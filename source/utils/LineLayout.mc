using Toybox.Graphics;
using Toybox.Math;

import Toybox.Lang;


// The line as the owner settled it (2026-12-03, #43; DESIGN.md §6.2, §6.3; the design
// simulator's drawLine, mono and monoW): strings and widths in, what to draw out, with no
// screen. The face draws exactly these operations (Face.drawOps), and a test measures the
// same operations in the real fonts (LineDrawnTest), so what is tested is what is drawn.
//
// The line itself is the time, the heart and the heart rate, centred on cx on what is drawn:
// the time with as many hour digits as it has, the heart and the heart rate's digits as
// drawn. Under it, on a baseline of their own, AM or PM (on a 12-hour watch) is right-aligned
// to the minutes' right edge and BPM to the heart rate's; above it the date is right-aligned
// to the minutes' too. The labels take no width of the line.
//
// Every digit has a cell of one width, the widest of the ten digits in its font, and is
// drawn centred in it; a colon or a dash takes its own width. So the line's width follows
// how many digits the hour and the heart rate have, never which digits are shown: nothing
// moves when a digit changes, and the line moves by half a cell when the hour or the heart
// rate gains or loses a digit (or the reading becomes "--").
module LineLayout {

    // §6.2's gaps, as fractions of the time's em, so that they grow with it: 14 and 5 px at
    // 52 (the mock's 0.27 and 0.091 of the size).
    const GAP_HEART = 0.273;        // between the time and the heart
    const GAP_RATE = 0.091;         // between the heart and the heart rate
    // The heart's box, in hs: its own width (Heart.HALF_WIDTH twice, 1.635 hs) and a little.
    // The heart is as tall as the digits (Heart.unit).
    const HEART_BOX = 1.64;

    // What an operation draws.
    enum {
        CELLS,      // a text in cells, from x on (the time, the heart rate)
        TEXT,       // a text, justified at x (AM/PM, BPM, the date)
        HEART       // the heart, centred on x, its tip on the baseline
    }

    // What an operation is, which is also the font it is drawn in (Face.fontFor) and its
    // colour.
    enum {
        TIME,       // the time's font
        RATE,       // the figures'
        HEART_RATE, // the heart: no font
        MERIDIEM,   // the line's labels' font
        BPM,        // the line's labels' font
        DATE,       // the date's font
        VALUE       // low / avg / high's values (#48, Stats): the values' font, in cells
    }

    // What the fonts and the screen give: measured once, when the fonts are loaded.
    class Widths {
        var timeCell as Number = 0;         // the widest digit of the time's font
        var timeColon as Number = 0;
        var figureCell as Number = 0;       // the same for the heart rate's font
        var figureDash as Number = 0;
        var meridiem as Number = 0;         // the width of "AM" or "PM", the wider, in the labels' font
        var bpm as Number = 0;              // the width of "BPM" there
        var gapHeart as Number = 0;
        var gapRate as Number = 0;
        var heartBox as Number = 0;
        var heartUnit as Float = 0.0;       // hs, from the digits' cap height
        var cap as Number = 0;              // the digits' cap height, the heart's height
        var valueCell as Number = 0;        // the widest digit of low / avg / high's font (#48)

        function initialize() {
        }
    }

    // One thing to draw: what, as which part (and so in which font), at x on a baseline, with
    // a justification (Graphics.TEXT_JUSTIFY_*; a CELLS operation starts at x, a HEART is
    // centred on it).
    class Op {
        var kind as Number;
        var role as Number;
        var text as String;
        var x as Number;
        var base as Number;
        var justify as Number;

        function initialize(kind as Number, role as Number, text as String, x as Number, base as Number,
            justify as Number) {
            self.kind = kind;
            self.role = role;
            self.text = text;
            self.x = x;
            self.base = base;
            self.justify = justify;
        }
    }

    // The gaps and the heart for a time font of this em whose digits are cap high (Layout.em
    // and Layout.cap of its ascent); the font measures are the caller's to fill in.
    function widths(em as Number, cap as Number) as Widths {
        var w = new Widths();
        w.gapHeart = Geometry.len(GAP_HEART, em);
        w.gapRate = Geometry.len(GAP_RATE, em);
        w.cap = cap;
        w.heartUnit = Heart.unit(cap);
        w.heartBox = Math.round(HEART_BOX * w.heartUnit).toNumber();
        return w;
    }

    // The width of a text drawn in cells: `cell` for a digit, `other` for anything else (the
    // colon of a time, the dashes of a missing heart rate).
    function textWidth(text as String, cell as Number, other as Number) as Number {
        var chars = text.toCharArray();
        var total = 0;
        for (var i = 0; i < chars.size(); i++) {
            total += isDigit(chars[i]) ? cell : other;
        }
        return total;
    }

    // The centre of each character of such a text that starts at x: a digit's is the centre
    // of its cell, and depends on its place in the text alone.
    function centres(text as String, x as Number, cell as Number, other as Number) as Array<Number> {
        var chars = text.toCharArray();
        var out = new [chars.size()] as Array<Number>;
        for (var i = 0; i < chars.size(); i++) {
            var w = isDigit(chars[i]) ? cell : other;
            out[i] = x + w / 2;
            x += w;
        }
        return out;
    }

    // The width of the line itself: the time, the heart and the heart rate as drawn.
    function lineWidth(time as String, rate as String, w as Widths) as Number {
        return textWidth(time, w.timeCell, w.timeColon) + w.gapHeart + w.heartBox + w.gapRate
            + textWidth(rate, w.figureCell, w.figureDash);
    }

