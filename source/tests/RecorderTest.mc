using Toybox.Test;

import Toybox.Lang;


// The recorder (DESIGN.md §16.4, §16.5, §17), on a store in a dictionary and a made-up history: the
// copy, the cursor, the page boundaries, a minute written once, the gaps, a dense history, the clock
// set back, the leases, the layout version, retention at every boundary and after days away, the
// two switches and their stored states, a write the memory does not allow, a damaged page.
(:test)
class RecorderTest {

    static const NOW = 29936802;   // Wed 2 Dec 2026, 10:42 UTC: offset 282 of page 83157
    static const P = 83157;

    static function lite() as Retention.Plan {
        return new Retention.Plan(false);
    }

    static function on() as FakeSwitches {
        return new FakeSwitches(true, false);
    }

    // A run of the service: the production code, RecorderService.run, on the test's plan, store,
    // history and switches, at 30 seconds into the minute. Returns its recorder.
    static function serviceRun(plan as Retention.Plan, store as RecordStore, hist as FakeHistory, now as Number,
                               sw as Switches) as Recorder {
        hist.now = now;
        return RecorderService.run(plan, store, hist, sw, now * 60 + 30);
    }

    // The value the history holds for a minute, as stored.
    static function want(m as Number) as Number {
        return Page.encode(FakeHistory.value(m));
    }

    // Every minute from `from` up to, not including, `to` holds what the history had.
    static function holds(store as FakeStore, plan as Retention.Plan, from as Number, to as Number) as Boolean {
        for (var m = from; m < to; m++) {
            if (store.minute(plan, m) != want(m)) {
                Test.assertMessage(false, "minute " + m + ": " + store.minute(plan, m) + ", not " + want(m));
                return false;
            }
        }
        return true;
    }

    (:test)
    static function theFirstRunCopiesTheLastSixHours(logger as Test.Logger) as Boolean {
        var plan = lite();
        var store = new FakeStore();
        var hist = new FakeHistory(NOW);
        var rec = new Recorder(plan, store, hist, false);
        Test.assertEqual(rec.record(NOW, NOW * 60, true, on()), Recorder.RAN);
        Test.assertEqualMessage(hist.opened, 360, "asked for 360, never more (R10)");
        Test.assertEqualMessage(rec.walked, 360, "walked them in one call");
        Test.assertEqualMessage(rec.cursor, NOW + 1, "the cursor: the minute after the newest sample");
        Test.assertEqualMessage(store.numberAt(Recorder.VERSION_KEY), 1, "the layout version");
        Test.assertEqualMessage(rec.t, 1, "a new store raised the erasure count");
        var b = store.get("p2") as ByteArray;
        var q = store.get("p1") as ByteArray;
        Test.assertMessage(Page.upto(b) == 283 && Page.upto(q) == 360, "upto 283 in page P, 360 in P - 1");
        Test.assertEqualMessage(rec.written, 2, "two pages, the older first");
        return holds(store, plan, NOW - 359, NOW + 1);
    }

    (:test)
    static function aLaterRunReadsFromTheCursor(logger as Test.Logger) as Boolean {
        var plan = lite();
        var store = new FakeStore();
        var hist = new FakeHistory(NOW);
        var rec = new Recorder(plan, store, hist, false);
        rec.record(NOW, NOW * 60, true, on());
        hist.now = NOW + 5;
        Test.assertEqual(rec.record(NOW + 5, (NOW + 5) * 60, false, on()), Recorder.RAN);
        Test.assertEqualMessage(hist.opened, 6, "now - cursor + 2");
        Test.assertEqualMessage(rec.walked, 6, "the five new minutes, and the first old one, which stops it");
        Test.assertEqualMessage(rec.cursor, NOW + 6, "moved on by five");
        Test.assertEqualMessage(rec.written, 1, "one page written");
        // Two runs that each saw different minutes of one bucket: both sets are in the page
        // (§16.10, 2).
        return holds(store, plan, NOW - 359, NOW + 6);
    }

