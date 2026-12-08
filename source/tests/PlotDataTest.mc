using Toybox.Test;

import Toybox.Lang;


// The plot data from samples (DESIGN.md §7.2, §16.7): one value a minute, each bucket's mean,
// the counts per heart rate, and the gaps.
(:test)
class PlotDataTest {

    static const NOW = 29936802;   // Wed 2 Dec 2026, 10:42 UTC

    static function lastDay() as Period.Window {
        return Period.window(Period.LAST_24H, NOW, 0, 0);
    }

    (:test)
    static function aBucketIsTheMeanOfItsMinutes(logger as Test.Logger) as Boolean {
        var w = lastDay();
        var b = new PlotBuilder(w);
        // Newest first, as the history gives them: the open bucket, 10:30 to 10:42.
        b.add(NOW, 70);
        b.add(NOW - 1, 71);
        // Bucket 0, the window's first quarter hour.
        b.add(w.start + 14, 60);
        b.add(w.start, 61);
        var d = b.finish();
        Test.assertEqualMessage(d.means[95], 71, "70.5 rounds up");
        Test.assertEqualMessage(d.means[0], 61, "60.5 too");
        Test.assertEqualMessage(d.means[1], 0, "a bucket with no minute is empty");
        Test.assertEqual(d.minutes, 4);
        Test.assertEqual(d.sum, 262);
        Test.assertEqual(d.lowest, 60);
        Test.assertEqual(d.highest, 71);
        Test.assertEqualMessage(d.average(), 66, "262 / 4 = 65.5, rounded up");
        Test.assertEqual(PlotData.countOf(d.counts, 70), 1);
        Test.assertEqual(PlotData.countOf(d.counts, 61), 1);
        Test.assertMessage(!d.isEmpty(), "four minutes");
        return true;
    }

    // The counts in two bytes (#95): up carries from the low byte into the high one at 256, down
    // borrows back at 256 to 255, both ways round and on a heart rate's neighbours untouched; down
    // on a count of 0 leaves it 0.
    (:test)
    static function aCountCarriesAndBorrowsAcrossAByte(logger as Test.Logger) as Boolean {
        var c = new [PlotData.COUNTS]b;
        for (var i = 0; i < 255; i++) {
            PlotData.up(c, 120);
        }
        Test.assertEqualMessage(PlotData.countOf(c, 120), 255, "255");
        PlotData.up(c, 120);
        Test.assertEqualMessage(PlotData.countOf(c, 120), 256, "255 + 1 carries");
        Test.assertMessage(c[240] == 0 && c[241] == 1, "as 0 and 1");
        PlotData.down(c, 120);
        Test.assertEqualMessage(PlotData.countOf(c, 120), 255, "256 - 1 borrows");
        Test.assertMessage(c[240] == 255 && c[241] == 0, "as 255 and 0");
        PlotData.up(c, 120);
        PlotData.up(c, 120);
        Test.assertEqualMessage(PlotData.countOf(c, 120), 257, "on again past the carry");
        PlotData.down(c, 120);
        PlotData.down(c, 120);
        Test.assertEqualMessage(PlotData.countOf(c, 120), 255, "and back");
        Test.assertMessage(PlotData.countOf(c, 119) == 0 && PlotData.countOf(c, 121) == 0, "the neighbours untouched");
        PlotData.down(c, 119);
        Test.assertEqualMessage(PlotData.countOf(c, 119), 0, "a count of 0 stays 0");
        for (var i = 0; i < 10080; i++) {
            PlotData.up(c, 254);
        }
        Test.assertEqualMessage(PlotData.countOf(c, 254), 10080, "a week of minutes at the highest rate");
        return true;
    }

    (:test)
    static function whatIsNotAMinuteOfTheWindowIsSkipped(logger as Test.Logger) as Boolean {
        var w = lastDay();
        var b = new PlotBuilder(w);
        b.add(NOW + 1, 90);             // after the current minute: a clock set back
        b.add(NOW, 80);
        b.add(NOW, 99);                 // a second sample of the minute just placed
        b.add(NOW - 1, null);           // no value
        b.add(NOW - 1, 82);             // the same minute's valid sample counts
        b.add(NOW - 2, 0);
        b.add(NOW - 3, 255);            // the older call's marker
        b.add(w.start - 1, 70);         // before the window
        var d = b.finish();
        Test.assertEqual(d.minutes, 2);
        Test.assertEqualMessage(d.means[95], 81, "80 and 82");
        Test.assertEqual(PlotData.countOf(d.counts, 99), 0);
        Test.assertEqual(PlotData.countOf(d.counts, 90), 0);
        Test.assertEqual(PlotData.countOf(d.counts, 70), 0);
        return true;
    }

