using Toybox.Graphics;
using Toybox.Math;
using Toybox.System;
using Toybox.Test;
using Toybox.WatchUi;

import Toybox.Lang;


// The distribution as the face draws it (#17): DistributionDraw through a RecordingFace
// (LineDrawnTest), whose drawTextAt, fillRectangleAt and colourAt record what is drawn, on the
// screen the suite runs on, in the centre layout with low / avg / high (Lite's frame).
//
// Awake, for 10 bpm bands over the fixed range (15 bands, every second boundary labelled at
// 416; and 8 bands, every one), the adaptive range, the zones, and a partial history: every
// text in the axis font, dim, on its baseline; the band limits at the boundaries, the first
// left-aligned to the plot's edge, the last right-aligned to its other edge, the others
// centred; the zones' names centred under their bands; the largest band's duration and 0
// right-aligned left of the ticks; one bar per band with minutes, in its band, standing on the
// baseline, in the colour of the band's middle; and, measured in the font, no label running
// into the next or off the round screen. At 416, the design's own figures. Empty: the baseline
// and "recording starts now" only. Always-on: nothing but the dim baseline and the grey
// outline, every piece of it a stroke (nothing filled), a step along each band's top at its
// boundaries and its bar's height and a riser wherever the height changes, and all of it inside
// the box the face's checkerboard covers (Timeline.lowPowerBox, Face.MASK_PAD).
(:test)
class DistributionDrawnTest {

    static const NOW = 29936802;   // Wed 2 Dec 2026, 10:42 UTC
    // Face.MASK_PAD, which is private.
    static const MASK_PAD = 2;

    static function measuringDc() as Graphics.Dc? {
        return LineDrawnTest.measuringDc();
    }

    static function frame() as Layout.Frame {
        var settings = System.getDeviceSettings();
        return Layout.frame(settings.screenWidth, settings.screenHeight, Layout.CENTRE, true);
    }

    // A plot data of the last 24 hours with one minute for each value, newest first from now.
    static function dataOf(values as Array<Number>) as PlotData {
        var w = Period.window(Period.LAST_24H, NOW, 0, 0);
        var b = new PlotBuilder(w);
        for (var i = 0; i < values.size(); i++) {
            b.add(NOW - i, values[i]);
        }
        return b.finish();
    }

    // n minutes from lo to hi, evenly, then more of `heavy`, so that one band is the largest.
    static function spread(lo as Number, hi as Number, n as Number, heavy as Number, extra as Number) as Array<Number> {
        var out = [] as Array<Number>;
        for (var i = 0; i < n; i++) {
            out.add(lo + (hi - lo) * i / (n - 1));
        }
        for (var i = 0; i < extra; i++) {
            out.add(heavy);
        }
        return out;
    }

    static function draw(face as RecordingFace, dc as Graphics.Dc, f as Layout.Frame, data as PlotData?, bands as Number,
                         range as Number, zones as Array<Number>, font as Graphics.FontType, lowPower as Boolean) as DistributionDraw {
        var p = new DistributionDraw(f);
        p.data = data;
        p.bands = bands;
        p.range = range;
        p.zones = zones;
        p.font = font;
        p.sink = face;
        face.reset();
        if (lowPower) {
            p.lowPower(dc);
        } else {
            p.awake(dc);
        }
        return p;
    }

    // Left and right of a recorded text, from its width in the font it was drawn in.
    static function extent(dc as Graphics.Dc, t as DrawnText) as [Number, Number] {
        var width = dc.getTextWidthInPixels(t.text, t.font);
        var l = (t.justify == Graphics.TEXT_JUSTIFY_RIGHT) ? t.x - width
            : (t.justify == Graphics.TEXT_JUSTIFY_CENTER) ? t.x - width / 2 : t.x;
        return [l, l + width];
    }

    // Whether a point is on the screen: inside the circle on a round one, the rectangle else.
    static function onScreen(f as Layout.Frame, x as Number, y as Number) as Boolean {
        if (System.getDeviceSettings().screenShape != System.SCREEN_SHAPE_ROUND) {
            return x >= 0 && x < f.width && y >= 0 && y < f.height;
        }
        var dx = x - f.cx;
        var dy = y - f.cy;
        return Math.sqrt(dx * dx + dy * dy) <= f.s / 2;
    }

