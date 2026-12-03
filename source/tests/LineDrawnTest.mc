using Toybox.Graphics;
using Toybox.System;
using Toybox.Test;
using Toybox.WatchUi;

import Toybox.Lang;


// The line as Face.drawLine draws it, with the real fonts (#43): every string it draws,
// measured with dc.getTextWidthInPixels in exactly the font that draws it, placed with the
// justification it is drawn with (AM/PM and BPM left-aligned at their x, each character of
// the time and the heart rate centred in its cell), and the heart's polygon. The drawn
// group, from AM/PM's left edge to BPM's right edge, must be centred on cx within a pixel,
// in both layouts, for a missing heart rate ("--"), two digits and three, on a 12-hour watch
// with a one-digit hour and both labels: the state of the owner's photograph of 2026-12-03,
// AM 9:52 and "--", where the line stood some 20 px left of centre. That was the line
// centred on three heart-rate cells, before #45; with three cells this test finds Semi 52's
// line 21.5 px left, Saira 48's 26.5 and the store's 14.5. It mirrors Face.drawLine's
// placing, so a change there is a change here. The store builds' fonts are tested here; the
// development build's trial entries in DevLineTest.
(:test)
class LineDrawnTest {

    // The drawn group's left and right edges, for a time font, figures' font and labels'
    // font, a time of timeSize pixels whose digits are cap high, and a heart rate as drawn.
    static function extent(
        dc as Graphics.Dc, cx as Number, timeSize as Number, cap as Number,
        timeFont as Graphics.FontType, figureFont as Graphics.FontType, labelFont as Graphics.FontType,
        rate as String
    ) as Array<Number> {
        var w = Face.measure(dc, timeSize, cap, timeFont, figureFont, labelFont);
        var p = LineLayout.awake(cx, "9:52", true, rate, true, w);
        var extent = [p.meridiemX, p.meridiemX + dc.getTextWidthInPixels("AM", labelFont)] as Array<Number>;
        cells(dc, "9:52", p.timeX, w.timeCell, w.timeColon, timeFont, extent);
        var heart = Heart.outline(p.heartX.toFloat(), 0.0, w.heartUnit);
        for (var i = 0; i < heart.size(); i++) {
            grow(extent, (heart[i][0] as Float).toNumber());
        }
        cells(dc, rate, p.rateX, w.figureCell, w.figureDash, figureFont, extent);
        grow(extent, p.bpmX + dc.getTextWidthInPixels("BPM", labelFont));
        return extent;
    }

    // Each character centred where LineLayout.centres puts it, as Face.drawCells draws it.
    static function cells(
        dc as Graphics.Dc, text as String, x as Number, cell as Number, other as Number,
        font as Graphics.FontType, extent as Array<Number>
    ) as Void {
        var chars = text.toCharArray();
        var centres = LineLayout.centres(text, x, cell, other);
        for (var i = 0; i < chars.size(); i++) {
            var width = dc.getTextWidthInPixels(chars[i].toString(), font);
            grow(extent, centres[i] - width / 2);
            grow(extent, centres[i] - width / 2 + width);
        }
    }

    static function grow(extent as Array<Number>, x as Number) as Void {
        if (x < extent[0]) {
            extent[0] = x;
        }
        if (x > extent[1]) {
            extent[1] = x;
        }
    }

    // Every rate in both layouts of a square screen, for one set of fonts whose digits are
    // cap high, logged; what is more than a pixel off cx, or "" when nothing is.
    static function offCentre(
        dc as Graphics.Dc, width as Number, name as String, size as Float, cap as Number,
        timeFont as Graphics.FontType, figureFont as Graphics.FontType, labelFont as Graphics.FontType,
        logger as Test.Logger
    ) as String {
        var rates = ["--", "72", "128"] as Array<String>;
        var off = "";
        for (var layout = Layout.CENTRE; layout <= Layout.GAUGE; layout++) {
            var f = Layout.frameFor(width, width, layout, true, size);
            for (var r = 0; r < rates.size(); r++) {
                var e = extent(dc, f.cx, f.timeSize, cap, timeFont, figureFont, labelFont, rates[r]);
                // Twice the offset, so that a half pixel stays a whole number.
                var twice = e[0] + e[1] - 2 * f.cx;
                var what = name + ", " + (f.gauge ? "gauge" : "centre") + ", AM 9:52 " + rates[r] + " BPM: drawn "
                    + e[0] + ".." + e[1] + ", " + (twice / 2.0).format("%+.1f") + " px from cx " + f.cx;
                logger.debug(what);
                if (twice.abs() > 2) {
                    off += what + "; ";
                }
            }
        }
        return off;
    }

    // A buffered bitmap's Dc, for the fonts' measures; null when none can be made.
    static function measuringDc() as Graphics.Dc? {
        var buffer = Graphics.createBufferedBitmap({ :width => 16, :height => 16 }).get();
        return (buffer == null) ? null : (buffer as Graphics.BufferedBitmap).getDc();
    }

    (:test)
    static function theStoreLineIsDrawnCentred(logger as Test.Logger) as Boolean {
        var dc = measuringDc();
        if (dc == null) {
            Test.assertMessage(false, "no buffered bitmap for the fonts' measures");
            return false;
        }
        var timeFont = WatchUi.loadResource(Rez.Fonts.Time) as Graphics.FontType;
        var figureFont = WatchUi.loadResource(Rez.Fonts.Figures) as Graphics.FontType;
        var labelFont = WatchUi.loadResource(Rez.Fonts.Labels) as Graphics.FontType;
        var off = offCentre(dc, System.getDeviceSettings().screenWidth, "store", Layout.TIME_SIZE,
            Layout.cap(Graphics.getFontAscent(timeFont)), timeFont, figureFont, labelFont, logger);
        Test.assertEqualMessage(off, "", "off centre: " + off);
        return true;
    }

}
