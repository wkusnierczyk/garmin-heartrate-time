using Toybox.Test;

import Toybox.Lang;


// The distribution's arithmetic (DESIGN.md §9) against the design's figures at 416 and the
// simulator's bands, distRect and shortDur.
(:test)
class DistributionTest {

    static const NOW = 29936802;   // Wed 2 Dec 2026, 10:42 UTC

    // Counts of minutes per heart rate with the given values, one minute each.
    static function counts(values as Array<Number>) as Array<Number> {
        var c = new [256] as Array<Number>;
        for (var v = 0; v < 256; v++) {
            c[v] = 0;
        }
        for (var i = 0; i < values.size(); i++) {
            c[values[i]] += 1;
        }
        return c;
    }

    static function same(a as Array<Number>, b as Array<Number>) as Boolean {
        if (a.size() != b.size()) {
            return false;
        }
        for (var i = 0; i < a.size(); i++) {
            if (a[i] != b[i]) {
                return false;
            }
        }
        return true;
    }

    // §9.1: the fixed range is 40 to the maximum rounded up to the next 10; adaptive, the
    // timeline's scale; the zones' limits are 40, the five thresholds, the maximum.
    (:test)
    static function theBandsLimitsFollowTheSchemeAndTheRange(logger as Test.Logger) as Boolean {
        var z185 = [93, 111, 130, 148, 167, 185] as Array<Number>;
        var fixed = Distribution.limits(Distribution.BPM_10, Distribution.FIXED, z185, 0, 0);
        Test.assertEqualMessage(fixed.size(), 16, "a maximum of 185: 40 to 190, fifteen bands");
        Test.assertMessage(fixed[0] == 40 && fixed[1] == 50 && fixed[15] == 190, "in tens from 40 to 190");
        fixed = Distribution.limits(Distribution.BPM_10, Distribution.FIXED, Colours.DEFAULT_ZONES, 0, 0);
        Test.assertMessage(fixed.size() == 16 && fixed[15] == 190, "190 stays 190");
        var z180 = [90, 108, 126, 144, 162, 180] as Array<Number>;
        fixed = Distribution.limits(Distribution.BPM_10, Distribution.FIXED, z180, 0, 0);
        Test.assertMessage(fixed.size() == 15 && fixed[14] == 180, "180: fourteen bands");
        var z38 = [20, 24, 28, 32, 35, 38] as Array<Number>;
        fixed = Distribution.limits(Distribution.BPM_10, Distribution.FIXED, z38, 0, 0);
        Test.assertMessage(fixed.size() == 2 && fixed[0] == 40 && fixed[1] == 50, "a maximum under 40: one band");
        // The range applies to the 10 bpm bands, from the data's lowest and highest.
        var adaptive = Distribution.limits(Distribution.BPM_10, Distribution.ADAPTIVE, z185, 52, 148);
        Test.assertMessage(adaptive.size() == 11 && adaptive[0] == 50 && adaptive[10] == 150, "52 to 148: 50 to 150");
        adaptive = Distribution.limits(Distribution.BPM_10, Distribution.ADAPTIVE, z185, 61, 79);
        Test.assertMessage(adaptive.size() == 5 && adaptive[0] == 60 && adaptive[4] == 100, "at least 40 wide");
        // Zones: the range does not apply.
        var zones = Distribution.limits(Distribution.ZONES, Distribution.ADAPTIVE, z185, 61, 79);
        Test.assertMessage(same(zones, [40, 93, 111, 130, 148, 167, 185] as Array<Number>), "40, the thresholds, the maximum");
        return true;
    }

