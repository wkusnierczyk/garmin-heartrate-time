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

    // §5.1, plot in the centre.
    const CENTRE_DATE = 0.183;
    const CENTRE_LINE = 0.279;
    const CENTRE_PLOT_X = 0.149;
    const CENTRE_PLOT_Y = 0.337;
    const CENTRE_PLOT_W = 0.712;
    const CENTRE_PLOT_H = 0.385;            // without the low/avg/high line
    const CENTRE_PLOT_H_STATS = 0.337;      // with it
    const CENTRE_STATS = 0.822;

    // §5.2, plot as a gauge.
    const GAUGE_R = 0.481;
    const GAUGE_D = 0.106;
    const GAUGE_DATE = 0.413;
    const GAUGE_LINE = 0.514;
    const GAUGE_STATS = 0.620;
    const GAUGE_EMPTY = 0.721;
    const GAUGE_LABELS = 0.913;
    const GAUGE_LABEL_DX = 0.159;

    // §6.1: the time's size, and the half size of AM/PM, BPM and the date.
    const TIME_SIZE = 0.106;
    const SMALL_SIZE = 0.053;
    // §6.7: the low/avg/high values (20 at 416) and the axis labels (14). The axis's is 14/416
    // to four places, so that it rounds as garmin-font-scaler rounds 14 x s / 416 on every
    // screen: 0.034 gave 10 px at 280 where the scaler makes 9 (tools/check-font-config.py).
    const VALUE_SIZE = 0.048;
    const AXIS_SIZE = 0.0337;
    // Below its baseline a Barlow Condensed glyph reaches at most this much of its size
    // (the bitmaps' line height less their base: 9 of 44 at 416).
    const DESCENT = 0.21;
    // The digits' cap height, the height of a flat digit's ink above the baseline, as a
    // share of the font's size: Barlow's 700 units of 1000, in Barlow Condensed and Barlow
    // Semi Condensed alike (their OS/2 cap height). A round digit overshoots it by a pixel
    // at some sizes. tools/check-font-config.py measures it in every bitmap of the time and
    // the figures. The line-size trial's Saira Semi Condensed has its own (DevLine.CAPS); the
    // date's rise in frameFor takes Barlow's for it too, within a pixel.
    const CAP = 0.70;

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
        var statsBase as Number = 0;    // low / avg / high (#16, #17)

        // The plot's rectangle, in the centre layout (#16, #17).
        var plotX as Number = 0;
        var plotY as Number = 0;
        var plotW as Number = 0;
        var plotH as Number = 0;

        // The gauge (#16): the radius a bar starts at, how far the highest value reaches
        // inwards, the baseline of "recording starts now", and the start and end labels.
        var gaugeR as Number = 0;
        var gaugeD as Number = 0;
        var emptyBase as Number = 0;
        var labelBase as Number = 0;
        var labelStartX as Number = 0;
        var labelEndX as Number = 0;

        // Text sizes, the font's em in pixels.
        var timeSize as Number = 0;
        var smallSize as Number = 0;
        var valueSize as Number = 0;
        var axisSize as Number = 0;

        function initialize() {
        }
    }

    // Where a text's box starts for a baseline: Connect IQ places text by the top of the
    // font's box, and the design by the baseline (§4).
    function top(baseline as Number, ascent as Number) as Number {
        return baseline - ascent;
    }

    // The digits' cap height for a font of this size, in whole pixels. A bitmap font's
    // ascent is its size (tools/check-font-config.py), so this is also the cap height of a
    // loaded font from Graphics.getFontAscent.
    function cap(size as Number) as Number {
        return Math.round(CAP * size).toNumber();
    }

    // How far a text of this size reaches below its baseline.
    function descent(size as Number) as Number {
        return Math.ceil(DESCENT * size).toNumber();
    }

    // The frame of a screen. layout is the *derived* setting (Settings.derive), and showStats
    // the derived one too: the plot's height follows it alone, never the data.
    function frame(width as Number, height as Number, layout as Number, showStats as Boolean) as Frame {
        return frameFor(width, height, layout, showStats, TIME_SIZE);
    }

    // The same with the time at another size, a fraction of s: the development build's
    // line-size trial (#43). AM/PM and BPM are half the time's size, and the date keeps
    // its distance from the top of the digits, so it moves up by what the digits grow.
    // Everything else stays where the design has it.
    function frameFor(
        width as Number, height as Number, layout as Number, showStats as Boolean, timeSize as Float
    ) as Frame {
        var f = new Frame();
        var s = Geometry.side(width, height);
        f.width = width;
        f.height = height;
        f.s = s;
        f.cx = width / 2;
        f.cy = height / 2;
        f.gauge = (layout == GAUGE);
        f.timeSize = Geometry.len(timeSize, s);
        f.smallSize = Geometry.len(timeSize * SMALL_SIZE / TIME_SIZE, s);
        f.valueSize = Geometry.len(VALUE_SIZE, s);
        f.axisSize = Geometry.len(AXIS_SIZE, s);
        var rise = cap(f.timeSize) - cap(Geometry.len(TIME_SIZE, s));
        if (f.gauge) {
            f.dateBase = Geometry.at(GAUGE_DATE, s, height) - rise;
            f.lineBase = Geometry.at(GAUGE_LINE, s, height);
            f.statsBase = Geometry.at(GAUGE_STATS, s, height);
            f.gaugeR = Geometry.len(GAUGE_R, s);
            f.gaugeD = Geometry.len(GAUGE_D, s);
            f.emptyBase = Geometry.at(GAUGE_EMPTY, s, height);
            f.labelBase = Geometry.at(GAUGE_LABELS, s, height);
            var dx = Geometry.len(GAUGE_LABEL_DX, s);
            f.labelStartX = f.cx - dx;
            f.labelEndX = f.cx + dx;
        } else {
            f.dateBase = Geometry.at(CENTRE_DATE, s, height) - rise;
            f.lineBase = Geometry.at(CENTRE_LINE, s, height);
            f.statsBase = Geometry.at(CENTRE_STATS, s, height);
            f.plotX = Geometry.at(CENTRE_PLOT_X, s, width);
            f.plotY = Geometry.at(CENTRE_PLOT_Y, s, height);
            f.plotW = Geometry.len(CENTRE_PLOT_W, s);
            f.plotH = Geometry.len(showStats ? CENTRE_PLOT_H_STATS : CENTRE_PLOT_H, s);
        }
        return f;
    }

}