    // The awake drawing of one case; what is wrong is added to problems.
    static function checkAwake(
        dc as Graphics.Dc, face as RecordingFace, f as Layout.Frame, font as Graphics.FontType, values as Array<Number>,
        bands as Number, range as Number, zones as Array<Number>, what as String, problems as Array<String>
    ) as Void {
        var data = dataOf(values);
        draw(face, dc, f, data, bands, range, zones, font, false);
        var x = f.plotX;
        var w = f.plotW;
        var base = f.plotY + f.plotH;
        var limits = Distribution.limits(bands, range, zones, data.lowest, data.highest);
        var mins = Distribution.minutes(data.counts, bands, limits, zones);
        var nb = mins.size();
        var most = Distribution.largest(mins);
        var dim = Colours.dim(false);
        var ascent = Graphics.getFontAscent(font);

        // The texts: the two of the scale, then those under the baseline.
        var want = [] as Array<Array>;
        var lx = x - Geometry.len(Timeline.VLABEL_DX, f.s);
        var dy = Geometry.len(Timeline.VLABEL_DY, f.s);
        want.add([Distribution.duration(most), lx, f.plotY + dy, Graphics.TEXT_JUSTIFY_RIGHT]);
        want.add(["0", lx, base + dy, Graphics.TEXT_JUSTIFY_RIGHT]);
        var ly = base + Geometry.len(Timeline.HLABEL_DY, f.s);
        if (bands == Distribution.ZONES) {
            for (var k = 0; k < nb; k++) {
                // The middle of the band, from the design's x + round(k w / nb).
                var a = x + Math.round(k * w.toFloat() / nb).toNumber();
                var b = x + Math.round((k + 1) * w.toFloat() / nb).toNumber();
                want.add([Distribution.ZONE_NAMES[k], (a + b) / 2, ly, Graphics.TEXT_JUSTIFY_CENTER]);
            }
        } else {
            // Labelled boundaries a band width apart that holds 1.5 times the last limit's width
            // and 6 px at 416 (the mock's distRect, #52).
            var lastWidth = dc.getTextWidthInPixels(limits[nb].format("%d"), font);
            var need = 1.5 * lastWidth + Math.round(Distribution.LABEL_PAD * f.s);
            var step = Math.ceil(need * nb / w.toFloat()).toNumber();
            if (step < 1) {
                step = 1;
            }
            // A centred label that would come within a pixel of the last one is dropped.
            var lastLeft = x + w - lastWidth;
            for (var k = 0; k <= nb; k++) {
                if (k == nb || (k % step == 0 && nb - k >= step)) {
                    var justify = (k == 0) ? Graphics.TEXT_JUSTIFY_LEFT : (k == nb) ? Graphics.TEXT_JUSTIFY_RIGHT
                        : Graphics.TEXT_JUSTIFY_CENTER;
                    var at = x + Math.round(k * w.toFloat() / nb).toNumber();
                    var label = limits[k].format("%d");
                    var lw = dc.getTextWidthInPixels(label, font);
                    if (justify == Graphics.TEXT_JUSTIFY_CENTER && at - lw / 2 + lw >= lastLeft) {
                        continue;
                    }
                    want.add([label, at, ly, justify]);
                }
            }
        }
        var texts = face.texts;
        if (texts.size() != want.size()) {
            problems.add(what + ": " + texts.size() + " texts drawn, not " + want.size());
            return;
        }
        for (var i = 0; i < want.size(); i++) {
            var t = texts[i];
            var e = want[i];
            var wt = e[0] as String;
            var wx = e[1] as Number;
            var wb = e[2] as Number;
            var wj = e[3] as Number;
            if (!t.text.equals(wt) || t.x != wx || t.top + ascent != wb || t.justify != wj
                || t.font != font || t.colour != dim) {
                problems.add(what + ": '" + t.text + "' at " + t.x + ", baseline " + (t.top + ascent) + ", justify "
                    + t.justify + ", colour " + t.colour.format("%06X") + (t.font != font ? ", another font" : "")
                    + "; want '" + wt + "' at " + wx + ", " + wb + ", " + wj);
            }
        }
        // The fit: the labels under the baseline in order, at least a pixel apart, and every
        // text on the screen from its box's top to its baseline.
        var prev = -99999;
        for (var i = 0; i < texts.size(); i++) {
            var span = extent(dc, texts[i]);
            if (i >= 2) {
                if (span[0] <= prev) {
                    problems.add(what + ": '" + texts[i].text + "' runs into the label before it");
                }
                prev = span[1];
            }
            // The baseline, and the top of a capital, about 0.7 of the ascent above it.
            for (var j = 0; j < 2; j++) {
                var y = texts[i].top + ascent * ((j == 0) ? 10 : 3) / 10;
                if (!onScreen(f, span[0], y) || !onScreen(f, span[1], y)) {
                    problems.add(what + ": '" + texts[i].text + "' " + span[0] + ".." + span[1] + " leaves the screen at " + y);
                }
            }
        }

        // The rectangles: the baseline, the bars, the five ticks.
        var bars = [] as Array<DrawnRect>;
        var baseline = 0;
        var ticks = 0;
        for (var i = 0; i < face.rects.size(); i++) {
            var r = face.rects[i];
            if (r.colour == Colours.BASELINE) {
                baseline++;
                if (r.x != x || r.y != base || r.w != w || r.h != 1) {
                    problems.add(what + ": the baseline at " + r.x + "," + r.y + " " + r.w + "x" + r.h);
                }
            } else if (r.colour == Colours.TICK) {
                ticks++;
            } else {
                bars.add(r);
            }
        }
        if (baseline != 1 || ticks != 5) {
            problems.add(what + ": " + baseline + " baselines and " + ticks + " ticks");
        }
        var j = 0;
        for (var k = 0; k < nb; k++) {
            if (mins[k] == 0) {
                continue;
            }
            if (j >= bars.size()) {
                problems.add(what + ": no bar for band " + k);
                return;
            }
            var r = bars[j];
            j++;
            var a = x + Math.round(k * w.toFloat() / nb).toNumber();
            var b = x + Math.round((k + 1) * w.toFloat() / nb).toNumber();
            var colour = Colours.of((limits[k] + limits[k + 1] + 1) / 2, Colours.EMBER, false, zones);
            var hgt = Math.round(mins[k] * f.plotH.toFloat() / most).toNumber();
            hgt = (hgt < 1) ? 1 : hgt;
            if (r.x != a + 1 || r.x + r.w != b - 1 || r.y + r.h != base || r.h != hgt || r.colour != colour) {
                problems.add(what + ": band " + k + "'s bar " + r.x + ".." + (r.x + r.w) + " from " + r.y + " high " + r.h
                    + " in " + r.colour.format("%06X") + "; want " + (a + 1) + ".." + (b - 1) + ", " + hgt + " high, in "
                    + colour.format("%06X"));
            }
        }
        if (j != bars.size()) {
            problems.add(what + ": " + bars.size() + " bars for " + j + " bands with minutes");
        }
    }