    // §9.1: a value under the first limit counts in the first band, one at or over the last in
    // the last; [v, v + 10) otherwise. §9.2: the zones by Garmin's thresholds, the upper limit
    // inclusive, zone 5 however high.
    (:test)
    static function aMinuteCountsInItsBand(logger as Test.Logger) as Boolean {
        var z = Colours.DEFAULT_ZONES;      // 95, 114, 133, 152, 171, 190
        var c = counts([35, 40, 49, 50, 59, 60, 189, 190, 230] as Array<Number>);
        var limits = Distribution.limits(Distribution.BPM_10, Distribution.FIXED, z, 0, 0);
        var m = Distribution.minutes(c, Distribution.BPM_10, limits, z);
        Test.assertEqual(m.size(), 15);
        Test.assertEqualMessage(m[0], 3, "35 under 40, 40 and 49 in the first band");
        Test.assertEqualMessage(m[1], 2, "50 and 59");
        Test.assertEqualMessage(m[2], 1, "60");
        Test.assertEqualMessage(m[14], 3, "189, and 190 and 230 at or over the last limit");
        Test.assertEqual(Distribution.largest(m), 3);

        c = counts([30, 94, 95, 114, 115, 133, 134, 152, 153, 171, 172, 190, 250] as Array<Number>);
        limits = Distribution.limits(Distribution.ZONES, Distribution.FIXED, z, 0, 0);
        m = Distribution.minutes(c, Distribution.ZONES, limits, z);
        Test.assertMessage(same(m, [2, 2, 2, 2, 2, 3] as Array<Number>), "zones: " + m);

        m = Distribution.minutes(counts([] as Array<Number>), Distribution.BPM_10,
            Distribution.limits(Distribution.BPM_10, Distribution.FIXED, z, 0, 0), z);
        Test.assertEqualMessage(Distribution.largest(m), 0, "no minute, no band");
        return true;
    }

    // The bands from a plot data built from minutes, as the face has it: what the counts give
    // for a whole day of 1,440 minutes and for a week, every minute counted once.
    (:test)
    static function theBandsSumToThePlotDatasMinutes(logger as Test.Logger) as Boolean {
        for (var period = Period.LAST_24H; period <= Period.WEEK; period++) {
            var w = Period.window(period, NOW, 0, 0);
            var values = new [w.span()]b;
            for (var i = 0; i < values.size(); i++) {
                values[i] = 45 + (i * 7) % 150;
            }
            var b = new PlotBuilder(w);
            b.addBytes(values, w.start);
            var d = b.finish();
            var z = Colours.DEFAULT_ZONES;
            for (var bands = Distribution.BPM_10; bands <= Distribution.ZONES; bands++) {
                for (var range = Distribution.FIXED; range <= Distribution.ADAPTIVE; range++) {
                    var limits = Distribution.limits(bands, range, z, d.lowest, d.highest);
                    var m = Distribution.minutes(d.counts, bands, limits, z);
                    var total = 0;
                    for (var k = 0; k < m.size(); k++) {
                        total += m[k];
                    }
                    Test.assertEqualMessage(total, d.minutes, "period " + period + ", bands " + bands + ", range " + range);
                }
            }
        }
        return true;
    }

    // §9.3: a band's colour is its middle's; a zone band's from 40 under <Z1 and the maximum
    // over Z5.
    (:test)
    static function aBandIsColouredByItsMiddle(logger as Test.Logger) as Boolean {
        var z = Colours.DEFAULT_ZONES;
        var limits = Distribution.limits(Distribution.BPM_10, Distribution.FIXED, z, 0, 0);
        Test.assertEqual(Distribution.middle(limits, 0), 45);
        Test.assertEqual(Distribution.middle(limits, 14), 185);
        limits = Distribution.limits(Distribution.ZONES, Distribution.FIXED, z, 0, 0);
        Test.assertEqualMessage(Distribution.middle(limits, 0), 68, "40 to 95: 67.5, half up");
        Test.assertEqualMessage(Distribution.middle(limits, 5), 181, "171 to 190");
        var z185 = [93, 111, 130, 148, 167, 185] as Array<Number>;
        limits = Distribution.limits(Distribution.ZONES, Distribution.FIXED, z185, 0, 0);
        Test.assertEqualMessage(Distribution.middle(limits, 0), 67, "the design's 66.5 for a maximum of 185");
        return true;
    }

