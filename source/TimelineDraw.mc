using Toybox.Graphics;
using Toybox.Math;

import Toybox.Lang;


// Draws the timeline (DESIGN.md §8) into a Dc: the plot's buffer awake, the screen itself in
// always-on (§14.2). Thin: every position and colour is asked of source/utils (Timeline,
// Colours); this class only holds what one drawing needs and makes the calls. Plot fills in
// the fields and calls one of the four draw functions.
class TimelineDraw {

    var frame as Layout.Frame;
    // The plot data, or null while there is none yet: then only the baseline or the base arc
    // is drawn, as §13 has it while the plot data is being built.
    var data as PlotData? = null;
    // The window drawn: the data's, with the current minute.
    var window as Period.Window;
    var theme as Number = Timeline.BARS;
    var colours as Number = Colours.EMBER;
    var mip as Boolean = false;
    var font as Graphics.FontType?;
    // The gauge's bottom line's font (Saira Semi Condensed Medium, 28 at 416; #75), whether it
    // names the interval in full (Settings.intervalNames), and the face whose drawTextAt and
    // fillPolygonAt draw it and the axis's texts, when there is one.
    var bottomFont as Graphics.FontType?;
    var longNames as Boolean = false;
    var sink as Face?;
    // The texts at the axis's ends, and the marks along it as fractions of it (§8.1).
    var ends as [String, String] = ["", ""];
    var marks as Array<Float> = [] as Array<Float>;
    // How many buckets the last drawing drew, for the measurements.
    var drawn as Number = 0;

    function initialize(frame as Layout.Frame, window as Period.Window) {
        self.frame = frame;
        self.window = window;
    }

    // ------------------------------------------------------------------ awake

    // The timeline awake, in its layout.
    function awake(dc as Graphics.Dc, asGauge as Boolean) as Void {
        if (asGauge) {
            drawGauge(dc);
        } else {
            drawCentre(dc);
        }
    }

