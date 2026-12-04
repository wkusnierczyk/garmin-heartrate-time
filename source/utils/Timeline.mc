using Toybox.Math;

import Toybox.Lang;


// The timeline's arithmetic (DESIGN.md §7.3, §8): the vertical scale, where a bucket and a
// value go in the centre layout (x and y) and in the gauge (angle and radius), the marks along
// the axis and the texts at its ends. Pure: the drawing (source/TimelineDraw.mc) asks here.
//
// Lengths are fractions of s, with the design's pixels at 416 beside them; angles are radians
// as the simulator has them, clockwise from 3 o'clock with y down (§4).
module Timeline {

    // The values of the `theme` setting (§15.1).
    enum {
        BARS,
        CURVE
    }

    // §8.1, the centre.
    const CURVE_W = 0.0072;         // 3 px: the curve's line, and the square a run starts with
    const AOD_W = 0.0063;           // 2.6 px, so 3: the always-on line, half of it masked (§14.2)
    const TICK_LEN = 0.0096;        // 4 px: a vertical tick, ending
    const TICK_GAP = 0.0024;        //   1 px left of the plot
    const VLABEL_DX = 0.022;        // 9 px: hi and lo, right-aligned this far left of the plot,
    const VLABEL_DY = 0.0192;       //   their baselines 8 px below their ticks (#52: 5 + 7 / 2.8)
    const DISK_R = 0.0048;          // 2 px: a mark along the axis
    const DISK_DY = 0.034;          // 14 px under the baseline
    // 33 px: the end labels' baseline under the plot's baseline, so that a capital's top (0.7 of
    // 21) stands 2 px under the marks along the axis (DISK_DY + DISK_R) (#52).
    const HLABEL_DY = 0.0793;
    // §8.2, the gauge.
    const START = 0.75 * Math.PI;   // 135 degrees: the lower left, the oldest
    const SWEEP = 1.5 * Math.PI;    // 270 degrees clockwise, open at the bottom
    const INSET = 0.0072;           // 3 px: how far in the lowest value still reaches
    const BAR_TRIM = 0.003;         // 0.17 degrees off each side of a bar, when n <= 96
    const MARK_DR = 0.012;          // 5 px: the marks' radius beyond GR
    // Both layouts: the day's "now" mark (owner, 2026-12-04, #75), a red disk (Colours.now) of
    // radius 3.5 px, its centre 9 px beyond the open bucket's bar or curve point: towards the
    // centre in the gauge, above it in the centre layout; with no data in that bucket yet, 9 px
    // inside the base arc or above the baseline. Not rounded: the disk is drawn anti-aliased.
    const NOW_GAP = 0.021635;       // 9 px
    const NOW_R = 0.008413;         // 3.5 px

    // §7.3: the scale from the lowest and the highest minute in the window, [lo, hi]: down and
    // up to tens, at least 40 apart; 40 to 120 for an empty history.
    function scale(lowest as Number, highest as Number, empty as Boolean) as [Number, Number] {
        if (empty) {
            return [40, 120];
        }
        var lo = (lowest / 10) * 10;
        var hi = ((highest + 9) / 10) * 10;
        if (hi - lo < 40) {
            hi = lo + 40;
        }
        return [lo, hi];
    }

    // --------------------------------------------------------------- the centre layout

    // Where bucket k starts across a plot w wide from x, in whole pixels: x + round(k w / n),
    // so that the n buckets share w exactly. The end of k is the start of k + 1.
    function edge(x as Number, w as Number, n as Number, k as Number) as Number {
        return x + (2 * k * w + n) / (2 * n);
    }

    // A bar's left edge and width (§8.1): as wide as its bucket less one black pixel when the
    // buckets are 3 px or wider, and touching otherwise.
    function bar(x as Number, w as Number, n as Number, k as Number) as [Number, Number] {
        var left = edge(x, w, n, k);
        var width = edge(x, w, n, k + 1) - left;
        if (w >= 3 * n && width > 1) {
            width -= 1;
        }
        return [left, width];
    }

