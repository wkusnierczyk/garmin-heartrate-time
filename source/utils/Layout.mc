using Toybox.Math;

import Toybox.Lang;


// Where the face's elements go (DESIGN.md §5), for both layouts and any screen: pure
// arithmetic on the screen's size, so it is tested without one. Text positions are
// baselines; a drawing call subtracts the font's ascent.
module Layout {

    // The values of the `layout` setting (DESIGN.md §15.1).
    enum {
        CENTRE,     // the plot in the centre, the date and the line above it
        GAUGE       // the timeline round the inside of the bezel, the rest in the centre
    }

    // §5.1, plot in the centre, as the mock of the settled line has it (owner, 2026-12-03,
    // #43) at 416: the line's baseline at 85 + its cap height (121), the date 10 above the
    // digits' top (75), the plot from 22 under the labels' baseline (167) to where it ended.
    const CENTRE_DATE = 0.180;
    const CENTRE_LINE = 0.291;
    const CENTRE_PLOT_X = 0.149;
    const CENTRE_PLOT_Y = 0.401;
    const CENTRE_PLOT_W = 0.712;
    const CENTRE_PLOT_H = 0.320;            // without the low/avg/high line
    const CENTRE_PLOT_H_STATS = 0.272;      // with it
    const CENTRE_STATS = 0.822;

    // §5.2, plot as a gauge: the line's block, the digits and the labels under them, centred
    // on cy (the baseline at 214); the date 12 above the digits' top (166), low/avg/high 40
    // under the labels' baseline (278), and the empty-history text 42 under that (320).
    const GAUGE_R = 0.481;
    const GAUGE_D = 0.106;
    const GAUGE_DATE = 0.399;
    const GAUGE_LINE = 0.514;
    const GAUGE_STATS = 0.668;
    const GAUGE_EMPTY = 0.769;
    // The gauge's two bottom lines (owner, 2026-12-03, #16): the period's ends and the scale,
    // each "from to to" with its "to" centred on cx, baselines 376 and 398 at 416, in Barlow
    // Semi Condensed Medium 16 (#52; 16/416 to five places, so that it rounds as the font
    // scaler does on every screen). In place of the end labels and the ruler.
    const GAUGE_ENDS = 0.9038;
    const GAUGE_SCALE = 0.9567;
    const ENDS_SIZE = 0.03846;

    // §6.1: the time's and the heart rate's size (52 at 416), in Saira Semi Condensed (owner,
    // 2026-12-03, #43); the half size of AM/PM and BPM (26) and the date's (22), in Barlow Semi
    // Condensed, as every label (#52). garmin-font-scaler makes the fonts at these sizes but rounds half to even, so
    // where a size falls on a half pixel (the time at 260, the labels at 360) the font is a
    // pixel under what Geometry.len gives: the line takes its em from its font (em), never
    // from these.
    const TIME_SIZE = 0.125;
    const LABEL_SIZE = 0.0625;
    const DATE_SIZE = 0.053;
    // §6.2: how far under the line's baseline AM/PM and BPM stand (24 at 416, the mock's
    // half size x 0.75 + 4).
    const LABEL_DROP = 0.058;
    // §6.7: the low/avg/high values (20 at 416) and the axis labels (14). The axis's is 14/416
    // to four places, so that it rounds as garmin-font-scaler rounds 14 x s / 416 on every
    // screen: 0.034 gave 10 px at 280 where the scaler makes 9 (tools/check-font-config.py).
    const VALUE_SIZE = 0.048;
    const AXIS_SIZE = 0.0337;
    // Below its baseline a Barlow Semi Condensed glyph reaches at most this much of its size
    // (the bitmaps' line height less their base: 5 of 22 at 416). The line's digits and
    // labels reach nothing below theirs.
    const DESCENT = 0.21;
    // Saira Semi Condensed's metrics per em, from its TTF (tools/check-font-config.py reads
    // both and compares): its ascender, 1.135, which ttf2bmp rounds up to the font's ascent
    // (60 at 52 px); and the digits' cap height, 0.688, the height of a flat digit's ink
    // above the baseline (36 at 52), which the heart's height follows. A round digit
    // overshoots it by a pixel at some sizes. tools/check-font-config.py measures it in
    // every bitmap of the time and the figures.
    const ASCENDER = 1.135;
    const CAP = 0.688;

    // One screen's positions and sizes, in pixels. What a layout does not have is 0.
    class Frame {
        var width as Number = 0;
        var height as Number = 0;
        var s as Number = 0;            // min(width, height)
        var cx as Number = 0;
        var cy as Number = 0;
        var gauge as Boolean = false;   // which layout this is

        // Baselines.
        var dateBase as Number = 0;
        var lineBase as Number = 0;
        var lineLabelBase as Number = 0;    // AM/PM and BPM, under the line (§6.2)
        var statsBase as Number = 0;    // low / avg / high (#16, #17)

        // The plot's rectangle, in the centre layout (#16, #17).
        var plotX as Number = 0;
        var plotY as Number = 0;
        var plotW as Number = 0;
        var plotH as Number = 0;

        // The gauge (#16): the radius a bar starts at, how far the highest value reaches
        // inwards, the baseline of "recording starts now", and the baselines of the two bottom
        // lines, the period's ends and the scale, with their size.
        var gaugeR as Number = 0;
        var gaugeD as Number = 0;
        var emptyBase as Number = 0;
        var endsBase as Number = 0;
        var scaleBase as Number = 0;
        var endsSize as Number = 0;

