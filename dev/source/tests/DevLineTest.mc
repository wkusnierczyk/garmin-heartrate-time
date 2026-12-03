using Toybox.Application.Properties;
using Toybox.Graphics;
using Toybox.System;
using Toybox.Test;
using Toybox.WatchUi;

import Toybox.Lang;


// The Line sample and the fit of the settled line (#43): the sample's stepping, the widest
// time and heart rate from the glyphs' widths, the fit's arithmetic by hand, and with the
// real fonts the widest line's width and its overrun or spare in both layouts, in 12 and 24
// hours, on the screen the suite runs on. The other screen families are worked out from their
// bitmaps by tools/check-font-config.py, which reads FIT below and must find the same figures
// at 416 x 416 (DevLineFit).
//
// At 416 x 416, with the real fonts: the widest line's width, then what it has to spare
// (negative) or by how much it overruns (positive), in the centre layout and the gauge; the
// same in 24 and in 12 hours, since AM/PM stands under the time and takes no width.
// tools/check-font-config.py checks its own figures against these.
(:test)
module DevLineFit {
    const FIT = [288, -8, -8] as Array<Number>;
}


(:test)
class DevLineTest {

    (:test)
    static function theSampleSteps(logger as Test.Logger) as Boolean {
        Test.assertEqual(DevLine.sampleLabel(0), "Current time");
        Test.assertEqual(DevLine.sampleLabel(1), "Widest line");
        var stored = PropertyUtils.getPropertyElseDefault(DevLine.SAMPLE_PROPERTY, 0);
        Properties.setValue(DevLine.SAMPLE_PROPERTY, 0);
        Test.assertEqualMessage(DevLine.nextSample(), 1, "select shows the widest line");
        Test.assertEqualMessage(DevLine.nextSample(), 0, "and the time again");
        Properties.setValue(DevLine.SAMPLE_PROPERTY, 7);
        Test.assertEqualMessage(DevLine.sample(), 0, "a value out of range is the current time");
        Properties.setValue(DevLine.SAMPLE_PROPERTY, stored);
        return true;
    }

    // The widest time and heart rate from made-up glyph widths, digit d at index d: in 12
    // hours 10 to 12, in 24 hours 00 to 23, the minutes 00 to 59, the heart rate 100 to 254.
    (:test)
    static function theWidestSampleIsPickedFromTheGlyphs(logger as Test.Logger) as Boolean {
        var digits = [20, 10, 21, 22, 19, 23, 18, 24, 25, 17] as Array<Number>;
        // 12: 10 + 21 = 31 beats 10 (30) and 11 (20); 5 is the widest tens of minutes, 8 the widest unit.
        Test.assertEqual(DevLine.widestTime(digits, false), "12:58");
        // 08: 20 + 25 = 45 beats 1x (35) and 2x (21 + 22 at most, 23 being the last 2x hour).
        Test.assertEqual(DevLine.widestTime(digits, true), "08:58");
        // 238: 21 + 22 + 25 = 68; 25x stops at 254, and 1xx has the narrow 1.
        Test.assertEqual(DevLine.widestRate(digits), 238);
        var same = [20, 20, 20, 20, 20, 20, 20, 20, 20, 20] as Array<Number>;
        Test.assertEqual(DevLine.widestTime(same, false), "10:00");
        Test.assertEqual(DevLine.widestTime(same, true), "00:00");
        Test.assertEqual(DevLine.widestRate(same), 100);
        var nine = [10, 10, 10, 10, 10, 10, 10, 10, 10, 30] as Array<Number>;
        Test.assertEqual(DevLine.widestTime(nine, false), "10:09");
        Test.assertEqual(DevLine.widestTime(nine, true), "09:09");
        Test.assertEqual(DevLine.widestRate(nine), 199);
        return true;
    }

