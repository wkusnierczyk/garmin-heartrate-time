using Toybox.Application.Properties;
using Toybox.Graphics;
using Toybox.Math;
using Toybox.System;
using Toybox.Test;
using Toybox.WatchUi;

import Toybox.Lang;


// The line trial (#43): its three entries, its labels and its sample, the fit's arithmetic
// against the inside of the gauge and the round screen, the widest time and heart rate from
// the glyphs' widths, and, with the real fonts, the heart's height and the widest line's
// width at every entry, labels' setting and 12/24-hour setting.
(:test)
class DevLineTest {

    (:test)
    static function theEntriesAreTheOwnersThreeCandidates(logger as Test.Logger) as Boolean {
        var labels = ["Saira 48", "Saira 50", "Semi 52"] as Array<String>;
        Test.assertEqual(DevLine.COUNT, labels.size());
        for (var n = 0; n < DevLine.COUNT; n++) {
            Test.assertEqualMessage(DevLine.label(n), labels[n], "entry " + n);
        }

        var stored = PropertyUtils.getPropertyElseDefault(DevLine.PROPERTY, 0);
        Properties.setValue(DevLine.PROPERTY, 1);
        Test.assertEqual(DevLine.current(), 1);
        Test.assertEqualMessage(DevLine.next(), 2, "select steps to the next");
        Test.assertEqualMessage(DevLine.next(), 0, "and after the last back to the first");
        Properties.setValue(DevLine.PROPERTY, 99);
        Test.assertEqualMessage(DevLine.current(), 0, "a value out of range is the first");
        Properties.setValue(DevLine.PROPERTY, stored);

        // The cap height from a font's ascent: Saira's ascender is 1.135 em, rounded up by
        // ttf2bmp, so 48 px has an ascent of 55 and digits 0.688 x 48 = 33 high; Barlow's is
        // its em, and its digits 0.70 of it.
        Test.assertEqual(DevLine.capHeight(0, 55), 33);
        Test.assertEqual(DevLine.capHeight(1, 57), 34);
        Test.assertEqual(DevLine.capHeight(2, 52), 36);
        return true;
    }

    // The labels: both shown, BPM hidden, AM/PM hidden, both hidden; and the sample.
    (:test)
    static function theLabelsAndTheSampleStep(logger as Test.Logger) as Boolean {
        var shown = [[true, true], [true, false], [false, true], [false, false]] as Array<Array<Boolean> >;
        Test.assertEqual(DevLine.LABELS_COUNT, shown.size());
        for (var l = 0; l < DevLine.LABELS_COUNT; l++) {
            Test.assertEqualMessage(DevLine.showsMeridiem(l), shown[l][0], "AM/PM at " + l);
            Test.assertEqualMessage(DevLine.showsBpm(l), shown[l][1], "BPM at " + l);
        }
        Test.assertEqual(DevLine.labelsLabel(0), "AM/PM and BPM");
        Test.assertEqual(DevLine.labelsLabel(3), "Both hidden");
        var stored = PropertyUtils.getPropertyElseDefault(DevLine.LABELS_PROPERTY, 0);
        Properties.setValue(DevLine.LABELS_PROPERTY, 3);
        Test.assertEqualMessage(DevLine.nextLabels(), 0, "after the last, the first");
        Test.assertEqualMessage(DevLine.nextLabels(), 1, "then the next");
        Properties.setValue(DevLine.LABELS_PROPERTY, 7);
        Test.assertEqualMessage(DevLine.labels(), 0, "a value out of range is both shown");
        Properties.setValue(DevLine.LABELS_PROPERTY, stored);

        Test.assertEqual(DevLine.sampleLabel(0), "Current time");
        Test.assertEqual(DevLine.sampleLabel(1), "Widest line");
        stored = PropertyUtils.getPropertyElseDefault(DevLine.SAMPLE_PROPERTY, 0);
        Properties.setValue(DevLine.SAMPLE_PROPERTY, 0);
        Test.assertEqualMessage(DevLine.nextSample(), 1, "select shows the widest line");
        Test.assertEqualMessage(DevLine.nextSample(), 0, "and the time again");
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
        // All alike: the first of each range.
        var same = [20, 20, 20, 20, 20, 20, 20, 20, 20, 20] as Array<Number>;
        Test.assertEqual(DevLine.widestTime(same, false), "10:00");
        Test.assertEqual(DevLine.widestTime(same, true), "00:00");
        Test.assertEqual(DevLine.widestRate(same), 100);
        // A wide 9 is never taken where it cannot stand: not in the tens of minutes, not after 25.
        var nine = [10, 10, 10, 10, 10, 10, 10, 10, 10, 30] as Array<Number>;
        Test.assertEqual(DevLine.widestTime(nine, false), "10:09");
        Test.assertEqual(DevLine.widestTime(nine, true), "09:09");
        Test.assertEqual(DevLine.widestRate(nine), 199);
        var five = [10, 10, 10, 10, 10, 30, 10, 10, 10, 10] as Array<Number>;
        Test.assertEqual(DevLine.widestTime(five, true), "05:55");
        Test.assertEqual(DevLine.widestRate(five), 155);
        Test.assertMessage(DevLine.widestRate(five) < HeartRate.INVALID, "a valid heart rate");
        return true;
    }

