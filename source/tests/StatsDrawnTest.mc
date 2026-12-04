using Toybox.Graphics;
using Toybox.Math;
using Toybox.System;
using Toybox.Test;
using Toybox.WatchUi;

import Toybox.Lang;


// Low / avg / high as the face draws it (#48, DESIGN.md §11): Face.drawStatsWith through a
// RecordingFace (LineDrawnTest), whose colourAt, fillRectangleAt and drawTextAt record what is
// drawn, with the face's own fonts, on the screen the suite runs on, in both layouts.
//
// What is expected is worked out here from the design, not from Stats: each item 20 px of symbol
// (0.04712 of s), 10 px (0.02356) and its value's digits, a cell each, the cell measured here as
// the widest digit of the values' font, loaded by its own id (Rez.Fonts.BottomLine, the gauge's
// bottom line's font, #75); twice the 10 px between the items; the group centred on cx on the
// frame's low / avg / high baseline. Every bar
// at its x, its top and height, in its colour: unlit #4A4F4C, the lit one (bottom, middle, top for
// the lowest, the average, the highest) white, or green, yellow and red when coloured; on MIP the
// palette's. Every digit centred in its cell, in the values' font, #DFE5E1 (#FFFFFF on MIP), on
// the baseline, inside its cell when measured. And the widest group a screen can show (three
// three-digit values) fits: inside the gauge's inside, clear of AM/PM and BPM above it, in the
// gauge layout; on the screen and clear of the plot's labels above it, in the centre layout.
(:test)
class StatsDrawnTest {

    static const NOW = 29936802;   // Wed 2 Dec 2026, 10:42 UTC

    static function fontsAndWidths(dc as Graphics.Dc) as [Array<Graphics.FontType>, LineLayout.Widths] {
        var fonts = LineDrawnTest.loadFonts();
        return [fonts, Face.measure(dc, fonts[0], fonts[1], fonts[2], fonts[4])];
    }

    static function frame(layout as Number) as Layout.Frame {
        var settings = System.getDeviceSettings();
        return Layout.frame(settings.screenWidth, settings.screenHeight, layout, true);
    }

    static function len(fraction as Float, s as Number) as Number {
        return Math.round(fraction * s).toNumber();
    }

    // The expected left edge of each item's symbol, from the design.
    static function symbolLefts(f as Layout.Frame, values as Array<Number>, cell as Number) as Array<Number> {
        var widths = [] as Array<Number>;
        var total = 0;
        var between = 2 * len(0.02356, f.s);
        for (var i = 0; i < 3; i++) {
            var w = len(0.04712, f.s) + len(0.02356, f.s) + values[i].format("%d").length() * cell;
            widths.add(w);
            total += w;
        }
        total += 2 * between;
        var x = f.cx - total / 2;
        var out = [] as Array<Number>;
        for (var i = 0; i < 3; i++) {
            out.add(x);
            x += widths[i] + between;
        }
        return out;
    }

