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
            if (s.settled()) {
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

    // #78: short of free memory, a rebuild does not start: it waits, an update at a time, with the
    // plot empty, and starts once there is room. A face started with a period it cannot afford
    // waits rather than stopping.
    (:test)
    static function aRebuildWaitsForMemory(logger as Test.Logger) as Boolean {
        var s = new TestSource(NOW);
        var window = Period.window(Period.LAST_24H, NOW, 0, 0);
        s.freeBytes = RecorderSource.REBUILD_FREE - 1;
        for (var i = 0; i < 5; i++) {
            tick(s, NOW);
        }
        Test.assertEqualMessage(s.rebuilds, 0, "no rebuild started");
        Test.assertMessage(s.waits >= 3, "it waited, an update at a time: " + s.waits);
        Test.assertMessage(s.plotData(window) == null && s.rebuilding(), "nothing drawn meanwhile");
        s.freeBytes = 1000000;
        var updates = settle(s, NOW, 20);
        Test.assertEqualMessage(s.rebuilds, 1, "with room, it starts");
        Test.assertMessage(updates < 20, "and ends");
        return agrees(s, NOW, "after the wait");
    }

    // #78: a rebuild under way goes on through a hide (a glance at a widget), and is let go only when
    // the settings view is about to be made (yieldMemory); then it starts again once the face
    // updates, and ends with the plot data the store holds.
    (:test)
    static function aRebuildLetGoForTheSettingsStartsAgain(logger as Test.Logger) as Boolean {
        var s = new TestSource(NOW);
        tick(s, NOW);
        tick(s, NOW);
        Test.assertMessage(s.rebuilding() && s.rebuilds == 1, "a rebuild under way");
        s.hide();
        settle(s, NOW, 20);
        Test.assertEqualMessage(s.rebuilds, 1, "a hide does not start it over");
        Test.assertMessage(agrees(s, NOW, "after a hide"), "and it ends as it would have");

        s = new TestSource(NOW);
        tick(s, NOW);
        tick(s, NOW);
        Test.assertMessage(s.rebuilding() && s.rebuilds == 1, "another, under way");
        s.yieldMemory();
        Test.assertMessage(s.rebuilding(), "let go for the settings: nothing to draw");
        var updates = settle(s, NOW, 20);
        Test.assertEqualMessage(s.rebuilds, 2, "it starts again at the next update");
        Test.assertMessage(updates < 20 && !s.rebuilding(), "and ends");
        return agrees(s, NOW, "after the settings");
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
        var service = RecorderTest.serviceRun(s.rec.plan, s.fake, s.hist, later, new FakeSwitches(true, false));
        Test.assertEqualMessage(service.outcome, Recorder.RAN, "the face's lease has lapsed: the service runs");
        Test.assertMessage(service.erased > 0 && s.fake.numberAt(Recorder.ERASURES) > t, "it erased, and raised \"t\" first");
        s.storageChanged();
        settle(s, later, 50);
        Test.assertEqualMessage(s.rebuilds, 2, "the count moved: rebuilt");
        return agrees(s, later, "after the service");
    }

    // The service's runs, every 2 hours with the sweep, for `minutes` before NOW: a store as full
    // as the edition keeps.
    static function fillByService(s as TestSource, minutes as Number) as Void {
        for (var now = NOW - minutes; now < NOW; now += 120) {
            RecorderTest.serviceRun(s.rec.plan, s.fake, s.hist, now, new FakeSwitches(true, false));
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

    // Finding 2: the face short of free memory, so that none of its writes is made (the guard
    // refuses them all), while the service, a process of its own, has memory. The face's runs stop
    // and let go of the lease, so the service is never kept off, and its retention keeps nothing
    // older than the window.
    (:test)
    static function aStoppedRunLetsTheServiceIn(logger as Test.Logger) as Boolean {
        var s = new TestSource(NOW);
        fillByFace(s);
        settle(s, NOW, 20);
        var serviceStore = FakeStore.sharing(s.fake);
        s.fake.refuse = "";
        var gave = 0;
        var last = 0;
        // Six hours: three service runs, keepFrom moved on by six hours past the full store's start.
        var end = NOW + 6 * 60;
        for (var now = NOW + 1; now < end; now++) {
            tick(s, now);
            if (now % 120 == 0) {
                last = now;
                if (RecorderTest.serviceRun(s.rec.plan, serviceStore, s.hist, now, new FakeSwitches(true, false)).outcome
                        == Recorder.GAVE_WAY) {
                    gave++;
                }
            }
        }
        var plan = s.rec.plan;
        Test.assertEqualMessage(gave, 0, "the service never kept off");
        // R6 at the service's last run: the face, unable to write, erases nothing between runs, so
        // the store lags by at most the time since then (§16.5).
        Test.assertMessage(last > NOW && !s.fake.anyBefore(plan, plan.keepFrom(last, null)),
            "retention held at the service's last run: nothing before its keepFrom");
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
        Test.assertEqualMessage(RecorderTest.serviceRun(s.rec.plan, s.fake, s.hist, NOW + 7, new FakeSwitches(true, false)).outcome,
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

    // Second review, 1: the face's first run stops (its lease cannot be written), and Record
    // history is then turned off on the watch, the property set but unsaved. The next run is not
    // taken as reading the properties as saved, and keeps "w".
    (:test)
    static function aWatchOffSurvivesAStoppedStart(logger as Test.Logger) as Boolean {
        var s = new TestSource(NOW);
        s.fake.refuse = "f";
        tick(s, NOW);
        s.fake.refuse = null;
        s.recordOnWatch(false);
        s.sw.record = false;
        tick(s, NOW + 1);
        Test.assertEqualMessage(s.fake.numberAt(Recorder.WATCH_RECORD), 1, "\"w\" kept until the property is saved");
        return true;
    }

    // Second review, 4: a clearing whose floor is stored only by a later retry, at an update with no
    // run due, drops the plot data at once: nothing cleared stays drawn. Its "t" is raised once.
    (:test)
    static function aClearingThatLandsLateRedraws(logger as Test.Logger) as Boolean {
        var s = new TestSource(NOW);
        settle(s, NOW, 20);
        for (var m = NOW + 1; m <= NOW + 6; m++) {
            tick(s, m);
        }
        var at = NOW + 6;
        var t = s.fake.numberAt(Recorder.ERASURES);
        s.fake.refuse = "k";
        s.clearNow(at);
        tick(s, at);
        tick(s, at);
        Test.assertEqualMessage(s.fake.numberAt(Recorder.ERASURES), t + 1, "\"t\" raised once over the tries");
        s.fake.refuse = null;
        var minutes = -1;
        for (var m = at + 1; m <= at + 3; m++) {
            tick(s, m);
            var d = s.plotData(Period.window(Period.LAST_24H, m, 0, 0));
            minutes = (d != null) ? d.minutes : 0;
        }
        Test.assertEqualMessage(s.fake.numberAt(Recorder.KEEP_FLOOR), at + 1, "the floor, for the minute of the clearing");
        Test.assertMessage(minutes <= 3, "the plot no longer shows what was cleared: " + minutes + " minutes");
        return true;
    }

    // Second review, 4: a clearing not yet stored has a last try when the face stops.
    (:test)
    static function aClearingIsTriedAgainAtStop(logger as Test.Logger) as Boolean {
        var s = new TestSource(NOW);
        settle(s, NOW, 20);
        s.fake.refuse = "k";
        s.clearNow(NOW + 1);
        s.fake.refuse = null;
        s.stop();
        Test.assertEqualMessage(s.fake.numberAt(Recorder.KEEP_FLOOR), NOW + 2, "stored at onStop");
        return true;
    }

    // Second review, 4: where the settings view runs without the face, a switch not stored is kept
    // and tried again at onStop.
    (:test)
    static function theSettingsViewAloneRetriesAtStop(logger as Test.Logger) as Boolean {
        var store = new FakeStore();
        store.refuse = "k";
        Recording.clearWith(store, NOW);
        store.refuse = "w";
        Recording.recordWith(store, 1);
        Test.assertMessage(Recording.pendingClear == NOW && Recording.pendingRecord == 1, "both pending");
        store.refuse = null;
        Recording.retryPending(store);
        Test.assertEqualMessage(store.numberAt(Recorder.KEEP_FLOOR), NOW + 1, "the floor stored at onStop");
        Test.assertEqualMessage(store.numberAt(Recorder.WATCH_RECORD), 1, "and the mirror");
        Test.assertMessage(Recording.pendingClear == -1 && Recording.pendingRecord == 0, "nothing pending");
        return true;
    }

    // Second review, 5: a retention the face cannot complete (here its "t" cannot be written
    // before the sweep deletes a damaged page) lets go of the lease.
    (:test)
    static function aStoppedRetentionReleasesTheLease(logger as Test.Logger) as Boolean {
        var s = new TestSource(NOW);
        fillByFace(s);
        settle(s, NOW, 20);
        tick(s, NOW + 1);
        s.fake.put(Recorder.slotKey(s.rec.plan.slot(NOW / Page.MINUTES - 2)), "torn");
        s.fake.put(Recorder.KEEP_FLOOR, NOW - 5000);
        s.fake.refuse = "t";
        tick(s, NOW + 5);
        Test.assertMessage(s.fake.get(Recorder.FACE_LEASE) == null, "the lease released");
        return true;
    }

    // Codex on #74: the face whose page writes are not made (the free memory), with no service run,
    // still keeps nothing older than the window: retention is due after a stopped copy too, and a
    // trim it cannot write deletes the page.
    (:test)
    static function aStoppedCopyStillRetains(logger as Test.Logger) as Boolean {
        var s = new TestSource(NOW);
        fillByFace(s);
        settle(s, NOW, 20);
        s.fake.refuse = "p";
        var last = NOW + 6 * 60 + 3;   // 16:45 UTC: a run's minute, past a move of the window
        for (var now = NOW + 1; now <= last; now++) {
            tick(s, now);
        }
        var plan = s.rec.plan;
        Test.assertMessage(!s.fake.anyBefore(plan, plan.keepFrom(last, null)), "nothing before keepFrom at the last run");
        return true;
    }

    // Codex on #74, second round: after a stopped copy the face's retention takes the turn again;
    // it lets it go afterwards, so the service, with memory of its own, is never held off by a face
    // that cannot write.
    (:test)
    static function aStoppedCopyLeavesNoLease(logger as Test.Logger) as Boolean {
        var s = new TestSource(NOW);
        fillByFace(s);
        settle(s, NOW, 20);
        var serviceStore = FakeStore.sharing(s.fake);
        s.fake.refuse = "p";
        var gave = 0;
        for (var now = NOW + 1; now <= NOW + 60; now++) {
            tick(s, now);
            if (now % 5 == 0) {
                Test.assertMessage(s.fake.get(Recorder.FACE_LEASE) == null, "minute " + (now - NOW) + ": no lease left");
                if (RecorderTest.serviceRun(s.rec.plan, serviceStore, s.hist, now, new FakeSwitches(true, false)).outcome
                        == Recorder.GAVE_WAY) {
                    gave++;
                }
            }
        }
        Test.assertEqualMessage(gave, 0, "the service never gave way to a face that could not write");
        return true;
    }

    // #104: the face rescans at start and when shown again after RESCAN_AFTER minutes or more, not at
    // every glance; minutes filled behind the plot data rebuild it, and it then agrees with the store.
    (:test)
    static function theFaceRescansAfterAnActivity(logger as Test.Logger) as Boolean {
        var s = new TestSource(NOW);
        s.hist.holeFrom = NOW - 100;
        s.hist.holeTo = NOW - 40;
        settle(s, NOW, 20);
        Test.assertEqualMessage(s.fake.minute(s.rec.plan, NOW - 50), 0, "the hole at start");
        var before = s.rebuilds;
        // A glance at a widget: shown again two minutes later, the history unchanged.
        s.force();
        settle(s, NOW + 2, 20);
        Test.assertEqualMessage(s.rec.rescan, false, "no rescan within RESCAN_AFTER");
        // An activity: away for 40 minutes; on save the system fills the hole in.
        s.hist.holeTo = 0;
        s.force();
        settle(s, NOW + 42, 20);
        Test.assertEqualMessage(s.rec.rescan, true, "a rescan on the return");
        Test.assertEqualMessage(s.fake.minute(s.rec.plan, NOW - 50), RecorderTest.want(NOW - 50), "the hole filled");
        Test.assertEqualMessage(s.rebuilds, before, "filled in place: no rebuild, the plot never blank");
        return agrees(s, NOW + 42, "after the rescan");
    }

    // #104: on screen, a rescan at least every RESCAN_EVERY minutes, for minutes the system fills in
    // after the face is back; filled in place.
    (:test)
    static function theFaceRescansHourlyOnScreen(logger as Test.Logger) as Boolean {
        var s = new TestSource(NOW);
        s.hist.holeFrom = NOW - 100;
        s.hist.holeTo = NOW - 40;
        settle(s, NOW, 20);
        var before = s.rebuilds;
        s.hist.holeTo = 0;
        var m = NOW + 1;
        var filled = false;
        for (; m <= NOW + RecorderSource.RESCAN_EVERY + 5; m++) {
            tick(s, m);
            if (s.fake.minute(s.rec.plan, NOW - 50) != 0) {
                filled = true;
                break;
            }
        }
        Test.assertMessage(filled && m >= NOW + RecorderSource.RESCAN_EVERY, "filled at the hourly rescan, minute " + (m - NOW));
        settle(s, m, 5);
        Test.assertEqualMessage(s.rebuilds, before, "in place: no rebuild");
        return agrees(s, m, "after the hourly rescan");
    }

    // #104 review, 1: a rescan whose write the free memory refuses is not tried again at every run.
    (:test)
    static function aStoppedRescanIsNotRepeated(logger as Test.Logger) as Boolean {
        var s = new TestSource(NOW);
        s.fake.refuse = "p";
        tick(s, NOW);
        Test.assertMessage(s.rec.rescan && s.rec.walked > 0, "the start rescans");
        tick(s, NOW + 5);
        Test.assertEqualMessage(s.rec.rescan, false, "five minutes later: no second rescan");
        return true;
    }

    // #104 review, nit 1: the clock set back makes a rescan due at once.
    (:test)
    static function aClockSetBackRescans(logger as Test.Logger) as Boolean {
        var s = new TestSource(NOW);
        settle(s, NOW, 20);
        s.force();
        tick(s, NOW - 30);
        Test.assertEqualMessage(s.rec.rescan, true, "a rescan after the clock went back");
        return true;
    }

    // #104: the service's rescan fills minutes behind the cursor of a face that is alive; "t" raised
    // first, so the face's plot data is built again, and agrees with the store, not short of them.
    (:test)
    static function theServicesRescanRebuildsTheFace(logger as Test.Logger) as Boolean {
        var s = new TestSource(NOW);
        s.hist.holeFrom = NOW - 100;
        s.hist.holeTo = NOW - 40;
        settle(s, NOW, 20);
        var before = s.rebuilds;
        var t = s.rec.erasures();
        s.hist.holeTo = 0;
        s.hide();
        RecorderTest.serviceRun(s.rec.plan, s.fake, s.hist, NOW + 20, s.sw);
        Test.assertEqualMessage(s.rec.erasures(), t + 1, "the service raised t before filling");
        s.storageChanged();
        settle(s, NOW + 21, 20);
        Test.assertMessage(s.rebuilds > before, "the face built its plot data again");
        return agrees(s, NOW + 21, "after the service's rescan");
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

    // The free memory the source sees: plenty, whatever the test runner has, unless a test sets less.
    var freeBytes as Number = 1000000;

    function free() as Number {
        return freeBytes;
    }

}
