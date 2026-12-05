using Toybox.Graphics;
using Toybox.Math;
using Toybox.System;
using Toybox.Test;
using Toybox.WatchUi;

import Toybox.Lang;


// The gauge's bottom line (owner, 2026-12-04, #75; DESIGN.md §8.2): one line, the interval, a
// heart and the scale's bounds, centred on cx. BottomLine's arithmetic against the design's figures
// at 416; then TimelineDraw's gauge through a recording face (HeartColourFace, a RecordingFace of
// LineDrawnTest that keeps the heart's colour too), on the screen the suite runs on, for every
// period, the short and the long names, and scales of two and three digits: the interval's one or
// two texts and the bounds in the BottomLine font on the frame's bottomBase, white, in order, the
// short name's number and unit 0.08 em apart, the heart dim between them, standing on the
// baseline, the whole centred on cx within a pixel. The texts' widths are measured in the font they
// were drawn in. Last, the widest line the settings can draw fits the screen and stays clear of
// the gauge's ends; its figures are logged (tools/check-font-config.py works the same out from
// every screen family's bitmaps).
(:test)
class BottomLineTest {

    static const NOW = 29936802;   // Wed 2 Dec 2026, 10:42 UTC
    static const MIDNIGHT = 29936802 - 642;

    // The design's names, spelt out.
    static const SHORT = [["1", "h"], ["1", "d"], ["24", "h"], ["1", "w"]] as Array<Array<String> >;
    static const LONG = ["1 hour", "1 day", "24 hours", "1 week"] as Array<String>;

    // At 416, 28 px: the unit 2 px from its number (0.08 em), 15 px to the heart (0.55 em), the
    // heart's box 16 px (1.64 x 9.8, its unit half of 0.70 em) and 6 px from it to the bounds
    // (0.22 em); the heart's centre 9.8 px above the baseline.
    (:test)
    static function thePartsStandAtTheDesignsGaps(logger as Test.Logger) as Boolean {
        // "24", 34 px, and "h", 15 px; the bounds 50 px: 34 + 2 + 15 + 15 + 16 + 6 + 50 = 138, from
        // 208 - 69.
        var p = BottomLine.place(208, 370, 28, [34, 15] as Array<Number>, 50);
        Test.assertMessage(p.textX.size() == 2 && p.textX[0] == 139 && p.textX[1] == 175,
            "the number at 139, the unit 2 px after it at 175");
        Test.assertEqualMessage(p.heartX, 139 + 51 + 15 + 8, "the heart's centre, in its 16 px box");
        Test.assertEqualMessage(p.boundsX, 139 + 51 + 15 + 16 + 6, "the bounds");
        Test.assertMessage(p.left == 139 && p.right == 277, "the line from 139 to 277");
        Test.assertMessage((p.heartUnit - 9.8).abs() < 0.001 && (p.heartY - 360.2).abs() < 0.001,
            "the heart's unit 9.8 and its centre at 360.2");
        // A long name, one text: no gap of its own.
        p = BottomLine.place(208, 370, 28, [60] as Array<Number>, 50);
        Test.assertMessage(p.textX.size() == 1 && p.textX[0] == 208 - 147 / 2, "one text, the line 147 px");
        Test.assertEqual(p.boundsX, p.textX[0] + 60 + 15 + 16 + 6);
        return true;
    }

    (:test)
    static function theNamesAndTheBounds(logger as Test.Logger) as Boolean {
        for (var period = Period.HOUR; period <= Period.WEEK; period++) {
            var s = BottomLine.interval(period, false);
            Test.assertMessage(s.size() == 2 && s[0].equals(SHORT[period][0]) && s[1].equals(SHORT[period][1]),
                "the short name of period " + period);
            var l = BottomLine.interval(period, true);
            Test.assertMessage(l.size() == 1 && l[0].equals(LONG[period]), "the long name of period " + period);
        }
        Test.assertEqual(BottomLine.bounds(40, 160), "40–160");
        Test.assertEqual(BottomLine.bounds(100, 250), "100–250");
        var dash = BottomLine.DASH.toCharArray();
        Test.assertMessage(dash.size() == 1 && dash[0].toNumber() == 0x2013, "the dash is U+2013, the en dash");
        // The font holds it: at 416 its bitmap's advance, 13 px, where a glyph the font lacks would
        // be measured at a fallback width.
        var dc = LineDrawnTest.measuringDc();
        if (dc != null && frame().s == 416) {
            var font = WatchUi.loadResource(Rez.Fonts.BottomLine) as Graphics.FontType;
            Test.assertEqualMessage(dc.getTextWidthInPixels(BottomLine.DASH, font), 13, "the en dash's advance at 28 px");
        }
        return true;
    }