    // §13: a history shorter than the period leaves the buckets before it empty, and a gap
    // inside it is empty buckets, never bridged.
    (:test)
    static function aPartialHistoryLeavesGaps(logger as Test.Logger) as Boolean {
        var w = lastDay();
        var b = new PlotBuilder(w);
        // Six hours of one sample a minute, as the system's history holds, with an hour off
        // the wrist from 07:00 to 08:00.
        for (var m = NOW; m > NOW - 360; m--) {
            var t = m % 1440;
            if (t < 7 * 60 || t >= 8 * 60) {
                b.add(m, 60 + m % 7);
            }
        }
        var d = b.finish();
        var filled = 0;
        for (var k = 0; k < 96; k++) {
            if (d.means[k] != 0) {
                filled++;
            }
        }
        // 10:42 back to 04:43: the buckets from 04:30 to 10:30, less 07:00 to 08:00.
        Test.assertEqualMessage(filled, 25 - 4, "the last six hours less the hour off");
        Test.assertEqualMessage(d.means[w.bucketOf(NOW - 180)], 0, "07:42 is in the gap");
        Test.assertEqualMessage(d.means[0], 0, "the window's start is before the history");
        Test.assertEqual(d.minutes, 300);
        return true;
    }

    (:test)
    static function noMinuteIsAnEmptyHistory(logger as Test.Logger) as Boolean {
        var d = new PlotBuilder(lastDay()).finish();
        Test.assertMessage(d.isEmpty(), "no minute");
        Test.assertEqual(d.lowest, 0);
        Test.assertEqual(d.average(), 0);
        return true;
    }

    (:test)
    static function plotDataIsTheSameWhenItDrawsTheSame(logger as Test.Logger) as Boolean {
        var w = lastDay();
        var a = new PlotBuilder(w);
        var b = new PlotBuilder(Period.window(Period.LAST_24H, NOW + 1, 0, 0));
        var c = new PlotBuilder(w);
        a.add(NOW - 1, 70);
        b.add(NOW - 1, 70);
        c.add(NOW - 1, 71);
        var da = a.finish();
        Test.assertMessage(da.sameAs(b.finish()), "a minute later, the same minutes");
        Test.assertMessage(!da.sameAs(c.finish()), "another value");
        Test.assertMessage(!da.sameAs(null), "nothing");
        return true;
    }

    // The window swaps minutes whose bucket mean, count, sum and the period's extremes all agree
    // (85 and 95 out, 75 and 105 in, in one quarter hour): the timeline draws the same, the
    // distribution does not (#17, Codex on PR #51), so the plot data is not the same.
    (:test)
    static function plotDataDiffersWhenOnlyTheCountsDo(logger as Test.Logger) as Boolean {
        var w = lastDay();
        var a = new PlotBuilder(w);
        var b = new PlotBuilder(w);
        var va = [75, 105, 85, 95] as Array<Number>;
        var vb = [75, 105, 75, 105] as Array<Number>;
        for (var i = 0; i < 4; i++) {
            a.add(NOW - 1 - i, va[i]);
            b.add(NOW - 1 - i, vb[i]);
        }
        var da = a.finish();
        var db = b.finish();
        Test.assertMessage(da.means[w.bucketOf(NOW - 1)] == db.means[w.bucketOf(NOW - 1)] && da.minutes == db.minutes
            && da.sum == db.sum && da.lowest == db.lowest && da.highest == db.highest,
            "the means, the totals and the extremes agree");
        var limits = Distribution.limits(Distribution.BPM_10, Distribution.FIXED, Colours.DEFAULT_ZONES, 0, 0);
        var ma = Distribution.minutes(da.counts, Distribution.BPM_10, limits, Colours.DEFAULT_ZONES);
        var mb = Distribution.minutes(db.counts, Distribution.BPM_10, limits, Colours.DEFAULT_ZONES);
        Test.assertMessage(ma[4] == 1 && mb[4] == 0, "the bands do not: 85 in 80 to 90 for the one only");
        Test.assertMessage(!da.sameAs(db), "so the plot data is not the same");
        return true;
    }

    // Minutes held as bytes give the same plot data as the same minutes added one by one.
    (:test)
    static function minutesAsBytesAreTheSameMinutes(logger as Test.Logger) as Boolean {
        for (var period = Period.HOUR; period <= Period.WEEK; period++) {
            var w = Period.window(period, NOW, NOW - 642, NOW + 798);
            var first = NOW - 359;
            var values = new [360]b;
            var one = new PlotBuilder(w);
            for (var i = 0; i < 360; i++) {
                var v = (i % 13 == 0) ? 0 : 50 + (i * 7) % 120;
                values[i] = v;
                one.add(first + i, v);
            }
            var bytes = new PlotBuilder(w);
            var went = bytes.addBytes(values, first);
            var a = one.finish();
            var b = bytes.finish();
            if (!a.sameAs(b)) {
                Test.assertMessage(false, "period " + period + ": the bytes differ from the minutes");
                return false;
            }
            Test.assertEqualMessage(went, (period == Period.HOUR) ? 60 : 360, "the minutes inside the window");
        }
        return true;
    }

}