    // §8.1: the plot in the centre, in the frame's plot rectangle.
    function drawCentre(dc as Graphics.Dc) as Void {
        var f = frame;
        var x = f.plotX;
        var top = f.plotY;
        var w = f.plotW;
        var h = f.plotH;
        var base = top + h;
        dc.setColor(Colours.baseline(mip), Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(x, base, w, 1);
        var d = data;
        if (d == null) {
            return;
        }
        if (d.isEmpty()) {
            text(dc, x + w / 2, top + h / 2, Timeline.EMPTY_TEXT, Graphics.TEXT_JUSTIFY_CENTER);
            return;
        }
        var sc = Timeline.scale(d.lowest, d.highest, false);
        var lo = sc[0];
        var hi = sc[1];
        var n = window.n;
        var means = d.means;
        antiAlias(dc, true);
        if (theme == Timeline.CURVE) {
            centrePoints(x, w, top, h, lo, hi);
            curve(dc, base, 0, 0);
        } else {
            // The bars, inline (the hot loop: Timeline.bar and Timeline.y, carried along).
            var floor = (w >= 3 * n);
            var table = Colours.table(colours, mip, false);
            var scale = h.toFloat() / (hi - lo);
            var left = x;
            for (var k = 0; k < n; k++) {
                var right = x + (2 * (k + 1) * w + n) / (2 * n);
                var v = means[k];
                if (v != 0) {
                    var yv = (base - (v - lo) * scale).toNumber();
                    // A bucket at the scale's floor keeps one pixel, so that it reads as there.
                    if (yv > base - 1) {
                        yv = base - 1;
                    }
                    var bw = right - left;
                    if (floor && bw > 1) {
                        bw -= 1;
                    }
                    var c = table[v];
                    if (c == null) {
                        c = colour(v);
                    }
                    dc.setColor(c, Graphics.COLOR_TRANSPARENT);
                    dc.fillRectangle(left, yv, bw, base - yv);
                    drawn++;
                }
                left = right;
            }
        }
        antiAlias(dc, false);

        // The day's "now" mark: the red disk over the open bucket (#75).
        var open = window.openBucket();
        if (window.period == Period.DAY && open >= 0 && open < n) {
            antiAlias(dc, true);
            nowDisk(dc, Timeline.nowCentre(x, w, n, open, means[open], lo, hi, top, h, f.s));
            antiAlias(dc, false);
        }

        // Five ticks on the left, hi at the top and lo at the bottom.
        var tickLen = Geometry.stroke(Timeline.TICK_LEN, f.s);
        var tickX = x - Geometry.stroke(Timeline.TICK_GAP, f.s) - tickLen;
        dc.setColor(Colours.tick(mip), Graphics.COLOR_TRANSPARENT);
        for (var i = 0; i <= 4; i++) {
            dc.fillRectangle(tickX, base - PlotData.rounded(h * i, 4), tickLen, 1);
        }
        var lx = x - Geometry.len(Timeline.VLABEL_DX, f.s);
        var dy = Geometry.len(Timeline.VLABEL_DY, f.s);
        text(dc, lx, top + dy, hi.format("%d"), Graphics.TEXT_JUSTIFY_RIGHT);
        text(dc, lx, base + dy, lo.format("%d"), Graphics.TEXT_JUSTIFY_RIGHT);

        // The marks along the axis, then the times at its ends.
        var r = Geometry.stroke(Timeline.DISK_R, f.s);
        var my = base + Geometry.len(Timeline.DISK_DY, f.s);
        dc.setColor(Colours.tick(mip), Graphics.COLOR_TRANSPARENT);
        antiAlias(dc, true);
        for (var i = 0; i < marks.size(); i++) {
            dc.fillCircle(x + marks[i] * w, my, r);
        }
        antiAlias(dc, false);
        var ly = base + Geometry.len(Timeline.HLABEL_DY, f.s);
        text(dc, x, ly, ends[0], Graphics.TEXT_JUSTIFY_LEFT);
        text(dc, x + w, ly, ends[1], Graphics.TEXT_JUSTIFY_RIGHT);
    }

    // §8.2: the plot as a gauge round the inside of the bezel, open at the bottom.
    function drawGauge(dc as Graphics.Dc) as Void {
        var f = frame;
        var cx = f.cx;
        var cy = f.cy;
        var gr = f.gaugeR;
        var gd = f.gaugeD;
        baseArc(dc, Colours.baseline(mip));
        var d = data;
        if (d == null) {
            return;
        }
        if (d.isEmpty()) {
            text(dc, cx, f.emptyBase, Timeline.EMPTY_TEXT, Graphics.TEXT_JUSTIFY_CENTER);
            return;
        }
        var sc = Timeline.scale(d.lowest, d.highest, false);
        var lo = sc[0];
        var hi = sc[1];
        var n = window.n;
        var means = d.means;
        var inset = Geometry.stroke(Timeline.INSET, f.s);
        antiAlias(dc, true);
        if (theme == Timeline.CURVE) {
            gaugePoints(cx, cy, gr, gd, inset, lo, hi);
            curve(dc, 0, cx, cy);
        } else {
            // The bars, inline (the hot loop: Timeline.segment's corners from two angles, the
            // cosine and sine of each worked out once).
            var t = Timeline.trim(n);
            var da = Timeline.SWEEP / n;
            var scale = (gd - inset).toFloat() / (hi - lo);
            var table = Colours.table(colours, mip, false);
            for (var k = 0; k < n; k++) {
                var v = means[k];
                if (v == 0) {
                    continue;
                }
                var a0 = Timeline.START + k * da + t;
                var a1 = Timeline.START + (k + 1) * da - t;
                var c0 = Math.cos(a0);
                var s0 = Math.sin(a0);
                var c1 = Math.cos(a1);
                var s1 = Math.sin(a1);
                var r0 = gr - inset - (v - lo) * scale;
                var c = table[v];
                if (c == null) {
                    c = colour(v);
                }
                dc.setColor(c, Graphics.COLOR_TRANSPARENT);
                dc.fillPolygon([[cx + gr * c0, cy + gr * s0], [cx + gr * c1, cy + gr * s1],
                    [cx + r0 * c1, cy + r0 * s1], [cx + r0 * c0, cy + r0 * s0]] as Array<Graphics.Point2D>);
                drawn++;
            }
        }

        dc.setPenWidth(1);
        // The day's "now" mark: the red disk inside the open bucket (#75).
        var open = window.openBucket();
        if (window.period == Period.DAY && open >= 0 && open < n) {
            nowDisk(dc, Timeline.nowGauge(cx, cy, n, open, means[open], lo, hi, gr, gd, inset, f.s));
        }

        // The marks along the sweep, outside the base arc.
        var mr = (gr + Geometry.len(Timeline.MARK_DR, f.s)).toFloat();
        var r = Geometry.stroke(Timeline.DISK_R, f.s);
        dc.setColor(Colours.tick(mip), Graphics.COLOR_TRANSPARENT);
        for (var i = 0; i < marks.size(); i++) {
            var m = Timeline.point(cx, cy, (Timeline.START + marks[i] * Timeline.SWEEP).toFloat(), mr);
            dc.fillCircle(m[0], m[1], r);
        }

        antiAlias(dc, false);

        // The interval, a heart and the scale's bounds, one line at the bottom (#75): in place
        // of the end labels and the ruler, and of the two lines of #16.
        bottomLine(dc, lo, hi);
    }

    // The gauge's bottom line, where BottomLine.place puts its parts: the interval's one or two
    // texts and the bounds white, the heart dim, in the bottom line's font and through the
    // face's drawTextAt and fillPolygonAt when there is a face to draw through, so that the test
    // of the drawing sees exactly what is drawn.
    private function bottomLine(dc as Graphics.Dc, lo as Number, hi as Number) as Void {
        var font = bottomFont;
        if (font == null) {
            return;
        }
        var texts = BottomLine.interval(window.period, longNames);
        var widths = [] as Array<Number>;
        for (var i = 0; i < texts.size(); i++) {
            widths.add(dc.getTextWidthInPixels(texts[i], font));
        }
        var bounds = BottomLine.bounds(lo, hi);
        var ascent = Graphics.getFontAscent(font);
        var base = frame.bottomBase;
        var p = BottomLine.place(frame.cx, base, Layout.em(ascent), widths, dc.getTextWidthInPixels(bounds, font));
        var top = Layout.top(base, ascent);
        var white = Colours.WHITE;
        for (var i = 0; i < texts.size(); i++) {
            put(dc, p.textX[i], top, font, texts[i], Graphics.TEXT_JUSTIFY_LEFT, white);
        }
        var heart = Heart.outline(p.heartX.toFloat(), p.heartY, p.heartUnit);
        var face = sink;
        antiAlias(dc, true);
        if (face != null) {
            face.colourAt(dc, Colours.dim(mip));
            face.fillPolygonAt(dc, heart);
        } else {
            dc.setColor(Colours.dim(mip), Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon(heart);
        }
        antiAlias(dc, false);
        put(dc, p.boundsX, top, font, bounds, Graphics.TEXT_JUSTIFY_LEFT, white);
    }

    // The day's "now" disk, red, centred on c (Timeline.nowCentre, nowGauge); the caller has
    // anti-aliasing on.
    private function nowDisk(dc as Graphics.Dc, c as [Float, Float]) as Void {
        dc.setColor(Colours.now(mip), Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(c[0], c[1], Timeline.nowRadius(frame.s));
    }

    private function put(dc as Graphics.Dc, x as Number, top as Number, font as Graphics.FontType, s as String,
                         justify as Number, colour as Number) as Void {
        var face = sink;
        if (face != null) {
            face.colourAt(dc, colour);
            face.drawTextAt(dc, x, top, font, s, justify);
        } else {
            dc.setColor(colour, Graphics.COLOR_TRANSPARENT);
            dc.drawText(x, top, font, s, justify as Graphics.TextJustification);
        }
    }

    // -------------------------------------------------------------- always-on

    // §14.2: the plot's line alone, whatever the theme: a grey curve through the buckets' points,
    // no fill and no colour, each run starting with its square, over a dim baseline; nothing
    // else. In the centre layout.
    function centreLowPower(dc as Graphics.Dc) as Void {
        var f = frame;
        var base = f.plotY + f.plotH;
        dc.setColor(Colours.BASELINE_AOD, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(f.plotX, base, f.plotW, 1);
        var d = data;
        if (d == null || d.isEmpty()) {
            return;
        }
        var sc = Timeline.scale(d.lowest, d.highest, false);
        centrePoints(f.plotX, f.plotW, f.plotY, f.plotH, sc[0], sc[1]);
        antiAlias(dc, true);
        line(dc, Geometry.stroke(Timeline.AOD_W, f.s), true);
        antiAlias(dc, false);
    }

    // The same as the gauge.
    function gaugeLowPower(dc as Graphics.Dc) as Void {
        var f = frame;
        baseArc(dc, Colours.BASELINE_AOD);
        var d = data;
        if (d == null || d.isEmpty()) {
            return;
        }
        var sc = Timeline.scale(d.lowest, d.highest, false);
        gaugePoints(f.cx, f.cy, f.gaugeR, f.gaugeD, Geometry.stroke(Timeline.INSET, f.s), sc[0], sc[1]);
        antiAlias(dc, true);
        line(dc, Geometry.stroke(Timeline.AOD_W, f.s), true);
        antiAlias(dc, false);
    }

    // ------------------------------------------------------------ the curve

    // The points of the buckets with a mean, worked out once for both passes of the curve:
    // xs and ys the point, bx and by where its fill meets the baseline or the base arc, nothing
    // for an empty bucket. Inline (the hot loop: Timeline.centreX, Timeline.y).
    private var _xs as Array<Float?> = [] as Array<Float?>;
    private var _ys as Array<Float?> = [] as Array<Float?>;
    private var _bx as Array<Float?> = [] as Array<Float?>;
    private var _by as Array<Float?> = [] as Array<Float?>;

    private function centrePoints(x as Number, w as Number, top as Number, h as Number, lo as Number, hi as Number) as Void {
        var n = window.n;
        var means = (data as PlotData).means;
        _xs = new [n] as Array<Float?>;
        _ys = new [n] as Array<Float?>;
        _bx = _xs;
        _by = new [n] as Array<Float?>;
        var base = (top + h).toFloat();
        var scale = h.toFloat() / (hi - lo);
        var step = w.toFloat() / n;
        for (var k = 0; k < n; k++) {
            var v = means[k];
            if (v != 0) {
                _xs[k] = x + (k + 0.5) * step;
                _ys[k] = base - (v - lo) * scale;
                _by[k] = base;
            }
        }
    }

    // Timeline.point at Timeline.midAngle and Timeline.radius, inline.
    private function gaugePoints(cx as Number, cy as Number, gr as Number, gd as Number, inset as Number, lo as Number, hi as Number) as Void {
        var n = window.n;
        var means = (data as PlotData).means;
        _xs = new [n] as Array<Float?>;
        _ys = new [n] as Array<Float?>;
        _bx = new [n] as Array<Float?>;
        _by = new [n] as Array<Float?>;
        var da = Timeline.SWEEP / n;
        var scale = (gd - inset).toFloat() / (hi - lo);
        for (var k = 0; k < n; k++) {
            var v = means[k];
            if (v != 0) {
                var a = Timeline.START + (k + 0.5) * da;
                var c = Math.cos(a).toFloat();
                var sn = Math.sin(a).toFloat();
                var r = gr - inset - (v - lo) * scale;
                _xs[k] = cx + r * c;
                _ys[k] = cy + r * sn;
                _bx[k] = cx + gr * c;
                _by[k] = cy + gr * sn;
            }
        }
    }

    // The curve awake (§8): the fills first, then the line over them, so that no fill covers a
    // line; no fill on MIP.
    private function curve(dc as Graphics.Dc, base as Number, cx as Number, cy as Number) as Void {
        var n = window.n;
        var means = (data as PlotData).means;
        if (!mip) {
            // One polygon, its corners set for each segment: no arrays made in the loop.
            var p0 = [0.0, 0.0] as Array<Float>;
            var p1 = [0.0, 0.0] as Array<Float>;
            var p2 = [0.0, 0.0] as Array<Float>;
            var p3 = [0.0, 0.0] as Array<Float>;
            var poly = [p0, p1, p2, p3] as Array<Graphics.Point2D>;
            var fills = Colours.table(colours, mip, true);
            var run = false;
            for (var k = 0; k < n; k++) {
                var v = means[k];
                if (v == 0) {
                    run = false;
                    continue;
                }
                if (run) {
                    p0[0] = _bx[k - 1] as Float;
                    p0[1] = _by[k - 1] as Float;
                    p1[0] = _xs[k - 1] as Float;
                    p1[1] = _ys[k - 1] as Float;
                    p2[0] = _xs[k] as Float;
                    p2[1] = _ys[k] as Float;
                    p3[0] = _bx[k] as Float;
                    p3[1] = _by[k] as Float;
                    var fc = fills[v];
                    if (fc == null) {
                        fc = fillColour(v);
                    }
                    dc.setColor(fc, Graphics.COLOR_TRANSPARENT);
                    dc.fillPolygon(poly);
                }
                run = true;
            }
        }
        line(dc, Geometry.stroke(Timeline.CURVE_W, frame.s), false);
    }

    // The line through the points, each run starting with its square: in the buckets' colours,
    // or in always-on in grey.
    private function line(dc as Graphics.Dc, pen as Number, grey as Boolean) as Void {
        var n = window.n;
        var means = (data as PlotData).means;
        var side = Geometry.stroke(Timeline.CURVE_W, frame.s);
        var half = side / 2.0;
        dc.setPenWidth(pen);
        if (grey) {
            dc.setColor(Colours.ALWAYS_ON, Graphics.COLOR_TRANSPARENT);
        }
        var table = Colours.table(colours, mip, false);
        var xs = _xs;
        var ys = _ys;
        var run = false;
        for (var k = 0; k < n; k++) {
            var v = means[k];
            if (v == 0) {
                run = false;
                continue;
            }
            if (!grey) {
                var c = table[v];
                if (c == null) {
                    c = colour(v);
                }
                dc.setColor(c, Graphics.COLOR_TRANSPARENT);
            }
            var x = xs[k] as Float;
            var y = ys[k] as Float;
            if (run) {
                dc.drawLine(xs[k - 1] as Float, ys[k - 1] as Float, x, y);
            } else {
                dc.fillRectangle(Math.round(x - half).toNumber(), Math.round(y - half).toNumber(), side, side);
            }
            drawn++;
            run = true;
        }
    }

    // A heart rate's colour in this drawing's set, and its fill (§10.4), from Colours' table.
    private function colour(v as Number) as Number {
        return Colours.cached(v, colours, mip, false);
    }

    private function fillColour(v as Number) as Number {
        return Colours.cached(v, colours, mip, true);
    }

    // ---------------------------------------------------------------- helpers

    // The 1 px base arc over the gauge's whole sweep.
    private function baseArc(dc as Graphics.Dc, colour as Number) as Void {
        dc.setColor(colour, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(1);
        dc.drawArc(frame.cx, frame.cy, frame.gaugeR, Graphics.ARC_CLOCKWISE,
            Timeline.arcDegrees(Timeline.START.toFloat()), Timeline.arcDegrees((Timeline.START + Timeline.SWEEP).toFloat()));
    }

    // A text of the axis, dim, on a baseline: through the face's drawTextAt when there is a face,
    // so that the tests see what is drawn (#52).
    private function text(dc as Graphics.Dc, x as Number, baseline as Number, s as String, justify as Number) as Void {
        var font = self.font;
        if (font == null) {
            return;
        }
        put(dc, x, Layout.top(baseline, Graphics.getFontAscent(font)), font, s, justify, Colours.dim(mip));
    }

    private function antiAlias(dc as Graphics.Dc, on as Boolean) as Void {
        if (dc has :setAntiAlias) {
            dc.setAntiAlias(on);
        }
    }

}
