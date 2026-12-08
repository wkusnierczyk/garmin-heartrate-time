import Toybox.Lang;


// The distribution's arithmetic (DESIGN.md §9): the bands' limits for each scheme and range,
// the minutes in each band from the plot data's counts of minutes per heart rate (§16.7),
// where a band and its bar stand across the plot, which boundaries are labelled, and the
// duration at the top of the scale. Pure: the drawing (source/DistributionDraw.mc) asks here.
module Distribution {

    // The values of the `bands` setting (§15.1).
    enum {
        BPM_10,
        ZONES
    }

    // The values of the `distRange` setting (§15.1). Lite has the fixed range only
    // (Settings.derive).
    enum {
        FIXED,
        ADAPTIVE
    }

    // §9.1: the fixed range starts at 40, and a band of the 10 bpm scheme is 10 wide.
    const FROM = 40;
    const WIDTH = 10;
    // §9.1: the zones' six bands, below zone 1 and zones 1 to 5.
    const ZONE_NAMES = ["<Z1", "Z1", "Z2", "Z3", "Z4", "Z5"] as Array<String>;

    // §9.3, as fractions of s with the design's pixels at 416: a bar stands 1 px in from each
    // side of its band; labelled boundaries stand at least 1.5 times the last limit's width and
    // 6 px apart (step).
    const BAR_GAP = 0.0024;
    const LABEL_PAD = 0.0144;

    // §9.1, §9.2: the limits of the bands, from the first band's lower limit to the last
    // one's upper limit, so one more than there are bands. zones are the six thresholds of
    // UserProfile.getHeartRateZones (Colours.zones), whose last is the maximum heart rate.
    //   - 10 bpm, fixed: 40 to the maximum rounded up to the next 10 (190 for 185), in tens;
    //     at least one band, for a maximum at or under 40;
    //   - 10 bpm, adaptive (Premium): lo to hi of the timeline's scale (§7.3), in tens;
    //   - zones: 40 (the lower limit of <Z1, for its colour), then z[0] to z[4], then the
    //     maximum, z[5] (the upper limit of Z5, for its colour).
    // lowest and highest are the plot data's, used by the adaptive range only.
    function limits(bands as Number, range as Number, zones as Array<Number>, lowest as Number,
                    highest as Number) as Array<Number> {
        if (bands == ZONES) {
            return [FROM, zones[0], zones[1], zones[2], zones[3], zones[4], zones[5]] as Array<Number>;
        }
        var from = FROM;
        var to = ((zones[5] + WIDTH - 1) / WIDTH) * WIDTH;
        if (range == ADAPTIVE) {
            var sc = Timeline.scale(lowest, highest, false);
            from = sc[0];
            to = sc[1];
        }
        if (to <= from) {
            to = from + WIDTH;
        }
        var out = [] as Array<Number>;
        for (var v = from; v <= to; v += WIDTH) {
            out.add(v);
        }
        return out;
    }

    // §9.1, §9.2: the minutes in each band, from counts, the minutes per heart rate 0 to 255.
    // 10 bpm: band k is [limits[k], limits[k + 1]); a value under the first limit counts in
    // the first band, one at or over the last in the last. Zones: Colours.zoneOf, Garmin's
    // thresholds with the upper limit inclusive, so a value is below zone 1 under z[0] and in
    // zone 5 over z[4], however high.
    function minutes(counts as ByteArray, bands as Number, limits as Array<Number>,
                     zones as Array<Number>) as Array<Number> {
        var nb = limits.size() - 1;
        var out = new [nb] as Array<Number>;
        for (var k = 0; k < nb; k++) {
            out[k] = 0;
        }
        var from = limits[0];
        var last = nb - 1;
        for (var v = 1; v < 256; v++) {
            var c = PlotData.countOf(counts, v);
            if (c == 0) {
                continue;
            }
            var k;
            if (bands == ZONES) {
                k = Colours.zoneOf(v, zones);
            } else {
                k = (v < from) ? 0 : (v - from) / WIDTH;
                if (k > last) {
                    k = last;
                }
            }
            out[k] += c;
        }
        return out;
    }

