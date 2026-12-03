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
    // The texts at the axis's ends, and the marks along it as fractions of it (§8.1).
    var ends as [String, String] = ["", ""];
    var marks as Array<Float> = [] as Array<Float>;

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
            // The fills first, then the line over them, so that no fill covers a line.
            for (var pass = 0; pass < 2; pass++) {
                var px = 0.0;
                var py = 0.0;
                var run = false;
                for (var k = 0; k < n; k++) {
                    var v = means[k];
                    if (v == 0) {
                        run = false;
                        continue;
                    }
                    var cx = Timeline.centreX(x, w, n, k);
                    var cy = Timeline.y(v, lo, hi, top, h);
                    var c = Colours.heartRate(v, colours, mip);
                    if (!run) {
                        if (pass == 1) {
                            square(dc, cx, cy, c);
                        }
                    } else if (pass == 0) {
                        if (!mip) {
                            dc.setColor(Colours.scaled(c, Colours.FILL), Graphics.COLOR_TRANSPARENT);
                            dc.fillPolygon([[px, base], [px, py], [cx, cy], [cx, base]] as Array<Graphics.Point2D>);
                        }
                    } else {
                        line(dc, px, py, cx, cy, c, Geometry.stroke(Timeline.CURVE_W, f.s));
                    }
                    px = cx;
                    py = cy;
                    run = true;
                }
            }
        } else {
            for (var k = 0; k < n; k++) {
                var v = means[k];
                if (v == 0) {
                    continue;
                }
                var b = Timeline.bar(x, w, n, k);
                var yv = Timeline.y(v, lo, hi, top, h).toNumber();
                // A bucket at the scale's floor keeps one pixel, so that it reads as there.
                if (yv > base - 1) {
                    yv = base - 1;
                }
                dc.setColor(Colours.heartRate(v, colours, mip), Graphics.COLOR_TRANSPARENT);
                dc.fillRectangle(b[0], yv, b[1], base - yv);
            }
        }
        antiAlias(dc, false);

        // The day's "now" mark, at the right edge of the open bucket unless it is the last.
        var open = window.openBucket();
        if (window.period == Period.DAY && open >= 0 && open < n - 1) {
            dc.setColor(Colours.WHITE, Graphics.COLOR_TRANSPARENT);
            var up = Geometry.len(Timeline.NOW_UP, f.s);
            dc.fillRectangle(Timeline.edge(x, w, n, open + 1), base - up, 1, up + Geometry.len(Timeline.NOW_DOWN, f.s));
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
            for (var pass = 0; pass < 2; pass++) {
                var pa = 0.0;
                var p = [0.0, 0.0] as [Float, Float];
                var run = false;
                for (var k = 0; k < n; k++) {
                    var v = means[k];
                    if (v == 0) {
                        run = false;
                        continue;
                    }
                    var a = Timeline.midAngle(n, k);
                    var q = Timeline.point(cx, cy, a, Timeline.radius(v, lo, hi, gr, gd, inset));
                    var c = Colours.heartRate(v, colours, mip);
                    if (!run) {
                        if (pass == 1) {
                            square(dc, q[0], q[1], c);
                        }
                    } else if (pass == 0) {
                        if (!mip) {
                            dc.setColor(Colours.scaled(c, Colours.FILL), Graphics.COLOR_TRANSPARENT);
                            dc.fillPolygon([Timeline.point(cx, cy, pa, gr.toFloat()), Timeline.point(cx, cy, a, gr.toFloat()), q, p]
                                as Array<Graphics.Point2D>);
                        }
                    } else {
                        line(dc, p[0], p[1], q[0], q[1], c, Geometry.stroke(Timeline.CURVE_W, f.s));
                    }
                    pa = a;
                    p = q;
                    run = true;
                }
            }
        } else {
            var t = Timeline.trim(n);
            for (var k = 0; k < n; k++) {
                var v = means[k];
                if (v == 0) {
                    continue;
                }
                dc.setColor(Colours.heartRate(v, colours, mip), Graphics.COLOR_TRANSPARENT);
                dc.fillPolygon(Timeline.segment(cx, cy, Timeline.angle(n, k) + t, Timeline.angle(n, k + 1) - t,
                    Timeline.radius(v, lo, hi, gr, gd, inset), gr.toFloat()) as Array<Graphics.Point2D>);
            }
        }

        dc.setPenWidth(1);
        // The day's "now" mark, along the radius at the end of the open bucket.
        var open = window.openBucket();
        if (window.period == Period.DAY && open >= 0 && open < n - 1) {
            var a = Timeline.angle(n, open + 1);
            var p0 = Timeline.point(cx, cy, a, (gr + Geometry.len(Timeline.NOW_OUT, f.s)).toFloat());
            var p1 = Timeline.point(cx, cy, a, (gr - Geometry.len(Timeline.NOW_IN, f.s)).toFloat());
            dc.setColor(Colours.WHITE, Graphics.COLOR_TRANSPARENT);
            dc.drawLine(p0[0], p0[1], p1[0], p1[1]);
        }

        // The marks along the sweep, outside the base arc.
        var mr = (gr + Geometry.len(Timeline.MARK_DR, f.s)).toFloat();
        var r = Geometry.stroke(Timeline.DISK_R, f.s);
        dc.setColor(Colours.tick(mip), Graphics.COLOR_TRANSPARENT);
        for (var i = 0; i < marks.size(); i++) {
            var m = Timeline.point(cx, cy, (Timeline.START + marks[i] * Timeline.SWEEP).toFloat(), mr);
            dc.fillCircle(m[0], m[1], r);
        }

        // The ruler, just before the start: across the depth, with three marks on its far side
        // from the plot, lo at the bezel end and hi at the inner end.
        var ra = (Timeline.START - Timeline.RULER_DA).toFloat();
        var outer = Timeline.point(cx, cy, ra, gr.toFloat());
        var inner = Timeline.point(cx, cy, ra, (gr - gd).toFloat());
        dc.drawLine(outer[0], outer[1], inner[0], inner[1]);
        for (var i = 0; i <= 2; i++) {
            var rr = (gr - gd * i / 2.0).toFloat();
            var m0 = Timeline.point(cx, cy, ra - Timeline.RULER_TICK, rr);
            var m1 = Timeline.point(cx, cy, ra, rr);
            dc.drawLine(m0[0], m0[1], m1[0], m1[1]);
        }
        antiAlias(dc, false);
        var la = (ra - Timeline.RULER_LABEL_DA).toFloat();
        var dy = Geometry.len(Timeline.RULER_LABEL_DY, f.s);
        var pl = Timeline.point(cx, cy, la, (gr - Geometry.len(Timeline.RULER_LO_DR, f.s)).toFloat());
        var ph = Timeline.point(cx, cy, la, (gr - gd + Geometry.len(Timeline.RULER_HI_DR, f.s)).toFloat());
        text(dc, pl[0].toNumber(), pl[1].toNumber() + dy, lo.format("%d"), Graphics.TEXT_JUSTIFY_CENTER);
        text(dc, ph[0].toNumber(), ph[1].toNumber() + dy, hi.format("%d"), Graphics.TEXT_JUSTIFY_CENTER);

        // The times at the ends, in the opening.
        text(dc, f.labelStartX, f.labelBase, ends[0], Graphics.TEXT_JUSTIFY_CENTER);
        text(dc, f.labelEndX, f.labelBase, ends[1], Graphics.TEXT_JUSTIFY_CENTER);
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
        var n = window.n;
        var means = d.means;
        var pen = Geometry.stroke(Timeline.AOD_W, f.s);
        var px = 0.0;
        var py = 0.0;
        var run = false;
        antiAlias(dc, true);
        for (var k = 0; k < n; k++) {
            var v = means[k];
            if (v == 0) {
                run = false;
                continue;
            }
            var cx = Timeline.centreX(f.plotX, f.plotW, n, k);
            var cy = Timeline.y(v, sc[0], sc[1], f.plotY, f.plotH);
            if (run) {
                line(dc, px, py, cx, cy, Colours.ALWAYS_ON, pen);
            } else {
                square(dc, cx, cy, Colours.ALWAYS_ON);
            }
            px = cx;
            py = cy;
            run = true;
        }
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
        var n = window.n;
        var means = d.means;
        var pen = Geometry.stroke(Timeline.AOD_W, f.s);
        var inset = Geometry.stroke(Timeline.INSET, f.s);
        var p = [0.0, 0.0] as [Float, Float];
        var run = false;
        antiAlias(dc, true);
        for (var k = 0; k < n; k++) {
            var v = means[k];
            if (v == 0) {
                run = false;
                continue;
            }
            var q = Timeline.point(f.cx, f.cy, Timeline.midAngle(n, k), Timeline.radius(v, sc[0], sc[1], f.gaugeR, f.gaugeD, inset));
            if (run) {
                line(dc, p[0], p[1], q[0], q[1], Colours.ALWAYS_ON, pen);
            } else {
                square(dc, q[0], q[1], Colours.ALWAYS_ON);
            }
            p = q;
            run = true;
        }
        antiAlias(dc, false);
    }

    // ---------------------------------------------------------------- helpers

    // The 1 px base arc over the gauge's whole sweep.
    private function baseArc(dc as Graphics.Dc, colour as Number) as Void {
        dc.setColor(colour, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(1);
        dc.drawArc(frame.cx, frame.cy, frame.gaugeR, Graphics.ARC_CLOCKWISE,
            Timeline.arcDegrees(Timeline.START.toFloat()), Timeline.arcDegrees((Timeline.START + Timeline.SWEEP).toFloat()));
    }

    // A text of the axis, dim, on a baseline.
    private function text(dc as Graphics.Dc, x as Number, baseline as Number, s as String, justify as Number) as Void {
        var font = self.font;
        if (font == null) {
            return;
        }
        dc.setColor(Colours.dim(mip), Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, Layout.top(baseline, Graphics.getFontAscent(font)), font, s, justify as Graphics.TextJustification);
    }

    // The square a run of buckets starts with, 3 x 3 px at 416, centred on its point.
    private function square(dc as Graphics.Dc, x as Float, y as Float, colour as Number) as Void {
        var side = Geometry.stroke(Timeline.CURVE_W, frame.s);
        dc.setColor(colour, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(Math.round(x - side / 2.0).toNumber(), Math.round(y - side / 2.0).toNumber(), side, side);
    }

    private function line(dc as Graphics.Dc, x0 as Float, y0 as Float, x1 as Float, y1 as Float, colour as Number, pen as Number) as Void {
        dc.setColor(colour, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(pen);
        dc.drawLine(x0, y0, x1, y1);
    }

    private function antiAlias(dc as Graphics.Dc, on as Boolean) as Void {
        if (dc has :setAntiAlias) {
            dc.setAntiAlias(on);
        }
    }

}