    // §16.4, step 6, at the boundary: a newest sample in the first minute of P gives upto(P) = 1 and
    // upto(P - 1) = 360; one in the last minute of P - 1, with the run already in P, gives
    // upto(P - 1) = 360 and no page P.
    (:test)
    static function theCursorMovesOnTheNewestSamplesPage(logger as Test.Logger) as Boolean {
        var plan = lite();
        var start = Page.first(P);
        var store = new FakeStore();
        var hist = new FakeHistory(start);
        var rec = new Recorder(plan, store, hist, false);
        rec.record(start, start * 60, true, on());
        var b = store.get(Recorder.slotKey(plan.slot(P))) as ByteArray;
        var q = store.get(Recorder.slotKey(plan.slot(P - 1))) as ByteArray;
        Test.assertMessage(Page.upto(b) == 1 && Page.upto(q) == 360, "first minute of P: upto 1 and 360");

        store = new FakeStore();
        hist = new FakeHistory(start);
        hist.ahead = -1;
        rec = new Recorder(plan, store, hist, false);
        rec.record(start, start * 60, true, on());
        Test.assertMessage(store.get(Recorder.slotKey(plan.slot(P))) == null, "the newest sample in P - 1: no page P");
        q = store.get(Recorder.slotKey(plan.slot(P - 1))) as ByteArray;
        Test.assertEqualMessage(Page.upto(q), 360, "P - 1 taken in whole");
        Test.assertEqualMessage(rec.cursor, start, "the cursor is P's first minute");
        hist.ahead = 0;
        hist.now = start + 5;
        rec.record(start + 5, (start + 5) * 60, false, on());
        Test.assertEqualMessage(hist.opened, 7, "five minutes later: from the first minute of P");
        return holds(store, plan, start - 359, start + 6);
    }

    // R7: a byte is set only if it is 0. A minute already set by an earlier run keeps its value.
    (:test)
    static function aMinuteIsWrittenOnce(logger as Test.Logger) as Boolean {
        var plan = lite();
        var store = new FakeStore();
        var b = Page.make(P, 0);
        b[Page.HEAD + 282 - 3] = 99;
        Page.setUpto(b, 282 - 10);
        store.put(Recorder.slotKey(plan.slot(P)), b);
        store.put(Recorder.VERSION_KEY, 1);
        var hist = new FakeHistory(NOW);
        var rec = new Recorder(plan, store, hist, false);
        rec.record(NOW, NOW * 60, true, on());
        Test.assertEqualMessage(store.minute(plan, NOW - 3), 99, "set before: kept");
        Test.assertEqualMessage(store.minute(plan, NOW - 4), want(NOW - 4), "the others placed");
        Test.assertEqualMessage(store.minute(plan, NOW - 11), 0, "and nothing before the cursor");
        return true;
    }

    // A gap is minutes whose byte is 0 (§16.6): an invalid sample's minute is taken in with nothing
    // stored, and a minute the history no longer holds was never copied.
    (:test)
    static function aGapIsZeros(logger as Test.Logger) as Boolean {
        var plan = lite();
        var store = new FakeStore();
        var hist = new FakeHistory(NOW);
        hist.depth = 100;
        var rec = new Recorder(plan, store, hist, false);
        rec.record(NOW, NOW * 60, true, on());
        var invalid = (NOW / 97) * 97;
        Test.assertMessage(FakeHistory.value(invalid) == null && store.minute(plan, invalid) == 0,
            "a sample with no value: nothing stored");
        Test.assertEqualMessage(rec.cursor, NOW + 1, "but its minute was taken in");
        Test.assertEqualMessage(store.minute(plan, NOW - 150), 0, "older than the history: nothing");
        Test.assertEqualMessage(store.minute(plan, NOW - 99), want(NOW - 99), "the history's oldest minute is there");
        return true;
    }

    // More than one entry a minute: the newest `count` do not reach the cursor. What was read is
    // placed, the cursor stays, "d" is stored, and every later read asks for 360.
    (:test)
    static function aDenseHistoryAsksFor360(logger as Test.Logger) as Boolean {
        var plan = lite();
        var store = new FakeStore();
        var hist = new FakeHistory(NOW);
        var rec = new Recorder(plan, store, hist, false);
        rec.record(NOW, NOW * 60, true, on());
        hist.per = 2;
        hist.now = NOW + 5;
        rec.record(NOW + 5, (NOW + 5) * 60, false, on());
        Test.assertEqualMessage(hist.opened, 6, "six entries: three minutes of two");
        Test.assertEqualMessage(store.numberAt(Recorder.DENSE), 1, "\"d\" stored");
        Test.assertEqualMessage(rec.cursor, NOW + 1, "the cursor stays");
        Test.assertEqualMessage(store.minute(plan, NOW + 5), want(NOW + 5), "what was read is placed");
        hist.now = NOW + 6;
        rec.record(NOW + 6, (NOW + 6) * 60, false, on());
        Test.assertEqualMessage(hist.opened, 360, "then 360, every time");
        Test.assertEqualMessage(rec.cursor, NOW + 7, "which reaches");
        return holds(store, plan, NOW - 359, NOW + 7);
    }

