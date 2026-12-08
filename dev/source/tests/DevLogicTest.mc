using Toybox.Test;

import Toybox.Lang;


// The pure parts of the development build's collectors: the interval statistics, the
// history walk, the minute counters and check E.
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
        var window = [0, 0, 0, 0, 0, 0] as Array<Number>;
        var times = [0, 0, 0, 0, 0, 0] as Array<Number>;
        var t0 = 60000;
        var walk = new HistoryWalk(IntervalStats.create());
        walk.watch(window, times, t0 / 60 + 1);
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
        // The window starts at the second sample's minute: 61, 62, 63, none (invalid), 65, 66.
        Test.assertEqualMessage(window[0], 61, "the window's first minute");
        Test.assertEqualMessage(times[0], t0 + 60, "with the sample's time");
        Test.assertEqualMessage(window[3], 0, "an invalid sample has no value");
        Test.assertEqualMessage(times[3], t0 + 240, "but its time");
        Test.assertEqualMessage(window[5], 66, "the window's last minute");

        var h = DevStats.zeros(Hist.SLOTS * Hist.SIZE);
        walk.into(h, Hist.MONITOR);
        Test.assertEqualMessage(h[Hist.MONITOR * Hist.SIZE + Hist.N], 13, "the slot gets the figures");
        Test.assertEqualMessage(h[Hist.SENSOR * Hist.SIZE + Hist.N], 0, "and only that slot");

        var back = new HistoryWalk(IntervalStats.create());
        back.add(1000, 60);
        back.add(900, null);
        Test.assertEqualMessage(back.backwards, 1, "a sample older than the one before is counted, not measured");
        Test.assertMessage(!back.lastHadValue, "the newest sample had no value");
        return true;
    }

    (:test)
    static function minutesAreCountedOnceHoweverManyUpdates(logger as Test.Logger) as Boolean {
        var m = new MinuteCounts();
        var hour10 = 500000 * 24 * 60 + 10 * 60;    // some day, 10:00
        Test.assertMessage(m.tick(hour10, false), "the first update of a minute");
        Test.assertMessage(!m.tick(hour10, false), "a second update of the same minute");
        Test.assertMessage(!m.tick(hour10, true), "and a third, asleep");
        Test.assertEqualMessage(m.all[10], 1, "one minute, three updates");
        Test.assertEqualMessage(m.asleep[10], 1, "a minute is asleep if any of its updates was");
        for (var i = 1; i < 60; i++) {
            for (var second = 0; second < 3; second++) {
                m.tick(hour10 + i, i % 2 == 0);
            }
        }
        Test.assertEqualMessage(m.all[10], 60, "sixty minutes in the hour");
        Test.assertEqualMessage(m.asleep[10], 30, "every other minute asleep, plus the first");
        m.tick(hour10 + 60, true);
        Test.assertEqualMessage(m.all[11], 1, "the next hour has its own slot");
        Test.assertEqualMessage(m.all[10], 60, "and the hour before keeps its count");
        return true;
    }

    (:test)
    static function anHourIsClearedWhenItComesRound(logger as Test.Logger) as Boolean {
        var m = new MinuteCounts();
        var day = 500000 * 24 * 60;
        m.tick(day + 10 * 60, true);
        m.tick(day + 11 * 60, true);
        m.tick(day + 12 * 60 + 5, false);
        // 13:00 and 14:00 see no update; then 15:00.
        m.tick(day + 15 * 60, false);
        Test.assertEqualMessage(m.all[10], 1, "three hours back is kept");
        Test.assertEqualMessage(m.all[12], 1, "the last hour with an update is kept");
        // The next day at 11:00: 10:00 was skipped, and is yesterday's no longer.
        m.tick(day + 24 * 60 + 11 * 60, false);
        Test.assertEqualMessage(m.all[11], 1, "the hour starts again from this minute");
        Test.assertEqualMessage(m.asleep[11], 0, "its asleep count too");
        Test.assertEqualMessage(m.all[10], 0, "a skipped hour is cleared");
        Test.assertEqualMessage(m.all[12], 1, "12:00 of yesterday is within the last 24 hours");
        // Two days on, everything before is gone.
        m.tick(day + 3 * 24 * 60 + 11 * 60 + 1, false);
        Test.assertEqualMessage(m.all[12], 0, "after more than a day every slot is cleared");
        Test.assertEqualMessage(m.all[11], 1, "but for the current minute");
        // The clock set back: start over rather than keep counts of a time to come.
        m.tick(day, false);
        Test.assertEqualMessage(m.all[11], 0, "a clock set back clears the table");
        Test.assertEqualMessage(m.all[0], 1, "and counts from there");
        return true;
    }

    // The model of check E. The heart rate climbs 15 beats a minute; the history samples
    // it at second 40 of every minute; a read is made at second 0. The nearest sample to a
    // read is then the one 20 s before it. A live read fits that sample best; a read one
    // minute old fits the sample before it; two minutes old, the one before that.
    static function climb(time as Number, t0 as Number) as Number {
        return 60 + (time - t0) / 4;
    }

    static function scoreReads(age as Number, totals as Array<Number>, pairs as Array<Number>) as LowReads {
        var reads = new LowReads();
        var firstMinute = 100000;
        var t0 = (firstMinute - 10) * 60;
        for (var i = 0; i < 10; i++) {
            var time = (firstMinute + i) * 60;
            reads.add(time, climb(time - age, t0));
            reads.add(time + 5, 0);     // a second read of the minute is ignored
        }
        var base = reads.windowBase();
        var window = DevStats.zeros(reads.WINDOW);
        var times = DevStats.zeros(reads.WINDOW);
        for (var k = 0; k < 20; k++) {
            times[k] = (base + k) * 60 + 40;
            window[k] = climb(times[k], t0);
        }
        // The history's newest sample is that of minute firstMinute + 8: the reads of that
        // minute and the next wait.
        reads.score(window, times, base, (firstMinute + 8) * 60 + 40, totals, pairs);
        return reads;
    }

    (:test)
    static function aReadFitsTheSampleOfItsAge(logger as Test.Logger) as Boolean {
        var probe = new LowReads();
        var totals = DevStats.zeros(LowReads.TOTALS);
        var pairs = DevStats.zeros(probe.PAIRS * LowReads.PAIR_SIZE);
        var live = scoreReads(0, totals, pairs);
        Test.assertEqualMessage(totals[LowReads.ZERO], 8, "eight reads scored");
        Test.assertEqualMessage(live.times.size(), 2, "two wait for the history");
        Test.assertEqualMessage(totals[LowReads.OFFSET_SUM], 8 * 20, "each 20 s from its nearest sample");
        Test.assertEqualMessage(totals[LowReads.ZERO + 1], 8 * 5, "a live read is 5 beats from the nearest sample");
        Test.assertEqualMessage(totals[LowReads.PLUS_1 + 1], 8 * 10, "10 from the one after");
        Test.assertEqualMessage(totals[LowReads.MINUS_1 + 1], 8 * 20, "20 from the one before");
        Test.assertEqualMessage(totals[LowReads.MINUS_2 + 1], 8 * 35, "35 from the one before that");
        Test.assertEqualMessage(pairs[LowReads.PAIR_TIME], (100000 + 7) * 60, "the newest pair is the last read scored");
        Test.assertEqualMessage(pairs[LowReads.PAIR_OFFSET], 20, "20 s after its sample");
        Test.assertEqualMessage(pairs[LowReads.PAIR_ZERO], pairs[LowReads.PAIR_VALUE] - 5, "which was 5 beats lower");
        Test.assertEqualMessage(pairs[LowReads.PAIR_SIZE + LowReads.PAIR_TIME], (100000 + 6) * 60, "the pair before it follows");

        totals = DevStats.zeros(LowReads.TOTALS);
        scoreReads(60, totals, pairs);
        Test.assertEqualMessage(totals[LowReads.MINUS_1 + 1], 8 * 5, "a read a minute old fits the sample before the nearest");
        Test.assertEqualMessage(totals[LowReads.ZERO + 1], 8 * 10, "and is 10 beats from the nearest");
        Test.assertEqualMessage(totals[LowReads.MINUS_2 + 1], 8 * 20, "20 from two before");
        Test.assertEqualMessage(totals[LowReads.PLUS_1 + 1], 8 * 25, "25 from the one after");

        totals = DevStats.zeros(LowReads.TOTALS);
        scoreReads(120, totals, pairs);
        Test.assertEqualMessage(totals[LowReads.MINUS_2 + 1], 8 * 5, "a read two minutes old fits two before the nearest");
        Test.assertEqualMessage(totals[LowReads.MINUS_1 + 1], 8 * 10, "and is 10 beats from the one before");

        // A history that samples at second 10: the nearest sample to a read at second 0 is
        // then the one 10 s AFTER it, and a live read still fits sample 0 best.
        var after = new LowReads();
        var time = 100000 * 60;
        after.add(time, 80);
        var base = after.windowBase();
        var window = DevStats.zeros(after.WINDOW);
        var times = DevStats.zeros(after.WINDOW);
        for (var k = 0; k < 8; k++) {
            times[k] = (base + k) * 60 + 10;
            window[k] = 80 + (k - 3) * 10;
        }
        totals = DevStats.zeros(LowReads.TOTALS);
        Test.assertEqualMessage(after.score(window, times, base, time + 190, totals, pairs), 1, "scored");
        Test.assertEqualMessage(pairs[LowReads.PAIR_OFFSET], -10, "the read came 10 s before its nearest sample");
        Test.assertEqualMessage(totals[LowReads.ZERO + 1], 0, "and equals it");
        Test.assertEqualMessage(totals[LowReads.MINUS_1 + 1], 10, "the sample before is the previous minute's");

        // No sample within a minute: the read waits, then is dropped and counted.
        var alone = new LowReads();
        alone.add(time, 70);
        window = DevStats.zeros(alone.WINDOW);
        times = DevStats.zeros(alone.WINDOW);
        totals = DevStats.zeros(LowReads.TOTALS);
        Test.assertEqualMessage(alone.score(window, times, alone.windowBase(), time + 100, totals, pairs), 0, "not scored");
        Test.assertEqualMessage(alone.times.size(), 1, "it waits while the history may still come");
        alone.score(window, times, alone.windowBase(), time + 200, totals, pairs);
        Test.assertEqualMessage(alone.times.size(), 0, "and is dropped once the history is past it");
        Test.assertEqualMessage(totals[LowReads.UNPAIRED], 1, "and counted");

        // A minute the history has a time for and no value pairs with nothing.
        var hole = new LowReads();
        hole.add(time, 70);
        base = hole.windowBase();
        for (var k = 0; k < 8; k++) {
            times[k] = (base + k) * 60 + 50;
            window[k] = (k == 2) ? 71 : 0;
        }
        totals = DevStats.zeros(LowReads.TOTALS);
        hole.score(window, times, base, time + 300, totals, pairs);
        Test.assertEqualMessage(totals[LowReads.ZERO], 1, "the nearest sample, 10 s before, has a value");
        Test.assertEqualMessage(totals[LowReads.ZERO + 1], 1, "one beat off");
        Test.assertEqualMessage(totals[LowReads.MINUS_1], 0, "the one before has none");
        Test.assertEqualMessage(totals[LowReads.PLUS_1], 0, "nor the one after");
        return true;
    }

    (:test)
    static function theReadsWaitingAreBounded(logger as Test.Logger) as Boolean {
        var reads = new LowReads();
        for (var i = 0; i < 100; i++) {
            reads.add((2000 + i) * 60, 70);
        }
        Test.assertEqualMessage(reads.times.size(), reads.CAPACITY, "the oldest reads are dropped");
        Test.assertEqualMessage(reads.times[0], (2000 + 100 - reads.CAPACITY) * 60, "oldest first");
        // A span wider than the window: what is beyond it waits, and nothing is read out of bounds.
        var wide = new LowReads();
        wide.add(3000 * 60, 70);
        wide.add(3200 * 60, 70);
        var totals = DevStats.zeros(LowReads.TOTALS);
        var pairs = DevStats.zeros(wide.PAIRS * LowReads.PAIR_SIZE);
        var times = DevStats.zeros(wide.WINDOW);
        times[3] = 3000 * 60 + 30;
        var scored = wide.score(DevStats.zeros(wide.WINDOW), times, wide.windowBase(), 4000 * 60, totals, pairs);
        Test.assertEqualMessage(scored, 1, "the read inside the window is scored");
        Test.assertEqualMessage(wide.times.size(), 1, "the one beyond it waits");
        Test.assertEqualMessage(new LowReads().windowBase(), 0, "no read, no window");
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

}
