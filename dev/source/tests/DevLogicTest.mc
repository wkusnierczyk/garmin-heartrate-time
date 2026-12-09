using Toybox.Application.Storage;
using Toybox.Test;

import Toybox.Lang;


// The pure parts of the development build's collectors: the interval statistics, the
// history walk, its shape and the run lines. (The minute counters and check E went with #79.)
(:test)
class DevLogicTest {

    (:test)
    static function theMedianIntervalComesFromTheHistogram(logger as Test.Logger) as Boolean {
        var h = IntervalStats.create();
        Test.assertEqualMessage(IntervalStats.median(h), -1, "no interval, no median");
        for (var i = 0; i < 9; i++) {
            IntervalStats.add(h, 60);
        }
        IntervalStats.add(h, 1800);
        Test.assertEqualMessage(IntervalStats.count(h), 10, "ten intervals");
        Test.assertEqualMessage(IntervalStats.median(h), 60, "one long gap does not move the median");
        IntervalStats.clear(h);
        IntervalStats.add(h, 58);
        IntervalStats.add(h, 62);
        IntervalStats.add(h, 121);
        Test.assertEqualMessage(IntervalStats.median(h), 60, "58 and 62 both count as 60, to the nearest 5");
        IntervalStats.clear(h);
        IntervalStats.add(h, 100000);
        IntervalStats.add(h, -5);
        Test.assertEqualMessage(IntervalStats.count(h), 2, "an interval off either end is still counted");
        Test.assertEqualMessage(IntervalStats.median(h), 0, "the lower of two is the median");
        IntervalStats.clear(h);
        IntervalStats.add(h, 400);
        Test.assertEqualMessage(IntervalStats.median(h), 300, "300 stands for 300 s and more");
        return true;
    }

    // Ten samples a minute apart, one of them invalid, one without a time, then a
    // ten-minute hole and two samples 20 s apart.
    (:test)
    static function theWalkKeepsRunningFiguresOnly(logger as Test.Logger) as Boolean {
        var t0 = 60000;
        var walk = new HistoryWalk(IntervalStats.create());
        for (var i = 0; i < 10; i++) {
            walk.add(t0 + i * 60, (i == 4) ? null : 60 + i);
        }
        walk.add(null, 99);
        walk.add(t0 + 9 * 60 + 600, 80);
        walk.add(t0 + 9 * 60 + 620, 81);

        Test.assertEqualMessage(walk.n, 13, "every sample is counted");
        Test.assertEqualMessage(walk.invalid, 1, "one sample had no value");
        Test.assertEqualMessage(walk.noWhen, 1, "one sample had no time");
        Test.assertEqualMessage(walk.oldest, t0, "the oldest is the first timed sample");
        Test.assertEqualMessage(walk.newest, t0 + 9 * 60 + 620, "the newest is the last timed sample");
        Test.assertEqualMessage(walk.median(), 60, "the usual interval");
        Test.assertEqualMessage(walk.maxGap, 600, "the hole");
        Test.assertEqualMessage(walk.maxGapAt, t0 + 9 * 60 + 600, "the sample that ended the hole");
        Test.assertEqualMessage(walk.minGap, 20, "the two close samples");
        Test.assertEqualMessage(walk.gaps, 1, "one interval over 150 s");
        Test.assertEqualMessage(walk.short, 1, "one interval under 45 s");
        Test.assertEqualMessage(walk.backwards, 0, "none out of order");
        Test.assertEqualMessage(walk.low, 60, "lowest valid value");
        Test.assertEqualMessage(walk.high, 99, "highest valid value, the untimed one included");
        Test.assertMessage(walk.lastHadValue, "the newest sample had a value");
        var h = DevStats.zeros(Hist.SLOTS * Hist.SIZE);
        walk.into(h, Hist.SENSOR);
        Test.assertEqualMessage(h[Hist.SENSOR * Hist.SIZE + Hist.N], 13, "the slot gets the figures");

        var back = new HistoryWalk(IntervalStats.create());
        back.add(1000, 60);
        back.add(900, null);
        Test.assertEqualMessage(back.backwards, 1, "a sample older than the one before is counted, not measured");
        Test.assertMessage(!back.lastHadValue, "the newest sample had no value");
        return true;
    }

