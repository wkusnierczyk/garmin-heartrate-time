using Toybox.Test;

import Toybox.Lang;


// The face's source (DESIGN.md §16.4, §16.7) stepped as Plot steps it, on a made-up store and
// history: the first start (a run that takes its update, then a rebuild of SCAN_MINUTES an update,
// nothing drawn meanwhile), a day on screen, the service erasing while the face is alive, Clear
// history on the watch, Record history off. Retention is the build's: Lite's day, or the week
// Premium and the development build keep.
(:test)
class RecorderSourceTest {

    static const NOW = 29936802;   // Wed 2 Dec 2026, 10:42 UTC

    // One update at minute now, as Plot.update makes it. Returns the step's status.
    static function tick(s as TestSource, now as Number) as Number {
        var window = Period.window(Period.LAST_24H, now, 0, 0);
        var due = Period.readDue(s.lastRead, now, Period.LAST_24H);
        if (due) {
            s.lastRead = now;
        }
        s.hist.now = now;
        return s.step(now, due, window);
    }

    // Updates at minute now until the plot data is there (at most `most`); returns how many.
    static function settle(s as TestSource, now as Number, most as Number) as Number {
        var n = 0;
        while (n < most) {
            tick(s, now);
            n++;
            if (!s.rebuilding()) {
                break;
            }
        }
        return n;
    }

    // The plot data drawn agrees with the store: what it holds from the window's start (or the keep
    // floor) up to the cursor.
    static function agrees(s as TestSource, now as Number, what as String) as Boolean {
        var window = Period.window(Period.LAST_24H, now, 0, 0);
        var got = s.plotData(window);
        if (got == null) {
            Test.assertMessage(false, what + ": no plot data");
            return false;
        }
        var plan = s.rec.plan;
        var keep = plan.keepFrom(now, s.rec.numberAt(Recorder.KEEP_FLOOR));
        var from = (keep > window.start) ? keep : window.start;
        var want = PlotWorkTest.reference(s.fake, plan, window, from, s.rec.cursorAt(now));
        if (!got.sameAs(want)) {
            Test.assertMessage(false, what + ": " + got.minutes + " minutes, not " + want.minutes);
            return false;
        }
        return true;
    }

    // The first start: the run reads 360 samples and takes its update; the rebuild follows, 300
    // minutes an update, with nothing to draw; then the plot data is the six hours copied.
    (:test)
    static function theFirstStart(logger as Test.Logger) as Boolean {
        var s = new TestSource(NOW);
        var window = Period.window(Period.LAST_24H, NOW, 0, 0);
        Test.assertEqualMessage(tick(s, NOW), PlotSource.WORKING, "the first update reads");
        Test.assertEqualMessage(s.walked, 360, "the system's six hours");
        Test.assertMessage(s.plotData(window) == null && s.rebuilding(), "nothing to draw yet");
        var updates = settle(s, NOW, 20);
        var minutes = window.start + window.span() - window.start;
        Test.assertMessage(updates <= (minutes + 299) / 300 + 1, "rebuilt in " + updates + " updates");
        Test.assertEqualMessage(s.rebuilds, 1, "one rebuild");
        var d = s.plotData(window);
        Test.assertMessage(d != null && d.minutes > 300 && !d.off, "six hours drawn");
        return agrees(s, NOW, "at start");
    }

    // A day and a half on screen, an update a minute: the plot data always agrees with the store, no
    // rebuild after the first, retention keeps the store to the edition's window.
    (:test)
    static function aDayOnScreen(logger as Test.Logger) as Boolean {
        var s = new TestSource(NOW);
        settle(s, NOW, 20);
        for (var now = NOW + 1; now < NOW + 36 * 60; now++) {
            tick(s, now);
            if (s.rebuilding()) {
                Test.assertMessage(false, "minute " + (now - NOW) + ": rebuilding");
                return false;
            }
            if (now % 90 == 0 && !agrees(s, now, "minute " + (now - NOW))) {
                return false;
            }
        }
        Test.assertEqualMessage(s.rebuilds, 1, "the first rebuild only");
        var plan = s.rec.plan;
        Test.assertMessage(!s.fake.anyBefore(plan, plan.keepFrom(NOW + 36 * 60 - 1, null)), "nothing older than the window");
        var d = s.plotData(Period.window(Period.LAST_24H, NOW + 36 * 60 - 1, 0, 0)) as PlotData;
        Test.assertMessage(d.minutes > 1300, "a full day drawn from the recording: " + d.minutes + " minutes");
        return true;
    }