        // Text sizes, the font's em in pixels, as the design has them, for what is placed
        // against them. The line's own are read from its fonts (em), never from the frame.
        var dateSize as Number = 0;
        var valueSize as Number = 0;
        var axisSize as Number = 0;
        // How much larger the plot's small texts are than the design's axisSize, and how much
        // lower the labels under the plot's baseline stand: 0 but in the development build's
        // trial of their sizes (#52, resize).
        var legendExtra as Number = 0;
        var legendDrop as Number = 0;

        function initialize() {
        }
    }

    // Where a text's box starts for a baseline: Connect IQ places text by the top of the
    // font's box, and the design by the baseline (§4).
    function top(baseline as Number, ascent as Number) as Number {
        return baseline - ascent;
    }

    // The em of a line font from its ascent (Graphics.getFontAscent): ttf2bmp rounds the
    // ascent up from em x ASCENDER, so this gives the em back for every size the line's
    // fonts have (tools/check-font-config.py checks each).
    function em(ascent as Number) as Number {
        return Math.floor(ascent / ASCENDER).toNumber();
    }

    // The digits' cap height of a line font of this em, in whole pixels.
    function cap(size as Number) as Number {
        return Math.round(CAP * size).toNumber();
    }

    // How far a text of this size reaches below its baseline.
    function descent(size as Number) as Number {
        return Math.ceil(DESCENT * size).toNumber();
    }

    // The plot's small texts at `legend` px and the gauge's bottom lines at `ends` px, in place of
    // the frame's axisSize and endsSize: the development build's trial of their sizes (owner,
    // 2026-12-03, #52). The labels under the plot's baseline drop by what they gained, as the
    // mock's `y + h + 5 + L(14)`, and further when that would bring a capital's top (LABEL_CAP of
    // the size) within a pixel of the marks along the axis, which the mock's do at 2x; in the
    // centre layout the plot gives up as much height as they dropped and their descent grew,
    // so that their foot stays where it was. In the gauge the scale's line keeps its baseline
    // and the ends' line stands round(1.2 ends) above it. With the frame's own sizes, as Lite
    // and Premium pass them, it changes nothing.
    const LABEL_CAP = 0.7;

    function resize(f as Frame, legend as Number, ends as Number) as Void {
        var extra = legend - f.axisSize;
        if (extra > 0) {
            var s = f.s;
            var drop = Geometry.len(Timeline.HLABEL_DY, s);
            var lower = drop + extra;
            var clear = Geometry.len(Timeline.DISK_DY, s) + Geometry.stroke(Timeline.DISK_R, s) + 2
                + Math.round(LABEL_CAP * legend).toNumber();
            if (clear > lower) {
                lower = clear;
            }
            f.legendExtra = extra;
            f.legendDrop = lower - drop;
            if (!f.gauge) {
                f.plotH -= f.legendDrop + descent(legend) - descent(f.axisSize);
            }
            f.axisSize = legend;
        }
        if (f.gauge && ends != f.endsSize) {
            f.endsSize = ends;
            f.endsBase = f.scaleBase - Math.round(ends * 1.2).toNumber();
        }
    }

    // The frame of a screen. layout is the *derived* setting (Settings.derive), and showStats
    // the derived one too: the plot's height follows it alone, never the data.
    function frame(width as Number, height as Number, layout as Number, showStats as Boolean) as Frame {
        var f = new Frame();
        var s = Geometry.side(width, height);
        f.width = width;
        f.height = height;
        f.s = s;
        f.cx = width / 2;
        f.cy = height / 2;
        f.gauge = (layout == GAUGE);
        f.dateSize = Geometry.len(DATE_SIZE, s);
        f.valueSize = Geometry.len(VALUE_SIZE, s);
        f.axisSize = Geometry.len(AXIS_SIZE, s);
        if (f.gauge) {
            f.dateBase = Geometry.at(GAUGE_DATE, s, height);
            f.lineBase = Geometry.at(GAUGE_LINE, s, height);
            f.statsBase = Geometry.at(GAUGE_STATS, s, height);
            f.gaugeR = Geometry.len(GAUGE_R, s);
            f.gaugeD = Geometry.len(GAUGE_D, s);
            f.emptyBase = Geometry.at(GAUGE_EMPTY, s, height);
            f.endsBase = Geometry.at(GAUGE_ENDS, s, height);
            f.scaleBase = Geometry.at(GAUGE_SCALE, s, height);
            f.endsSize = Geometry.len(ENDS_SIZE, s);
        } else {
            f.dateBase = Geometry.at(CENTRE_DATE, s, height);
            f.lineBase = Geometry.at(CENTRE_LINE, s, height);
            f.statsBase = Geometry.at(CENTRE_STATS, s, height);
            f.plotX = Geometry.at(CENTRE_PLOT_X, s, width);
            f.plotY = Geometry.at(CENTRE_PLOT_Y, s, height);
            f.plotW = Geometry.len(CENTRE_PLOT_W, s);
            f.plotH = Geometry.len(showStats ? CENTRE_PLOT_H_STATS : CENTRE_PLOT_H, s);
        }
        f.lineLabelBase = f.lineBase + Geometry.len(LABEL_DROP, s);
        return f;
    }

}