    (:test)
    static function theDistributionIsDrawnAsDesigned(logger as Test.Logger) as Boolean {
        var dc = measuringDc();
        if (dc == null) {
            Test.assertMessage(false, "no buffered bitmap for the fonts' measures");
            return false;
        }
        var f = frame();
        var font = WatchUi.loadResource(Rez.Fonts.Axis) as Graphics.FontType;
        var face = new RecordingFace();
        var z = Colours.DEFAULT_ZONES;
        var z120 = [60, 72, 84, 96, 108, 120] as Array<Number>;
        var z220 = [110, 132, 154, 176, 198, 220] as Array<Number>;
        var problems = [] as Array<String>;
        // Nearly a day's worth, 35 to 200 and more at 72: the largest band over ten hours.
        checkAwake(dc, face, f, font, spread(35, 200, 700, 72, 700), Distribution.BPM_10, Distribution.FIXED, z,
            "10 bpm fixed 190", problems);
        checkAwake(dc, face, f, font, spread(45, 115, 200, 64, 40), Distribution.BPM_10, Distribution.FIXED, z120,
            "10 bpm fixed 120", problems);
        checkAwake(dc, face, f, font, spread(50, 215, 300, 90, 100), Distribution.BPM_10, Distribution.FIXED, z220,
            "10 bpm fixed 220", problems);
        checkAwake(dc, face, f, font, spread(61, 79, 30, 66, 10), Distribution.BPM_10, Distribution.ADAPTIVE, z,
            "10 bpm adaptive 60 to 100", problems);
        checkAwake(dc, face, f, font, spread(32, 248, 400, 120, 50), Distribution.BPM_10, Distribution.ADAPTIVE, z,
            "10 bpm adaptive 30 to 250", problems);
        checkAwake(dc, face, f, font, spread(40, 200, 500, 100, 100), Distribution.ZONES, Distribution.FIXED, z,
            "zones", problems);
        // Partial: two bands of minutes, under an hour.
        checkAwake(dc, face, f, font, spread(70, 80, 12, 74, 30), Distribution.BPM_10, Distribution.FIXED, z,
            "partial", problems);
        checkAwake(dc, face, f, font, spread(70, 80, 12, 74, 30), Distribution.ZONES, Distribution.FIXED, z,
            "partial zones", problems);
        for (var i = 0; i < problems.size(); i++) {
            logger.error(problems[i]);
        }
        Test.assertMessage(problems.size() == 0, problems.size() + " problems in the distribution");
        return true;
    }

