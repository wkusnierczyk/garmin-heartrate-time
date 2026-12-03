using Toybox.Test;

import Toybox.Lang;


// The periods' windows and buckets (DESIGN.md §7.1, §7.4), and when the plot's input is read.
(:test)
class PeriodTest {

    // Wed 2 Dec 2026, 10:42 UTC, in epoch minutes.
    static const NOW = 29936802;

    (:test)
    static function theLast24HoursAre96QuarterHoursEndingWithTheOpenOne(logger as Test.Logger) as Boolean {
        var w = Period.window(Period.LAST_24H, NOW, 0, 0);
        Test.assertEqual(w.period, Period.LAST_24H);
        Test.assertEqual(w.len, 15);
        Test.assertEqual(w.n, 96);
        Test.assertEqualMessage(w.start % 15, 0, "aligned to a UTC quarter hour");
        Test.assertEqualMessage(w.start, NOW - 12 - 95 * 15, "10:30 is the open bucket's start");
        Test.assertEqual(w.span(), 1440);
        Test.assertEqualMessage(w.openBucket(), 95, "the open bucket is the last");
        Test.assertEqual(w.bucketOf(w.start), 0);
        Test.assertEqual(w.bucketOf(w.start + 14), 0);
        Test.assertEqual(w.bucketOf(w.start + 15), 1);
        Test.assertEqualMessage(w.bucketOf(w.start - 1), -1, "before the window");
        Test.assertEqualMessage(w.bucketOf(w.start + 1440), -1, "after it");
        return true;
    }

    (:test)
    static function theHourIsTheLast60Minutes(logger as Test.Logger) as Boolean {
        var w = Period.window(Period.HOUR, NOW, 0, 0);
        Test.assertEqual(w.start, NOW - 59);
        Test.assertEqual(w.len, 1);
        Test.assertEqual(w.n, 60);
        Test.assertEqualMessage(w.openBucket(), 59, "ending with the current minute");
        return true;
    }

    (:test)
    static function theWeekIs168HoursEndingWithTheOpenOne(logger as Test.Logger) as Boolean {
        var w = Period.window(Period.WEEK, NOW, 0, 0);
        Test.assertEqual(w.len, 60);
        Test.assertEqual(w.n, 168);
        Test.assertEqualMessage(w.start % 60, 0, "aligned to a UTC hour");
        Test.assertEqual(w.start, NOW - 42 - 167 * 60);
        Test.assertEqual(w.openBucket(), 167);
        return true;
    }

    // §7.4: the day's buckets are the local day's quarter hours, 96, 100 or 92.
    (:test)
    static function theDayRunsFromMidnightToMidnight(logger as Test.Logger) as Boolean {
        var midnight = NOW - 642;
        var w = Period.window(Period.DAY, NOW, midnight, midnight + 1440);
        Test.assertEqual(w.start, midnight);
        Test.assertEqual(w.n, 96);
        Test.assertEqualMessage(w.openBucket(), 42, "10:42 is in the 43rd quarter hour");
        Test.assertEqualMessage(Period.window(Period.DAY, NOW, midnight, midnight + 1500).n, 100, "the day the clocks go back");
        Test.assertEqualMessage(Period.window(Period.DAY, NOW, midnight, midnight + 1380).n, 92, "the day they go forward");
        Test.assertEqualMessage(Period.window(9, NOW, 0, 0).period, Period.LAST_24H, "any other value is the default");
        return true;
    }

    // A guess made with one offset, put right by the local time it reads.
    (:test)
    static function aGuessIsPutRightTheShorterWayRound(logger as Test.Logger) as Boolean {
        Test.assertEqualMessage(Period.adjust(1000, 0, 0), 1000, "already midnight");
        Test.assertEqualMessage(Period.adjust(1000, 0, 23 * 60), 1060, "23:00 is an hour short of midnight");
        Test.assertEqualMessage(Period.adjust(1000, 0, 60), 940, "01:00 is an hour past it");
        Test.assertEqualMessage(Period.adjust(1000, 360, 420), 940, "07:00 for 06:00");
        Test.assertEqualMessage(Period.adjust(1000, 360, 330), 1030, "05:30 for 06:00");
        return true;
    }

    // §16.4, *When it runs*: every fifth minute, every minute with the hour period.
    (:test)
    static function theInputIsReadEveryFiveMinutes(logger as Test.Logger) as Boolean {
        Test.assertMessage(Period.readDue(null, NOW, Period.LAST_24H), "at start");
        Test.assertMessage(!Period.readDue(NOW, NOW, Period.LAST_24H), "not twice in a minute");
        Test.assertMessage(!Period.readDue(NOW, NOW + 2, Period.LAST_24H), "10:44: not yet");
        Test.assertMessage(Period.readDue(NOW, NOW + 3, Period.LAST_24H), "10:45");
        Test.assertMessage(Period.readDue(NOW, NOW + 1, Period.HOUR), "the hour's window moves every minute");
        Test.assertMessage(!Period.readDue(NOW, NOW, Period.HOUR), "but not within it");
        Test.assertMessage(Period.readDue(NOW, NOW - 1, Period.WEEK), "the clock set back");
        return true;
    }

    (:test)
    static function windowsAreEqualByWhatTheyCover(logger as Test.Logger) as Boolean {
        var a = Period.window(Period.LAST_24H, NOW, 0, 0);
        Test.assertMessage(a.equals(Period.window(Period.LAST_24H, NOW + 2, 0, 0)), "the same quarter hour");
        Test.assertMessage(!a.equals(Period.window(Period.LAST_24H, NOW + 3, 0, 0)), "the next");
        Test.assertMessage(!a.equals(Period.window(Period.WEEK, NOW, 0, 0)), "another period");
        Test.assertMessage(!a.equals(null), "nothing");
        return true;
    }

}
