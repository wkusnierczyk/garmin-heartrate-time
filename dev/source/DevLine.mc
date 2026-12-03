using Toybox.Application.Properties;
using Toybox.Math;

import Toybox.Lang;


// The line trial (#43), its second round: the development build draws the line, the time, the
// heart rate, AM/PM and BPM, awake and in always-on, in one of the owner's three candidates
// (2026-12-03), Saira Semi Condensed with the time at 48 and 50 px and Barlow Semi Condensed at
// 52 px at 416 (the em, as ttf2bmp's size is), AM/PM and BPM at half that; and with AM/PM, BPM,
// both or neither shown, so that the owner sees on the wrist what has to give for the line to
// fit. The fonts are dev/fonts' (416x416 only, the development build being for the epix Pro
// (Gen 2) 47 mm). The store builds keep the design's line, Barlow Condensed at 44 with both
// labels, until the choice is made.
//
// The choices are the devLineSize property, 0 to 2, and devLineLabels, 0 to 3
// (dev/resources-base), stepped through from the development menu's Line size and Line labels
// entries.
//
// The fit (fits, room) is the trial's too: a line wider than the room it has is drawn as it
// is, and the face's label and the log say so. No overrun is acceptable (owner, 2026-12-03).
module DevLine {

    const PROPERTY = "devLineSize";
    const COUNT = 3;

    // The time's size at 416, and its typeface, per entry. tools/check-font-config.py reads
    // SIZES, FACES and TYPEFACE_FILES to check dev/fonts.
    const SIZES = [48, 50, 52] as Array<Number>;
    const FACES = [0, 0, 1] as Array<Number>;
    const TYPEFACES = ["Saira", "Semi"] as Array<String>;
    const REFERENCE = 416;

    // Per typeface, from its TTF (tools/check-font-config.py reads both from the TTFs and
    // compares): the ascender and the digits' cap height, per em. Barlow's ascender is its em,
    // so a Barlow font's ascent is its size; Saira's is 1.135 em, so a Saira font at 48 has an
    // ascent of 55, and its digits are 0.688 em high, 33 px at 48.
    const ASCENDERS = [1.135, 1.0] as Array<Float>;
    const CAPS = [0.688, 0.70] as Array<Float>;

    // The labels the line shows (owner, 2026-12-03): both (the store builds' line), BPM
    // hidden, AM/PM hidden, neither. AM/PM is drawn on a 12-hour watch only, whatever this says.
    const LABELS_PROPERTY = "devLineLabels";
    const LABELS_COUNT = 4;
    const LABELS = ["AM/PM and BPM", "BPM hidden", "AM/PM hidden", "Both hidden"] as Array<String>;

    // The entry the property holds; anything else, a missing key included, is the first.
    function current() as Number {
        return stored(PROPERTY, COUNT);
    }

    // The labels' setting the property holds; anything else is the first, both shown.
    function labels() as Number {
        return stored(LABELS_PROPERTY, LABELS_COUNT);
    }

    function stored(key as String, count as Number) as Number {
        var value = PropertyUtils.getPropertyElseDefault(key, 0);
        return (value instanceof Lang.Number && value >= 0 && value < count) ? value : 0;
    }

    // Steps to the next entry, after the last back to the first, and tells the face, which
    // loads the fonts again. Returns the entry now chosen.
    function next() as Number {
        step(PROPERTY, COUNT);
        return current();
    }

    // The same for the labels.
    function nextLabels() as Number {
        step(LABELS_PROPERTY, LABELS_COUNT);
        return labels();
    }

    function step(key as String, count as Number) as Void {
        try {
            Properties.setValue(key, (stored(key, count) + 1) % count);
        } catch (e) {
        }
        Face.settingsChanged();
    }

    // The line's sample (owner, 2026-12-03): the real time and heart rate (the default), or the
    // widest line the watch's 12- or 24-hour setting can draw, whatever the hour, so that the
    // owner can judge the fit at any time of day. Only the line takes it, awake and in always-on;
    // the plot, the date and low / avg / high keep their real data.
    const SAMPLE_PROPERTY = "devLineSample";
    const SAMPLE_COUNT = 2;
    const SAMPLES = ["Current time", "Widest line"] as Array<String>;

    function sample() as Number {
        return stored(SAMPLE_PROPERTY, SAMPLE_COUNT);
    }

    function nextSample() as Number {
        step(SAMPLE_PROPERTY, SAMPLE_COUNT);
        return sample();
    }

    function sampleLabel(s as Number) as String {
        return SAMPLES[s];
    }

    // The widest time a 12- or 24-hour watch draws, from the widths of the ten digits' glyphs
    // in the time's font (index d, the digit d). Every digit has a cell of one width, so the
    // line's layout is the same for any time with as many hour digits; what differs is the ink,
    // and this is the time with the most of it: in 12 hours a two-digit hour, 10 to 12, and in
    // 24 hours 00 to 23, each with the widest minutes, 00 to 59.
    function widestTime(digits as Array<Number>, is24Hour as Boolean) as String {
        var best = -1;
        var hour = 0;
        var first = is24Hour ? 0 : 10;
        var last = is24Hour ? 23 : 12;
        for (var h = first; h <= last; h++) {
            var w = digits[h / 10] + digits[h % 10];
            if (w > best) {
                best = w;
                hour = h;
            }
        }
        return hour.format("%02d") + ":" + widestOf(digits, 0, 5).format("%d") + widestOf(digits, 0, 9).format("%d");
    }

