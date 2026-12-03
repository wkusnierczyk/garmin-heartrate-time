using Toybox.Graphics;
using Toybox.System;
using Toybox.Test;
using Toybox.WatchUi;

import Toybox.Lang;


// The line as the face draws it, with the real fonts (#43): the operations Face.drawOps draws
// (LineLayout.awake, lowPower and date), each measured in the font the face draws it in
// (Face.fontFor of its role, loaded from Face.fontIds) and placed by its own x and
// justification. So a label drawn with another justification, font or x fails here, and so
// does a line that is not centred.
//
// What is checked, in both layouts of the screen the suite runs on, for a missing, a two- and
// a three-digit heart rate, a one- and a two-digit hour, in 12 and in 24 hours: the line (the
// time's cells, the heart, the heart rate's cells) is centred on cx within a pixel; every
// glyph stands inside its cell; AM/PM ends at the minutes' right edge, BPM at the heart rate's
// and the date at the minutes'; AM/PM and BPM are drawn at half the line's em, on their own
// baseline, wholly under the line's; the date is drawn in the date's font above the digits.
// Always-on: the time centred alone, AM/PM ending at the minutes.
(:test)
class LineDrawnTest {

    // A buffered bitmap's Dc, for the fonts' measures; null when none can be made.
    static function measuringDc() as Graphics.Dc? {
        var buffer = Graphics.createBufferedBitmap({ :width => 16, :height => 16 }).get();
        return (buffer == null) ? null : (buffer as Graphics.BufferedBitmap).getDc();
    }

    static function loadFonts() as Array<Graphics.FontType> {
        var ids = Face.fontIds();
        var fonts = [] as Array<Graphics.FontType>;
        for (var i = 0; i < ids.size(); i++) {
            fonts.add(WatchUi.loadResource(ids[i]) as Graphics.FontType);
        }
        return fonts;
    }

    // An operation's left and right edges as drawn: a text by its justification and its
    // width in its font, a text in cells by its cells (after checking that each glyph stands
    // inside its cell), the heart by its polygon.
    static function edges(
        dc as Graphics.Dc, op as LineLayout.Op, fonts as Array<Graphics.FontType>, w as LineLayout.Widths,
        problems as Array<String>
    ) as [Number, Number] {
        if (op.kind == LineLayout.HEART) {
            var pts = Heart.outline(op.x.toFloat(), op.base - Heart.rise(w.heartUnit), w.heartUnit);
            var lo = op.x;
            var hi = op.x;
            for (var i = 0; i < pts.size(); i++) {
                var x = (pts[i][0] as Float).toNumber();
                lo = (x < lo) ? x : lo;
                hi = (x > hi) ? x : hi;
            }
            return [lo, hi];
        }
        var font = fonts[Face.fontFor(op.role)];
        if (op.kind == LineLayout.CELLS) {
            var time = op.role == LineLayout.TIME;
            var cell = time ? w.timeCell : w.figureCell;
            var other = time ? w.timeColon : w.figureDash;
            var chars = op.text.toCharArray();
            var centres = LineLayout.centres(op.text, op.x, cell, other);
            var right = op.x + LineLayout.textWidth(op.text, cell, other);
            for (var i = 0; i < chars.size(); i++) {
                var gw = dc.getTextWidthInPixels(chars[i].toString(), font);
                var own = LineLayout.isDigit(chars[i]) ? cell : other;
                if (gw > own || centres[i] - gw / 2 < op.x || centres[i] - gw / 2 + gw > right) {
                    problems.add("'" + chars[i] + "' of " + op.text + " outside its cell");
                }
            }
            return [op.x, right];
        }
        var width = dc.getTextWidthInPixels(op.text, font);
        var left = (op.justify == Graphics.TEXT_JUSTIFY_RIGHT) ? op.x - width
            : (op.justify == Graphics.TEXT_JUSTIFY_CENTER) ? op.x - width / 2 : op.x;
        return [left, left + width];
    }

    static function find(ops as Array<LineLayout.Op>, role as Number) as LineLayout.Op? {
        return LineLayoutTest.find(ops, role);
    }