    // The fit by hand at 416, with LineLayoutTest's measures: the widest line is "00:00" (or
    // "10:00" PM), 120 + 14 + 39 + 5 + 78 = 256 wide, from 80 to 336, BPM under its right end
    // and PM under the minutes, inside it. Its box runs from the digits' top, 121 - 36 = 85,
    // to 4 under the labels' baseline, 149, in the centre layout: its farthest corner is
    // sqrt(128^2 + 123^2) = 177.5 from the centre, against the screen less 10, 198: 20 to
    // spare (ceil(-20.5)). In the gauge, 178 to 242: sqrt(128^2 + 34^2) = 132.4 against the
    // gauge's inside, 156: 23 to spare.
    (:test)
    static function theFitByHand(logger as Test.Logger) as Boolean {
        var w = LineLayoutTest.widths();
        var hours = [true, false] as Array<Boolean>;
        for (var h = 0; h < 2; h++) {
            var centre = Layout.frame(416, 416, Layout.CENTRE, true);
            var c = DevLine.fit(centre, true, DevLine.widest(centre, hours[h], w), w);
            Test.assertEqual(c[0], 256);
            Test.assertEqual(c[1], -20);
            var gauge = Layout.frame(416, 416, Layout.GAUGE, true);
            var g = DevLine.fit(gauge, true, DevLine.widest(gauge, hours[h], w), w);
            Test.assertEqual(g[0], 256);
            Test.assertEqual(g[1], -23);
            Test.assertMessage(DevLine.fitsBoth(416, 416, true, true, hours[h], w), "fits both");
        }
        // A rectangle's centre layout: the screen's width less 8 each side; 128 against 152.
        var tall = Layout.frame(320, 360, Layout.CENTRE, true);
        var r = DevLine.fit(tall, false, DevLine.widest(tall, true, w), w);
        Test.assertEqual(r[1], 128 - 152);
        // Wider than the room: a line of 400 cells overruns.
        w.timeCell = 80;
        var centre = Layout.frame(416, 416, Layout.CENTRE, true);
        Test.assertMessage(DevLine.fit(centre, true, DevLine.widest(centre, true, w), w)[1] > 0, "an overrun");
        Test.assertMessage(!DevLine.fitsBoth(416, 416, true, true, true, w), "fits neither");
        Test.assertMessage(DevLine.report(centre, true, w).find("!") != null, "and the log marks it");
        return true;
    }

    // With the real fonts on the screen the suite runs on (the epix Pro (Gen 2) 47 mm, 416 x
    // 416): the widest line of a 12- and a 24-hour watch fits both layouts, by FIT's figures.
    (:test)
    static function theWidestLineFitsBothLayouts(logger as Test.Logger) as Boolean {
        var settings = System.getDeviceSettings();
        var buffer = Graphics.createBufferedBitmap({ :width => 16, :height => 16 }).get();
        if (buffer == null) {
            Test.assertMessage(false, "no buffered bitmap for the fonts' measures");
            return false;
        }
        var dc = (buffer as Graphics.BufferedBitmap).getDc();
        var ids = Face.fontIds();
        var time = WatchUi.loadResource(ids[0]) as Graphics.FontType;
        var figures = WatchUi.loadResource(ids[1]) as Graphics.FontType;
        var labels = WatchUi.loadResource(ids[2]) as Graphics.FontType;
        var values = WatchUi.loadResource(ids[4]) as Graphics.FontType;
        var w = Face.measure(dc, time, figures, labels, values);
        logger.debug("em " + Layout.em(Graphics.getFontAscent(time)) + ", cap " + w.cap + ", time cell " + w.timeCell
            + ", colon " + w.timeColon + ", figure cell " + w.figureCell + ", dash " + w.figureDash + ", AM/PM " + w.meridiem
            + ", BPM " + w.bpm + ", gaps " + w.gapHeart + " " + w.gapRate + ", heart box " + w.heartBox);
        var round = settings.screenShape == System.SCREEN_SHAPE_ROUND;
        var hours = [true, false] as Array<Boolean>;
        for (var h = 0; h < 2; h++) {
            var got = [] as Array<Number>;
            for (var layout = Layout.CENTRE; layout <= Layout.GAUGE; layout++) {
                var f = Layout.frame(settings.screenWidth, settings.screenHeight, layout, true);
                var r = DevLine.fit(f, round, DevLine.widest(f, hours[h], w), w);
                if (layout == Layout.CENTRE) {
                    got.add(r[0]);
                }
                got.add(r[1]);
                logger.debug(DevLine.report(f, round, w));
                Test.assertMessage(r[1] <= 0, (hours[h] ? "24h" : "12h") + ": the widest line overruns the "
                    + (f.gauge ? "gauge" : "screen") + " by " + r[1]);
            }
            if (settings.screenWidth == 416 && settings.screenHeight == 416) {
                Test.assertEqualMessage(got.toString(), DevLineFit.FIT.toString(), "the figures at 416, " + (hours[h] ? "24h" : "12h"));
            }
        }
        return true;
    }

}
