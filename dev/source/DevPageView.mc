using Toybox.Application;
using Toybox.Application.Storage;
using Toybox.Graphics;
using Toybox.Time;
using Toybox.WatchUi;

import Toybox.Lang;


// The measurements page (issue #29; design/DESIGN.md, section 19): screens of plain text,
// one at a time. Up and down, or a swipe, step through them; select opens the steps that
// run only on demand; back returns to the menu. A step that takes several updates (a
// summary) is run from this view's own, which it asks for until it is done.
//
// Lazily (#78): the screen shown is the only one laid out, and what it reads from storage (the
// service's runs, the recorder's figures, the store) it reads when it is shown, into a DevScreen
// that goes when it is left. On the watch the page ran out of memory reading every screen's
// figures at once on top of the face and the menu.
class DevPageView extends WatchUi.View {

    private var _stats as DevStats;
    // Opened on screen 2, as before #79: screens 1 and 16 read the update times from storage under the
    // settings (DevStats.yieldPerf), about 1.3 KB while one is shown, so only when asked for.
    private var _page as Number = DevPages.SENSOR;
    // What the screen shown read for itself; null until it is drawn, and again once it is left.
    private var _screen as DevScreen? = null;

    function initialize(stats as DevStats) {
        View.initialize();
        _stats = stats;
    }

    // Leaving the page stores what its steps produced, as the face's own onHide does, and lets
    // the screen's figures go.
    function onHide() as Void {
        _screen = null;
        _stats.save(Time.now().value());
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        // A summary asked for from this page has no face update to run it.
        _stats.pump();
        var screen = _screen;
        if (screen == null) {
            screen = new DevScreen(_page, _stats);
            _screen = screen;
        } else {
            screen.step();
        }
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();
        DevPages.draw(dc, DevPages.lines(_page, _stats, screen));
        if (_stats.pending() || screen.scanning()) {
            WatchUi.requestUpdate();
        }
    }

    function turn(by as Number) as Void {
        show((_page + by + DevPages.COUNT) % DevPages.COUNT);
    }

    // The screen left lets its figures go before the next reads its own.
    function show(page as Number) as Void {
        _page = page;
        _screen = null;
        WatchUi.requestUpdate();
    }

}


// What one screen of the page reads for itself, and holds only while it is shown: its lines as
// written by tools/dev-screens.py (a jsonData resource; DevPages.lines lays them out), the service's
// runs and its last error (screens 9 and 10), the history's shape and the runs that filled (13, #107),
// the update times and the recorder's runs (1 and 16, #79),
// the face's recorder's figures (14, read again at each update), what the store holds (15, read a
// slot an update: reading every byte of 29 pages in one call is too near the watchdog, review of PR
// #74, finding 8) and the service's recorder run (13 and 15).
// Nothing for the other screens, which show the collectors' own figures.
class DevScreen {

    var spec as Array<String>;
    var numbers as Array<Number> = [] as Array<Number>;
    var more as Array<Number> = [] as Array<Number>;
    var text as String = "";
    // Screen 13's text lines: the history shape's heading and its newest runs (anything but a String
    // in them is a line left out, DevPages.line).
    var words as Array<String> = [] as Array<String>;

    private var _page as Number;
    // The next slot of the store to read, or -1 once every slot is read.
    private var _slot as Number = -1;
    private var _slots as Number = 0;

    function initialize(page as Number, stats as DevStats) {
        _page = page;
        spec = Application.loadResource(DevPages.resource(page)) as Array<String>;
        if (page == DevPages.SERVICE || page == DevPages.RUNS) {
            numbers = stats.loadNumbers(DevKeys.SERVICE_RUNS, -DevKeys.RUN_SIZE);
            if (page == DevPages.RUNS) {
                text = stats.loadString(DevKeys.SERVICE_ERROR);
            }
        } else if (page == DevPages.SHAPE) {
            try {
                var shape = Storage.getValue(DevKeys.SHAPE);
                if (shape instanceof Lang.Array) {
                    words = shape as Array<String>;
                }
            } catch (e) {
            }
            numbers = stats.loadNumbers(DevKeys.FACE_FILLS, -DevRec.FILL);
            more = stats.loadNumbers(DevKeys.RECORDER_SERVICE, DevRecService.SIZE);
        } else if (page == DevPages.AWAKE_TIMES || page == DevPages.LOW_TIMES) {
            // Read from storage while the face has let them go (DevStats.yieldPerf).
            var perf = stats.perf;
            if (perf.size() == 0) {
                perf = stats.loadPerf();
            }
            numbers = DevPerf.figures(perf, Time.now().value(), stats.counters[DevStats.RESET_TIME]);
        } else if (page == DevPages.RECORDER) {
            numbers = DevRec.face();
        } else if (page == DevPages.STORE) {
            numbers = DevRec.store();
            more = stats.loadNumbers(DevKeys.RECORDER_SERVICE, DevRecService.SIZE);
            _slots = DevRec.slots();
            _slot = 0;
        }
    }

    // At each update after the first: the recorder's figures again, or the store's next slot.
    function step() as Void {
        if (_page == DevPages.RECORDER) {
            numbers = DevRec.face();
        } else if (_slot >= 0) {
            try {
                DevRec.scanSlot(numbers, _slot);
                _slot++;
            } catch (e) {
                _slot = _slots;
            }
            if (_slot >= _slots) {
                _slot = -1;
            }
        }
    }

    // Whether the store's figures are still being read, a slot an update.
    function scanning() as Boolean {
        return _slot >= 0;
    }

}


class DevPageDelegate extends WatchUi.BehaviorDelegate {

    private var _view as DevPageView;

    function initialize(view as DevPageView) {
        BehaviorDelegate.initialize();
        _view = view;
    }

    function onNextPage() as Boolean {
        _view.turn(1);
        return true;
    }

    function onPreviousPage() as Boolean {
        _view.turn(-1);
        return true;
    }

    function onSelect() as Boolean {
        WatchUi.pushView(DevActions.build(), new DevActionsDelegate(_view), WatchUi.SLIDE_LEFT);
        return true;
    }

    function onBack() as Boolean {
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
        return true;
    }

}


// The steps that run only when asked for. Store 372 B and Store a lease are gone (#78): what they
// asked is answered (design/recording.md, M2 and M3).
module DevActions {

    const SUMMARY = "Summary now";
    const WATCHDOG = "Watchdog step";
    const RESET = "Reset everything";

    function build() as WatchUi.Menu2 {
        var menu = new WatchUi.Menu2({ :title => "Run a step" });
        menu.addItem(new WatchUi.MenuItem(SUMMARY, "Both history calls", SUMMARY, null));
        menu.addItem(new WatchUi.MenuItem(WATCHDOG, "Doubles; will crash", WATCHDOG, null));
        menu.addItem(new WatchUi.MenuItem(RESET, "Clears all figures", RESET, null));
        return menu;
    }

    // Runs the step named and returns the screen that shows its result.
    function run(id as Object?, stats as DevStats) as Number {
        if (SUMMARY.equals(id)) {
            stats.requestSummary();
            return DevPages.SENSOR;
        }
        if (WATCHDOG.equals(id)) {
            stats.watchdogStep();
            return DevPages.PROBES;
        }
        if (RESET.equals(id)) {
            stats.reset();
            return DevPages.SAVES;
        }
        return DevPages.SENSOR;
    }

}


class DevActionsDelegate extends WatchUi.Menu2InputDelegate {

    private var _view as DevPageView;

    function initialize(view as DevPageView) {
        Menu2InputDelegate.initialize();
        _view = view;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        _view.show(DevActions.run(item.getId(), Dev.get()));
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }

}