    // §16.4, step 3: the clock set back an hour. Page P's bytes after now are erased, "t" first, and
    // the cursor is now; entries stamped after now are skipped.
    (:test)
    static function theClockSetBack(logger as Test.Logger) as Boolean {
        var plan = lite();
        var store = new FakeStore();
        var hist = new FakeHistory(NOW);
        var rec = new Recorder(plan, store, hist, false);
        rec.record(NOW, NOW * 60, true, on());
        var t = rec.t;
        var back = NOW - 60;
        hist.now = back;
        hist.ahead = 60;
        rec.record(back, back * 60, false, on());
        Test.assertEqualMessage(rec.t, t + 1, "\"t\" raised");
        Test.assertMessage(rec.unsafe, "an erasure inside what the plot counts");
        for (var m = back + 1; m <= NOW; m++) {
            if (store.minute(plan, m) != 0) {
                Test.assertMessage(false, "minute " + m + " is after now and still stored");
                return false;
            }
        }
        Test.assertEqualMessage(store.minute(plan, back), want(back), "now itself stays");
        Test.assertEqualMessage(Page.upto(store.get("p2") as ByteArray), back - Page.first(P), "upto at now's offset");
        return true;
    }

    // §16.4, step 0.
    (:test)
    static function theLeases(logger as Test.Logger) as Boolean {
        var plan = lite();
        var sec = NOW * 60;
        var store = new FakeStore();
        var hist = new FakeHistory(NOW);
        var service = new Recorder(plan, store, hist, true);
        var face = new Recorder(plan, store, hist, false);
        store.put(Recorder.FACE_LEASE, sec - 100);
        store.puts = 0;
        Test.assertEqualMessage(service.record(NOW, sec, true, on()), Recorder.GAVE_WAY, "a face lease of 100 s: the service gives way");
        Test.assertMessage(store.get(Recorder.SERVICE_LEASE) == null, "and leaves no lease of its own");
        Test.assertMessage(store.get("p2") == null, "having touched nothing");
        // #132: on 2026-12-09 every page that went back did so after a service run that gave way and
        // wrote only its lease. A service run that finds the face at work writes and deletes nothing.
        Test.assertEqualMessage(store.puts, 0, "the service, giving way, writes nothing");
        Test.assertEqualMessage(store.removes, 0, "nor deletes anything");
        // The face starts between the service's first look and its lease: the service, looking
        // again, still gives way, and clears its lease.
        store.remove(Recorder.FACE_LEASE);
        store.arriveOn = Recorder.SERVICE_LEASE;
        store.arriveKey = Recorder.FACE_LEASE;
        store.arriveValue = sec;
        Test.assertEqualMessage(service.record(NOW, sec, true, on()), Recorder.GAVE_WAY, "the face came in between: the service gives way");
        Test.assertMessage(store.get(Recorder.SERVICE_LEASE) == null, "and clears its lease");
        Test.assertMessage(store.get("p2") == null, "having touched no page");
        store.put(Recorder.FACE_LEASE, sec - 660);
        Test.assertEqualMessage(service.record(NOW, sec, true, on()), Recorder.RAN, "11 minutes old: expired");
        service.release();
        store.put(Recorder.FACE_LEASE, sec + 600);
        Test.assertEqualMessage(service.record(NOW, sec, true, on()), Recorder.RAN, "dated in the future: expired");
        store.put(Recorder.SERVICE_LEASE, sec - 10);
        Test.assertEqualMessage(face.record(NOW, sec, false, on()), Recorder.GAVE_WAY, "a service lease of 10 s: the face waits");
        Test.assertEqualMessage(store.numberAt(Recorder.FACE_LEASE), sec, "having announced itself first");
        store.put(Recorder.SERVICE_LEASE, sec - 40);
        Test.assertEqualMessage(face.record(NOW, sec, false, on()), Recorder.RAN, "40 s: the service is gone");
        store.refuse = "";
        face.release();
        Test.assertMessage(store.get(Recorder.FACE_LEASE) == null, "released, deleted: even where no write can be made");
        return true;
    }

    // §16.4, step 1: another layout. Every page goes and is copied again; the floors stay.
    (:test)
    static function aNewLayoutKeepsTheFloors(logger as Test.Logger) as Boolean {
        var plan = lite();
        var store = new FakeStore();
        var hist = new FakeHistory(NOW);
        var rec = new Recorder(plan, store, hist, false);
        rec.record(NOW, NOW * 60, true, on());
        store.put(Recorder.VERSION_KEY, 99);
        store.put("p4", Page.make(P + 2, 0));
        store.put(Recorder.KEEP_FLOOR, NOW - 30);
        var t = store.get(Recorder.ERASURES) as Number;
        rec.record(NOW, NOW * 60, false, on());
        Test.assertEqualMessage(store.numberAt(Recorder.VERSION_KEY), 1, "the version, last");
        Test.assertEqualMessage(store.numberAt(Recorder.ERASURES), t + 1, "\"t\" raised");
        Test.assertMessage(store.get("p4") == null, "every page deleted");
        Test.assertEqualMessage(store.numberAt(Recorder.KEEP_FLOOR), NOW - 30, "the keep floor kept");
        Test.assertEqualMessage(store.minute(plan, NOW - 31), 0, "and obeyed: nothing before it copied again");
        return holds(store, plan, NOW - 30, NOW + 1);
    }