    // The room at 416, worked out by hand. The centre layout's line stands on 116 under a
    // circle of radius 208; with digits 31 high its top row, 85, is 123 from the centre, and
    // 2 sqrt(208^2 - 123^2) = 335.5, so 334 (each half in whole pixels). The gauge's inside is
    // 200 - 44 = 156; the line stands on 214, and with digits 48 high its top row, 166, is 42
    // from the centre: 2 sqrt(156^2 - 42^2) = 300.5, so 300.
    (:test)
    static function theRoomIsTheChordAtTheLinesFarthestRow(logger as Test.Logger) as Boolean {
        var centre = Layout.frame(416, 416, Layout.CENTRE, true);
        var gauge = Layout.frame(416, 416, Layout.GAUGE, true);
        Test.assertEqual(DevLine.room(centre, true, 31), 334);
        Test.assertEqual(DevLine.room(centre, true, 48), 306);
        Test.assertEqual(DevLine.room(gauge, true, 31), 306);
        Test.assertEqual(DevLine.room(gauge, true, 48), 300);
        Test.assertEqualMessage(DevLine.room(gauge, false, 48), 300, "the gauge is round on any screen");
        var tall = Layout.frame(320, 360, Layout.CENTRE, true);
        Test.assertEqualMessage(DevLine.room(tall, false, 48), 320, "a rectangle's centre layout has its width");
        Test.assertEqualMessage(DevLine.room(gauge, true, 200), 0, "no room for a line taller than the circle");

        // A line of the room's width fits, one pixel more does not; and it is centred on cx.
        var w = LineLayoutTest.widths();
        var p = LineLayout.awake(208, "09:05", false, "100", true, w);
        Test.assertEqual(p.width, 230);
        Test.assertMessage(DevLine.fits(p, 208, 230), "230 in 230");
        Test.assertMessage(!DevLine.fits(p, 208, 229), "230 in 229");
        Test.assertMessage(!DevLine.fits(p, 208, 0), "and nothing in none");
        return true;
    }

    // The widest line is a two-digit hour and three heart-rate digits; in 12 hours with AM/PM
    // before it unless hidden, and BPM after it unless hidden.
    (:test)
    static function theWidestLineIsTheSettingsWidest(logger as Test.Logger) as Boolean {
        var w = LineLayoutTest.widths();
        // 24 hours: 96 + 12 + 16 + 4 + 60 + 6 + 36 = 230; 12 hours adds "PM" and its gap, 30;
        // BPM and its gap are 42.
        var want = [[230, 260], [188, 218], [230, 230], [188, 188]] as Array<Array<Number> >;
        for (var l = 0; l < DevLine.LABELS_COUNT; l++) {
            Test.assertEqualMessage(DevLine.widest(208, true, l, w).width, want[l][0], "24 hours, labels " + l);
            Test.assertEqualMessage(DevLine.widest(208, false, l, w).width, want[l][1], "12 hours, labels " + l);
        }
        var p = DevLine.widest(208, true, 0, w);
        Test.assertEqualMessage(p.bpmX + w.bpm, p.left + p.width, "BPM ends the widest line");
        return true;
    }

