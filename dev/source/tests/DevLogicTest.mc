using Toybox.Test;

import Toybox.Lang;


// The pure parts of the development build's collectors: the interval statistics, the
// history walk and the comparison of the two calls, the minute counters and check E.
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
        Test.assertEqualMessage(walk.headCount, Hist.HEAD, "the first four timed samples are kept");
        Test.assertEqualMessage(walk.headTimes[3], t0 + 180, "with their times");
        Test.assertEqualMessage(walk.headValues[3], 63, "and values");
        Test.assertEqualMessage(walk.inN, 0, "nothing is in bounds that were not set");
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

    // A walk of `count` samples a minute apart from `first` (epoch seconds), sample i worth
    // 60 + (its minute modulo 50), every tenth minute invalid; `wrong` is added to one value.
    static function walkOf(first as Number, count as Number, lower as Number, upper as Number, wrong as Number) as HistoryWalk {
        var walk = new HistoryWalk(IntervalStats.create());
        walk.bound(lower, upper);
        for (var i = 0; i < count; i++) {
            var when = first + i * 60;
            var minute = when / 60;
            var value = 60 + minute % 50 + ((i == count / 2) ? wrong : 0);
            walk.add(when, (minute % 10 == 0) ? null : value);
        }
        return walk;
    }

    // The second walk is taken later: it may hold newer samples and have lost the oldest.
    // The two are compared over what both cover.
    (:test)
    static function theTwoCallsAreComparedOverTheirOverlap(logger as Test.Logger) as Boolean {
        var t0 = 6000000;
        var first = walkOf(t0, 360, 0, 0, 0);
        var upper = first.newest;

        var same = Hist.compare(first, walkOf(t0, 360, t0, upper, 0));
        Test.assertEqualMessage(same[0], Hist.SAME, "the same samples");
        Test.assertEqualMessage(same[1], 360, "all of them compared");

        // One minute later: the second walk starts and ends one sample on.
        var shifted = Hist.compare(first, walkOf(t0 + 60, 360, t0, upper, 0));
        Test.assertEqualMessage(shifted[0], Hist.SAME, "a walk one sample later agrees over the overlap");
        Test.assertEqualMessage(shifted[1], 359, "which is one sample shorter");
        // Three later, the dropped head including an invalid sample (minute t0 / 60 is a tenth).
        var three = Hist.compare(first, walkOf(t0 + 180, 360, t0, upper, 0));
        Test.assertEqualMessage(three[0], Hist.SAME, "three samples later still agrees");
        Test.assertEqualMessage(three[1], 357, "over three fewer");

        var wrong = Hist.compare(first, walkOf(t0 + 60, 360, t0, upper, 7));
        Test.assertEqualMessage(wrong[0], Hist.DIFFERENT + Hist.VALUES, "another value in the overlap differs, in the values");
        var fewer = Hist.compare(first, walkOf(t0 + 120, 300, t0, upper, 0));
        Test.assertMessage(fewer[0] >= Hist.DIFFERENT && ((fewer[0] - Hist.DIFFERENT) & Hist.COUNT) != 0,
            "fewer samples in the overlap differs, in the count");

        var far = Hist.compare(first, walkOf(t0 + 600, 360, t0, upper, 0));
        Test.assertEqualMessage(far[0], Hist.NO_OVERLAP, "more of the first is out of reach than its head keeps");
        var apart = Hist.compare(first, walkOf(t0 + 400 * 60, 360, t0, upper, 0));
        Test.assertEqualMessage(apart[0], Hist.NO_OVERLAP, "nothing in common");
        Test.assertEqualMessage(Hist.compare(first, new HistoryWalk(IntervalStats.create()))[0], Hist.NO_OVERLAP,
            "an empty walk");

        // Samples without a time cannot be placed: the whole walks are compared.
        var untimed = new HistoryWalk(IntervalStats.create());
        var other = new HistoryWalk(IntervalStats.create());
        for (var i = 0; i < 5; i++) {
            untimed.add(null, 70 + i);
            other.add(t0 + i * 60, 70 + i);
        }
        Test.assertEqualMessage(Hist.compare(other, untimed)[0], Hist.SAME, "untimed samples compare by count and values");
        untimed.add(null, null);
        Test.assertEqualMessage(Hist.compare(other, untimed)[0], Hist.DIFFERENT + Hist.COUNT + Hist.INVALID_COUNT,
            "and say how they differ");

        Test.assertEqualMessage(DevText.agreement(Hist.SAME), "same", "as the page says it");
        Test.assertEqualMessage(DevText.agreement(Hist.DIFFERENT + Hist.COUNT + Hist.VALUES), "diff nv", "with what differs");
        Test.assertEqualMessage(DevText.agreement(Hist.NO_OVERLAP), "none", "or no overlap");
        Test.assertEqualMessage(DevText.agreement(Hist.UNKNOWN), "?", "or not known");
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

}