    // R6 over 30 hours of the face on screen (a run every 5 minutes) and a day away, in Lite, and
    // over 8 days of service runs every 2 hours and a week away, in Premium: after every run no
    // stored byte holds a minute before keepFrom, at every page boundary included, and no more pages
    // are kept than there are slots.
    (:test)
    static function nothingOlderThanTheWindowIsKept(logger as Test.Logger) as Boolean {
        for (var w = 0; w < 2; w++) {
            var week = (w == 1);
            var plan = new Retention.Plan(week);
            var store = new FakeStore();
            var hist = new FakeHistory(NOW);
            var rec = new Recorder(plan, store, hist, week);
            // Premium every hour: a run every 2 hours from 10:42 never finds keepFrom on a page's first
            // minute, though the trim is the same.
            var every = week ? 60 : 5;
            var span = week ? 8 * 1440 : 30 * 60;
            var boundary = false;
            for (var now = NOW; now < NOW + span; now += every) {
                hist.now = now;
                rec.record(now, now * 60, week, on());
                rec.retain(now, week || now == NOW, now + 1);
                rec.release();
                var keep = plan.keepFrom(now, null);
                if (store.anyBefore(plan, keep) || store.pages(plan) > plan.pages) {
                    Test.assertMessage(false, (week ? "Premium" : "Lite") + ", minute " + now + ": a byte before keepFrom");
                    return false;
                }
                if (keep % Page.MINUTES == 0) {
                    boundary = true;
                    var before = store.get(Recorder.slotKey(plan.slot(keep / Page.MINUTES - 1)));
                    if (Page.numberOf(before) == keep / Page.MINUTES - 1) {
                        Test.assertMessage(false, "keepFrom on a page's first minute: the page before it stays");
                        return false;
                    }
                }
            }
            Test.assertMessage(boundary, "keepFrom met a page boundary");
            var back = NOW + span + (week ? 7 * 1440 + 30 : 1440 + 30);
            hist.now = back;
            serviceRun(plan, store, hist, back, on());
            var keep = plan.keepFrom(back, null);
            Test.assertMessage(!store.anyBefore(plan, keep), "after a long absence: nothing old");
            for (var m = keep; m < back - 359; m++) {
                if (store.minute(plan, m) > 0) {
                    Test.assertMessage(false, "minute " + m + ", from before the absence, is still stored");
                    return false;
                }
            }
            Test.assertMessage(store.pages(plan) <= 3, "the last six hours, and at most the page keepFrom is in");
            if (!holds(store, plan, back - 359, back + 1)) {
                return false;
            }
        }
        return true;
    }

    // §17.2: Clear history on the watch. The floor is the minute after; the next run sweeps, and the
    // system's last six hours are not copied back. The minute of the clearing is never recorded.
    (:test)
    static function clearHistoryOnTheWatch(logger as Test.Logger) as Boolean {
        var plan = lite();
        var store = new FakeStore();
        var hist = new FakeHistory(NOW);
        var rec = new Recorder(plan, store, hist, false);
        rec.record(NOW, NOW * 60, true, on());
        rec.retain(NOW, true, NOW + 1);
        var t = store.get(Recorder.ERASURES) as Number;
        Test.assertMessage(rec.clearFloor(NOW), "cleared");
        Test.assertEqualMessage(store.numberAt(Recorder.ERASURES), t + 1, "\"t\" raised first");
        Test.assertEqualMessage(store.numberAt(Recorder.KEEP_FLOOR), NOW + 1, "then the floor, the minute after");
        hist.now = NOW + 3;
        rec.record(NOW + 3, (NOW + 3) * 60, false, on());
        rec.retain(NOW + 3, true, NOW + 1);
        Test.assertMessage(!store.anyBefore(plan, NOW + 1), "nothing before the floor, the clearing's minute included");
        Test.assertEqualMessage(store.pages(plan), 1, "one page left, the present one");
        return holds(store, plan, NOW + 1, NOW + 4);
    }