    // The long names need a screen of 280 px or more (owner, 2026-12-04, #42): below it the short
    // names are drawn whatever the setting says; from it the setting is honoured. By the rule,
    // then through the gauge's drawing on a 260 and a 280 px frame (the suite's own fonts: the
    // texts drawn are what is checked, not where).
    (:test)
    static function theLongNamesNeedA280Screen(logger as Test.Logger) as Boolean {
        Test.assertEqualMessage(BottomLine.LONG_MIN, 280, "the long names from 280 px");
        Test.assertMessage(!BottomLine.drawsLong(true, 260), "260 px: the long setting draws the short names");
        Test.assertMessage(BottomLine.drawsLong(true, 280), "280 px: the long setting is honoured");
        Test.assertMessage(BottomLine.drawsLong(true, 320), "the 320x360 rectangle: honoured");
        Test.assertMessage(!BottomLine.drawsLong(false, 416), "the short setting is short everywhere");
        var dc = LineDrawnTest.measuringDc();
        if (dc == null) {
            return false;
        }
        var axis = WatchUi.loadResource(Rez.Fonts.Axis) as Graphics.FontType;
        var bottom = WatchUi.loadResource(Rez.Fonts.BottomLine) as Graphics.FontType;
        var face = new HeartColourFace();
        var sides = [260, 280] as Array<Number>;
        for (var i = 0; i < sides.size(); i++) {
            var f = Layout.frame(sides[i], sides[i], Layout.GAUGE, true);
            draw(dc, f, face, axis, bottom, Period.LAST_24H, true, 100, 240);
            var texts = face.texts;
            if (sides[i] < 280) {
                Test.assertMessage(texts.size() == 3 && texts[0].text.equals("24") && texts[1].text.equals("h"),
                    "260 px, long names set: 24h drawn, short");
            } else {
                Test.assertMessage(texts.size() == 2 && texts[0].text.equals("24 hours"),
                    "280 px, long names set: 24 hours drawn");
            }
        }
        return true;
    }

    static function frame() as Layout.Frame {
        var settings = System.getDeviceSettings();
        return Layout.frame(settings.screenWidth, settings.screenHeight, Layout.GAUGE, true);
    }

    // The gauge for a period, with the names, over a scale lo to hi, drawn into dc through face.
    static function draw(dc as Graphics.Dc, f as Layout.Frame, face as HeartColourFace, axis as Graphics.FontType,
                         bottom as Graphics.FontType, period as Number, long as Boolean, lo as Number, hi as Number) as Void {
        var w = Period.window(period, NOW, MIDNIGHT, MIDNIGHT + 1440);
        var b = new PlotBuilder(w);
        b.add(NOW, lo + 1);
        b.add(NOW - 1, hi - 1);
        var p = new TimelineDraw(f, w);
        p.data = b.finish();
        p.font = axis;
        p.bottomFont = bottom;
        p.longNames = long;
        p.sink = face;
        face.reset();
        p.drawGauge(dc);
    }

    (:test)
    static function theLineIsDrawnAsDesigned(logger as Test.Logger) as Boolean {
        var dc = LineDrawnTest.measuringDc();
        if (dc == null) {
            return false;
        }
        var f = frame();
        var axis = WatchUi.loadResource(Rez.Fonts.Axis) as Graphics.FontType;
        var bottom = WatchUi.loadResource(Rez.Fonts.BottomLine) as Graphics.FontType;
        var ascent = Graphics.getFontAscent(bottom);
        var em = Layout.em(ascent);
        var face = new HeartColourFace();
        var scales = [[40, 160], [100, 250], [60, 100]] as Array<Array<Number> >;
        var problems = [] as Array<String>;
        for (var period = Period.HOUR; period <= Period.WEEK; period++) {
            for (var long = 0; long < 2; long++) {
                for (var c = 0; c < scales.size(); c++) {
                    var lo = scales[c][0];
                    var hi = scales[c][1];
                    draw(dc, f, face, axis, bottom, period, long == 1, lo, hi);
                    // The long names only from 280 px (#42): below, the short ones whatever the setting.
                    var want = (long == 1 && f.s >= 280) ? [LONG[period]] as Array<String> : SHORT[period];
                    var what = want[0] + ", " + lo + " to " + hi;
                    check(dc, f, face, bottom, ascent, em, want, lo.format("%d") + "–" + hi.format("%d"), what, problems);
                }
            }
        }
        for (var i = 0; i < problems.size(); i++) {
            logger.error(problems[i]);
        }
        Test.assertMessage(problems.size() == 0, problems.size() + " problems in the gauge's bottom line");
        return true;
    }