    // Where the time starts: the line centred on cx.
    function timeLeft(cx as Number, time as String, rate as String, w as Widths) as Number {
        return cx - lineWidth(time, rate, w) / 2;
    }

    // The minutes' right edge, which AM/PM and the date are right-aligned to.
    function timeRight(cx as Number, time as String, rate as String, w as Widths) as Number {
        return timeLeft(cx, time, rate, w) + textWidth(time, w.timeCell, w.timeColon);
    }

    // The line, awake: time is "H:MM" or "HH:MM"; meridiem "AM" or "PM", or null on a 24-hour
    // watch; rate the heart rate as drawn, digits or "--". base is the line's baseline and
    // labelBase that of AM/PM and BPM under it (Layout.Frame's lineBase, lineLabelBase).
    function awake(
        cx as Number, base as Number, labelBase as Number,
        time as String, meridiem as String?, rate as String, w as Widths
    ) as Array<Op> {
        var left = timeLeft(cx, time, rate, w);
        var right = left + textWidth(time, w.timeCell, w.timeColon);
        var heartLeft = right + w.gapHeart;
        var rateX = heartLeft + w.heartBox + w.gapRate;
        var rateRight = rateX + textWidth(rate, w.figureCell, w.figureDash);
        var ops = [
            new Op(CELLS, TIME, time, left, base, Graphics.TEXT_JUSTIFY_LEFT),
            new Op(HEART, HEART_RATE, "", heartLeft + w.heartBox / 2, base, Graphics.TEXT_JUSTIFY_CENTER),
            new Op(CELLS, RATE, rate, rateX, base, Graphics.TEXT_JUSTIFY_LEFT),
            new Op(TEXT, BPM, "BPM", rateRight, labelBase, Graphics.TEXT_JUSTIFY_RIGHT)
        ] as Array<Op>;
        if (meridiem != null) {
            ops.add(new Op(TEXT, MERIDIEM, meridiem, right, labelBase, Graphics.TEXT_JUSTIFY_RIGHT));
        }
        return ops;
    }

    // The always-on line (§14.2): the time alone, centred on cx, and on a 12-hour watch AM
    // or PM under it, right-aligned to the minutes, as awake.
    function lowPower(
        cx as Number, base as Number, labelBase as Number, time as String, meridiem as String?, w as Widths
    ) as Array<Op> {
        var width = textWidth(time, w.timeCell, w.timeColon);
        var left = cx - width / 2;
        var ops = [new Op(CELLS, TIME, time, left, base, Graphics.TEXT_JUSTIFY_LEFT)] as Array<Op>;
        if (meridiem != null) {
            ops.add(new Op(TEXT, MERIDIEM, meridiem, left + width, labelBase, Graphics.TEXT_JUSTIFY_RIGHT));
        }
        return ops;
    }

    // The date above the line, right-aligned to the minutes' right edge (owner, 2026-12-03):
    // it follows the line when the line moves by half a cell.
    function date(cx as Number, base as Number, text as String, time as String, rate as String, w as Widths) as Op {
        return new Op(TEXT, DATE, text, timeRight(cx, time, rate, w), base, Graphics.TEXT_JUSTIFY_RIGHT);
    }

    // The box of the operations, [left, right], each text taken at the width the measures
    // give it (AM or PM at the wider of the two): what the fit is worked out on.
    function extent(ops as Array<Op>, w as Widths) as [Number, Number] {
        var lo = 0;
        var hi = 0;
        for (var i = 0; i < ops.size(); i++) {
            var op = ops[i];
            var a;
            var b;
            if (op.kind == CELLS) {
                a = op.x;
                b = op.x + ((op.role == TIME) ? textWidth(op.text, w.timeCell, w.timeColon)
                    : textWidth(op.text, w.figureCell, w.figureDash));
            } else if (op.kind == HEART) {
                a = op.x - w.heartBox / 2;
                b = a + w.heartBox;
            } else {
                var width = (op.role == BPM) ? w.bpm : w.meridiem;
                a = (op.justify == Graphics.TEXT_JUSTIFY_RIGHT) ? op.x - width : op.x;
                b = a + width;
            }
            if (i == 0 || a < lo) {
                lo = a;
            }
            if (i == 0 || b > hi) {
                hi = b;
            }
        }
        return [lo, hi];
    }

    // The box the always-on mask covers over the time (DESIGN.md §14.2), [x, y, w, h], from
    // lowPower's operations: across, the time's left edge to its right (extent; AM or PM, under
    // it, ends at the minutes); down, from the highest top of the operations' font boxes (the
    // time's, since AM or PM stands under it) to the lowest bottom (AM/PM's, or the time's
    // without it); padded by pad all round. timeFont and labelFont are the
    // time's font and the line labels' as [ascent, height] (Graphics.getFontAscent,
    // Dc.getFontHeight). Everything the always-on line draws lies inside it (LineDrawnTest).
    function lowPowerBox(
        ops as Array<Op>, w as Widths, timeFont as [Number, Number], labelFont as [Number, Number], pad as Number
    ) as [Number, Number, Number, Number] {
        var across = extent(ops, w);
        var top = 0;
        var bottom = 0;
        var first = true;
        for (var i = 0; i < ops.size(); i++) {
            var op = ops[i];
            var font = (op.role == TIME) ? timeFont : labelFont;
            var a = Layout.top(op.base, font[0]);
            var b = a + font[1];
            if (first || a < top) {
                top = a;
            }
            if (first || b > bottom) {
                bottom = b;
            }
            first = false;
        }
        return [across[0] - pad, top - pad, across[1] - across[0] + 2 * pad, bottom - top + 2 * pad];
    }

    function isDigit(c as Char) as Boolean {
        return c >= '0' && c <= '9';
    }

}