    // §17.2, §17.4: Clear history from the phone, carried out by the service, which acknowledges it
    // with "q" and cannot set the property back; the face then sets it back without clearing again,
    // and a fresh run that finds the property unset removes the acknowledgement.
    (:test)
    static function clearHistoryFromThePhone(logger as Test.Logger) as Boolean {
        var plan = lite();
        var store = new FakeStore();
        var hist = new FakeHistory(NOW);
        serviceRun(plan, store, hist, NOW, on());
        var asked = new FakeSwitches(true, true);
        serviceRun(plan, store, hist, NOW + 120, asked);
        Test.assertEqualMessage(store.numberAt(Recorder.KEEP_FLOOR), NOW + 121, "cleared by the service");
        Test.assertEqualMessage(store.numberAt(Recorder.CLEARED), 1, "and acknowledged");
        Test.assertEqualMessage(asked.resets, 0, "the service sets no property");
        Test.assertMessage(!store.anyBefore(plan, NOW + 121), "nothing before the floor");
        var face = new Recorder(plan, store, hist, false);
        hist.now = NOW + 125;
        face.record(NOW + 125, (NOW + 125) * 60, true, asked);
        Test.assertEqualMessage(store.numberAt(Recorder.KEEP_FLOOR), NOW + 121, "the face does not clear again");
        Test.assertEqualMessage(asked.resets, 1, "it sets the property back");
        face.release();
        hist.now = NOW + 240;
        serviceRun(plan, store, hist, NOW + 240, asked);
        Test.assertMessage(store.get(Recorder.CLEARED) == null, "a fresh run with the property unset: \"q\" goes");
        return holds(store, plan, NOW + 121, NOW + 241);
    }

    // §17.3's table: off at 10:40 and on at 13:10 from the phone, service runs every 2 hours. Nothing
    // of 10:00 to 14:01 is copied; 14:01 on is.
    (:test)
    static function recordHistoryOffAndOn(logger as Test.Logger) as Boolean {
        var plan = lite();
        var store = new FakeStore();
        var t0 = NOW;
        var hist = new FakeHistory(t0);
        serviceRun(plan, store, hist, t0, on());
        var off = new FakeSwitches(false, false);
        var service = serviceRun(plan, store, hist, t0 + 120, off);
        Test.assertEqualMessage(service.outcome, Recorder.OFF, "12:00 finds it off");
        Test.assertEqualMessage(store.numberAt(Recorder.OFF_SINCE), t0 + 120, "\"o\" stored");
        Test.assertEqualMessage(service.asked, 0, "nothing read");
        Test.assertEqualMessage(serviceRun(plan, store, hist, t0 + 240, on()).outcome, Recorder.RAN, "14:00 finds it on");
        Test.assertEqualMessage(store.numberAt(Recorder.COPY_FLOOR), t0 + 241, "the copy floor, the minute after");
        Test.assertMessage(store.get(Recorder.OFF_SINCE) == null, "and \"o\" gone");
        serviceRun(plan, store, hist, t0 + 360, on());
        for (var m = t0 + 1; m <= t0 + 240; m++) {
            if (store.minute(plan, m) > 0) {
                Test.assertMessage(false, "minute " + (m - t0) + " after 10:00 was copied");
                return false;
            }
        }
        Test.assertMessage(holds(store, plan, t0 - 359, t0 + 1), "what was recorded before 10:00 stays");
        return holds(store, plan, t0 + 241, t0 + 361);
    }

    // §17.4: Record history set off on the watch is mirrored in "w" before the property, and "w"
    // overrules the property until a fresh run reads the property with the same value.
    (:test)
    static function recordHistoryOnTheWatch(logger as Test.Logger) as Boolean {
        var plan = lite();
        var store = new FakeStore();
        var hist = new FakeHistory(NOW);
        store.put(Recorder.WATCH_RECORD, 1);
        var face = new Recorder(plan, store, hist, false);
        var sw = on();
        Test.assertEqualMessage(face.record(NOW, NOW * 60, true, sw), Recorder.OFF, "off, as the watch set it");
        Test.assertEqualMessage(sw.setTo, 0, "the face sets the property again");
        Test.assertEqualMessage(store.numberAt(Recorder.WATCH_RECORD), 1, "and keeps \"w\"");
        face.release();
        var service = new Recorder(plan, store, hist, true);
        Test.assertEqualMessage(service.record(NOW + 1, (NOW + 1) * 60, true, on()), Recorder.OFF,
            "the service, reading the old property, obeys \"w\"");
        service.release();
        Test.assertEqualMessage(service.record(NOW + 2, (NOW + 2) * 60, true, new FakeSwitches(false, false)), Recorder.OFF,
            "the property saved");
        Test.assertMessage(store.get(Recorder.WATCH_RECORD) == null, "\"w\" goes");
        return true;
    }

    // A write the free memory does not allow (or that throws) stops the run: page P - 1 first, then
    // P, so the cursor never passes a minute that is not stored, and the next run reads it again.
    (:test)
    static function aWriteNotMadeLosesNothing(logger as Test.Logger) as Boolean {
        var plan = lite();
        var store = new FakeStore();
        var hist = new FakeHistory(NOW);
        var rec = new Recorder(plan, store, hist, false);
        rec.record(NOW, NOW * 60, true, on());
        store.refuse = "p";
        hist.now = NOW + 30;
        Test.assertEqualMessage(rec.record(NOW + 30, (NOW + 30) * 60, false, on()), Recorder.STOPPED, "stopped");
        Test.assertEqualMessage(rec.cursor, NOW + 1, "the cursor as stored");
        store.refuse = "p2";
        var start = Page.first(P + 1);
        hist.now = start + 3;
        rec.record(start + 3, (start + 3) * 60, false, on());
        Test.assertEqualMessage(Page.upto(store.get("p2") as ByteArray), 283, "page P not written");
        store.refuse = null;
        hist.now = start + 4;
        Test.assertEqualMessage(rec.record(start + 4, (start + 4) * 60, false, on()), Recorder.RAN, "then it can be");
        return holds(store, plan, NOW - 359, start + 5);
    }