    // The face not updated for three hours (the display off, sleep mode): its lease lapses, the
    // service runs, copies and erases. onStorageChanged, then the next update finds the erasure
    // count moved and rebuilds; the plot data agrees with the store again.
    (:test)
    static function theServiceErasesWhileTheFaceLives(logger as Test.Logger) as Boolean {
        var s = new TestSource(NOW);
        settle(s, NOW, 20);
        var later = NOW + 180;
        s.hist.now = later;
        var service = new Recorder(s.rec.plan, s.fake, s.hist, true);
        Test.assertEqualMessage(RecorderTest.serviceRun(service, s.hist, later, new FakeSwitches(true, false)),
            Recorder.RAN, "the face's lease has lapsed: the service runs");
        s.storageChanged();
        tick(s, later);
        Test.assertMessage(s.rebuilds == 2 || !s.rebuilding(), "the count moved: rebuilt");
        settle(s, later, 20);
        return agrees(s, later, "after the service");
    }

    // A service run while the face is on screen gives way.
    (:test)
    static function theServiceGivesWay(logger as Test.Logger) as Boolean {
        var s = new TestSource(NOW);
        settle(s, NOW, 20);
        tick(s, NOW + 5);
        var service = new Recorder(s.rec.plan, s.fake, s.hist, true);
        Test.assertEqualMessage(RecorderTest.serviceRun(service, s.hist, NOW + 7, new FakeSwitches(true, false)),
            Recorder.GAVE_WAY, "a face lease two minutes old");
        return true;
    }

    // Clear history on the watch: the plot data is rebuilt, empty, at once; the minutes recorded
    // after it are drawn; nothing before it ever is.
    (:test)
    static function clearHistoryEmptiesThePlot(logger as Test.Logger) as Boolean {
        var s = new TestSource(NOW);
        settle(s, NOW, 20);
        s.clearNow(NOW + 2);
        settle(s, NOW + 2, 20);
        var window = Period.window(Period.LAST_24H, NOW + 2, 0, 0);
        var d = s.plotData(window);
        Test.assertMessage(d != null && d.isEmpty(), "recording starts now");
        Test.assertMessage(!s.fake.anyBefore(s.rec.plan, NOW + 3), "nothing before the floor is stored");
        for (var now = NOW + 3; now <= NOW + 20; now++) {
            tick(s, now);
        }
        d = s.plotData(Period.window(Period.LAST_24H, NOW + 20, 0, 0));
        Test.assertMessage(d != null && d.minutes > 10 && d.minutes <= 18, "the minutes since: " + (d != null ? d.minutes : -1));
        return agrees(s, NOW + 20, "after the clearing");
    }

    // Record history off with nothing stored: the plot data is empty and says so (§13).
    (:test)
    static function recordingOff(logger as Test.Logger) as Boolean {
        var s = new TestSource(NOW);
        s.sw.record = false;
        settle(s, NOW, 20);
        var d = s.plotData(Period.window(Period.LAST_24H, NOW, 0, 0));
        Test.assertMessage(d != null && d.isEmpty() && d.off, "empty, and off");
        Test.assertEqualMessage(s.hist.opened, 0, "the history is not read");
        return true;
    }

}


// The face's source on a FakeStore and a FakeHistory, its switches made up, its seconds the
// minute's.
(:test)
class TestSource extends RecorderSource {

    var fake as FakeStore;
    var hist as FakeHistory;
    var sw as FakeSwitches;
    var lastRead as Number? = null;

    function initialize(now as Number) {
        var store = new FakeStore();
        var history = new FakeHistory(now);
        RecorderSource.initialize(store, history);
        fake = store;
        hist = history;
        sw = new FakeSwitches(true, false);
    }

    function switches() as Switches {
        return sw;
    }

    function seconds(now as Number) as Number {
        return now * 60 + 30;
    }

}