    // §9.3 at 416 with low / avg / high: the plot 62, 167, 296 x 113.
    (:test)
    static function aBandsBarAndHeight(logger as Test.Logger) as Boolean {
        Test.assertEqual(Distribution.height(0, 100, 113), 0);
        Test.assertEqual(Distribution.height(100, 100, 113), 113);
        Test.assertEqualMessage(Distribution.height(50, 100, 113), 57, "56.5, half up");
        Test.assertEqualMessage(Distribution.height(1, 1440, 113), 1, "a band with a minute keeps a pixel");
        var b = Distribution.bar(62, 296, 15, 0, 416);
        Test.assertMessage(b[0] == 63 && b[1] == 18, "1 px in from 62 to 1 px in from 82: " + b);
        b = Distribution.bar(62, 296, 15, 14, 416);
        Test.assertMessage(b[0] + b[1] == 357, "the last ends 1 px in from 358: " + b);
        b = Distribution.bar(62, 296, 6, 2, 416);
        Test.assertMessage(b[0] == 162 && b[1] == 47, "zones: 49.3 px bands, 161 to 210: " + b);
        return true;
    }

    // §9.3: labelled boundaries a step of bands apart that holds 1.5 times the widest label and
    // 6 px (#52), the last always, none within a step of it.
    (:test)
    static function theLabelledBoundaries(logger as Test.Logger) as Boolean {
        Test.assertEqualMessage(Distribution.step(296, 9, 17, 416), 1, "32.9 px bands hold 25.5 + 6");
        Test.assertEqualMessage(Distribution.step(296, 9, 18, 416), 2, "but not 27 + 6");
        Test.assertEqualMessage(Distribution.step(296, 10, 17, 416), 2, "29.6 px bands do not hold 31.5");
        Test.assertEqualMessage(Distribution.step(296, 15, 18, 416), 2, "19.7 px bands: two");
        Test.assertEqualMessage(Distribution.step(296, 15, 34, 416), 3, "190 at 21 px, 34 wide: 57 px, three of 19.7");
        Test.assertEqualMessage(Distribution.step(296, 1, 18, 416), 1, "at least 1");
        Test.assertMessage(same(Distribution.labelled(15, 2), [0, 2, 4, 6, 8, 10, 12, 15] as Array<Number>),
            "15 bands by 2: 14 is too near 15");
        Test.assertMessage(same(Distribution.labelled(16, 2), [0, 2, 4, 6, 8, 10, 12, 14, 16] as Array<Number>),
            "16 bands by 2");
        Test.assertMessage(same(Distribution.labelled(4, 1), [0, 1, 2, 3, 4] as Array<Number>), "4 bands, every one");
        // 230 centred at 331 (two 13.5 px bands before 358), 20 px wide, ends at 341: clear of a
        // last label from 339 only if it starts after 341.
        Test.assertMessage(!Distribution.clearOf(331, 20, 339), "230 would run into 250");
        Test.assertMessage(Distribution.clearOf(331, 20, 342), "a pixel between");
        Test.assertMessage(!Distribution.clearOf(331, 20, 341), "touching is not clear");
        return true;
    }

    // §9.3, the simulator's shortDur: minutes under an hour, hours with a decimal under ten,
    // whole hours from ten.
    (:test)
    static function aDurationReadsAsTheSimulatorWritesIt(logger as Test.Logger) as Boolean {
        var cases = [[0, "0m"], [45, "45m"], [59, "59m"], [60, "1.0h"], [150, "2.5h"], [155, "2.6h"], [594, "9.9h"],
                     [597, "10h"], [600, "10h"], [629, "10h"], [630, "11h"], [660, "11h"], [1440, "24h"],
                     [10080, "168h"]] as Array<Array>;
        for (var i = 0; i < cases.size(); i++) {
            var m = cases[i][0] as Number;
            var want = cases[i][1] as String;
            var got = Distribution.duration(m);
            Test.assertMessage(got.equals(want), m + " minutes: " + got + ", not " + want);
        }
        return true;
    }

}