    // §16.2: a damaged page is deleted, "t" first, and filled again from the history.
    (:test)
    static function aDamagedPageIsReplaced(logger as Test.Logger) as Boolean {
        var plan = lite();
        var store = new FakeStore();
        var hist = new FakeHistory(NOW);
        var rec = new Recorder(plan, store, hist, false);
        rec.record(NOW, NOW * 60, true, on());
        var t = rec.t;
        var torn = store.get("p2") as ByteArray;
        torn[370] = 9;
        store.put("p2", torn);
        rec.record(NOW + 1, (NOW + 1) * 60, false, on());
        Test.assertEqualMessage(rec.t, t + 1, "\"t\" raised");
        Test.assertMessage(rec.unsafe, "the plot data is to be rebuilt");
        Test.assertEqualMessage(Page.check(store.get("p2"), P), Page.GOOD, "a whole page again");
        return holds(store, plan, NOW - 359 + 1, NOW + 1);
    }

    // Review of PR #74, finding 4: a clock set back does not store "d": entries stamped in the
    // future are not more than one a minute.
    (:test)
    static function aClockSetBackIsNotDense(logger as Test.Logger) as Boolean {
        var plan = lite();
        var store = new FakeStore();
        var hist = new FakeHistory(NOW);
        var rec = new Recorder(plan, store, hist, false);
        rec.record(NOW, NOW * 60, true, on());
        var back = NOW - 60;
        hist.now = back;
        hist.ahead = 60;
        rec.record(back, back * 60, false, on());
        hist.now = back + 5;
        rec.record(back + 5, (back + 5) * 60, false, on());
        Test.assertEqualMessage(store.numberAt(Recorder.DENSE), -1, "\"d\" not stored by a clock set back");
        Test.assertMessage(hist.opened < 360, "nor 360 asked for");
        return true;
    }

    // "d" lapses once a read of 360 finds one entry a minute again.
    (:test)
    static function denseLapses(logger as Test.Logger) as Boolean {
        var plan = lite();
        var store = new FakeStore();
        var hist = new FakeHistory(NOW);
        var rec = new Recorder(plan, store, hist, false);
        rec.record(NOW, NOW * 60, true, on());
        hist.per = 2;
        hist.now = NOW + 5;
        rec.record(NOW + 5, (NOW + 5) * 60, false, on());
        Test.assertEqualMessage(store.numberAt(Recorder.DENSE), 1, "dense: stored");
        hist.per = 1;
        hist.now = NOW + 6;
        rec.record(NOW + 6, (NOW + 6) * 60, false, on());
        Test.assertMessage(store.get(Recorder.DENSE) == null, "one a minute again: gone");
        hist.now = NOW + 11;
        rec.record(NOW + 11, (NOW + 11) * 60, false, on());
        Test.assertEqualMessage(hist.opened, 6, "and reads are small again");
        return true;
    }

    // Finding 1: a run that writes a page into a slot holding another page's remains raises "t"
    // first: that is an erasure of the other page's minutes.
    (:test)
    static function writingOverASlotRaisesT(logger as Test.Logger) as Boolean {
        var plan = lite();
        var store = new FakeStore();
        store.put(Recorder.VERSION_KEY, 1);
        var old = Page.make(P - 5, 0);
        old[Page.HEAD + 300] = 77;
        Page.setUpto(old, 360);
        store.put(Recorder.slotKey(plan.slot(P)), old);
        var hist = new FakeHistory(NOW);
        var rec = new Recorder(plan, store, hist, false);
        rec.record(NOW, NOW * 60, true, on());
        Test.assertEqualMessage(rec.raisedFrom, 0, "\"t\" raised before page P took the slot");
        Test.assertMessage(rec.unsafe, "an erasure the plot data may count");
        return true;
    }