    // At 416 (the suite's epix Pro 47 mm), the design's figures (§5.1, §9.3): the plot 62, 167,
    // 296 x 97 with low / avg / high; for 40 to 190 the labels 40 left at 62, 70 centred at 121,
    // every third boundary to 160, then 190 right at 358, on 297; the scale's labels
    // right-aligned at 53, on 175 and 272.
    (:test)
    static function at416TheDesignsFigures(logger as Test.Logger) as Boolean {
        var f = frame();
        if (f.s != 416) {
            logger.debug("not a 416 px screen: nothing to check");
            return true;
        }
        var dc = measuringDc();
        if (dc == null) {
            return false;
        }
        var font = WatchUi.loadResource(Rez.Fonts.Axis) as Graphics.FontType;
        var ascent = Graphics.getFontAscent(font);
        var face = new RecordingFace();
        draw(face, dc, f, dataOf(spread(35, 200, 700, 72, 700)), Distribution.BPM_10, Distribution.FIXED,
            Colours.DEFAULT_ZONES, font, false);
        var t = face.texts;
        // At 21 px "190" is 34 wide: a step of three 19.7 px bands holds 1.5 x 34 + 6 (#52).
        Test.assertEqualMessage(t.size(), 8, "two of the scale, six limits");
        // 70 to 80 holds 42 of the 700 spread and the 700 at 72: 742 minutes.
        Test.assertMessage(t[0].text.equals("12h") && t[0].x == 53 && t[0].top + ascent == 175
            && t[0].justify == Graphics.TEXT_JUSTIFY_RIGHT, "12h at the top, at 53 on 175: " + t[0].text + " " + t[0].x);
        Test.assertMessage(t[1].text.equals("0") && t[1].x == 53 && t[1].top + ascent == 272, "0 at the bottom");
        Test.assertMessage(t[2].text.equals("40") && t[2].x == 62 && t[2].justify == Graphics.TEXT_JUSTIFY_LEFT
            && t[2].top + ascent == 297, "40 from the plot's edge, on 297");
        Test.assertMessage(t[3].text.equals("70") && t[3].x == 121 && t[3].justify == Graphics.TEXT_JUSTIFY_CENTER, "70 at 121");
        Test.assertMessage(t[6].text.equals("160") && t[7].text.equals("190") && t[7].x == 358
            && t[7].justify == Graphics.TEXT_JUSTIFY_RIGHT, "160, then 190 to the plot's other edge");
        return true;
    }

