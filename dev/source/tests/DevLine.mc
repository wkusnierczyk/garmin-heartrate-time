using Toybox.Math;

import Toybox.Lang;


// The fit of the line the owner settled on (Saira Semi Condensed, the time at 52 px at 416, AM/PM
// under it, #43; no BPM under the heart rate since #91): whether the widest line the watch's 12- or 24-hour setting can draw stays
// inside its room in both layouts. No overrun is acceptable (owner, 2026-12-03). The Line sample
// that drew that widest line on the face is gone (owner, 2026-12-04, #15: the memory it took), and
// so, since the line fits both layouts on the watch (2026-12-04, 8 px to spare in each), is the
// face's check of it at every change of the settings, with its label "· wide" and its log lines
// (#78: the memory). The arithmetic stays, beside the tests that alone use it (:test), which
// measure the fit with the real fonts (DevLineTest), and for tools/check-font-config.py, which reads
// MARGIN and PAD here and works the fit out for every family from the bitmaps.
(:test)
module DevLine {

    // The room (the mock's fit, DESIGN.md §6.2): in the centre layout the round screen less
    // MARGIN of s (10 px at 416), in the gauge layout the inside of the gauge (GR - GD). The
    // line's box runs from its digits' top (the cap height above the baseline) to PAD of s
    // (4 px) under the labels' baseline, from its leftmost to its rightmost part. A 24-hour
    // line has nothing under it since BPM went (#91), and is held to the same box as a
    // 12-hour one, with PM under it: never less than what it draws, and as wide.
    const MARGIN = 0.024;
    const PAD = 0.010;

    // The widest line in 12 or 24 hours, as the face draws it: a two-digit hour and a
    // three-digit heart rate, AM or PM under the time in 12 hours. Its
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