    // The checks of one state; what fails is added to problems.
    static function check(
        dc as Graphics.Dc, f as Layout.Frame, fonts as Array<Graphics.FontType>, w as LineLayout.Widths,
        time as String, meridiem as String?, rate as String, problems as Array<String>, logger as Test.Logger
    ) as Void {
        var what = (f.gauge ? "gauge" : "centre") + " " + time + (meridiem != null ? " " + meridiem : "") + " " + rate;
        var ops = LineLayout.awake(f.cx, f.lineBase, f.lineLabelBase, time, meridiem, rate, w);
        ops.add(LineLayout.date(f.cx, f.dateBase, "WED 28 SEP", time, rate, w));
        var t = find(ops, LineLayout.TIME);
        var h = find(ops, LineLayout.HEART_RATE);
        var r = find(ops, LineLayout.RATE);
        var b = find(ops, LineLayout.BPM);
        var d = find(ops, LineLayout.DATE);
        var m = find(ops, LineLayout.MERIDIEM);
        if (t == null || h == null || r == null || b == null || d == null || (meridiem != null) != (m != null)) {
            problems.add(what + ": the parts drawn");
            return;
        }
        var te = edges(dc, t, fonts, w, problems);
        var he = edges(dc, h, fonts, w, problems);
        var re = edges(dc, r, fonts, w, problems);
        var be = edges(dc, b, fonts, w, problems);
        var de = edges(dc, d, fonts, w, problems);
        var lo = te[0];
        var hi = (re[1] > he[1]) ? re[1] : he[1];
        lo = (he[0] < lo) ? he[0] : lo;
        logger.debug(what + ": line " + lo + ".." + hi + " about cx " + f.cx + ", BPM " + be[0] + ".." + be[1]
            + ", date " + de[0] + ".." + de[1]);
        if ((lo + hi - 2 * f.cx).abs() > 2) {
            problems.add(what + ": the line " + lo + ".." + hi + " is not centred on " + f.cx);
        }
        if (be[1] != re[1] || b.base != f.lineLabelBase) {
            problems.add(what + ": BPM ends at " + be[1] + " on " + b.base + ", not at the rate's " + re[1]);
        }
        if (de[1] != te[1] || d.base != f.dateBase) {
            problems.add(what + ": the date ends at " + de[1] + ", not at the minutes' " + te[1]);
        }
        if (m != null) {
            var ae = edges(dc, m, fonts, w, problems);
            if (ae[1] != te[1] || m.base != f.lineLabelBase || ae[0] < te[0]) {
                problems.add(what + ": AM/PM " + ae[0] + ".." + ae[1] + " does not end at the minutes' " + te[1]);
            }
        }
        if (r.base != f.lineBase || t.base != f.lineBase || h.base != f.lineBase) {
            problems.add(what + ": the line's baseline");
        }
    }

    // The fonts the roles are drawn in: the line's labels at half its em, wholly under its
    // baseline; the date in the date's font, above the digits' top.
    (:test)
    static function eachPartHasItsFont(logger as Test.Logger) as Boolean {
        var fonts = loadFonts();
        var em = Layout.em(Graphics.getFontAscent(fonts[Face.fontFor(LineLayout.TIME)]));
        var settings = System.getDeviceSettings();
        var s = Geometry.side(settings.screenWidth, settings.screenHeight);
        Test.assertEqualMessage(em, Geometry.len(Layout.TIME_SIZE, s), "the time at the design's size here");
        Test.assertEqualMessage(Layout.em(Graphics.getFontAscent(fonts[Face.fontFor(LineLayout.RATE)])), em,
            "the heart rate as large");
        var labels = [LineLayout.MERIDIEM, LineLayout.BPM] as Array<Number>;
        for (var layout = Layout.CENTRE; layout <= Layout.GAUGE; layout++) {
            var f = Layout.frame(settings.screenWidth, settings.screenHeight, layout, true);
            for (var i = 0; i < labels.size(); i++) {
                var lem = Layout.em(Graphics.getFontAscent(fonts[Face.fontFor(labels[i])]));
                Test.assertMessage((2 * lem - em).abs() <= 1, "AM/PM and BPM at half the line's em");
                Test.assertMessage(f.lineLabelBase - Layout.cap(lem) > f.lineBase, "and under the line");
            }
            var date = fonts[Face.fontFor(LineLayout.DATE)];
            Test.assertEqualMessage(Graphics.getFontAscent(date), f.dateSize, "the date in Barlow Condensed, its ascent its size");
            Test.assertMessage(f.dateBase < f.lineBase - Layout.cap(em), "the date above the digits");
        }
        return true;
    }