    // One drawing, checked; what is wrong is added to problems.
    static function check(
        dc as Graphics.Dc, f as Layout.Frame, values as Array<Number>, coloured as Boolean, mip as Boolean,
        what as String, problems as Array<String>
    ) as Void {
        var fw = fontsAndWidths(dc);
        var face = new RecordingFace();
        face.drawStatsWith(dc, f, values, coloured, mip, fw[0], fw[1]);
        var font = WatchUi.loadResource(Rez.Fonts.BottomLine) as Graphics.FontType;
        var cell = Face.widestDigit(dc, font);
        var ascent = Graphics.getFontAscent(font);
        var lefts = symbolLefts(f, values, cell);
        var base = f.statsBase;
        var symbol = len(0.04712, f.s);
        var barH = len(0.0101, f.s);
        barH = (barH < 1) ? 1 : barH;
        var top = len(0.04712, f.s);
        var rises = [top, (top + barH) / 2, barH] as Array<Number>;
        var litColours = mip ? [0x00AA00, 0xFFFF00, 0xFF0000] : [0x4CD964, 0xFFD60A, 0xFF3B30];
        var unlit = mip ? 0x555555 : 0x4A4F4C;
        var valueColour = mip ? 0xFFFFFF : 0xDFE5E1;

        if (face.rects.size() != 9) {
            problems.add(what + ": " + face.rects.size() + " bars, not 9");
            return;
        }
        var digits = 0;
        for (var i = 0; i < 3; i++) {
            // The bars, from the top: the bottom one lit for the lowest, the top for the highest.
            for (var b = 0; b < 3; b++) {
                var r = face.rects[3 * i + b];
                var lit = (b == 2 - i);
                var colour = lit ? (coloured ? litColours[i] : 0xFFFFFF) : unlit;
                if (r.x != lefts[i] || r.y != base - rises[b] || r.w != symbol || r.h != barH || r.colour != colour) {
                    problems.add(what + ": item " + i + " bar " + b + " at " + r.x + "," + r.y + " " + r.w + "x" + r.h + " in "
                        + r.colour.format("%06X") + "; want " + lefts[i] + "," + (base - rises[b]) + " " + symbol + "x" + barH
                        + " in " + colour.format("%06X"));
                }
            }
            // The value, a digit to a cell, from 10 px after the symbol.
            var text = values[i].format("%d");
            var x = lefts[i] + symbol + len(0.02356, f.s);
            for (var k = 0; k < text.length(); k++) {
                if (digits >= face.texts.size()) {
                    problems.add(what + ": too few digits drawn");
                    return;
                }
                var t = face.texts[digits];
                digits++;
                var want = text.substring(k, k + 1) as String;
                var centre = x + k * cell + cell / 2;
                var w = dc.getTextWidthInPixels(t.text, t.font);
                if (!t.text.equals(want) || t.x != centre || t.justify != Graphics.TEXT_JUSTIFY_CENTER
                        || t.top + ascent != base || t.font != fw[0][4] || t.colour != valueColour
                        || t.x - w / 2 < x + k * cell || t.x - w / 2 + w > x + (k + 1) * cell) {
                    problems.add(what + ": '" + t.text + "' at " + t.x + " on " + (t.top + ascent) + " in "
                        + t.colour.format("%06X") + ", justify " + t.justify + ((t.font != fw[0][4]) ? ", another font" : "")
                        + "; want '" + want + "' centred at " + centre
                        + " on " + base + " in " + valueColour.format("%06X"));
                }
            }
        }
        if (digits != face.texts.size()) {
            problems.add(what + ": " + face.texts.size() + " digits drawn, not " + digits);
        }
        // The same font object as the face's values' font, and a different one from the others.
        if (fw[0][4] == fw[0][1] || fw[0][4] == fw[0][3]) {
            problems.add(what + ": the values' font is another's");
        }
        // Centred on cx within a pixel: the first symbol's left and the last value's right.
        var right = lefts[2] + symbol + len(0.02356, f.s) + values[2].format("%d").length() * cell;
        if ((lefts[0] + right - 2 * f.cx).abs() > 1) {
            problems.add(what + ": the group " + lefts[0] + ".." + right + " is not centred on " + f.cx);
        }
    }

    (:test)
    static function lowAvgHighIsDrawnAsDesigned(logger as Test.Logger) as Boolean {
        var dc = LineDrawnTest.measuringDc();
        if (dc == null) {
            Test.assertMessage(false, "no buffered bitmap for the fonts' measures");
            return false;
        }
        var problems = [] as Array<String>;
        for (var layout = Layout.CENTRE; layout <= Layout.GAUGE; layout++) {
            var f = frame(layout);
            var name = (layout == Layout.GAUGE) ? "gauge" : "centre";
            check(dc, f, [48, 71, 163] as Array<Number>, false, false, name + ", uncoloured", problems);
            check(dc, f, [48, 71, 163] as Array<Number>, true, false, name + ", coloured", problems);
            check(dc, f, [102, 140, 188] as Array<Number>, true, true, name + ", coloured, MIP", problems);
            check(dc, f, [7, 9, 11] as Array<Number>, false, true, name + ", MIP", problems);
        }
        for (var i = 0; i < problems.size(); i++) {
            logger.error(problems[i]);
        }
        Test.assertMessage(problems.size() == 0, problems.size() + " problems in low / avg / high");
        return true;
    }