    // One drawing of the line: what is wrong is added to problems.
    static function check(
        dc as Graphics.Dc, f as Layout.Frame, face as HeartColourFace, font as Graphics.FontType, ascent as Number,
        em as Number, interval as Array<String>, bounds as String, what as String, problems as Array<String>
    ) as Void {
        var texts = face.texts;
        var n = interval.size();
        if (texts.size() != n + 1 || face.hearts.size() != 1) {
            problems.add(what + ": " + texts.size() + " texts and " + face.hearts.size() + " hearts, not " + (n + 1) + " and 1");
            return;
        }
        var want = [] as Array<String>;
        want.addAll(interval);
        want.add(bounds);
        for (var i = 0; i < texts.size(); i++) {
            var t = texts[i];
            if (!t.text.equals(want[i]) || t.font != font || t.top + ascent != f.bottomBase
                    || t.justify != Graphics.TEXT_JUSTIFY_LEFT || t.colour != Colours.WHITE) {
                problems.add(what + ": '" + t.text + "' is not '" + want[i] + "', left-aligned, white, in the bottom line's "
                    + "font on " + f.bottomBase);
            }
        }
        // The short name's number and unit 0.08 em apart.
        var nameRight = texts[0].x + dc.getTextWidthInPixels(texts[0].text, font);
        if (n == 2) {
            if (texts[1].x != nameRight + Math.round(0.08 * em).toNumber()) {
                problems.add(what + ": the unit at " + texts[1].x + ", not 0.08 em after the number's end, " + nameRight);
            }
            nameRight = texts[1].x + dc.getTextWidthInPixels(texts[1].text, font);
        }
        // The heart dim, between the interval and the bounds, its tip near the baseline and its
        // top under the line's em.
        var heart = face.hearts[0];
        var x0 = 9999.0;
        var x1 = -9999.0;
        var y0 = 9999.0;
        var y1 = -9999.0;
        for (var i = 0; i < heart.size(); i++) {
            var pt = heart[i] as Array<Numeric>;
            var px = pt[0].toFloat();
            var py = pt[1].toFloat();
            x0 = (px < x0) ? px : x0;
            x1 = (px > x1) ? px : x1;
            y0 = (py < y0) ? py : y0;
            y1 = (py > y1) ? py : y1;
        }
        var boundsX = texts[n].x;
        if (face.heartColours[0] != Colours.dim(false)) {
            problems.add(what + ": the heart is " + face.heartColours[0].format("%06X") + ", not the dim grey");
        }
        if (x0 < nameRight + 0.4 * em || x1 > boundsX - 0.1 * em || y1 > f.bottomBase || y1 < f.bottomBase - 0.15 * em
                || y0 < f.bottomBase - 0.8 * em) {
            problems.add(what + ": the heart from " + x0 + "," + y0 + " to " + x1 + "," + y1 + " is not between "
                + nameRight + " and " + boundsX + " on " + f.bottomBase);
        }
        // Centred on cx within a pixel.
        var right = boundsX + dc.getTextWidthInPixels(bounds, font);
        if ((texts[0].x + right - 2 * f.cx).abs() > 1) {
            problems.add(what + ": the line " + texts[0].x + " to " + right + " is not centred on " + f.cx);
        }
    }