    (:test)
    static function theLineIsDrawnCentredAndItsLabelsAligned(logger as Test.Logger) as Boolean {
        var dc = measuringDc();
        if (dc == null) {
            Test.assertMessage(false, "no buffered bitmap for the fonts' measures");
            return false;
        }
        var fonts = loadFonts();
        var w = Face.measure(dc, fonts[0], fonts[1], fonts[2]);
        var settings = System.getDeviceSettings();
        var times = ["9:52", "10:08", "12:59", "09:52", "20:08"] as Array<String>;
        var meridiems = ["AM", "PM", "PM", null, null] as Array<String?>;
        var rates = ["--", "72", "128"] as Array<String>;
        var problems = [] as Array<String>;
        for (var layout = Layout.CENTRE; layout <= Layout.GAUGE; layout++) {
            var f = Layout.frame(settings.screenWidth, settings.screenHeight, layout, true);
            for (var t = 0; t < times.size(); t++) {
                for (var r = 0; r < rates.size(); r++) {
                    check(dc, f, fonts, w, times[t], meridiems[t], rates[r], problems, logger);
                }
            }
        }
        Test.assertEqualMessage(problems.size(), 0, problems.toString());
        return true;
    }

    (:test)
    static function inAlwaysOnTheTimeIsCentredAndAmOrPmAligned(logger as Test.Logger) as Boolean {
        var dc = measuringDc();
        if (dc == null) {
            Test.assertMessage(false, "no buffered bitmap for the fonts' measures");
            return false;
        }
        var fonts = loadFonts();
        var w = Face.measure(dc, fonts[0], fonts[1], fonts[2]);
        var settings = System.getDeviceSettings();
        var times = ["9:52", "10:08", "09:52", "20:08"] as Array<String>;
        var meridiems = ["AM", "PM", null, null] as Array<String?>;
        var problems = [] as Array<String>;
        for (var layout = Layout.CENTRE; layout <= Layout.GAUGE; layout++) {
            var f = Layout.frame(settings.screenWidth, settings.screenHeight, layout, true);
            for (var i = 0; i < times.size(); i++) {
                var ops = LineLayout.lowPower(f.cx, f.lineBase, f.lineLabelBase, times[i], meridiems[i], w);
                var t = find(ops, LineLayout.TIME);
                var m = find(ops, LineLayout.MERIDIEM);
                if (t == null || ops.size() != ((meridiems[i] != null) ? 2 : 1)) {
                    problems.add(times[i] + ": the parts drawn");
                    continue;
                }
                var te = edges(dc, t, fonts, w, problems);
                if ((te[0] + te[1] - 2 * f.cx).abs() > 2) {
                    problems.add(times[i] + ": the time " + te[0] + ".." + te[1] + " not centred on " + f.cx);
                }
                if (m != null) {
                    var ae = edges(dc, m, fonts, w, problems);
                    if (ae[1] != te[1] || m.base != f.lineLabelBase) {
                        problems.add(times[i] + ": AM/PM ends at " + ae[1] + ", not at the minutes' " + te[1]);
                    }
                    var box = LineLayout.extent(ops, w);
                    if (box[0] > ae[0] || box[1] < ae[1] || box[0] > te[0] || box[1] < te[1]) {
                        problems.add(times[i] + ": the mask's box " + box[0] + ".." + box[1] + " misses a part");
                    }
                }
            }
        }
        Test.assertEqualMessage(problems.size(), 0, problems.toString());
        return true;
    }

}