    // The centre of bucket k, where the curve's point stands: x + (k + 0.5) w / n.
    function centreX(x as Number, w as Number, n as Number, k as Number) as Float {
        return x + (k + 0.5) * w / n;
    }

    // Y(v) = y + h - (v - lo) / (hi - lo) h: lo on the baseline at y + h, hi at the top.
    function y(v as Number, lo as Number, hi as Number, top as Number, h as Number) as Float {
        return top + h - (v - lo).toFloat() / (hi - lo) * h;
    }

    // ------------------------------------------------------------------- the gauge

    // The angle where bucket k starts; bucket k covers angle(k) to angle(k + 1).
    function angle(n as Number, k as Number) as Float {
        return (START + SWEEP * k / n).toFloat();
    }

    // The angle of bucket k's middle, where the curve's point stands.
    function midAngle(n as Number, k as Number) as Float {
        return (START + SWEEP * (k + 0.5) / n).toFloat();
    }

    // How much a bar is narrowed at each side: 0.003 rad when n <= 96, none for the week.
    function trim(n as Number) as Float {
        return (n <= 96) ? BAR_TRIM : 0.0;
    }

    // R(v) = GR - inset - (v - lo) / (hi - lo) (GD - inset): higher values reach further in,
    // the lowest still `inset` in from the base arc, the highest to GR - GD.
    function radius(v as Number, lo as Number, hi as Number, r as Number, depth as Number, inset as Number) as Float {
        return r - inset - (v - lo).toFloat() / (hi - lo) * (depth - inset);
    }

    // The point at angle a and radius r about (cx, cy).
    function point(cx as Number, cy as Number, a as Float, r as Float) as [Float, Float] {
        return [cx + r * Math.cos(a), cy + r * Math.sin(a)] as [Float, Float];
    }

    // A ring segment from a0 to a1 between the radii r0 and r1, as four corners: the arcs are
    // 4.5 degrees at the most (60 buckets), whose chord leaves the arc by 0.15 px at 200 px.
    function segment(cx as Number, cy as Number, a0 as Float, a1 as Float, r0 as Float, r1 as Float) as Array<[Float, Float]> {
        return [point(cx, cy, a0, r1), point(cx, cy, a1, r1), point(cx, cy, a1, r0), point(cx, cy, a0, r0)]
            as Array<[Float, Float]>;
    }

    // In Dc.drawArc's degrees, counter-clockwise from 3 o'clock, the design's angle a: the
    // gauge's start, 135 degrees, is 225, and its end, 45 degrees, is 315 (§4).
    function arcDegrees(a as Float) as Number {
        var d = Math.round(-a * 180.0 / Math.PI).toNumber() % 360;
        return (d < 0) ? d + 360 : d;
    }

    // ------------------------------------------------------------- along the axis

    // §8.1's horizontal marks, as fractions of the axis: the quarter points, but for the week,
    // whose marks stand at each local midnight inside the window, and the day, whose stand at
    // local 06:00, 12:00 and 18:00 (§7.4). Plot works out those minutes (Period.midnights,
    // Period.day) and passes them as `minutes`; only those strictly inside the window are
    // marked, none at the ends. The simulator's tickFracs marks a week that starts at local
    // midnight there too; the design has no mark at an end (§22).
    function marks(w as Period.Window, minutes as Array<Number>?) as Array<Float> {
        if ((w.period != Period.WEEK && w.period != Period.DAY) || minutes == null) {
            return [0.25, 0.5, 0.75] as Array<Float>;
        }
        var span = w.span();
        var out = [] as Array<Float>;
        for (var i = 0; i < minutes.size(); i++) {
            var m = minutes[i];
            if (m > w.start && m < w.start + span) {
                out.add((m - w.start).toFloat() / span);
            }
        }
        return out;
    }

