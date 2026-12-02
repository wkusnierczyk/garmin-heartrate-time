using Toybox.Application.Properties;
using Toybox.Graphics;
using Toybox.Math;
using Toybox.System;
using Toybox.Test;
using Toybox.WatchUi;

import Toybox.Lang;


// The line-size trial (#43): its twelve entries, the fit's arithmetic against the inside of the gauge
// and the round screen, and, with the real fonts, the heart's height and the widest line's
// width at every entry.
(:test)
class DevLineTest {

    (:test)
    static function theEntriesAreThreeTypefacesAtFourSizes(logger as Test.Logger) as Boolean {
        var labels = ["Cond 44", "Cond 52", "Cond 60", "Cond 68", "Semi 44", "Semi 52", "Semi 60", "Semi 68",
                      "Saira 44", "Saira 52", "Saira 60", "Saira 68"] as Array<String>;
        Test.assertEqual(DevLine.COUNT, labels.size());
        for (var n = 0; n < DevLine.COUNT; n++) {
            Test.assertEqualMessage(DevLine.label(n), labels[n], "entry " + n);
        }
        Test.assertMessage((DevLine.size(0) - Layout.TIME_SIZE).abs() < 0.0005, "the first entry is the design's size");
        Test.assertMessage(DevLine.fonts(0)[0] == Rez.Fonts.Time && DevLine.fonts(0)[1] == Rez.Fonts.Figures
            && DevLine.fonts(0)[2] == Rez.Fonts.Labels, "and the design's fonts, the store's own");

        var stored = PropertyUtils.getPropertyElseDefault(DevLine.PROPERTY, 0);
        Properties.setValue(DevLine.PROPERTY, 10);
        Test.assertEqual(DevLine.current(), 10);
        Test.assertEqualMessage(DevLine.next(), 11, "select steps to the next");
        Test.assertEqualMessage(DevLine.next(), 0, "and after the last back to the first");
        Properties.setValue(DevLine.PROPERTY, 99);
        Test.assertEqualMessage(DevLine.current(), 0, "a value out of range is the first");
        Properties.setValue(DevLine.PROPERTY, stored);

        // The cap height from a font's ascent: Barlow's ascent is its em; Saira's is 1.135 em,
        // rounded up by ttf2bmp, so 44 px has an ascent of 50 and digits 0.688 x 44 = 30 high.
        Test.assertEqual(DevLine.capHeight(0, 44), 31);
        Test.assertEqual(DevLine.capHeight(7, 68), 48);
        Test.assertEqual(DevLine.capHeight(8, 50), 30);
        Test.assertEqual(DevLine.capHeight(9, 60), 36);
        Test.assertEqual(DevLine.capHeight(10, 69), 41);
        Test.assertEqual(DevLine.capHeight(11, 78), 47);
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
        var p = LineLayout.awake(208, "09:05", false, false, "72", w);
        Test.assertEqual(p.width, 230);
        Test.assertMessage(DevLine.fits(p, 208, 230), "230 in 230");
        Test.assertMessage(!DevLine.fits(p, 208, 229), "230 in 229");
        Test.assertMessage(!DevLine.fits(p, 208, 0), "and nothing in none");
        return true;
    }

    // The widest line the settings can draw is a two-digit hour, the seconds if on, and three
    // heart-rate digits; in 12 hours with AM/PM before it.
    (:test)
    static function theWidestLineIsTheSettingsWidest(logger as Test.Logger) as Boolean {
        var w = LineLayoutTest.widths();
        // The heart rate keeps three cells whatever its value, so 24 hours is the 230 of
        // LineLayoutTest; the seconds add 51, and 12 hours "PM" and its gap, 30.
        Test.assertEqual(DevLine.widest(208, true, false, w).width, 230);
        Test.assertEqual(DevLine.widest(208, true, true, w).width, 230 + 51);
        Test.assertEqual(DevLine.widest(208, false, false, w).width, 230 + 30);
        Test.assertEqual(DevLine.widest(208, false, true, w).width, 230 + 30 + 51);
        var p = DevLine.widest(208, true, false, w);
        Test.assertEqualMessage(p.bpmX + w.bpm, p.left + p.width, "three digits fill the heart rate's cells");
        return true;
    }