    // The history's shape (#107), fed oldest first: two values, 140 minutes with no entry at all, ten
    // values, ten entries without a value, three values, a hole of two minutes counted into them, five
    // more, and the minute in progress without a value.
    (:test)
    static function theShapeKeepsRunsOfMinutes(logger as Test.Logger) as Boolean {
        var top = 100000;
        var shape = new HistoryShape();
        shape.add((top - 172) * 60, 61);
        shape.add((top - 171) * 60, 60);
        for (var i = 30; i >= 1; i--) {
            var v = null;
            if (i <= 5) {
                v = 69 + i;
            } else if (i >= 8 && i <= 10) {
                v = 80;
            } else if (i >= 21) {
                v = 150;
            }
            shape.add((top - i) * 60, v);
        }
        shape.add(top * 60, null);
        shape.close();
        Test.assertEqualMessage(shape.lines.toString(), "[2v61 ~140 10v150 -10, 10v80 -1]",
            "the runs, oldest first, in lines of at most 20 characters");
        Test.assertEqualMessage(shape.more, 0, "every run kept");

        // Odd entries are left out: a minute twice, one older than the one before, one without a time.
        var odd = new HistoryShape();
        odd.add((top - 1) * 60, 70);
        odd.add((top - 1) * 60 + 20, 71);
        odd.add((top - 5) * 60, 72);
        odd.add(null, 73);
        odd.add(top * 60, 74);
        odd.close();
        Test.assertEqualMessage(odd.lines.toString(), "[2v74]", "only the ordered minutes are runs");
        var none = new HistoryShape();
        none.close();
        Test.assertEqualMessage(none.lines.size(), 0, "an empty history, no runs");

        // More runs than are kept: the newest lines, and how many older ones were left out.
        var many = new HistoryShape();
        for (var i = 0; i < 200; i++) {
            many.add((top + i) * 60, (i % 8 < 4) ? 70 + i : null);
        }
        many.close();
        Test.assertEqualMessage(many.lines.size(), HistoryShape.LINES, "as many lines as are kept");
        Test.assertMessage(many.more > 0, "the older lines counted: " + many.more);
        for (var i = 0; i < many.lines.size(); i++) {
            Test.assertMessage(many.lines[i].length() <= HistoryShape.WIDTH, "no line wider than the screen's");
        }
        // The edges and the kinds of gap: all without a value; a leading hole; a hole of exactly three
        // (a gap) and of two (folded); entries with no value and minutes with no entry in one gap; four
        // digits.
        Test.assertEqualMessage(shapeOf([0, null, 1, null, 2, null] as Array<Number?>), "[-3]", "no value at all");
        Test.assertEqualMessage(shapeOf([0, null, 1, null, 2, 70, 3, 71, 4, 72] as Array<Number?>), "[-2 3v72]",
            "a leading hole shows");
        Test.assertEqualMessage(shapeOf([0, 70, 1, 70, 2, null, 3, null, 4, null, 5, 70, 6, 70] as Array<Number?>),
            "[2v70 -3 2v70]", "three minutes without a value are a gap");
        Test.assertEqualMessage(shapeOf([0, 70, 1, 70, 2, null, 3, null, 4, 70] as Array<Number?>), "[5v70]",
            "two are counted into the run");
        Test.assertEqualMessage(shapeOf([0, 70, 1, null, 5, 71] as Array<Number?>), "[1v70 -1~3 1v71]",
            "a gap of both kinds");
        Test.assertEqualMessage(shapeOf([0, 70, 1001, 71] as Array<Number?>), "[1v70 ~1000 1v71]", "four digits");
        var last = many.lines[HistoryShape.LINES - 1];
        Test.assertMessage(last.find("4v265 -4") != null, "the newest kept: " + last);
        return true;
    }