    // At 416 (the suite's epix Pro 47 mm), the design's figures: on 342 in the centre layout and
    // 278 in the gauge; for 52, 78 and 164 the symbols at 208 - width / 2 and on.
    (:test)
    static function at416TheDesignsFigures(logger as Test.Logger) as Boolean {
        var f = frame(Layout.CENTRE);
        if (f.s != 416) {
            logger.debug("not a 416 px screen: nothing to check");
            return true;
        }
        Test.assertEqual(f.statsBase, 342);
        Test.assertEqual(frame(Layout.GAUGE).statsBase, 278);
        var dc = LineDrawnTest.measuringDc();
        if (dc == null) {
            return false;
        }
        var fw = fontsAndWidths(dc);
        var face = new RecordingFace();
        face.drawStatsWith(dc, f, [52, 78, 164] as Array<Number>, false, false, fw[0], fw[1]);
        var cell = fw[1].valueCell;
        logger.debug("value cell " + cell + " px");
        var width = 3 * 30 + 7 * cell + 2 * 20;
        Test.assertEqualMessage(face.rects[0].x, 208 - width / 2, "the lowest's symbol");
        Test.assertEqualMessage(face.rects[0].y, 342 - 20, "its top bar 20 px above the baseline");
        Test.assertEqualMessage(face.rects[0].w, 20, "20 px wide");
        Test.assertEqualMessage(face.rects[0].h, 4, "4 px high");
        Test.assertEqualMessage(face.rects[2].colour, 0xFFFFFF, "its bottom bar lit");
        Test.assertEqualMessage(face.rects[3].x, 208 - width / 2 + 30 + 2 * cell + 20, "the average's symbol");
        Test.assertEqualMessage(face.rects[4].colour, 0xFFFFFF, "its middle bar lit");
        Test.assertEqualMessage(face.rects[6].colour, 0xFFFFFF, "the highest's top bar lit");
        Test.assertEqualMessage(face.texts[0].x, 208 - width / 2 + 30 + cell / 2, "the lowest's first digit");
        Test.assertEqualMessage(Layout.em(Graphics.getFontAscent(face.texts[0].font)), 28, "the values at 28 px");
        return true;
    }

    // The widest group (three three-digit values, as wide as any) on this screen: inside the
    // gauge's inside (GR - GD) and under AM/PM and BPM in the gauge layout; on the screen and under
    // the plot's end labels and band limits in the centre layout; from the symbols' tops, or the
    // digits' if taller, to the baseline. At 28 px (#75) its lower corners reach past the gauge's
    // inside by up to PENDING_OVERRUN, as the owner approved the mock, pending the owner's call on
    // it (DESIGN.md §11, §21; tools/check-font-config.py allows the same).
    static const PENDING_OVERRUN = 4;