    // Empty and not yet built (§13): the baseline, and the text for an empty history only.
    (:test)
    static function anEmptyHistoryDrawsTheTextOnly(logger as Test.Logger) as Boolean {
        var dc = measuringDc();
        if (dc == null) {
            return false;
        }
        var f = frame();
        var font = WatchUi.loadResource(Rez.Fonts.Axis) as Graphics.FontType;
        var face = new RecordingFace();
        draw(face, dc, f, dataOf([] as Array<Number>), Distribution.BPM_10, Distribution.FIXED, Colours.DEFAULT_ZONES, font, false);
        Test.assertMessage(face.texts.size() == 1 && face.texts[0].text.equals(Timeline.EMPTY_TEXT)
            && face.texts[0].justify == Graphics.TEXT_JUSTIFY_CENTER && face.texts[0].x == f.plotX + f.plotW / 2,
            "recording starts now, centred in the plot");
        Test.assertMessage(face.rects.size() == 1 && face.rects[0].colour == Colours.BASELINE, "and the baseline");
        var off = dataOf([] as Array<Number>);
        off.off = true;
        draw(face, dc, f, off, Distribution.BPM_10, Distribution.FIXED, Colours.DEFAULT_ZONES, font, false);
        Test.assertMessage(face.texts.size() == 1 && face.texts[0].text.equals(Timeline.OFF_TEXT),
            "with Record history off: recording is off (§13)");
        draw(face, dc, f, null, Distribution.ZONES, Distribution.FIXED, Colours.DEFAULT_ZONES, font, false);
        Test.assertMessage(face.texts.size() == 0 && face.rects.size() == 1, "being built: the baseline alone");
        draw(face, dc, f, dataOf([] as Array<Number>), Distribution.BPM_10, Distribution.FIXED, Colours.DEFAULT_ZONES, font, true);
        Test.assertMessage(face.texts.size() == 0 && face.rects.size() == 1 && face.rects[0].colour == Colours.BASELINE_AOD,
            "always-on, empty: the dim baseline alone, no text");
        return true;
    }

    static function hasRect(rects as Array<DrawnRect>, x as Number, y as Number, w as Number, h as Number) as Boolean {
        for (var i = 0; i < rects.size(); i++) {
            var r = rects[i];
            if (r.x == x && r.y == y && r.w == w && r.h == h) {
                return true;
            }
        }
        return false;
    }

    // §14.2: the outline in always-on, for each scheme, a full and a partial history.
    (:test)
    static function inAlwaysOnTheOutlineAloneInsideTheMask(logger as Test.Logger) as Boolean {
        var dc = measuringDc();
        if (dc == null) {
            return false;
        }
        var f = frame();
        var font = WatchUi.loadResource(Rez.Fonts.Axis) as Graphics.FontType;
        var face = new RecordingFace();
        var pen = Geometry.stroke(Timeline.AOD_W, f.s);
        var box = Timeline.lowPowerBox(f, MASK_PAD);
        var base = f.plotY + f.plotH;
        var cases = [[spread(35, 200, 700, 72, 700), Distribution.BPM_10], [spread(40, 200, 500, 100, 100), Distribution.ZONES],
                     [spread(70, 80, 12, 74, 30), Distribution.BPM_10]] as Array<Array>;
        var problems = [] as Array<String>;
        for (var c = 0; c < cases.size(); c++) {
            var data = dataOf(cases[c][0] as Array<Number>);
            var bands = cases[c][1] as Number;
            draw(face, dc, f, data, bands, Distribution.FIXED, Colours.DEFAULT_ZONES, font, true);
            var limits = Distribution.limits(bands, Distribution.FIXED, Colours.DEFAULT_ZONES, data.lowest, data.highest);
            var mins = Distribution.minutes(data.counts, bands, limits, Colours.DEFAULT_ZONES);
            var most = Distribution.largest(mins);
            if (face.texts.size() != 0) {
                problems.add("case " + c + ": a text in always-on");
            }
            var tops = 0;
            for (var i = 0; i < face.rects.size(); i++) {
                var r = face.rects[i];
                if (i == 0) {
                    if (r.colour != Colours.BASELINE_AOD || r.h != 1 || r.y != base) {
                        problems.add("case " + c + ": the first is not the dim baseline");
                    }
                    continue;
                }
                if (r.colour != Colours.ALWAYS_ON) {
                    problems.add("case " + c + ": a rectangle in " + r.colour.format("%06X"));
                }
                if (r.w != pen && r.h != pen) {
                    problems.add("case " + c + ": a rectangle " + r.w + "x" + r.h + " is filled, not a stroke of " + pen);
                }
                if (r.x < box[0] || r.y < box[1] || r.x + r.w > box[0] + box[2] || r.y + r.h > box[1] + box[3]) {
                    problems.add("case " + c + ": " + r.x + "," + r.y + " " + r.w + "x" + r.h + " outside the mask's box");
                }
                if (r.h == pen && r.w > pen) {
                    tops++;
                }
            }
            // One step along the top of each band, at its height (the baseline for an empty band):
            // from its left boundary to its right one (x + round(k w / nb), Timeline.edge), widened
            // by half the pen at each end, centred on base - Distribution.height; and a riser at
            // every boundary where the height changes, from the one height to the other.
            var nb = mins.size();
            if (tops != nb || nb == 0 || most == 0) {
                problems.add("case " + c + ": " + tops + " steps for " + nb + " bands");
            }
            var half = pen / 2;
            var x = f.plotX;
            var w = f.plotW;
            var prev = base;
            for (var k = 0; k <= nb; k++) {
                var xk = x + Math.round(k * w.toFloat() / nb).toNumber();
                var yk = (k < nb) ? base - Distribution.height(mins[k], most, f.plotH) : base;
                if (k < nb) {
                    var xn = x + Math.round((k + 1) * w.toFloat() / nb).toNumber();
                    if (!hasRect(face.rects, xk - half, yk - half, xn - xk + pen, pen)) {
                        problems.add("case " + c + ": no step for band " + k + " at " + (xk - half) + "," + (yk - half)
                            + " " + (xn - xk + pen) + "x" + pen);
                    }
                }
                if (yk != prev) {
                    var y0 = (yk < prev) ? yk : prev;
                    var y1 = (yk < prev) ? prev : yk;
                    if (!hasRect(face.rects, xk - half, y0 - half, pen, y1 - y0 + pen)) {
                        problems.add("case " + c + ": no riser at boundary " + k + " from " + y0 + " to " + y1);
                    }
                }
                prev = yk;
            }
        }
        for (var i = 0; i < problems.size(); i++) {
            logger.error(problems[i]);
        }
        Test.assertMessage(problems.size() == 0, problems.size() + " problems in always-on");
        return true;
    }