    // Every erasure of retention raises "t" first: the trim of page Pk, the deletion of Pk - 1, and
    // the sweep, each alone.
    (:test)
    static function everyErasureRaisesT(logger as Test.Logger) as Boolean {
        var plan = lite();
        var keep = plan.keepFrom(NOW, null);
        var pk = keep / Page.MINUTES;
        for (var c = 0; c < 3; c++) {
            var store = new FakeStore();
            store.put(Recorder.VERSION_KEY, 1);
            store.put(Recorder.ERASURES, 5);
            var b = Page.make(pk, (c == 0) ? 0 : keep - Page.first(pk));
            b[Page.HEAD + 1] = (c == 0) ? 70 : 0;
            store.put(Recorder.slotKey(plan.slot(pk)), b);
            if (c == 1) {
                store.put(Recorder.slotKey(plan.slot(pk - 1)), Page.make(pk - 1, 0));
            }
            if (c == 2) {
                store.put(Recorder.slotKey(plan.slot(pk + 2)), "torn");
            }
            var rec = new Recorder(plan, store, new FakeHistory(NOW), false);
            rec.take(NOW * 60);
            rec.retain(NOW, c == 2, NOW + 1);
            var what = ["the trim", "the page before Pk", "the sweep"][c];
            Test.assertMessage(rec.erased > 0, what + " erased");
            Test.assertEqualMessage(store.numberAt(Recorder.ERASURES), 6, what + ": \"t\" raised");
        }
        return true;
    }

    // A trim whose write is not made deletes the page instead: R6 holds, at the price of that
    // page's later minutes.
    (:test)
    static function aTrimNotWrittenDeletes(logger as Test.Logger) as Boolean {
        var plan = lite();
        var keep = plan.keepFrom(NOW, null);
        var pk = keep / Page.MINUTES;
        var store = new FakeStore();
        store.put(Recorder.VERSION_KEY, 1);
        var b = Page.make(pk, 0);
        b[Page.HEAD + 1] = 70;
        store.put(Recorder.slotKey(plan.slot(pk)), b);
        store.refuse = "p";
        var rec = new Recorder(plan, store, new FakeHistory(NOW), false);
        rec.take(NOW * 60);
        rec.retain(NOW, false, NOW + 1);
        Test.assertMessage(!store.anyBefore(plan, keep), "nothing before keepFrom");
        return true;
    }

    // Second review, 2 and 3: the service whose own lease cannot be written, while the face holds
    // the store, erases nothing: retention only with the turn. Through RecorderService.run itself.
    (:test)
    static function theServiceRetainsOnlyWithTheTurn(logger as Test.Logger) as Boolean {
        var plan = lite();
        var store = new FakeStore();
        store.put(Recorder.VERSION_KEY, 1);
        store.put(Recorder.FACE_LEASE, NOW * 60);
        store.put(Recorder.slotKey(0), "torn");
        store.refuse = "b";
        var service = serviceRun(plan, store, new FakeHistory(NOW), NOW, on());
        Test.assertEqualMessage(service.erased, 0, "nothing erased without the turn");
        Test.assertMessage("torn".equals(store.get(Recorder.slotKey(0))), "the damaged slot is the next run's");
        store.refuse = null;
        store.remove(Recorder.FACE_LEASE);
        service = serviceRun(plan, store, new FakeHistory(NOW + 1), NOW + 1, on());
        Test.assertMessage(service.erased > 0 && store.get(Recorder.slotKey(0)) == null, "with the turn, the sweep deletes it");
        Test.assertMessage(store.get(Recorder.SERVICE_LEASE) == null, "and the lease is released");
        return true;
    }

    // Second review, 6: the history's iterator is let go before the pages are written.
    (:test)
    static function theIteratorIsLetGoBeforeTheWrites(logger as Test.Logger) as Boolean {
        var plan = lite();
        var store = new FakeStore();
        var hist = new FakeHistory(NOW);
        store.watch = hist;
        var rec = new Recorder(plan, store, hist, false);
        Test.assertEqual(rec.record(NOW, NOW * 60, true, on()), Recorder.RAN);
        Test.assertMessage(store.puts > 0 && !store.heldAtWrite, "no page written while the iterator was held");
        return true;
    }

    // First review, 2, through the production service run: a service whose page writes are not
    // made (its copy stops) still runs retention with its turn, deleting what it cannot trim.
    (:test)
    static function theServiceRetainsAfterAStoppedCopy(logger as Test.Logger) as Boolean {
        var plan = lite();
        var store = new FakeStore();
        var hist = new FakeHistory(NOW);
        for (var now = NOW - 30 * 60; now <= NOW; now += 120) {
            serviceRun(plan, store, hist, now, on());
        }
        store.refuse = "p";
        var later = NOW + 600;
        var service = serviceRun(plan, store, hist, later, on());
        Test.assertEqualMessage(service.outcome, Recorder.STOPPED, "the copy could not be written");
        Test.assertMessage(service.erased > 0 && !store.anyBefore(plan, plan.keepFrom(later, null)),
            "and retention ran: nothing before keepFrom");
        return true;
    }

