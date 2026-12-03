using Toybox.Graphics;

import Toybox.Lang;


// Draws the distribution (DESIGN.md §9) into a Dc, always in the centre layout's plot
// rectangle: the plot's buffer awake, the screen itself in always-on (§14.2). Thin: the bands,
// their minutes, every position and colour are asked of source/utils (Distribution, Timeline,
// Colours); this class only holds what one drawing needs and makes the calls. Plot fills in the
// fields and calls awake or lowPower.
//
// Everything it draws is a rectangle or a text, and both go through the face it is given
// (Face.colourAt, fillRectangleAt and drawTextAt), so that a test's recording face sees
// exactly what is drawn, where, in which font and colour.
class DistributionDraw {

    var frame as Layout.Frame;
    // The plot data, or null while there is none yet: then only the baseline is drawn (§13).
    var data as PlotData? = null;
    var bands as Number = Distribution.BPM_10;
    var range as Number = Distribution.FIXED;
    // The wearer's six thresholds (§9.2), Colours.zones.
    var zones as Array<Number> = Colours.DEFAULT_ZONES;
    var colours as Number = Colours.EMBER;
    var mip as Boolean = false;
    var font as Graphics.FontType?;
    var sink as Face?;
    // How many bars the last drawing drew, for the measurements.
    var drawn as Number = 0;

    function initialize(frame as Layout.Frame) {
        self.frame = frame;
    }

    // §9.3: the baseline, the bars in their bands' colours, the five ticks with the largest
    // band's duration at the top and 0 at the bottom, and the band limits (10 bpm) or the zones'
    // names under the baseline; "recording starts now" for an empty history.
    function awake(dc as Graphics.Dc) as Void {
        var f = frame;
        var x = f.plotX;
        var top = f.plotY;
        var w = f.plotW;
        var h = f.plotH;
        var base = top + h;
        rect(dc, x, base, w, 1, Colours.baseline(mip));
        var d = data;
        if (d == null) {
            return;
        }
        var dim = Colours.dim(mip);
        if (d.isEmpty()) {
            text(dc, x + w / 2, top + h / 2, Timeline.EMPTY_TEXT, Graphics.TEXT_JUSTIFY_CENTER, dim);
            return;
        }
        var limits = Distribution.limits(bands, range, zones, d.lowest, d.highest);
        var mins = Distribution.minutes(d.counts, bands, limits, zones);
        var nb = mins.size();
        var most = Distribution.largest(mins);

        for (var k = 0; k < nb; k++) {
            var bh = Distribution.height(mins[k], most, h);
            if (bh == 0) {
                continue;
            }
            var b = Distribution.bar(x, w, nb, k, f.s);
            rect(dc, b[0], base - bh, b[1], bh, Colours.of(Distribution.middle(limits, k), colours, mip, zones));
            drawn++;
        }

        // Five ticks on the left, as the timeline's; the largest band's time at the top, 0 at
        // the bottom.
        var tickLen = Geometry.stroke(Timeline.TICK_LEN, f.s);
        var tickX = x - Geometry.stroke(Timeline.TICK_GAP, f.s) - tickLen;
        var tick = Colours.tick(mip);
        for (var i = 0; i <= 4; i++) {
            rect(dc, tickX, base - PlotData.rounded(h * i, 4), tickLen, 1, tick);
        }
        var lx = x - Geometry.len(Timeline.VLABEL_DX, f.s);
        // Lower by the labels' gain / 2.8 in the development build's trial of their size (#52).
        var dy = Geometry.len(Timeline.VLABEL_DY, f.s) + Math.round(f.legendExtra / 2.8).toNumber();
        text(dc, lx, top + dy, Distribution.duration(most), Graphics.TEXT_JUSTIFY_RIGHT, dim);
        text(dc, lx, base + dy, "0", Graphics.TEXT_JUSTIFY_RIGHT, dim);

        // Under the baseline: the zones' names centred under their bands, or the band limits
        // under the boundaries, the first left-aligned to the plot's edge, the last
        // right-aligned, the others centred.
        var ly = base + Geometry.len(Timeline.HLABEL_DY, f.s) + f.legendDrop;
        if (bands == Distribution.ZONES) {
            for (var k = 0; k < nb; k++) {
                var mid = (Timeline.edge(x, w, nb, k) + Timeline.edge(x, w, nb, k + 1)) / 2;
                text(dc, mid, ly, Distribution.ZONE_NAMES[k], Graphics.TEXT_JUSTIFY_CENTER, dim);
            }
            return;
        }
        // A step of boundaries wide enough for the last limit, the widest (Distribution.step); a
        // label that would still run into the last one is dropped (Distribution.clearOf).
        var font = self.font;
        var lastText = limits[nb].format("%d");
        var lastWidth = (font != null) ? dc.getTextWidthInPixels(lastText, font) : 0;
        var marked = Distribution.labelled(nb, Distribution.step(w, nb, lastWidth, f.s));
        var lastLeft = x + w - lastWidth;
        for (var i = 0; i < marked.size(); i++) {
            var k = marked[i];
            var label = limits[k].format("%d");
            var at = Timeline.edge(x, w, nb, k);
            if (k == 0) {
                text(dc, at, ly, label, Graphics.TEXT_JUSTIFY_LEFT, dim);
            } else if (k == nb) {
                text(dc, at, ly, label, Graphics.TEXT_JUSTIFY_RIGHT, dim);
            } else if (font == null || Distribution.clearOf(at, dc.getTextWidthInPixels(label, font), lastLeft)) {
                text(dc, at, ly, label, Graphics.TEXT_JUSTIFY_CENTER, dim);
            }
        }
    }