    // With the real fonts, at 416: every entry's fonts have the ascent ttf2bmp gives them,
    // the cap height read from it is the digits' (and the heart's), and the widest lines are
    // these wide, for each labels' setting, in 24 and in 12 hours; the verdicts against the
    // centre layout's round screen and the gauge's inside are the trial's finding (DESIGN.md
    // §6.2, the PR's table). tools/check-font-config.py measured the same bitmaps.
    (:test)
    static function theWidthsAtEveryEntry(logger as Test.Logger) as Boolean {
        var settings = System.getDeviceSettings();
        if (settings.screenWidth != 416 || settings.screenHeight != 416) {
            logger.debug("not a 416 x 416 screen: the trial's fonts are made for 416 alone");
            return true;
        }
        var buffer = Graphics.createBufferedBitmap({ :width => 16, :height => 16 }).get();
        if (buffer == null) {
            Test.assertMessage(false, "no buffered bitmap for the fonts' measures");
            return false;
        }
        var dc = (buffer as Graphics.BufferedBitmap).getDc();
        // Per entry: the cap height, the heart's box, the room of the centre layout and of
        // the gauge; then per labels' setting (both, BPM hidden, AM/PM hidden, both hidden),
        // the widest line in 24 and in 12 hours.
        var want = [
            [33, 35, 332, 306, 322, 363, 267, 308, 322, 322, 267, 267],
            [34, 36, 330, 306, 335, 377, 278, 320, 335, 335, 278, 278],
            [36, 39, 326, 306, 320, 358, 267, 305, 320, 320, 267, 267]
        ] as Array<Array<Number> >;
        // And where each fits, in the same order: 0 neither layout, 1 the centre layout only,
        // 2 the gauge only, 3 both. The 24-hour line with both labels fits the gauge at none of
        // the three; the 12-hour line with both labels fits neither layout at any. Hiding BPM
        // lets Semi 52 fit both layouts in 12 hours too; hiding both, every entry fits both.
        var fit = [
            [1, 0, 3, 1, 1, 1, 3, 3],
            [0, 0, 3, 1, 0, 0, 3, 3],
            [1, 0, 3, 3, 1, 1, 3, 3]
        ] as Array<Array<Number> >;
        var hours = [true, false] as Array<Boolean>;
        for (var n = 0; n < DevLine.COUNT; n++) {
            var ids = DevLine.fonts(n);
            var time = WatchUi.loadResource(ids[0]) as Graphics.FontType;
            var figures = WatchUi.loadResource(ids[1]) as Graphics.FontType;
            var labels = WatchUi.loadResource(ids[2]) as Graphics.FontType;
            var centre = Layout.frameFor(416, 416, Layout.CENTRE, true, DevLine.size(n));
            var gauge = Layout.frameFor(416, 416, Layout.GAUGE, true, DevLine.size(n));
            // The ascent is the size times the typeface's ascender, rounded up as ttf2bmp does.
            var asc = DevLine.ASCENDERS[DevLine.FACES[n]];
            var ascent = Math.ceil(DevLine.SIZES[n] * asc - 0.0001).toNumber();
            Test.assertEqualMessage(Graphics.getFontAscent(time), ascent, DevLine.label(n) + ": the time's ascent");
            Test.assertEqualMessage(Graphics.getFontAscent(figures), ascent, DevLine.label(n) + ": the figures' too");
            Test.assertEqualMessage(Graphics.getFontAscent(labels), Math.ceil(DevLine.SIZES[n] / 2 * asc - 0.0001).toNumber(),
                DevLine.label(n) + ": the labels' at half the size");
            var w = Face.measure(dc, centre.timeSize, DevLine.capHeight(n, Graphics.getFontAscent(time)), time, figures, labels);
            var t = want[n];
            var rooms = [DevLine.room(centre, true, w.cap), DevLine.room(gauge, true, w.cap)] as Array<Number>;
            var frames = [centre, gauge] as Array<Layout.Frame>;
            logger.debug(DevLine.label(n) + ": cap " + w.cap + ", heart box " + w.heartBox + ", rooms " + rooms[0] + " "
                + rooms[1] + ", time cell " + w.timeCell + ", colon " + w.timeColon + ", figure cell " + w.figureCell
                + ", AM/PM " + w.meridiem + ", BPM " + w.bpm + ", gaps " + w.gapSmall + " " + w.gapHeart + " " + w.gapRate
                + ", centre base " + centre.lineBase + ", gauge base " + gauge.lineBase + " r " + gauge.gaugeR + " d " + gauge.gaugeD);
            Test.assertEqualMessage(w.cap, t[0], DevLine.label(n) + ": the cap height");
            Test.assertMessage((w.heartUnit * Heart.HEIGHT - w.cap).abs() < 0.001, DevLine.label(n) + ": the heart as tall");
            Test.assertEqualMessage(w.heartBox, t[1], DevLine.label(n) + ": the heart's box");
            Test.assertEqualMessage(rooms[0], t[2], DevLine.label(n) + ": the centre layout's room");
            Test.assertEqualMessage(rooms[1], t[3], DevLine.label(n) + ": the gauge's room");
            for (var l = 0; l < DevLine.LABELS_COUNT; l++) {
                for (var k = 0; k < 2; k++) {
                    var p = DevLine.widest(208, hours[k], l, w);
                    Test.assertEqualMessage(p.width, t[4 + 2 * l + k],
                        DevLine.label(n) + ", " + DevLine.labelsLabel(l) + ": widest line " + (hours[k] ? "24h" : "12h"));
                    var where = 0;
                    for (var f = 0; f < 2; f++) {
                        if (DevLine.fits(p, 208, rooms[f])) {
                            where += f + 1;
                        }
                    }
                    Test.assertEqualMessage(where, fit[n][2 * l + k],
                        DevLine.label(n) + ", " + DevLine.labelsLabel(l) + ": where the widest line fits, " + (hours[k] ? "24h" : "12h"));
                    Test.assertEqualMessage(DevLine.fitsBoth(416, 416, true, true, n, hours[k], l, w), where == 3,
                        DevLine.label(n) + ": fitsBoth agrees");
                }
                for (var f = 0; f < 2; f++) {
                    logger.debug(DevLine.report(n, l, frames[f], true, w));
                }
            }
            // The widest sample in these fonts.
            var timeDigits = new [10] as Array<Number>;
            var figureDigits = new [10] as Array<Number>;
            for (var d = 0; d < 10; d++) {
                timeDigits[d] = dc.getTextWidthInPixels(d.format("%d"), time);
                figureDigits[d] = dc.getTextWidthInPixels(d.format("%d"), figures);
            }
            logger.debug(DevLine.label(n) + ": sample 12h " + DevLine.widestTime(timeDigits, false) + ", 24h "
                + DevLine.widestTime(timeDigits, true) + ", " + DevLine.widestRate(figureDigits) + " bpm");
        }
        return true;
    }


