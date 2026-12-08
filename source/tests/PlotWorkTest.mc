using Toybox.Test;

import Toybox.Lang;


// The plot data kept from the store (DESIGN.md §16.7): a rebuild, and the slide and the add of
// every run, against the plot data PlotBuilder makes from the same stored minutes. The bucketing,
// the merge of runs into a bucket, the minutes leaving the window by age, and the gaps.
(:test)
class PlotWorkTest {

    static const NOW = 29936802;   // Wed 2 Dec 2026, 10:42 UTC

    // The plot data the store holds for a window, counting the minutes from `from` up to `upto`.
    static function reference(store as FakeStore, plan as Retention.Plan, window as Period.Window, from as Number,
                              upto as Number) as PlotData {
        // The window as it is at the last minute counted: the plot data's own may be a few minutes
        // older (its buckets do not move every minute), and PlotBuilder skips minutes after `now`.
        var w = new Period.Window();
        w.period = window.period;
        w.start = window.start;
        w.len = window.len;
        w.n = window.n;
        w.now = (upto - 1 > window.now) ? upto - 1 : window.now;
        var b = new PlotBuilder(w);
        for (var m = from; m < upto; m++) {
            var v = store.minute(plan, m);
            if (v > 0) {
                b.add(m, v);
            }
        }
        return b.finish();
    }

    static function agrees(work as PlotWork, store as FakeStore, plan as Retention.Plan, what as String) as Boolean {
        var got = work.snapshot(false);
        var want = reference(store, plan, work.data.window, work.from, work.upto);
        if (!got.sameAs(want)) {
            Test.assertMessage(false, what + ": " + got.minutes + " minutes, " + got.sum + " in all, not " + want.minutes
                + ", " + want.sum);
            return false;
        }
        return true;
    }

    // A store with `hours` hours of face runs every 5 minutes, ending at `end`, retention included.
    static function filled(plan as Retention.Plan, end as Number, hours as Number) as [FakeStore, Recorder] {
        var store = new FakeStore();
        var hist = new FakeHistory(end);
        var rec = new Recorder(plan, store, hist, false);
        for (var now = end - hours * 60; now <= end; now += 5) {
            hist.now = now;
            rec.record(now, now * 60, false, new FakeSwitches(true, false));
            rec.retain(now, true, now + 1);
        }
        return [store, rec];
    }

    (:test)
    static function aRebuildCountsWhatIsStored(logger as Test.Logger) as Boolean {
        for (var w = 0; w < 2; w++) {
            var plan = new Retention.Plan(w == 1);
            var made = filled(plan, NOW, 30);
            var store = made[0];
            var rec = made[1];
            var periods = [Period.LAST_24H, Period.HOUR, Period.WEEK] as Array<Number>;
            for (var i = 0; i < periods.size(); i++) {
                var window = Period.window(periods[i], NOW, 0, 0);
                var keep = plan.keepFrom(NOW, null);
                var scan = new Rebuild(window, rec.cursorAt(NOW), rec.erasures(), keep);
                var reader = new StoreReader(store, plan);
                var updates = 0;
                while (!scan.done() && updates < 100) {
                    scan.step(reader, 300);
                    updates++;
                }
                var minutes = scan.end - scan.from;
                Test.assertEqualMessage(updates, (minutes + 299) / 300, "300 minutes an update");
                if (!agrees(scan.result(), store, plan, "period " + periods[i] + (w == 1 ? ", a week kept" : ""))) {
                    return false;
                }
            }
        }
        return true;
    }

    // A rebuild resumed in the middle of a bucket (#95): the store's varied minutes, steps of 37
    // minutes, which end inside buckets of 15 and 60, and a keep floor off a bucket's boundary, for
    // the last 24 hours, the week and the hour: the bucket being summed carries over each step, and
    // the plot data is the store's.
    (:test)
    static function aRebuildResumedInsideABucketCountsWhatIsStored(logger as Test.Logger) as Boolean {
        var plan = new Retention.Plan(true);
        var made = filled(plan, NOW, 30);
        var store = made[0];
        var rec = made[1];
        var periods = [Period.LAST_24H, Period.WEEK, Period.HOUR] as Array<Number>;
        // 29936802 is 12 past a quarter hour: 7 minutes on from this is no bucket's start.
        var keeps = [NOW - 1207, NOW - 1207, NOW - 53] as Array<Number>;
        for (var i = 0; i < periods.size(); i++) {
            var window = Period.window(periods[i], NOW, 0, 0);
            var scan = new Rebuild(window, rec.cursorAt(NOW), rec.erasures(), keeps[i]);
            Test.assertMessage((scan.from - window.start) % window.len != 0 || window.len == 1,
                "the floor is off a bucket's start");
            var reader = new StoreReader(store, plan);
            var updates = 0;
            while (!scan.done() && updates < 200) {
                scan.step(reader, 37);
                updates++;
            }
            Test.assertEqualMessage(updates, (scan.end - scan.from + 36) / 37, "37 minutes an update");
            var work = scan.result();
            if (work.snapshot(false).minutes < 40) {
                Test.assertMessage(false, "period " + periods[i] + ": too few minutes to tell");
                return false;
            }
            if (!agrees(work, store, plan, "period " + periods[i] + ", resumed every 37 minutes")) {
                return false;
            }
        }
        return true;
    }

