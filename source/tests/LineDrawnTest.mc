using Toybox.Graphics;
using Toybox.System;
using Toybox.Test;
using Toybox.WatchUi;

import Toybox.Lang;


// One text the face drew: where, in which font, with which justification.
(:test)
class DrawnText {
    var x as Number;
    var top as Number;
    var font as Graphics.FontType;
    var text as String;
    var justify as Number;
    // The colour last set through the face's colourAt, -1 for none (#16's bottom lines).
    var colour as Number = -1;

    function initialize(x as Number, top as Number, font as Graphics.FontType, text as String, justify as Number) {
        self.x = x;
        self.top = top;
        self.font = font;
        self.text = text;
        self.justify = justify;
    }
}


// One rectangle the face filled (the distribution's, #17), in the colour last set through
// colourAt.
(:test)
class DrawnRect {
    var x as Number;
    var y as Number;
    var w as Number;
    var h as Number;
    var colour as Number;

    function initialize(x as Number, y as Number, w as Number, h as Number, colour as Number) {
        self.x = x;
        self.y = y;
        self.w = w;
        self.h = h;
        self.colour = colour;
    }
}


// The face with its drawing calls recorded instead of drawn: everything else, drawOps,
// place, drawCells and drawHeart, is the face's own.
(:test)
class RecordingFace extends Face {

    var texts as Array<DrawnText> = [] as Array<DrawnText>;
    var rects as Array<DrawnRect> = [] as Array<DrawnRect>;
    var hearts as Array<Array<Graphics.Point2D> > = [] as Array<Array<Graphics.Point2D> >;
    private var _colour as Number = -1;

    function initialize() {
        Face.initialize();
    }

    function reset() as Void {
        texts = [] as Array<DrawnText>;
        rects = [] as Array<DrawnRect>;
        hearts = [] as Array<Array<Graphics.Point2D> >;
    }

    function drawTextAt(dc as Graphics.Dc, x as Number, top as Number, font as Graphics.FontType, text as String,
        justify as Number) as Void {
        var t = new DrawnText(x, top, font, text, justify);
        t.colour = _colour;
        texts.add(t);
    }

    function colourAt(dc as Graphics.Dc, colour as Number) as Void {
        _colour = colour;
    }

    function fillRectangleAt(dc as Graphics.Dc, x as Number, y as Number, w as Number, h as Number) as Void {
        rects.add(new DrawnRect(x, y, w, h, _colour));
    }

    function fillPolygonAt(dc as Graphics.Dc, points as Array<Graphics.Point2D>) as Void {
        hearts.add(points);
    }
}


