using Toybox.Graphics;
using Toybox.Time;
using Toybox.WatchUi;

import Toybox.Lang;


// The measurements page (issue #29; design/DESIGN.md, section 19): screens of plain text,
// one at a time. Up and down, or a swipe, step through them; select opens the steps that
// run only on demand; back returns to the menu. A step that takes several updates (a
// summary, the full walk) is run from this view's own, which it asks for until it is done.
class DevPageView extends WatchUi.View {

    private var _stats as DevStats;
    private var _page as Number = 0;

    function initialize(stats as DevStats) {
        View.initialize();
        _stats = stats;
    }

    function onShow() as Void {
        _stats.refreshService();
        _stats.refreshRecorder(true);
    }

    // Leaving the page stores what its steps produced, as the face's own onHide does.
    function onHide() as Void {
        _stats.save(Time.now().value());
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        // A summary asked for from this page has no face update to run it.
        _stats.pump();
        _stats.refreshRecorder(false);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();
        DevPages.draw(dc, DevPages.lines(_page, _stats));
        if (_stats.pending()) {
            WatchUi.requestUpdate();
        }
    }

    function turn(by as Number) as Void {
        _page = (_page + by + DevPages.COUNT) % DevPages.COUNT;
        WatchUi.requestUpdate();
    }

    function show(page as Number) as Void {
        _page = page;
        WatchUi.requestUpdate();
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


// The steps that run only when asked for.
module DevActions {

    const SUMMARY = "Summary now";
    const PROBE_PAGE = "Store 372 B";
    const PROBE_BIG = "Store 5000 B";
    const PROBE_LEASE = "Store a lease";
    const FULL_WALK = "Full history walk";
    const WATCHDOG = "Watchdog step";
    const RESET = "Reset everything";

    function build() as WatchUi.Menu2 {
        var menu = new WatchUi.Menu2({ :title => "Run a step" });
        menu.addItem(new WatchUi.MenuItem(SUMMARY, "Both history calls", SUMMARY, null));
        menu.addItem(new WatchUi.MenuItem(PROBE_PAGE, "Write, read, time", PROBE_PAGE, null));
        menu.addItem(new WatchUi.MenuItem(PROBE_BIG, "Write, read, time", PROBE_BIG, null));
        menu.addItem(new WatchUi.MenuItem(PROBE_LEASE, "Four numbers", PROBE_LEASE, null));
        menu.addItem(new WatchUi.MenuItem(FULL_WALK, "All of it, in parts", FULL_WALK, null));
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
        if (PROBE_PAGE.equals(id)) {
            stats.probeStorage(DevStats.PAGE_CODE, stats.PAGE_BYTES);
            return DevPages.PROBES;
        }
        if (PROBE_BIG.equals(id)) {
            stats.probeStorage(DevStats.BIG_CODE, stats.BIG_BYTES);
            return DevPages.PROBES;
        }
        if (PROBE_LEASE.equals(id)) {
            stats.probeStorage(DevStats.LEASE_CODE, 0);
            return DevPages.PROBES;
        }
        if (FULL_WALK.equals(id)) {
            stats.requestFullWalk();
            return DevPages.DEPTH;
        }
        if (WATCHDOG.equals(id)) {
            stats.watchdogStep();
            return DevPages.PROBES;
        }
        if (RESET.equals(id)) {
            stats.reset();
            return DevPages.SAVES;
        }
        return DevPages.CALLS;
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