    // The face on screen after a rebuild, a run every 5 minutes for a day and a half, or every minute
    // for eight hours with the hour: at each, slide, add and retention, and the plot data stays what
    // the store holds, for the last 24 hours (whose window moves every 15 minutes, by a page boundary
    // too) and for the hour (every minute).
    (:test)
    static function theSlideAndTheAddFollowTheStore(logger as Test.Logger) as Boolean {
        var plan = new Retention.Plan(false);
        var periods = [Period.LAST_24H, Period.HOUR] as Array<Number>;
        for (var i = 0; i < periods.size(); i++) {
            var made = filled(plan, NOW, 26);
            var store = made[0];
            var rec = made[1];
            var hist = new FakeHistory(NOW);
            rec = new Recorder(plan, store, hist, false);
            var window = Period.window(periods[i], NOW, 0, 0);
            var scan = new Rebuild(window, rec.cursorAt(NOW), rec.erasures(), plan.keepFrom(NOW, null));
            var reader = new StoreReader(store, plan);
            while (!scan.done()) {
                scan.step(reader, 300);
            }
            var work = scan.result();
            var hour = periods[i] == Period.HOUR;
            var every = hour ? 1 : 5;
            for (var now = NOW + every; now < NOW + (hour ? 8 : 36) * 60; now += every) {
                hist.now = now;
                rec.record(now, now * 60, false, new FakeSwitches(true, false));
                window = Period.window(periods[i], now, 0, 0);
                if (!work.data.window.equals(window)) {
                    if (!PlotWork.slideable(work.data.window, window, 150)) {
                        Test.assertMessage(false, "minute " + now + ": the window cannot slide");
                        return false;
                    }
                    work.slide(window, reader);
                }
                work.add(rec.cursor, reader);
                rec.retain(now, false, work.from);
                if (rec.raisedFrom >= 0) {
                    if (rec.unsafe || rec.raisedFrom != work.t) {
                        Test.assertMessage(false, "minute " + now + ": retention erased what the plot data counts");
                        return false;
                    }
                    work.t = rec.t;
                }
                if ((now - NOW) % 60 == 0 && !agrees(work, store, plan, "period " + periods[i] + ", minute " + (now - NOW))) {
                    return false;
                }
            }
            if (!agrees(work, store, plan, "at the end")) {
                return false;
            }
        }
        return true;
    }

    // Which moves slide, and which rebuild.
    (:test)
    static function whatSlides(logger as Test.Logger) as Boolean {
        var a = Period.window(Period.LAST_24H, NOW, 0, 0);
        Test.assertMessage(PlotWork.slideable(a, Period.window(Period.LAST_24H, NOW + 15, 0, 0), 150), "a quarter hour on");
        Test.assertMessage(PlotWork.slideable(a, Period.window(Period.LAST_24H, NOW + 150, 0, 0), 150), "150 minutes on");
        Test.assertMessage(!PlotWork.slideable(a, Period.window(Period.LAST_24H, NOW + 165, 0, 0), 150), "but not 165");
        Test.assertMessage(!PlotWork.slideable(a, a, 150), "nor no move");
        Test.assertMessage(!PlotWork.slideable(a, Period.window(Period.LAST_24H, NOW - 15, 0, 0), 150), "nor back");
        Test.assertMessage(!PlotWork.slideable(a, Period.window(Period.WEEK, NOW + 15, 0, 0), 150), "nor another period");
        var day = Period.window(Period.DAY, NOW, NOW - 642, NOW + 798);
        Test.assertMessage(!PlotWork.slideable(day, Period.window(Period.DAY, NOW + 900, NOW + 798, NOW + 2238), 150),
            "the day starts again at midnight");
        return true;
    }