    // #104: the system fills minutes in after the cursor has passed them (an activity's, when it is
    // saved). A run from the cursor never sees them; a rescan reads the six hours again and fills
    // every minute still 0, and nothing stored changes: not a minute set before, nor one the history
    // no longer has a value for.
    (:test)
    static function aRescanFillsWhatTheHistoryFilledInLater(logger as Test.Logger) as Boolean {
        var plan = lite();
        var store = new FakeStore();
        var hist = new FakeHistory(NOW);
        hist.holeFrom = NOW - 100;
        hist.holeTo = NOW - 40;
        var rec = new Recorder(plan, store, hist, false);
        rec.record(NOW, NOW * 60, true, on());
        Test.assertEqualMessage(store.minute(plan, NOW - 50), 0, "the hole: nothing stored");
        // Later the history has those minutes; and, should it ever no longer have a value for
        // minutes already stored, they keep what was stored.
        hist.holeFrom = NOW - 300;
        hist.holeTo = NOW - 200;
        hist.now = NOW + 5;
        rec.record(NOW + 5, (NOW + 5) * 60, false, on());
        Test.assertEqualMessage(store.minute(plan, NOW - 50), 0, "from the cursor: still nothing");
        Test.assertEqualMessage(rec.filled, 0, "nothing filled without a rescan");
        hist.now = NOW + 6;
        rec.rescan = true;
        Test.assertEqual(rec.record(NOW + 6, (NOW + 6) * 60, false, on()), Recorder.RAN);
        Test.assertEqualMessage(hist.opened, 360, "a rescan asks for the six hours");
        Test.assertEqualMessage(rec.filled, 60 - countNulls(NOW - 100, NOW - 40), "the hole's minutes filled");
        Test.assertEqualMessage(rec.cursor, NOW + 7, "the cursor as a plain run leaves it");
        Test.assertMessage(holds(store, plan, NOW - 199, NOW + 7), "every minute the history holds is stored");
        // Minutes the history no longer has a value for keep what was stored.
        return holds(store, plan, NOW - 300, NOW - 200);
    }

    // A rescan never sets a minute already set, and never one before the copy floor (Record history
    // was off, or the history was cleared, §17).
    (:test)
    static function aRescanKeepsTheStoredAndTheCopyFloor(logger as Test.Logger) as Boolean {
        var plan = lite();
        var store = new FakeStore();
        var hist = new FakeHistory(NOW);
        hist.holeFrom = NOW - 100;
        hist.holeTo = NOW - 40;
        var rec = new Recorder(plan, store, hist, false);
        rec.record(NOW, NOW * 60, true, on());
        var b = store.get(Recorder.slotKey(plan.slot(P))) as ByteArray;
        b[Page.HEAD + 282 - 45] = 99;
        store.put(Recorder.slotKey(plan.slot(P)), b);
        store.put(Recorder.COPY_FLOOR, NOW - 70);
        hist.holeTo = 0;
        rec.rescan = true;
        rec.record(NOW, NOW * 60, false, on());
        Test.assertEqualMessage(store.minute(plan, NOW - 45), 99, "set before: kept");
        Test.assertEqualMessage(store.minute(plan, NOW - 80), 0, "before the copy floor: not filled");
        Test.assertEqualMessage(store.minute(plan, NOW - 60), want(NOW - 60), "after it: filled");
        return true;
    }

    // The service rescans at every run: what the history filled in reaches the record within two
    // hours, the face or no face.
    (:test)
    static function theServiceRescans(logger as Test.Logger) as Boolean {
        var plan = lite();
        var store = new FakeStore();
        var hist = new FakeHistory(NOW);
        hist.holeFrom = NOW - 100;
        hist.holeTo = NOW - 40;
        serviceRun(plan, store, hist, NOW, on());
        Test.assertEqualMessage(store.minute(plan, NOW - 50), 0, "the hole");
        hist.holeTo = 0;
        var rec = serviceRun(plan, store, hist, NOW + 120, on());
        Test.assertEqualMessage(hist.opened, 360, "the six hours");
        Test.assertMessage(rec.filled > 0, "filled behind the cursor");
        return holds(store, plan, NOW - 100, NOW - 40);
    }

    // #104 review, 5: a rescan that fills nothing raises nothing.
    (:test)
    static function aRescanWithNothingToFillLeavesT(logger as Test.Logger) as Boolean {
        var plan = lite();
        var store = new FakeStore();
        var hist = new FakeHistory(NOW);
        var rec = new Recorder(plan, store, hist, false);
        rec.record(NOW, NOW * 60, true, on());
        var t = rec.erasures();
        hist.now = NOW + 5;
        rec.rescan = true;
        rec.record(NOW + 5, (NOW + 5) * 60, false, on());
        Test.assertEqualMessage(rec.filled, 0, "nothing to fill");
        Test.assertEqualMessage(rec.erasures(), t, "t as it was");
        return true;
    }

    static function countNulls(from as Number, to as Number) as Number {
        var n = 0;
        for (var m = from; m < to; m++) {
            if (want(m) == 0) {
                n++;
            }
        }
        return n;
    }

}