    // The hand-off (#17): Plot draws the distribution when the settings say so, through the face
    // it was given, into the buffer and directly, and its outline in always-on.
    (:test)
    static function plotDrawsTheDistributionThroughTheFace(logger as Test.Logger) as Boolean {
        var d = PlotTest.dc();
        if (d == null) {
            return false;
        }
        var s = new Settings();
        s.plot = Settings.PLOT_DISTRIBUTION;
        s = Settings.derive(s, false);
        Test.assertEqualMessage(s.layout, Layout.CENTRE, "as Lite, the distribution in the centre");
        var frame = Layout.frame(120, 120, s.layout, s.showStats);
        var axis = WatchUi.loadResource(Rez.Fonts.Axis) as Graphics.FontType;
        for (var direct = 0; direct < 2; direct++) {
            var face = new RecordingFace();
            var plot = new Plot(new FakeSource(NOW - 100, 3), new Period.Clock());
            plot.setSink(face);
            var heavy = plot.update(s, NOW, 0);
            plot.draw(d, frame, s, false, axis, NOW, 0, false, heavy, direct == 1);
            var labels = 0;
            for (var i = 0; i < face.texts.size(); i++) {
                if (face.texts[i].font == axis && face.texts[i].colour == Colours.dim(false)) {
                    labels++;
                }
            }
            Test.assertMessage(labels >= 4 && face.texts[1].text.equals("0"), "the distribution's labels through the face"
                + ((direct == 1) ? ", drawn directly" : ", into the buffer") + ": " + labels);
            Test.assertMessage(plot.lastBuckets > 0, "and its bars");
            face.reset();
            plot.drawLowPower(d, frame, s, NOW, 0, false);
            var grey = 0;
            for (var i = 0; i < face.rects.size(); i++) {
                if (face.rects[i].colour == Colours.ALWAYS_ON) {
                    grey++;
                }
            }
            Test.assertMessage(face.texts.size() == 0 && grey > 0, "always-on: the grey outline, no text");
        }
        return true;
    }

}