    // The widest three-digit heart rate, 100 to 254 (HeartRate's valid range ends below 255),
    // from the widths of the ten digits' glyphs in the figures' font.
    function widestRate(digits as Array<Number>) as Number {
        var best = -1;
        var rate = 100;
        for (var r = 100; r < HeartRate.INVALID; r++) {
            var w = digits[r / 100] + digits[r / 10 % 10] + digits[r % 10];
            if (w > best) {
                best = w;
                rate = r;
            }
        }
        return rate;
    }

    // The widest digit from lo to hi, the lowest of equals.
    function widestOf(digits as Array<Number>, lo as Number, hi as Number) as Number {
        var d = lo;
        for (var i = lo + 1; i <= hi; i++) {
            if (digits[i] > digits[d]) {
                d = i;
            }
        }
        return d;
    }

    // Whether a labels' setting shows AM/PM, and BPM.
    function showsMeridiem(l as Number) as Boolean {
        return l == 0 || l == 1;
    }

    function showsBpm(l as Number) as Boolean {
        return l == 0 || l == 2;
    }

    // "Saira 48", "Saira 50", "Semi 52": what the menu and the log call an entry.
    function label(n as Number) as String {
        return TYPEFACES[FACES[n]] + " " + SIZES[n].format("%d");
    }

    // And a labels' setting.
    function labelsLabel(l as Number) as String {
        return LABELS[l];
    }

    // The digits' cap height of an entry's font with this ascent: the em, recovered from the
    // ascent as ttf2bmp rounded it up (floor(ascent / ascender), exact for these sizes), times
    // the cap height per em.
    function capHeight(n as Number, ascent as Number) as Number {
        var em = Math.floor(ascent / ASCENDERS[FACES[n]]).toNumber();
        return Math.round(CAPS[FACES[n]] * em).toNumber();
    }

    // The time's size as a fraction of s, as Layout.frameFor takes it.
    function size(n as Number) as Float {
        return SIZES[n].toFloat() / REFERENCE;
    }

    // The fonts of an entry: the time's, the figures' and the labels'.
    function fonts(n as Number) as [ResourceId, ResourceId, ResourceId] {
        switch (n) {
            case 1: return [Rez.Fonts.TimeSa50, Rez.Fonts.FiguresSa50, Rez.Fonts.LabelsSa50];
            case 2: return [Rez.Fonts.TimeS52, Rez.Fonts.FiguresS52, Rez.Fonts.LabelsS52];
        }
        return [Rez.Fonts.TimeSa48, Rez.Fonts.FiguresSa48, Rez.Fonts.LabelsSa48];
    }

    // The widest line in 12 or 24 hours with a labels' setting: a two-digit hour and a
    // three-digit heart rate (10:00 to 12:59 in 12 hours). Its width follows the 12- or 24-hour
    // setting and the labels alone (DESIGN.md §6.2), so the verdict does not change with the
    // time or the heart rate.
    function widest(cx as Number, is24Hour as Boolean, l as Number, w as LineLayout.Widths) as LineLayout.Plan {
        return LineLayout.awake(cx, is24Hour ? "00:00" : "10:00", !is24Hour && showsMeridiem(l), "100", showsBpm(l), w);
    }

    // The room the line has: the width of the free circle round the centre, of radius r, at
    // the line's row farthest from the centre, from its top (the digits' and the heart's cap
    // height above the baseline) to its baseline. The digits, AM/PM and BPM have no descent.
    // In the gauge layout the circle is the inside of the gauge, where its highest values
    // reach; in the centre layout it is the round screen. On a rectangular screen the centre
    // layout has the screen's width. 0 when the line's rows are outside the circle.
    function room(f as Layout.Frame, round as Boolean, cap as Number) as Number {
        if (!f.gauge && !round) {
            return f.width;
        }
        var r = f.gauge ? f.gaugeR - f.gaugeD : f.s / 2;
        var dy = (f.lineBase - cap - f.cy).abs();
        var below = (f.lineBase - f.cy).abs();
        if (below > dy) {
            dy = below;
        }
        if (dy >= r) {
            return 0;
        }
        return 2 * Math.sqrt(r * r - dy * dy).toNumber();
    }

    // Whether a line, as LineLayout placed it, stands inside its room, centred on cx.
    function fits(p as LineLayout.Plan, cx as Number, room as Number) as Boolean {
        return p.left >= cx - room / 2 && p.left + p.width <= cx + room / 2;
    }

    // Whether the widest line of a 12- or 24-hour watch with a labels' setting fits both
    // layouts, the centre's round screen and the gauge's inside: the face's label says
    // "wide" when it does not, whichever layout is drawn.
    function fitsBoth(
        width as Number, height as Number, round as Boolean, showStats as Boolean,
        n as Number, is24Hour as Boolean, l as Number, w as LineLayout.Widths
    ) as Boolean {
        for (var layout = Layout.CENTRE; layout <= Layout.GAUGE; layout++) {
            var f = Layout.frameFor(width, height, layout, showStats, size(n));
            if (!fits(widest(f.cx, is24Hour, l, w), f.cx, room(f, round, w.cap))) {
                return false;
            }
        }
        return true;
    }

    // One line of the log: the entry, the labels, the layout and the room, then the widest
    // line's width in 24 and 12 hours, each marked "!" when it does not fit.
    function report(n as Number, l as Number, f as Layout.Frame, round as Boolean, w as LineLayout.Widths) as String {
        var room = room(f, round, w.cap);
        var out = "line " + label(n) + ", " + labelsLabel(l) + ", " + (f.gauge ? "gauge" : "centre")
            + " room " + room + ":";
        var hours = [true, false] as Array<Boolean>;
        for (var h = 0; h < 2; h++) {
            var p = widest(f.cx, hours[h], l, w);
            out += " " + (hours[h] ? "24h " : "12h ") + p.width + (fits(p, f.cx, room) ? "" : "!");
        }
        return out;
    }

}