    // The line as drawn, AM 9:52 with "--", two digits and three, both labels, at every entry
    // and in both layouts, is centred on cx within a pixel (#43): LineDrawnTest's measure, with
    // the trial's fonts.
    (:test)
    static function theTrialLineIsDrawnCentred(logger as Test.Logger) as Boolean {
        var settings = System.getDeviceSettings();
        if (settings.screenWidth != 416 || settings.screenHeight != 416) {
            logger.debug("not a 416 x 416 screen: the trial's fonts are made for 416 alone");
            return true;
        }
        var dc = LineDrawnTest.measuringDc();
        if (dc == null) {
            Test.assertMessage(false, "no buffered bitmap for the fonts' measures");
            return false;
        }
        var off = "";
        for (var n = 0; n < DevLine.COUNT; n++) {
            var ids = DevLine.fonts(n);
            var timeFont = WatchUi.loadResource(ids[0]) as Graphics.FontType;
            var figureFont = WatchUi.loadResource(ids[1]) as Graphics.FontType;
            var labelFont = WatchUi.loadResource(ids[2]) as Graphics.FontType;
            off += LineDrawnTest.offCentre(dc, 416, DevLine.label(n), DevLine.size(n),
                DevLine.capHeight(n, Graphics.getFontAscent(timeFont)), timeFont, figureFont, labelFont, logger);
        }
        Test.assertEqualMessage(off, "", "off centre: " + off);
        return true;
    }

}