// The timeline's rows in the development menu (#16): the theme is open in both editions, the
// period, the layout and the colours are Premium's, and every value has its name.
(:test)
function theTimelinesRowsAreLockedAsLiteLocksThem(logger as Test.Logger) as Boolean {
    Test.assertMessage(!DevPlot.locked(DevPlot.THEME, false), "Lite chooses its theme");
    Test.assertMessage(DevPlot.locked(DevPlot.PERIOD, false) && DevPlot.locked(DevPlot.LAYOUT, false)
        && DevPlot.locked(DevPlot.COLOURS, false), "the rest is Premium's");
    Test.assertMessage(!DevPlot.locked(DevPlot.PERIOD, true), "open as Premium");
    Test.assertEqual(DevPlot.name(DevPlot.PERIOD, Period.LAST_24H), "Last 24 h");
    Test.assertEqual(DevPlot.name(DevPlot.LAYOUT, Layout.GAUGE), "Plot as a gauge");
    Test.assertEqual(DevPlot.name(DevPlot.COLOURS, Colours.MONO), "Mono");
    Test.assertEqual(DevPlot.name(DevPlot.THEME, Timeline.CURVE), "Curve");
    Test.assertEqual(DevPlot.count(DevPlot.PERIOD), 4);
    Test.assertMessage(Settings.COLOURS.equals(DevPlot.key(DevPlot.COLOURS)), "the colours row writes colours");
    Test.assertMessage(DevPlot.key("Edition") == null, "another row");
    return true;
}

// The distribution's rows (#17): the plot and the bands are open in both editions, the range
// is Premium's; each writes its property and has two values.
(:test)
function theDistributionsRowsAreLockedAsLiteLocksThem(logger as Test.Logger) as Boolean {
    Test.assertMessage(!DevPlot.locked(DevPlot.KIND, false) && !DevPlot.locked(DevPlot.BANDS, false),
        "Lite chooses its plot and its bands");
    Test.assertMessage(DevPlot.locked(DevPlot.RANGE, false), "the range is Premium's");
    Test.assertMessage(!DevPlot.locked(DevPlot.RANGE, true), "open as Premium");
    Test.assertEqual(DevPlot.name(DevPlot.KIND, Settings.PLOT_DISTRIBUTION), "The distribution");
    Test.assertEqual(DevPlot.name(DevPlot.BANDS, Distribution.ZONES), "Zones");
    Test.assertEqual(DevPlot.name(DevPlot.RANGE, Distribution.FIXED), "Fixed");
    Test.assertEqual(DevPlot.count(DevPlot.KIND), 2);
    Test.assertEqual(DevPlot.count(DevPlot.RANGE), 2);
    Test.assertMessage(Settings.PLOT.equals(DevPlot.key(DevPlot.KIND)) && Settings.BANDS.equals(DevPlot.key(DevPlot.BANDS))
        && Settings.DIST_RANGE.equals(DevPlot.key(DevPlot.RANGE)), "each row writes its property");
    // As Lite the layout row reads what the plot gives it: the distribution in the centre.
    var s = new Settings();
    s.plot = Settings.PLOT_DISTRIBUTION;
    Test.assertEqual(DevPlot.value(DevPlot.LAYOUT, Settings.derive(s, false)), Layout.CENTRE);
    return true;
}