    // A shape of (minute, value) pairs from minute 100000, oldest first, as its lines.
    static function shapeOf(pairs as Array<Number?>) as String {
        var shape = new HistoryShape();
        for (var i = 0; i + 1 < pairs.size(); i += 2) {
            shape.add((100000 + (pairs[i] as Number)) * 60, pairs[i + 1]);
        }
        shape.close();
        return shape.lines.toString();
    }

    // The recorder's line in the log and the runs that filled (#107): the span of the minutes filled
    // from the run's bits, and the ring of the last three.
    (:test)
    static function aRunIsOneShortLine(logger as Test.Logger) as Boolean {
        var now = 30000000;
        var rec = new Recorder(new Retention.Plan(Retention.week()), new RecordStore(), new History(), false);
        rec.outcome = Recorder.RAN;
        rec.rescan = true;
        rec.asked = 360;
        rec.walked = 360;
        rec.placed = 6;
        rec.filled = 2;
        rec.cursor = now + 1;
        rec.t = 4;
        rec.fillFrom = now - 360;
        var bits = new [46]b;
        bits[1] = 0x0c;
        rec.fills = bits;
        var line = DevRecService.line("F", rec, now);
        Test.assertEqualMessage(line.substring(0, 6) as String, "HRT F ", "who ran it");
        Test.assertEqualMessage(line.substring(11, line.length()) as String, " r* a360 w360 p6 f2@350-349 c-1 t4",
            "then the run: " + line);
        rec.fills = null;
        rec.rescan = false;
        rec.outcome = Recorder.STOPPED;
        line = DevRecService.line("B", rec, now);
        Test.assertEqualMessage(line.substring(11, line.length()) as String, " s a360 w360 p6 f2 c-1 t4", "no bits, no span");
        // A run that gave way: no cursor or "t" of its own, in the line or the service's figures.
        var gave = new Recorder(new Retention.Plan(Retention.week()), new RecordStore(), new History(), true);
        gave.outcome = Recorder.GAVE_WAY;
        line = DevRecService.line("B", gave, now);
        Test.assertEqualMessage(line.substring(11, line.length()) as String, " g a0 w0 p0 f0 c- t-", "gave way: " + line);
        var figures = DevRecService.figures(gave, new StorageStore(), now * 60, 5);
        Test.assertEqualMessage(figures[DevRecService.CURSOR], DevCalls.NONE, "no cursor stored");
        Test.assertEqualMessage(figures[DevRecService.ERASURE_COUNT], -1, "nor a t");

        rec.fills = bits;
        var ring = [] as Array<Number>;
        for (var i = 0; i < 4; i++) {
            ring = DevRec.pushFill(ring, rec, now * 60 + i, 3);
        }
        Test.assertEqualMessage(ring.size(), 3 * DevRec.FILL, "three kept");
        Test.assertEqualMessage(ring[DevRec.FILL_TIME], now * 60 + 1, "the oldest gone");
        Test.assertEqualMessage(ring[2 * DevRec.FILL + DevRec.FILL_OLD], 350, "the oldest minute filled, minutes ago");
        Test.assertEqualMessage(ring[2 * DevRec.FILL + DevRec.FILL_NEW], 349, "and the newest");
        rec.fills = null;
        ring = DevRec.pushFill(ring, rec, now * 60, 3);
        Test.assertEqualMessage(ring[2 * DevRec.FILL + DevRec.FILL_OLD], -1, "not known once the bits are gone");
        return true;
    }