    (:test)
    static function theWidestGroupFits(logger as Test.Logger) as Boolean {
        var dc = LineDrawnTest.measuringDc();
        if (dc == null) {
            return false;
        }
        var fw = fontsAndWidths(dc);
        var round = System.getDeviceSettings().screenShape == System.SCREEN_SHAPE_ROUND;
        for (var layout = Layout.CENTRE; layout <= Layout.GAUGE; layout++) {
            var f = frame(layout);
            var face = new RecordingFace();
            face.drawStatsWith(dc, f, [188, 188, 188] as Array<Number>, false, false, fw[0], fw[1]);
            var left = face.rects[0].x;
            var last = face.texts[face.texts.size() - 1];
            var right = last.x + fw[1].valueCell / 2;
            var cap = Layout.cap(Graphics.getFontAscent(fw[0][4]) * 1000 / 1135);
            var symbolTop = face.rects[0].y;
            var top = (f.statsBase - cap < symbolTop) ? f.statsBase - cap : symbolTop;
            var room = f.gauge ? (f.gaugeR - f.gaugeD) : f.s / 2;
            var far = 0.0;
            var corners = [[left, top], [right, top], [left, f.statsBase], [right, f.statsBase]] as Array<Array<Number> >;
            for (var i = 0; i < 4; i++) {
                var dx = corners[i][0] - f.cx;
                var dy = corners[i][1] - f.cy;
                var d = Math.sqrt(dx * dx + dy * dy);
                far = (d > far) ? d : far;
            }
            var inside = f.gauge ? far <= room + PENDING_OVERRUN : round ? far <= room : (left >= 0 && right <= f.width);
            var above = f.gauge ? f.lineLabelBase : f.plotY + f.plotH + Geometry.len(Timeline.HLABEL_DY, f.s);
            logger.debug((f.gauge ? "gauge" : "centre") + ": " + left + ".." + right + ", " + top + " to " + f.statsBase
                + ", " + (room - far).format("%.1f") + " px to spare, " + (top - above) + " under what is above");
            Test.assertMessage(inside, "the widest group leaves its room in the " + (f.gauge ? "gauge" : "centre") + " layout");
            Test.assertMessage(top > above, "and runs into what is above it");
        }
        return true;
    }

    // The hand-off: Plot asks the face for low / avg / high after the plot, awake, into the buffer
    // and drawn directly, on AMOLED and on MIP, and the face's own drawStats (StatsFace answers
    // only for its fonts) draws the plot data's lowest, average and highest, in that order, with
    // the derived colouring and the display's colours; never while hidden (Premium's default), for
    // an empty history, while the data is being built, or in always-on.
    (:test)
    static function plotAsksForItWhenShown(logger as Test.Logger) as Boolean {
        var d = PlotTest.dc();
        if (d == null) {
            return false;
        }
        var axis = WatchUi.loadResource(Rez.Fonts.Axis) as Graphics.FontType;
        var lite = Settings.derive(new Settings(), false);
        var premium = Settings.derive(new Settings(), true);
        var coloured = new Settings();
        coloured.showStats = true;
        coloured.statColours = true;
        coloured = Settings.derive(coloured, true);
        var cases = [[lite, 1, false], [premium, 0, false], [coloured, 1, true]] as Array<Array>;
        for (var c = 0; c < cases.size(); c++) {
            var s = cases[c][0] as Settings;
            var calls = cases[c][1] as Number;
            var isColoured = cases[c][2] as Boolean;
            for (var k = 0; k < 4; k++) {
                var direct = (k % 2 == 1);
                var mip = (k >= 2);
                var what = "case " + c + (direct ? ", direct" : ", buffered") + (mip ? ", MIP" : "");
                var frame = Layout.frame(120, 120, s.layout, s.showStats);
                var face = new StatsFace();
                var plot = new Plot(new FakeSource(NOW - 100, 3), new Period.Clock());
                plot.setSink(face);
                var heavy = plot.update(s, NOW, 0);
                plot.draw(d, frame, s, mip, axis, NOW, 0, false, heavy, direct);
                var data = plot.data();
                Test.assertMessage(face.calls == calls, what + ": " + face.calls + " calls");
                if (calls > 0 && data != null) {
                    var v = face.values;
                    Test.assertMessage(v != null && v[0] == data.lowest && v[1] == data.average() && v[2] == data.highest
                        && data.lowest < data.average() && data.average() < data.highest,
                        what + ": the plot data's lowest, average and highest, in that order");
                    Test.assertMessage(face.coloured == isColoured && face.mip == mip && face.frame == frame,
                        what + ": with the plot's frame, the derived colouring and the display");
                    // What was drawn after the plot (whose own texts and rectangles go through the
                    // face too, #52): nine bars, the lowest's bottom one lit in its colour, and the
                    // values' digits in the display's value colour.
                    var r0 = face.rectsBefore;
                    Test.assertEqualMessage(face.rects.size() - r0, 9, what + ": nine bars drawn through the face");
                    Test.assertEqualMessage(face.rects[r0 + 2].colour, Colours.statLit(Stats.LOWEST, isColoured, mip),
                        what + ": the lowest's lit bar");
                    Test.assertEqualMessage(face.rects[r0].colour, Colours.statUnlit(mip), what + ": an unlit bar");
                    var digits = data.lowest.format("%d") + data.average().format("%d") + data.highest.format("%d");
                    var drawn = "";
                    for (var i = face.textsBefore; i < face.texts.size(); i++) {
                        drawn += face.texts[i].text;
                        Test.assertEqualMessage(face.texts[i].colour, Colours.statValue(mip), what + ": a value's colour");
                    }
                    Test.assertMessage(drawn.equals(digits), what + ": drew " + drawn + ", not " + digits);
                }
                face.calls = 0;
                plot.drawLowPower(d, frame, s, NOW, 0, false);
                Test.assertEqualMessage(face.calls, 0, "never in always-on");
            }
        }
        // An empty history, and the data being built: no call.
        var plot = new Plot(new EmptySource(), new Period.Clock());
        var face = new StatsFace();
        plot.setSink(face);
        var frame = Layout.frame(120, 120, lite.layout, true);
        var heavy = plot.update(lite, NOW, 0);
        var data = plot.data();
        Test.assertMessage(data != null && data.isEmpty(), "a source with nothing in the window");
        plot.draw(d, frame, lite, false, axis, NOW, 0, false, heavy, true);
        Test.assertEqualMessage(face.calls, 0, "nothing for an empty history");
        var source = new FakeSource(NOW - 100, 3);
        source.status = PlotSource.WORKING;
        plot = new Plot(source, new Period.Clock());
        plot.setSink(face);
        heavy = plot.update(lite, NOW, 0);
        Test.assertMessage(plot.data() == null, "no data while it is being read");
        plot.draw(d, frame, lite, false, axis, NOW, 0, false, heavy, true);
        Test.assertEqualMessage(face.calls, 0, "nothing while the data is being built");
        return true;
    }

}