    // What the always-on plot can light, as a box [x, y, w, h] for the mask (§14.2): the whole
    // screen in the gauge layout; in the centre layout the plot rectangle with its baseline,
    // padded by `pad` (more than half the line's width), which every point of the line lies in.
    function lowPowerBox(f as Layout.Frame, pad as Number) as [Number, Number, Number, Number] {
        if (f.gauge) {
            return [0, 0, f.width, f.height];
        }
        return [f.plotX - pad, f.plotY - pad, f.plotW + 2 * pad, f.plotH + 1 + 2 * pad];
    }

    // The local time of a minute, as the end labels need it: [day of week 1 (Sunday) to 7,
    // day of the month, month 1 to 12, hour 0 to 23, minute]. Plot reads it with Gregorian.info.
    typedef Local as [Number, Number, Number, Number, Number];

    // The time as an end label has it (§8.1): the clock of §6.4, with " AM" or " PM" after it
    // on a 12-hour watch.
    function clock(t as Local, is24Hour as Boolean) as String {
        var text = TimeText.hoursAndMinutes(t[3], t[4], is24Hour);
        return is24Hour ? text : text + " " + TimeText.meridiem(t[3]);
    }

    // The texts at the axis's two ends (§8.1), [start, end]: the hour's start and the current
    // time; the day's local midnights; the last 24 hours' start and the time the open bucket will
    // close, the time alone on a 12- or 24-hour watch (owner, 2026-12-03, #52: a weekday made the
    // gauge's first bottom line too wide); the week's first day and today, as day and month.
    // first is the local time of the window's start; last that of its end for the last 24
    // hours, and of the current minute for the hour and the week.
    function ends(period as Number, first as Local, last as Local, is24Hour as Boolean) as [String, String] {
        if (period == Period.HOUR) {
            return [clock(first, is24Hour), clock(last, is24Hour)];
        }
        if (period == Period.DAY) {
            return is24Hour ? ["00:00", "24:00"] : ["12:00 AM", "12:00 AM"];
        }
        if (period == Period.WEEK) {
            return [dayMonth(first), dayMonth(last)];
        }
        return [clock(first, is24Hour), clock(last, is24Hour)];
    }

    function dayMonth(t as Local) as String {
        return t[1].format("%d") + " " + DateText.MONTHS[DateText.wrap(t[2] - 1, 12)];
    }

    // ------------------------------------------------------------- the day's "now"

    // The centre of the day's "now" disk in the centre layout, the plot from x, w wide, top, h
    // high: over the middle of bucket k, NOW_GAP above its mean v's height (Timeline.y), or above
    // the baseline when v is 0, the bucket having no data yet.
    function nowCentre(x as Number, w as Number, n as Number, k as Number, v as Number, lo as Number, hi as Number,
                       top as Number, h as Number, s as Number) as [Float, Float] {
        var from = (v != 0) ? y(v, lo, hi, top, h) : (top + h).toFloat();
        return [centreX(x, w, n, k), from - NOW_GAP * s] as [Float, Float];
    }

    // The same in the gauge, about (cx, cy): at bucket k's middle angle, NOW_GAP in from its
    // mean v's radius (Timeline.radius), or from the base arc when v is 0.
    function nowGauge(cx as Number, cy as Number, n as Number, k as Number, v as Number, lo as Number, hi as Number,
                      r as Number, depth as Number, inset as Number, s as Number) as [Float, Float] {
        var from = (v != 0) ? radius(v, lo, hi, r, depth, inset) : r.toFloat();
        return point(cx, cy, midAngle(n, k), (from - NOW_GAP * s).toFloat());
    }

    // The disk's radius.
    function nowRadius(s as Number) as Float {
        return (NOW_R * s).toFloat();
    }

    // §13: what an empty history reads, in the plot's place.
    const EMPTY_TEXT = "recording starts now";

}