// The line as the face draws it, with the real fonts (#43): LineLayout's operations for a
// state go through the face's own Face.drawOps (and so Face.place, drawCells and drawHeart),
// and what it draws is recorded at its two drawing calls (RecordingFace). Each recorded text is
// measured in the very font object it was drawn in and placed by the x, top and justification
// it was drawn with. The fonts are checked against what each part must be drawn in (Face.fontIds'
// order: the time's, the figures', the line labels', the date's), not against Face.fontFor, so a
// change of justification, font or x anywhere in the drawing path fails here.
//
// What is checked, in both layouts of the screen the suite runs on, for a missing, a two- and
// a three-digit heart rate, a one- and a two-digit hour, in 12 and in 24 hours: the line (the
// time's cells, the heart, the heart rate's cells) is centred on cx within a pixel; every
// glyph is drawn centred and inside its cell, on the line's baseline; AM/PM ends at the
// minutes' right edge, BPM at the heart rate's and the date at the minutes', on their own
// baselines; AM/PM and BPM are in the line labels' font, the date in the date's. Always-on: the
// time centred alone, AM/PM ending at the minutes, and everything drawn inside the mask's box.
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

    // The font each part must be drawn in, in Face.fontIds' order (DESIGN.md §6.7).
    static function expectedFont(role as Number) as Number {
        if (role == LineLayout.RATE) {
            return 1;
        }
        if (role == LineLayout.MERIDIEM || role == LineLayout.BPM) {
            return 2;
        }
        return (role == LineLayout.DATE) ? 3 : 0;
    }

    // Draws one operation through the face and returns its left and right edges as drawn, and
    // adds what is wrong with it to problems: a text by its recorded justification and its
    // width in its recorded font; a text in cells by the cells round its recorded characters
    // (after checking that each is centred inside its cell); the heart by its polygon.
    static function drawn(
        dc as Graphics.Dc, face as RecordingFace, op as LineLayout.Op, base as Number,
        fonts as Array<Graphics.FontType>, w as LineLayout.Widths, lowPower as Boolean, what as String,
        problems as Array<String>
    ) as [Number, Number] {
        face.reset();
        face.drawOps(dc, [op] as Array<LineLayout.Op>, w, fonts, 72, lowPower);
        var name = what + " role " + op.role;
        if (op.kind == LineLayout.HEART) {
            if (face.hearts.size() != 1 || face.texts.size() != 0) {
                problems.add(name + ": the heart is not one polygon");
                return [0, 0];
            }
            var pts = face.hearts[0];
            var lo = 99999;
            var hi = -99999;
            for (var i = 0; i < pts.size(); i++) {
                var x = (pts[i][0] as Float).toNumber();
                lo = (x < lo) ? x : lo;
                hi = (x > hi) ? x : hi;
            }
            return [lo, hi];
        }
        var calls = face.texts;
        var want = fonts[expectedFont(op.role)];
        if (calls.size() == 0 || face.hearts.size() != 0) {
            problems.add(name + ": nothing drawn");
            return [0, 0];
        }
        for (var i = 0; i < calls.size(); i++) {
            if (calls[i].font != want) {
                problems.add(name + ": '" + calls[i].text + "' drawn in another font");
            }
            if (calls[i].top + Graphics.getFontAscent(calls[i].font) != base) {
                problems.add(name + ": '" + calls[i].text + "' off its baseline " + base);
            }
        }
        if (op.kind == LineLayout.CELLS) {
            var time = op.role == LineLayout.TIME;
            var cell = time ? w.timeCell : w.figureCell;
            var other = time ? w.timeColon : w.figureDash;
            var chars = op.text.toCharArray();
            if (calls.size() != chars.size()) {
                problems.add(name + ": " + calls.size() + " characters drawn for " + op.text);
                return [0, 0];
            }
            var left = 0;
            var right = 0;
            for (var i = 0; i < chars.size(); i++) {
                var c = calls[i];
                var own = LineLayout.isDigit(chars[i]) ? cell : other;
                // The cell round this character, from where it was drawn.
                var a = c.x - own / 2;
                if (i == 0) {
                    left = a;
                } else if (a != right) {
                    problems.add(name + ": '" + c.text + "' does not follow the cell before it");
                }
                right = a + own;
                var gw = dc.getTextWidthInPixels(c.text, c.font);
                if (!c.text.equals(chars[i].toString()) || c.justify != Graphics.TEXT_JUSTIFY_CENTER
                    || gw > own || c.x - gw / 2 < a || c.x - gw / 2 + gw > right) {
                    problems.add(name + ": '" + c.text + "' not centred inside its cell");
                }
            }
            return [left, right];
        }
        if (calls.size() != 1 || !calls[0].text.equals(op.text)) {
            problems.add(name + ": not drawn as one text");
        }
        var c = calls[0];
        var width = dc.getTextWidthInPixels(c.text, c.font);
        var l = (c.justify == Graphics.TEXT_JUSTIFY_RIGHT) ? c.x - width
            : (c.justify == Graphics.TEXT_JUSTIFY_CENTER) ? c.x - width / 2 : c.x;
        return [l, l + width];
    }

    static function find(ops as Array<LineLayout.Op>, role as Number) as LineLayout.Op? {
        return LineLayoutTest.find(ops, role);
    }

    // The checks of one awake state; what fails is added to problems.
    static function check(
        dc as Graphics.Dc, face as RecordingFace, f as Layout.Frame, fonts as Array<Graphics.FontType>,
        w as LineLayout.Widths, time as String, meridiem as String?, rate as String, problems as Array<String>,
        logger as Test.Logger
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
            problems.add(what + ": the parts");
            return;
        }
        var te = drawn(dc, face, t, f.lineBase, fonts, w, false, what, problems);
        var he = drawn(dc, face, h, f.lineBase, fonts, w, false, what, problems);
        var re = drawn(dc, face, r, f.lineBase, fonts, w, false, what, problems);
        var be = drawn(dc, face, b, f.lineLabelBase, fonts, w, false, what, problems);
        var de = drawn(dc, face, d, f.dateBase, fonts, w, false, what, problems);
        var lo = (he[0] < te[0]) ? he[0] : te[0];
        var hi = (re[1] > he[1]) ? re[1] : he[1];
        logger.debug(what + ": line " + lo + ".." + hi + " about cx " + f.cx + ", BPM " + be[0] + ".." + be[1]
            + ", date " + de[0] + ".." + de[1]);
        if ((lo + hi - 2 * f.cx).abs() > 2) {
            problems.add(what + ": the line " + lo + ".." + hi + " is not centred on " + f.cx);
        }
        if (be[1] != re[1]) {
            problems.add(what + ": BPM ends at " + be[1] + ", not at the rate's " + re[1]);
        }
        if (de[1] != te[1]) {
            problems.add(what + ": the date ends at " + de[1] + ", not at the minutes' " + te[1]);
        }
        if (m != null) {
            var ae = drawn(dc, face, m, f.lineLabelBase, fonts, w, false, what, problems);
            if (ae[1] != te[1] || ae[0] < te[0]) {
                problems.add(what + ": AM/PM " + ae[0] + ".." + ae[1] + " does not end at the minutes' " + te[1]);
            }
        }
    }

    // The fonts themselves: the line labels' at half the line's em, wholly under its baseline;
    // the labels' and the date's Saira Semi Condensed (#52), their em read back from their ascent, the date above
    // the digits' top.
    (:test)
    static function eachPartHasItsFont(logger as Test.Logger) as Boolean {
        var fonts = loadFonts();
        var em = Layout.em(Graphics.getFontAscent(fonts[0]));
        var settings = System.getDeviceSettings();
        var s = Geometry.side(settings.screenWidth, settings.screenHeight);
        Test.assertEqualMessage(em, LayoutTest.scalerSize(Layout.TIME_SIZE, s), "the time at the design's size here, as the scaler rounds it");
        Test.assertEqualMessage(Layout.em(Graphics.getFontAscent(fonts[1])), em, "the heart rate as large");
        var lem = Layout.em(Graphics.getFontAscent(fonts[2]));
        Test.assertEqualMessage(lem, LayoutTest.scalerSize(Layout.LABEL_SIZE, s), "AM/PM and BPM in Saira Semi Condensed at the design's size");
        Test.assertMessage((2 * lem - em).abs() <= 1, "AM/PM and BPM at half the line's em");
        for (var layout = Layout.CENTRE; layout <= Layout.GAUGE; layout++) {
            var f = Layout.frame(settings.screenWidth, settings.screenHeight, layout, true);
            Test.assertMessage(f.lineLabelBase - Layout.cap(lem) > f.lineBase, "the labels under the line");
            Test.assertEqualMessage(Layout.em(Graphics.getFontAscent(fonts[3])), LayoutTest.scalerSize(Layout.DATE_SIZE, s),
                "the date in Saira Semi Condensed at the design's size");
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
        var w = Face.measure(dc, fonts[0], fonts[1], fonts[2], fonts[4]);
        var face = new RecordingFace();
        var settings = System.getDeviceSettings();
        var times = ["9:52", "10:08", "12:59", "09:52", "20:08"] as Array<String>;
        var meridiems = ["AM", "PM", "PM", null, null] as Array<String?>;
        var rates = ["--", "72", "128"] as Array<String>;
        var problems = [] as Array<String>;
        for (var layout = Layout.CENTRE; layout <= Layout.GAUGE; layout++) {
            var f = Layout.frame(settings.screenWidth, settings.screenHeight, layout, true);
            for (var t = 0; t < times.size(); t++) {
                for (var r = 0; r < rates.size(); r++) {
                    check(dc, face, f, fonts, w, times[t], meridiems[t], rates[r], problems, logger);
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
        var w = Face.measure(dc, fonts[0], fonts[1], fonts[2], fonts[4]);
        var face = new RecordingFace();
        var settings = System.getDeviceSettings();
        var times = ["9:52", "10:08", "09:52", "20:08"] as Array<String>;
        var meridiems = ["AM", "PM", null, null] as Array<String?>;
        var problems = [] as Array<String>;
        for (var layout = Layout.CENTRE; layout <= Layout.GAUGE; layout++) {
            var f = Layout.frame(settings.screenWidth, settings.screenHeight, layout, true);
            for (var i = 0; i < times.size(); i++) {
                var what = "always-on " + (f.gauge ? "gauge " : "centre ") + times[i];
                var ops = LineLayout.lowPower(f.cx, f.lineBase, f.lineLabelBase, times[i], meridiems[i], w);
                var t = find(ops, LineLayout.TIME);
                var m = find(ops, LineLayout.MERIDIEM);
                if (t == null || ops.size() != ((meridiems[i] != null) ? 2 : 1)) {
                    problems.add(what + ": the parts");
                    continue;
                }
                var te = drawn(dc, face, t, f.lineBase, fonts, w, true, what, problems);
                if ((te[0] + te[1] - 2 * f.cx).abs() > 2) {
                    problems.add(what + ": the time " + te[0] + ".." + te[1] + " not centred on " + f.cx);
                }
                if (m != null) {
                    var ae = drawn(dc, face, m, f.lineLabelBase, fonts, w, true, what, problems);
                    if (ae[1] != te[1]) {
                        problems.add(what + ": AM/PM ends at " + ae[1] + ", not at the minutes' " + te[1]);
                    }
                    var box = LineLayout.extent(ops, w);
                    if (box[0] > ae[0] || box[1] < ae[1] || box[0] > te[0] || box[1] < te[1]) {
                        problems.add(what + ": the mask's box " + box[0] + ".." + box[1] + " misses a part");
                    }
                }
                masked(dc, face, ops, fonts, w, what, problems);
            }
        }
        Test.assertEqualMessage(problems.size(), 0, problems.toString());
        return true;
    }

    // §14.2: every text the always-on line draws, its whole box (its width in its font by its
    // justification, its font's height from its top), lies inside the box the face masks over the
    // time (LineLayout.lowPowerBox), even unpadded: a pixel outside it would stay lit all minute
    // after minute, and the burn-in protector blanks the screen after three.
    static function masked(
        dc as Graphics.Dc, face as RecordingFace, ops as Array<LineLayout.Op>, fonts as Array<Graphics.FontType>,
        w as LineLayout.Widths, what as String, problems as Array<String>
    ) as Void {
        var timeFont = fonts[Face.fontFor(LineLayout.TIME)];
        var labelFont = fonts[Face.fontFor(LineLayout.MERIDIEM)];
        var box = LineLayout.lowPowerBox(ops, w,
            [Graphics.getFontAscent(timeFont), dc.getFontHeight(timeFont)] as [Number, Number],
            [Graphics.getFontAscent(labelFont), dc.getFontHeight(labelFont)] as [Number, Number], 0);
        face.reset();
        face.drawOps(dc, ops, w, fonts, null, true);
        if (face.texts.size() == 0) {
            problems.add(what + ": nothing drawn");
        }
        for (var i = 0; i < face.texts.size(); i++) {
            var t = face.texts[i];
            var width = dc.getTextWidthInPixels(t.text, t.font);
            var left = (t.justify == Graphics.TEXT_JUSTIFY_RIGHT) ? t.x - width
                : (t.justify == Graphics.TEXT_JUSTIFY_CENTER) ? t.x - width / 2 : t.x;
            var bottom = t.top + dc.getFontHeight(t.font);
            if (left < box[0] || left + width > box[0] + box[2] || t.top < box[1] || bottom > box[1] + box[3]) {
                problems.add(what + ": '" + t.text + "' at " + left + "," + t.top + ".." + (left + width) + "," + bottom
                    + " outside the mask's box " + box.toString());
            }
        }
    }

}