// A recording face whose fonts are the face's own, loaded here, since a face that was never
// updated has none (Face.loadedFonts, lineWidths): so Plot's call runs the face's own drawStats.
// What drawStats hands to drawStatsWith is kept, and then drawn as the face draws it.
(:test)
class StatsFace extends RecordingFace {

    var calls as Number = 0;
    var values as Array<Number>?;
    var frame as Layout.Frame?;
    var coloured as Boolean = false;
    var mip as Boolean = false;
    // How many texts and rectangles the plot had drawn through the face before low / avg / high.
    var textsBefore as Number = 0;
    var rectsBefore as Number = 0;
    private var _testFonts as Array<Graphics.FontType>?;
    private var _testWidths as LineLayout.Widths?;

    function initialize() {
        RecordingFace.initialize();
        var m = LineDrawnTest.measuringDc();
        if (m != null) {
            var fw = StatsDrawnTest.fontsAndWidths(m);
            _testFonts = fw[0];
            _testWidths = fw[1];
        }
    }

    function loadedFonts() as Array<Graphics.FontType>? {
        return _testFonts;
    }

    function lineWidths() as LineLayout.Widths? {
        return _testWidths;
    }

    function drawStatsWith(
        dc as Graphics.Dc, frame as Layout.Frame, values as Array<Number>, coloured as Boolean, mip as Boolean,
        fonts as Array<Graphics.FontType>, widths as LineLayout.Widths
    ) as Void {
        calls++;
        textsBefore = texts.size();
        rectsBefore = rects.size();
        self.values = values;
        self.frame = frame;
        self.coloured = coloured;
        self.mip = mip;
        Face.drawStatsWith(dc, frame, values, coloured, mip, fonts, widths);
    }
}


// A source whose plot data has no minute: the history is empty (§13).
(:test)
class EmptySource extends FakeSource {

    function initialize() {
        FakeSource.initialize(PlotTest.NOW, 3);
    }

    function plotData(window as Period.Window) as PlotData? {
        return new PlotBuilder(window).finish();
    }
}
