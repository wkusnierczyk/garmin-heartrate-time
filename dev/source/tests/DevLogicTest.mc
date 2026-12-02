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
        var t0 = 60000;
        var walk = new HistoryWalk(IntervalStats.create(), window, t0 / 60 + 1);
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
        Test.assertEqualMessage(window[3], 0, "an invalid sample leaves its minute empty");
        Test.assertEqualMessage(window[5], 66, "the window's last minute");

        var h = DevStats.zeros(Hist.SLOTS * Hist.SIZE);
        walk.into(h, Hist.MONITOR);
        Test.assertEqualMessage(h[Hist.MONITOR * Hist.SIZE + Hist.N], 13, "the slot gets the figures");
        Test.assertEqualMessage(h[Hist.SENSOR * Hist.SIZE + Hist.N], 0, "and only that slot");

        var back = new HistoryWalk(IntervalStats.create(), null, 0);
        back.add(1000, 60);
        back.add(900, null);
        Test.assertEqualMessage(back.backwards, 1, "a sample older than the one before is counted, not measured");
        Test.assertMessage(!back.lastHadValue, "the newest sample had no value");
        return true;
    }

    (:test)
    static function theTwoCallsAgreeOnlyOnTheSameSamples(logger as Test.Logger) as Boolean {
        var h = DevStats.zeros(Hist.SLOTS * Hist.SIZE);
        var s = Hist.SENSOR * Hist.SIZE;
        var a = Hist.MONITOR * Hist.SIZE;
        Test.assertEqualMessage(Hist.agree(h, Hist.SENSOR, Hist.MONITOR), Hist.UNKNOWN, "neither call was made");
        var both = [s, a] as Array<Number>;
        for (var i = 0; i < 2; i++) {
            var at = both[i];
            h[at + Hist.CODE] = DevCalls.OK_VALUE;
            h[at + Hist.N] = 360;
            h[at + Hist.INVALID] = 3;
            h[at + Hist.SUM] = 25000;
            h[at + Hist.OLDEST] = 1000;
            h[at + Hist.NEWEST] = 22540;
        }
        Test.assertEqualMessage(Hist.agree(h, Hist.SENSOR, Hist.MONITOR), Hist.AGREE, "the same figures");
        h[a + Hist.SUM] = 25001;
        Test.assertEqualMessage(Hist.agree(h, Hist.SENSOR, Hist.MONITOR), Hist.DIFFER, "another sum");
        h[a + Hist.NEWEST] = 22600;
        Test.assertEqualMessage(Hist.agree(h, Hist.SENSOR, Hist.MONITOR), Hist.SHIFTED,
            "a sample arrived between the walks: not comparable");
        h[a + Hist.SUM] = 25000;
        h[a + Hist.NEWEST] = 0;
        h[a + Hist.OLDEST] = 0;
        h[a + Hist.NO_WHEN] = 360;
        Test.assertEqualMessage(Hist.agree(h, Hist.SENSOR, Hist.MONITOR), Hist.AGREE,
            "samples without a time are compared by count and values");
        h[a + Hist.CODE] = DevCalls.EXCEPTION;
        Test.assertEqualMessage(Hist.agree(h, Hist.SENSOR, Hist.MONITOR), Hist.UNKNOWN, "a call that threw");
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

    // The heart rate climbs four beats a minute. A live read equals its own minute's
    // sample; a read one minute stale equals the sample of the minute before.
    (:test)
    static function aStaleReadFitsTheMinuteBefore(logger as Test.Logger) as Boolean {
        var live = new LowReads();
        var stale = new LowReads();
        var first = 1000;
        for (var i = 0; i < 10; i++) {
            live.add(first + i, 60 + 4 * i);
            live.add(first + i, 0);     // a second read of the minute is ignored
            stale.add(first + i, 60 + 4 * (i - 1));
        }
        var base = live.windowBase();
        Test.assertEqualMessage(base, first - 1, "the window opens a minute before the oldest read");
        var window = DevStats.zeros(live.WINDOW);
        for (var k = 0; k < 12; k++) {
            window[k] = 60 + 4 * (base + k - first);
        }
        // The history has reached minute first + 8: the read of first + 8 and the one after
        // it wait for the next summary.
        var totals = DevStats.zeros(LowReads.TOTALS);
        var pairs = DevStats.zeros(live.PAIRS * live.PAIR_SIZE);
        Test.assertEqualMessage(live.score(window, base, first + 8, totals, pairs), 8, "eight reads scored");
        Test.assertEqualMessage(live.minutes.size(), 2, "two reads wait");
        Test.assertEqualMessage(totals[LowReads.OWN_N], 8, "eight pairs with the read's own minute");
        Test.assertEqualMessage(totals[LowReads.OWN_SUM], 0, "a live read equals its own minute");
        Test.assertEqualMessage(totals[LowReads.OWN_EXACT], 8, "exactly");
        Test.assertEqualMessage(totals[LowReads.BEFORE_SUM], 32, "and is four beats from the minute before");
        Test.assertEqualMessage(totals[LowReads.AFTER_SUM], 32, "and from the minute after");
        var last = (live.PAIRS - 1) * live.PAIR_SIZE;
        Test.assertEqualMessage(pairs[last], first + 7, "the newest pair is the last read scored");
        Test.assertEqualMessage(pairs[last + 1], 88, "its value");
        Test.assertEqualMessage(pairs[last + 2], 84, "the minute before");
        Test.assertEqualMessage(pairs[last + 3], 88, "its own minute");
        Test.assertEqualMessage(pairs[last + 4], 92, "the minute after");

        totals = DevStats.zeros(LowReads.TOTALS);
        stale.score(window, base, first + 8, totals, pairs);
        Test.assertEqualMessage(totals[LowReads.BEFORE_SUM], 0, "a stale read equals the minute before");
        Test.assertEqualMessage(totals[LowReads.OWN_SUM], 32, "and is four beats from its own minute");
        Test.assertEqualMessage(totals[LowReads.AFTER_SUM], 64, "and eight from the minute after");

        // A minute the history has no value for pairs with nothing.
        var holes = new LowReads();
        holes.add(first, 70);
        window = DevStats.zeros(holes.WINDOW);
        window[1] = 71;
        totals = DevStats.zeros(LowReads.TOTALS);
        holes.score(window, first - 1, first + 5, totals, pairs);
        Test.assertEqualMessage(totals[LowReads.OWN_N], 1, "its own minute is there");
        Test.assertEqualMessage(totals[LowReads.OWN_SUM], 1, "one beat off");
        Test.assertEqualMessage(totals[LowReads.BEFORE_N], 0, "the minute before is not");
        Test.assertEqualMessage(totals[LowReads.AFTER_N], 0, "nor the minute after");
        return true;
    }

    (:test)
    static function theReadsWaitingAreBounded(logger as Test.Logger) as Boolean {
        var reads = new LowReads();
        for (var i = 0; i < 100; i++) {
            reads.add(2000 + i, 70);
        }
        Test.assertEqualMessage(reads.minutes.size(), reads.CAPACITY, "the oldest reads are dropped");
        Test.assertEqualMessage(reads.minutes[0], 2000 + 100 - reads.CAPACITY, "oldest first");
        // A span wider than the window: what is beyond it waits, and nothing is read out of bounds.
        var wide = new LowReads();
        wide.add(3000, 70);
        wide.add(3200, 70);
        var totals = DevStats.zeros(LowReads.TOTALS);
        var pairs = DevStats.zeros(wide.PAIRS * wide.PAIR_SIZE);
        var scored = wide.score(DevStats.zeros(wide.WINDOW), wide.windowBase(), 4000, totals, pairs);
        Test.assertEqualMessage(scored, 1, "the read inside the window is scored");
        Test.assertEqualMessage(wide.minutes.size(), 1, "the one beyond it waits");
        Test.assertEqualMessage(new LowReads().windowBase(), 0, "no read, no window");
        return true;
    }

}