    // The widest line the settings can draw, for each period's short and long name with the
    // widest bounds of three digits (lo from 100 to 220 and hi up to 260, the highest scale a
    // heart rate under 255 gives): its ends, which are digits (the interval's number, the bounds'
    // last digit), from the digits' cap height to the baseline, inside the round screen (or the
    // rectangle); and its box, from the em's 0.75 above the baseline (the ascenders of h, d, k)
    // to its descent below (the y of day), a pixel clear of the gauge's ends, its bars and base arc
    // at 45 and 135 degrees, from GR - GD to GR. Logged: the widest line's width, its room to the
    // screen's edge and to the gauge's ends. tools/check-font-config.py measures every glyph's ink
    // the same way on every screen family.
    (:test)
    static function theWidestLineFits(logger as Test.Logger) as Boolean {
        var dc = LineDrawnTest.measuringDc();
        if (dc == null) {
            return false;
        }
        var f = frame();
        var font = WatchUi.loadResource(Rez.Fonts.BottomLine) as Graphics.FontType;
        var em = Layout.em(Graphics.getFontAscent(font));
        var widest = "";
        var widestW = 0;
        for (var lo = 100; lo <= 220; lo += 10) {
            for (var hi = lo + 40; hi <= 260; hi += 10) {
                var b = BottomLine.bounds(lo, hi);
                var bw = dc.getTextWidthInPixels(b, font);
                if (bw > widestW) {
                    widestW = bw;
                    widest = b;
                }
            }
        }
        var round = System.getDeviceSettings().screenShape == System.SCREEN_SHAPE_ROUND;
        var base = f.bottomBase;
        var cap = base - Layout.cap(em);
        var top = base - Math.round(0.75 * em).toNumber();
        var foot = base + Layout.descent(em);
        var problems = [] as Array<String>;
        for (var period = Period.HOUR; period <= Period.WEEK; period++) {
            for (var long = 0; long < 2; long++) {
                // As the face draws it: the long names only from 280 px (#42).
                var texts = BottomLine.interval(period, long == 1 && f.s >= 280);
                var widths = [] as Array<Number>;
                for (var i = 0; i < texts.size(); i++) {
                    widths.add(dc.getTextWidthInPixels(texts[i], font));
                }
                var p = BottomLine.place(f.cx, base, em, widths, widestW);
                var room = 0.0;
                if (round) {
                    var far = 0.0;
                    var xs = [p.left, p.right] as Array<Number>;
                    var ys = [cap, base] as Array<Number>;
                    for (var i = 0; i < 2; i++) {
                        for (var j = 0; j < 2; j++) {
                            var dx = xs[i] - f.cx;
                            var dy = ys[j] - f.cy;
                            var d = Math.sqrt(dx * dx + dy * dy);
                            far = (d > far) ? d : far;
                        }
                    }
                    room = f.s / 2.0 - far;
                } else {
                    var side = (p.left < f.width - p.right) ? p.left : f.width - p.right;
                    room = side.toFloat();
                }
                var clear = gaugeClearance(f, p.left, top, p.right, foot);
                var what = texts[0] + (texts.size() > 1 ? texts[1] : "") + " " + widest;
                logger.debug(what + ": " + (p.right - p.left) + " px wide (" + p.left + " to " + p.right + "), "
                    + room.format("%.1f") + " px to the screen's edge, " + clear.format("%.1f") + " px clear of the gauge's ends");
                if (room < 0 || clear < 1) {
                    problems.add(what + " does not fit: " + room.format("%.1f") + " px to the edge, " + clear.format("%.1f")
                        + " to the gauge");
                }
            }
        }
        for (var i = 0; i < problems.size(); i++) {
            logger.error(problems[i]);
        }
        Test.assertMessage(problems.size() == 0, problems.size() + " lines that do not fit");
        return true;
    }

    // The least distance from the gauge's two ends, the rays at 45 and 135 degrees from GR - GD
    // to GR, to a box.
    static function gaugeClearance(f as Layout.Frame, x0 as Number, y0 as Number, x1 as Number, y1 as Number) as Float {
        var best = 9999.0;
        var angles = [Math.PI / 4, 3 * Math.PI / 4] as Array<Float>;
        for (var a = 0; a < 2; a++) {
            for (var i = 0; i <= 50; i++) {
                var r = (f.gaugeR - f.gaugeD) + f.gaugeD * i / 50.0;
                var px = f.cx + r * Math.cos(angles[a]);
                var py = f.cy + r * Math.sin(angles[a]);
                var dx = (px < x0) ? x0 - px : ((px > x1) ? px - x1 : 0.0);
                var dy = (py < y0) ? y0 - py : ((py > y1) ? py - y1 : 0.0);
                var d = Math.sqrt(dx * dx + dy * dy).toFloat();
                best = (d < best) ? d : best;
            }
        }
        return best;
    }

}


// A recording face that keeps each heart's colour, the last set through colourAt.
(:test)
class HeartColourFace extends RecordingFace {

    var heartColours as Array<Number> = [] as Array<Number>;
    private var _last as Number = -1;

    function initialize() {
        RecordingFace.initialize();
    }

    function reset() as Void {
        RecordingFace.reset();
        heartColours = [] as Array<Number>;
    }

    function colourAt(dc as Graphics.Dc, colour as Number) as Void {
        _last = colour;
        RecordingFace.colourAt(dc, colour);
    }

    function fillPolygonAt(dc as Graphics.Dc, points as Array<Graphics.Point2D>) as Void {
        heartColours.add(_last);
        RecordingFace.fillPolygonAt(dc, points);
    }
}