    // §14.2: the outline of the bars as one stepped grey line, AOD_W thick and centred on its
    // path: up from the baseline at the plot's left edge, along the top of each band, down to
    // the baseline at its right edge, each step at a band boundary. Nothing filled, no colour,
    // no text, over the dim baseline. Every rectangle lies within the plot rectangle padded by
    // half the line, which the face's mask covers (Timeline.lowPowerBox).
    function lowPower(dc as Graphics.Dc) as Void {
        var f = frame;
        var x = f.plotX;
        var w = f.plotW;
        var h = f.plotH;
        var base = f.plotY + h;
        rect(dc, x, base, w, 1, Colours.BASELINE_AOD);
        var d = data;
        if (d == null || d.isEmpty()) {
            return;
        }
        var limits = Distribution.limits(bands, range, zones, d.lowest, d.highest);
        var mins = Distribution.minutes(d.counts, bands, limits, zones);
        var nb = mins.size();
        var most = Distribution.largest(mins);
        var pen = Geometry.stroke(Timeline.AOD_W, f.s);
        var half = pen / 2;
        var grey = Colours.ALWAYS_ON;
        var prev = base;
        for (var k = 0; k <= nb; k++) {
            var xk = Timeline.edge(x, w, nb, k);
            var yk = (k < nb) ? base - Distribution.height(mins[k], most, h) : base;
            if (yk != prev) {
                var y0 = (yk < prev) ? yk : prev;
                var y1 = (yk < prev) ? prev : yk;
                rect(dc, xk - half, y0 - half, pen, y1 - y0 + pen, grey);
            }
            if (k < nb) {
                rect(dc, xk - half, yk - half, Timeline.edge(x, w, nb, k + 1) - xk + pen, pen, grey);
                drawn++;
            }
            prev = yk;
        }
    }

    // A rectangle in a colour, through the face when there is one.
    private function rect(dc as Graphics.Dc, x as Number, y as Number, w as Number, h as Number, colour as Number) as Void {
        var face = sink;
        if (face != null) {
            face.colourAt(dc, colour);
            face.fillRectangleAt(dc, x, y, w, h);
        } else {
            dc.setColor(colour, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(x, y, w, h);
        }
    }

    // A text of the axis on a baseline, in the axis font, through the face when there is one.
    private function text(dc as Graphics.Dc, x as Number, baseline as Number, s as String, justify as Number,
                          colour as Number) as Void {
        var font = self.font;
        if (font == null) {
            return;
        }
        var top = Layout.top(baseline, Graphics.getFontAscent(font));
        var face = sink;
        if (face != null) {
            face.colourAt(dc, colour);
            face.drawTextAt(dc, x, top, font, s, justify);
        } else {
            dc.setColor(colour, Graphics.COLOR_TRANSPARENT);
            dc.drawText(x, top, font, s, justify as Graphics.TextJustification);
        }
    }

}