    // With the real fonts, at 416: every entry's time font is as high as its size (so the
    // cap height read from it is Layout.cap of the size, and the heart that tall), and the
    // widest lines are these wide, in 24 hours, 24 with the seconds, 12, and 12 with the
    // seconds; tools/check-font-config.py measured the same from the bitmaps. The verdicts
    // against the centre layout's round screen and the gauge's inside are the trial's
    // finding: at 416 every line fits only at the design's Cond 44; at Cond 52 and in Semi
    // and Saira at 44, only the 24-hour line without seconds (and 12 hours in Semi 44's
    // centre layout).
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
        // Per entry: the cap height, the heart's box, the four widths (in Semi 68 AM is a
        // pixel wider than PM, and the 12-hour lines take the wider), and for each layout
        // (centre, gauge) the room and how many of the four fit, which are the narrowest.
        var want = [
            [31, 44, 255, 306, 283, 334, 334, 4, 306, 3],
            [36, 52, 298, 359, 331, 392, 326, 1, 306, 1],
            [42, 60, 342, 411, 380, 449, 318, 0, 302, 0],
            [48, 69, 393, 471, 437, 515, 306, 0, 300, 0],
            [31, 44, 279, 338, 311, 370, 334, 2, 306, 1],
            [36, 52, 333, 403, 371, 441, 326, 0, 306, 0],
            [42, 60, 381, 461, 424, 504, 318, 0, 302, 0],
            [48, 69, 432, 522, 482, 572, 306, 0, 300, 0],
            [30, 43, 302, 365, 340, 403, 336, 1, 308, 1],
            [36, 52, 360, 434, 404, 478, 326, 0, 306, 0],
            [41, 59, 414, 500, 464, 550, 318, 0, 304, 0],
            [47, 67, 472, 570, 529, 627, 308, 0, 300, 0]
        ] as Array<Array<Number> >;
        for (var n = 0; n < DevLine.COUNT; n++) {
            var ids = DevLine.fonts(n);
            var time = WatchUi.loadResource(ids[0]) as Graphics.FontType;
            var figures = WatchUi.loadResource(ids[1]) as Graphics.FontType;
            var labels = WatchUi.loadResource(ids[2]) as Graphics.FontType;
            var centre = Layout.frameFor(416, 416, Layout.CENTRE, true, DevLine.size(n));
            var gauge = Layout.frameFor(416, 416, Layout.GAUGE, true, DevLine.size(n));
            // The ascent is the size times the typeface's ascender, rounded up as ttf2bmp does.
            var asc = DevLine.ASCENDERS[n / 4];
            var ascent = Math.ceil(DevLine.SIZES[n] * asc - 0.0001).toNumber();
            Test.assertEqualMessage(Graphics.getFontAscent(time), ascent, DevLine.label(n) + ": the time's ascent");
            Test.assertEqualMessage(Graphics.getFontAscent(figures), ascent, DevLine.label(n) + ": the figures' too");
            Test.assertEqualMessage(Graphics.getFontAscent(labels), Math.ceil(DevLine.SIZES[n] / 2 * asc - 0.0001).toNumber(),
                DevLine.label(n) + ": the labels' at half the size");
            var w = Face.measure(dc, centre.timeSize, DevLine.capHeight(n, Graphics.getFontAscent(time)), time, figures, labels);
            var t = want[n];
            Test.assertEqualMessage(w.cap, t[0], DevLine.label(n) + ": the cap height");
            Test.assertMessage((w.heartUnit * Heart.HEIGHT - w.cap).abs() < 0.001, DevLine.label(n) + ": the heart as tall");
            Test.assertEqualMessage(w.heartBox, t[1], DevLine.label(n) + ": the heart's box");
            var hours = [true, true, false, false] as Array<Boolean>;
            for (var k = 0; k < 4; k++) {
                var p = DevLine.widest(208, hours[k], k % 2 == 1, w);
                Test.assertEqualMessage(p.width, t[2 + k], DevLine.label(n) + ": widest line " + k);
            }
            var frames = [centre, gauge] as Array<Layout.Frame>;
            for (var l = 0; l < 2; l++) {
                var room = DevLine.room(frames[l], true, w.cap);
                Test.assertEqualMessage(room, t[6 + 2 * l], DevLine.label(n) + ": the room in layout " + l);
                var fit = 0;
                for (var k = 0; k < 4; k++) {
                    if (DevLine.fits(DevLine.widest(208, hours[k], k % 2 == 1, w), 208, room)) {
                        fit++;
                    }
                }
                Test.assertEqualMessage(fit, t[7 + 2 * l], DevLine.label(n) + ": how many fit in layout " + l);
            }
            logger.debug(DevLine.report(n, centre, true, w));
            logger.debug(DevLine.report(n, gauge, true, w));
        }
        return true;
    }

}
