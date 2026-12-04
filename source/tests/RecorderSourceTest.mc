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
    // service runs, copies and erases (the store is full: the edition's whole window). Its erasure
    // raises "t"; onStorageChanged, then the next update finds the count moved and rebuilds; the
    // plot data agrees with the store again.
    (:test)
    static function theServiceErasesWhileTheFaceLives(logger as Test.Logger) as Boolean {
        var s = new TestSource(NOW);
        fillByService(s, s.rec.plan.retain + 360);
        settle(s, NOW, 50);
        Test.assertEqualMessage(s.rebuilds, 1, "the start's rebuild");
        var t = s.fake.numberAt(Recorder.ERASURES);
        var later = NOW + 180;
        s.hist.now = later;
        var service = new Recorder(s.rec.plan, s.fake, s.hist, true);
        Test.assertEqualMessage(RecorderTest.serviceRun(service, s.hist, later, new FakeSwitches(true, false)),
            Recorder.RAN, "the face's lease has lapsed: the service runs");
        Test.assertMessage(service.erased > 0 && s.fake.numberAt(Recorder.ERASURES) > t, "it erased, and raised \"t\" first");
        s.storageChanged();
        settle(s, later, 50);
        Test.assertEqualMessage(s.rebuilds, 2, "the count moved: rebuilt");
        return agrees(s, later, "after the service");
    }

    // The service's runs, every 2 hours with the sweep, for `minutes` before NOW: a store as full
    // as the edition keeps.
    static function fillByService(s as TestSource, minutes as Number) as Void {
        var rec = new Recorder(s.rec.plan, s.fake, s.hist, true);
        for (var now = NOW - minutes; now < NOW; now += 120) {
            RecorderTest.serviceRun(rec, s.hist, now, new FakeSwitches(true, false));
        }
    }

    // The face's runs, every 5 minutes, for the 30 hours before NOW.
    static function fillByFace(s as TestSource) as Void {
        var rec = new Recorder(s.rec.plan, s.fake, s.hist, false);
        for (var now = NOW - 30 * 60; now < NOW; now += 5) {
            s.hist.now = now;
            rec.record(now, now * 60, false, new FakeSwitches(true, false));
            rec.retain(now, true, now + 1);
            rec.release();
        }
    }

    // Review of PR #74, finding 1: the face not updated from 11:30 to 12:10 UTC, no service run
    // between. Its run at 12:10 writes the page of 12:00 to 18:00 into the slot that held 06:00 to
    // 12:00 the day before (in Lite), whose last minutes the plot data still counts: it raises "t"
    // first, and the plot data is rebuilt rather than slid over bytes that are gone.
    (:test)
    static function aSlotWrittenOverRebuildsThePlotData(logger as Test.Logger) as Boolean {
        var s = new TestSource(NOW);
        fillByFace(s);
        settle(s, NOW, 20);
        for (var now = NOW + 1; now <= NOW + 48; now++) {
            tick(s, now);
        }
        if (!agrees(s, NOW + 48, "before the gap")) {
            return false;
        }
        settle(s, NOW + 88, 20);
        tick(s, NOW + 89);
        return agrees(s, NOW + 89, "after a 40-minute gap across 12:00 UTC");
    }

    // Finding 2: page writes refused (the free memory) while the lease's pass: the face's run
    // stops, and lets go of its lease, so that the service is not kept off; the service's trim,
    // unable to write a page, deletes it. Nothing older than the window stays.
    (:test)
    static function aStoppedRunLetsTheServiceIn(logger as Test.Logger) as Boolean {
        var s = new TestSource(NOW);
        fillByFace(s);
        settle(s, NOW, 20);
        s.fake.refuse = "p";
        var gave = 0;
        // Six hours: three service runs, keepFrom moved on by six hours past the full store's start.
        var end = NOW + 6 * 60;
        for (var now = NOW + 1; now < end; now++) {
            tick(s, now);
            if (now % 120 == 0) {
                var service = new Recorder(s.rec.plan, s.fake, s.hist, true);
                if (RecorderTest.serviceRun(service, s.hist, now, new FakeSwitches(true, false)) == Recorder.GAVE_WAY) {
                    gave++;
                }
            }
        }
        var plan = s.rec.plan;
        Test.assertEqualMessage(gave, 0, "the service never kept off");
        Test.assertMessage(!s.fake.anyBefore(plan, plan.keepFrom(end - 1, null)), "retention held: nothing before keepFrom");
        return true;
    }

    // Finding 5: a rebuild that completes across a move of the window is slid and added before any
    // retention, so it is not followed by a second one.
    (:test)
    static function aRebuildAcrossAWindowMoveIsTheOnlyOne(logger as Test.Logger) as Boolean {
        var s = new TestSource(NOW);
        fillByFace(s);
        for (var now = NOW; now < NOW + 12; now++) {
            tick(s, now);
        }
        Test.assertEqualMessage(s.rebuilds, 1, "one rebuild");
        return agrees(s, NOW + 11, "after");
    }

    // A sweep that deletes a damaged page inside the window (here two pages back, which no run
    // loads) is an erasure the plot data counts: it does not take the new "t" as its own, and is
    // rebuilt.
    (:test)
    static function anUnsafeErasureRebuilds(logger as Test.Logger) as Boolean {
        var s = new TestSource(NOW);
        fillByFace(s);
        settle(s, NOW, 20);
        var plan = s.rec.plan;
        var key = Recorder.slotKey(plan.slot(NOW / Page.MINUTES - 2));
        var torn = s.fake.get(key) as ByteArray;
        torn[370] = 9;
        s.fake.put(key, torn);
        // The keep floor moved, below the window: no minute more is kept or erased by it, but the
        // face sweeps at its next retention.
        s.fake.put(Recorder.KEEP_FLOOR, NOW - 5000);
        for (var now = NOW + 1; now <= NOW + 10; now++) {
            tick(s, now);
        }
        settle(s, NOW + 10, 20);
        Test.assertEqualMessage(s.rebuilds, 2, "rebuilt after the damaged page went");
        return agrees(s, NOW + 10, "without the damaged page's minutes");
    }

    // Finding 3: Clear history and Record history set on the watch, when their write is not made,
    // stay pending and are made at a later update.
    (:test)
    static function aWatchSwitchNotStoredIsRetried(logger as Test.Logger) as Boolean {
        var s = new TestSource(NOW);
        settle(s, NOW, 20);
        s.fake.refuse = "k";
        s.clearNow(NOW + 1);
        tick(s, NOW + 1);
        Test.assertEqualMessage(s.fake.numberAt(Recorder.KEEP_FLOOR), -1, "the floor could not be stored");
        s.fake.refuse = "w";
        s.recordOnWatch(false);
        Test.assertEqualMessage(s.fake.numberAt(Recorder.WATCH_RECORD), -1, "nor Record history's mirror");
        s.fake.refuse = null;
        tick(s, NOW + 2);
        Test.assertEqualMessage(s.fake.numberAt(Recorder.KEEP_FLOOR), NOW + 2, "the floor, for the minute it was asked in");
        Test.assertEqualMessage(s.fake.numberAt(Recorder.WATCH_RECORD), 1, "and the mirror, off");
        return true;
    }

    // Finding 6: the clock set back ten hours on the face alone: the pages after the present one go.
    (:test)
    static function theFaceSweepsWhenTheClockGoesBack(logger as Test.Logger) as Boolean {
        var s = new TestSource(NOW);
        fillByFace(s);
        settle(s, NOW, 20);
        var back = NOW - 600;
        s.force();
        settle(s, back, 20);
        tick(s, back);
        var plan = s.rec.plan;
        for (var slot = 0; slot < plan.pages; slot++) {
            var p = Page.numberOf(s.fake.get(Recorder.slotKey(slot)));
            if (p != null && p > back / Page.MINUTES) {
                Test.assertMessage(false, "page " + p + " is after the present one, " + (back / Page.MINUTES));
                return false;
            }
        }
        return true;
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
        // The rebuild's last update leaves retention to the next (finding 5).
        tick(s, NOW + 2);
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
