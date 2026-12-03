using Toybox.Application.Properties;
using Toybox.Math;

import Toybox.Lang;


// The development build's Line sample (owner, 2026-12-03, #43), and the fit of the line the
// owner settled on (Saira Semi Condensed, the time at 52 px at 416, AM/PM and BPM under it):
// the line shows the current time and heart rate, or the widest line the watch's 12- or
// 24-hour setting can draw, so that the owner can judge the fit on the wrist at any hour; and
// the face's label and the log say whether that widest line stays inside its room in both
// layouts. No overrun is acceptable (owner, 2026-12-03).
//
// The sample is the devLineSample property, 0 or 1 (dev/resources-base), stepped through from
// the development menu's Line sample entry. The trial that chose the typeface and size (Line
// size, Line labels) is over and gone.
module DevLine {

    const SAMPLE_PROPERTY = "devLineSample";
    const SAMPLE_COUNT = 2;
    const SAMPLES = ["Current time", "Widest line"] as Array<String>;

    // The room (the mock's fit, DESIGN.md §6.2): in the centre layout the round screen less
    // MARGIN of s (10 px at 416), in the gauge layout the inside of the gauge (GR - GD). The
    // line's box runs from its digits' top (the cap height above the baseline) to PAD of s
    // (4 px) under the labels' baseline, from its leftmost to its rightmost part.
    const MARGIN = 0.024;
    const PAD = 0.010;

    function sample() as Number {
        var value = PropertyUtils.getPropertyElseDefault(SAMPLE_PROPERTY, 0);
        return (value instanceof Lang.Number && value >= 0 && value < SAMPLE_COUNT) ? value : 0;
    }

    // Steps to the other sample and tells the face, which measures its fonts again.
    function nextSample() as Number {
        try {
            Properties.setValue(SAMPLE_PROPERTY, (sample() + 1) % SAMPLE_COUNT);
        } catch (e) {
        }
        Face.settingsChanged();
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

    // The widest line in 12 or 24 hours, as the face draws it: a two-digit hour and a
    // three-digit heart rate, AM or PM under the time in 12 hours, BPM under the rate. Its
    // width follows the 12- or 24-hour setting alone, so the verdict does not change with the
    // time or the heart rate.
    function widest(f as Layout.Frame, is24Hour as Boolean, w as LineLayout.Widths) as Array<LineLayout.Op> {
        return LineLayout.awake(f.cx, f.lineBase, f.lineLabelBase, is24Hour ? "00:00" : "10:00",
            is24Hour ? null : "PM", "100", w);
    }

    // How a line fits its room: its width, and by how many pixels its box's farthest corner
    // reaches past the room (negative: the pixels to spare).
    function fit(f as Layout.Frame, round as Boolean, ops as Array<LineLayout.Op>, w as LineLayout.Widths) as [Number, Number] {
        var x = LineLayout.extent(ops, w);
        var margin = Geometry.len(MARGIN, f.s);
        if (!f.gauge && !round) {
            // A rectangle's centre layout has the screen's width, less the margin each side.
            var half = f.width / 2 - margin;
            var lo = f.cx - x[0];
            var hi = x[1] - f.cx;
            return [x[1] - x[0], ((lo > hi) ? lo : hi) - half];
        }
        var r = f.gauge ? f.gaugeR - f.gaugeD : f.s / 2 - margin;
        var ys = [f.lineBase - w.cap, f.lineLabelBase + Geometry.len(PAD, f.s)] as Array<Number>;
        var far = 0.0;
        for (var i = 0; i < 2; i++) {
            for (var j = 0; j < 2; j++) {
                var dx = (x[i] - f.cx).toFloat();
                var dy = (ys[j] - f.cy).toFloat();
                var d = Math.sqrt(dx * dx + dy * dy).toFloat();
                if (d > far) {
                    far = d;
                }
            }
        }
        return [x[1] - x[0], Math.ceil(far - r).toNumber()];
    }

    // Whether the widest line of a 12- or 24-hour watch fits both layouts, the centre's round
    // screen and the gauge's inside: the face's label says "wide" when it does not.
    function fitsBoth(width as Number, height as Number, round as Boolean, showStats as Boolean, is24Hour as Boolean,
        w as LineLayout.Widths) as Boolean {
        for (var layout = Layout.CENTRE; layout <= Layout.GAUGE; layout++) {
            var f = Layout.frame(width, height, layout, showStats);
            if (fit(f, round, widest(f, is24Hour, w), w)[1] > 0) {
                return false;
            }
        }
        return true;
    }

    // One line of the log: the layout, then the widest line's width in 24 and 12 hours and
    // how far it overruns (+) or what it has to spare (-), marked "!" when it overruns.
    function report(f as Layout.Frame, round as Boolean, w as LineLayout.Widths) as String {
        var out = "line " + (f.gauge ? "gauge" : "centre") + " " + f.width + "x" + f.height + ":";
        var hours = [true, false] as Array<Boolean>;
        for (var h = 0; h < 2; h++) {
            var r = fit(f, round, widest(f, hours[h], w), w);
            out += " " + (hours[h] ? "24h " : "12h ") + r[0] + " " + r[1].format("%+d") + ((r[1] > 0) ? "!" : "");
        }
        return out;
    }

}