    // What a process finds of the newest pages (#132): each page's cursor, and what is not a page.
    (:test)
    static function aViewNamesEachPage(logger as Test.Logger) as Boolean {
        var p = 83412;
        var now = Page.first(p) + 52;
        var plan = new Retention.Plan(Retention.week());
        var store = new FakeStore();
        store.put(Recorder.slotKey(plan.slot(p)), page(p, 52) as Storage.ValueType);
        store.put(Recorder.slotKey(plan.slot(p - 1)), page(p - 1, 360) as Storage.ValueType);
        store.put(Recorder.slotKey(plan.slot(p - 2)), page(p - 2, 45) as Storage.ValueType);
        store.put(Recorder.slotKey(plan.slot(p - 3)), page(p - 3 - plan.pages, 360) as Storage.ValueType);
        store.put(Recorder.slotKey(plan.slot(p - 4)), 7);
        var puts = store.puts;
        var seen = DevRecService.view(store, now);
        Test.assertEqualMessage(store.puts, puts, "a view writes nothing");
        var line = DevRecService.viewLine("F", "start", seen);
        Test.assertEqualMessage(line.substring(0, 6) as String, "HRT V ", "its tag");
        Test.assertEqualMessage(line.substring(6, 8) as String, "F ", "who looked");
        Test.assertEqualMessage(line.substring(13, line.length()) as String,
            " start 412:52/- 411:360/- 410:45/- 409:old/- 408:bad/- 407:-/-", "then the pages: " + line);
        // The second copies: made for each good page, no minute in them, and never shortened.
        DevRecService.mirror(store, seen);
        line = DevRecService.viewLine("F", "run", seen);
        Test.assertEqualMessage(line.substring(13, line.length()) as String,
            " run 412:52/52 411:360/360 410:45/45 409:old/- 408:bad/- 407:-/-", "the copies made: " + line);
        Test.assertEqualMessage(DevRecService.view(store, now).toString(), seen.toString(), "and stored");
        store.put(Recorder.slotKey(plan.slot(p - 1)), page(p - 1, 100) as Storage.ValueType);
        puts = store.puts;
        seen = DevRecService.view(store, now);
        DevRecService.mirror(store, seen);
        Test.assertEqualMessage(store.puts, puts, "a page that went back leaves its copy");
        line = DevRecService.viewLine("F", "run", seen);
        Test.assertMessage(line.find(" 411:100/360 ") != null, "and both show: " + line);
        return true;
    }

    // A page whose cursor is lower than at the last look, or that is gone, went back (#132); a new
    // page, a longer one and one that has left the view did not.
    (:test)
    static function aPageThatWentBackIsNoticed(logger as Test.Logger) as Boolean {
        // Two pages and their two copies.
        Test.assertMessage(!DevRecService.wentBack(null, [12, 5, 360, 5, 360] as Array<Number>), "the first look");
        Test.assertMessage(!DevRecService.wentBack([12, 5, 360, 5, 360] as Array<Number>,
            [12, 9, 360, 5, 360] as Array<Number>), "a longer page");
        Test.assertMessage(!DevRecService.wentBack([12, 360, 360, 360, 360] as Array<Number>,
            [13, 2, 360, DevRecService.NO_PAGE, 360] as Array<Number>), "the next page, and the oldest out of view");
        Test.assertMessage(DevRecService.wentBack([12, 9, 360, 9, 360] as Array<Number>,
            [12, 9, 45, 9, 360] as Array<Number>), "an older page shorter");
        Test.assertMessage(DevRecService.wentBack([12, 360, 360, 360, 360] as Array<Number>,
            [13, 2, 45, 2, 360] as Array<Number>), "compared page by page, not place by place");
        Test.assertMessage(DevRecService.wentBack([12, 360, 360, 360, 360] as Array<Number>,
            [13, 2, 360, 2, 45] as Array<Number>), "a copy shorter");
        Test.assertMessage(DevRecService.wentBack([12, 9, 360, 9, 360] as Array<Number>,
            [12, DevRecService.NO_PAGE, 360, 9, 360] as Array<Number>), "a page gone");
        return true;
    }

    static function page(p as Number, upto as Number) as ByteArray {
        var b = Page.make(p, 0);
        Page.setUpto(b, upto);
        return b;
    }

}