    // The most minutes in a band, which the bars are scaled to: 0 when there are none.
    function largest(minutes as Array<Number>) as Number {
        var most = 0;
        for (var k = 0; k < minutes.size(); k++) {
            if (minutes[k] > most) {
                most = minutes[k];
            }
        }
        return most;
    }

    // §9.3: the heart rate a band is coloured by, the middle of its limits, rounded half up
    // (66.5 for <Z1 with zones from 93: 67).
    function middle(limits as Array<Number>, k as Number) as Number {
        return PlotData.rounded(limits[k] + limits[k + 1], 2);
    }

    // §9.3: how high a band's bar is, c / cmax of h, rounded; a band with minutes keeps one
    // pixel (as a timeline bar at the scale's floor does, §22), one without draws nothing.
    function height(c as Number, cmax as Number, h as Number) as Number {
        if (c <= 0 || cmax <= 0) {
            return 0;
        }
        var bh = PlotData.rounded(c * h, cmax);
        return (bh < 1) ? 1 : bh;
    }

    // A band's bar, [left, width]: from 1 px in from the band's left boundary to 1 px in from
    // its right one, the boundaries being Timeline.edge's, so that the bands share w exactly.
    function bar(x as Number, w as Number, nb as Number, k as Number, s as Number) as [Number, Number] {
        var gap = Geometry.stroke(BAR_GAP, s);
        var left = Timeline.edge(x, w, nb, k) + gap;
        var width = Timeline.edge(x, w, nb, k + 1) - gap - left;
        return [left, (width < 1) ? 1 : width];
    }

    // §9.3: every how many boundaries a limit is labelled, so that labels never meet at any
    // size of their font (#52, the mock's distRect): the fewest bands whose width, w / nb, holds
    // 1.5 times the last limit's width, lastWidth (the first label is left-aligned, so it takes a
    // whole width to the next one's half), and LABEL_PAD; at least 1. The last limit is not always
    // the widest label (in Saira at 21 px `100` is 34 px, as wide as `190`, and `200` 38): a
    // centred label that would still meet the last is dropped (clearOf), and
    // tools/check-font-config.py measures every range on every family.
    function step(w as Number, nb as Number, lastWidth as Number, s as Number) as Number {
        var need = nb * (3 * lastWidth + 2 * Geometry.len(LABEL_PAD, s));
        var st = (need + 2 * w - 1) / (2 * w);
        return (st < 1) ? 1 : st;
    }

    // §9.3: the boundaries of nb bands that carry a label, 0 to nb: the last always; one
    // before it when it is a multiple of step and at least step boundaries from the last, so
    // that no label runs into the last one.
    function labelled(nb as Number, step as Number) as Array<Number> {
        var out = [] as Array<Number>;
        for (var k = 0; k <= nb; k++) {
            if (k == nb || (k % step == 0 && nb - k >= step)) {
                out.add(k);
            }
        }
        return out;
    }

    // §9.3: whether a centred label, width wide at x, ends before limit, where the last label
    // starts, with a pixel between. The count of boundaries alone does not keep two three-digit
    // limits apart when the bands are narrow and their number even (the adaptive range from 30
    // to 250: 22 bands of 13.5 px at 416, 230 and 250 two bands apart): such a label is dropped
    // too (§22).
    function clearOf(x as Number, width as Number, limit as Number) as Boolean {
        return x - width / 2 + width < limit;
    }

    // §9.3: a duration in minutes as the top of the scale reads it: under an hour whole
    // minutes and m (45m); from an hour, hours and h, with one decimal under ten hours (2.5h)
    // and none from ten (11h). Rounded half up; a duration that rounds to ten hours reads 10h,
    // where the simulator's toFixed gives 10.0h (§22).
    function duration(m as Number) as String {
        if (m < 60) {
            return m.format("%d") + "m";
        }
        var tenths = PlotData.rounded(m, 6);
        if (tenths < 100) {
            return (tenths / 10).format("%d") + "." + (tenths % 10).format("%d") + "h";
        }
        return PlotData.rounded(m, 60).format("%d") + "h";
    }

}