    // A week of minutes all at the highest valid rate, 254, and a day at 72 (#95): counts kept in
    // two bytes, well past what one holds, and every bucket's mean, come out whole, as the store has
    // them, after the rebuild and after a slide that takes minutes off again.
    (:test)
    static function aFullWeekAtTheHighestRateCountsWhole(logger as Test.Logger) as Boolean {
        var rates = [254, 72] as Array<Number>;
        var periods = [Period.WEEK, Period.LAST_24H] as Array<Number>;
        for (var i = 0; i < 2; i++) {
            var plan = new Retention.Plan(true);
            var store = new FakeStore();
            var window = Period.window(periods[i], NOW, 0, 0);
            var keep = plan.keepFrom(NOW, null);
            var from = (keep > window.start) ? keep : window.start;
            for (var p = from / Page.MINUTES; p <= NOW / Page.MINUTES; p++) {
                var b = Page.make(p, 0);
                var start = Page.first(p);
                var last = (start + Page.MINUTES <= NOW + 1) ? Page.MINUTES : NOW + 1 - start;
                for (var m = 0; m < last; m++) {
                    b[Page.HEAD + m] = rates[i];
                }
                Page.setUpto(b, last);
                store.put(Recorder.slotKey(plan.slot(p)), b);
            }
            var scan = new Rebuild(window, NOW + 1, 0, keep);
            var reader = new StoreReader(store, plan);
            while (!scan.done()) {
                scan.step(reader, 300);
            }
            var minutes = scan.end - scan.from;
            Test.assertMessage(minutes > 255, "more minutes than a byte counts: " + minutes);
            var work = scan.result();
            Test.assertEqualMessage(PlotData.countOf(work.data.counts, rates[i]), minutes,
                "every minute counted at " + rates[i]);
            var d = work.snapshot(false);
            Test.assertEqualMessage(d.minutes, minutes, "the minutes");
            Test.assertEqualMessage(d.sum, minutes * rates[i], "the sum");
            Test.assertEqualMessage(d.means[window.n - 2], rates[i], "a full bucket's mean");
            if (!agrees(work, store, plan, "period " + periods[i])) {
                return false;
            }
            work.slide(Period.window(periods[i], NOW + 60, 0, 0), reader);
            if (!agrees(work, store, plan, "period " + periods[i] + ", an hour on")) {
                return false;
            }
        }
        return true;
    }

    // A bucket's mean is over the minutes it has (§13, a thin bucket), a gap is an empty bucket, and
    // the keep floor bounds what is counted.
    (:test)
    static function bucketsGapsAndTheFloor(logger as Test.Logger) as Boolean {
        var plan = new Retention.Plan(false);
        var store = new FakeStore();
        var p = NOW / 360;
        var b = Page.make(p, 0);
        var start = Page.first(p);
        // 10:30 to 10:44: three minutes of 60, 70 and 90; 10:15 to 10:29: none.
        b[Page.HEAD + (NOW - 12) - start] = 60;
        b[Page.HEAD + (NOW - 10) - start] = 70;
        b[Page.HEAD + (NOW - 2) - start] = 90;
        b[Page.HEAD + (NOW - 20) - start] = 100;
        Page.setUpto(b, NOW + 1 - start);
        store.put(Recorder.slotKey(plan.slot(p)), b);
        var window = Period.window(Period.LAST_24H, NOW, 0, 0);
        var reader = new StoreReader(store, plan);
        var scan = new Rebuild(window, NOW + 1, 0, plan.keepFrom(NOW, null));
        while (!scan.done()) {
            scan.step(reader, 300);
        }
        var d = scan.result().snapshot(false);
        Test.assertEqualMessage(d.means[95], 73, "the open bucket: (60 + 70 + 90) / 3, rounded");
        Test.assertEqualMessage(d.means[94], 100, "10:15 to 10:29: one minute");
        Test.assertEqualMessage(d.means[93], 0, "an empty bucket: a gap");
        Test.assertEqualMessage(d.minutes, 4, "four minutes");
        scan = new Rebuild(window, NOW + 1, 0, NOW - 11);
        while (!scan.done()) {
            scan.step(reader, 300);
        }
        d = scan.result().snapshot(false);
        Test.assertMessage(d.minutes == 2 && d.means[95] == 80 && d.means[94] == 0, "from the keep floor on: 70 and 90");
        return true;
    }

}


// The pages of a FakeStore, checked.
(:test)
class StoreReader extends PageReader {

    private var _store as FakeStore;
    private var _plan as Retention.Plan;

    function initialize(store as FakeStore, plan as Retention.Plan) {
        PageReader.initialize();
        _store = store;
        _plan = plan;
    }

    function page(p as Number) as ByteArray? {
        var v = _store.get(Recorder.slotKey(_plan.slot(p)));
        return (Page.check(v, p) == Page.GOOD) ? v as ByteArray : null;
    }

}
