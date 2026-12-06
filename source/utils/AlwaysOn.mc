using Toybox.Graphics;
using Toybox.Math;

import Toybox.Lang;


// The always-on block (DESIGN.md §14.2; the owner's pick, mock round 2, 2026-12-04, #67): the
// time over the heart rate, both figures in the always-on figures' font (Saira Semi Condensed
// SemiBold, 90 at 416), right-aligned to one edge; AM or PM (12-hour only) in the always-on
// labels' font (SemiBold, 45) on the time's baseline, a small gap after that edge; a heart before
// the heart rate; the whole block centred on the screen. No BPM after the heart rate (owner,
// 2026-12-06, #91: it went from the awake line and from here as visual noise). Strings
// and measures in, what to draw out, with no screen: the face draws exactly these operations
// (Face.drawAlwaysOn), and LowPowerTest draws them through the face in the real fonts.
//
// The figures keep the face's fixed cells (§6.3): every digit centred in a cell of the widest
// digit's width, a colon or a dash its own width, so that a digit keeps its place whatever the
// others are. The block stands still but for the digits' count (owner, 2026-12-04, #67): it is
// centred on its widest form for the hour's number of digits (on a 12-hour watch one or two; on a
// 24-hour one always two) and the heart rate's class (three digits, or fewer and "--"), so that it
// can move only at 9:59 to 10:00 and 12:59 to 1:00 and when the heart rate crosses 99 and 100, and
// a shorter form stands off the exact centre by a few pixels at most (DESIGN.md §14.2). Across, the widest form runs from its first glyph's own box
// (not its cell: a 1 is narrower than its cell) to the figures' right edge, or on a 12-hour watch
// to AM's or PM's end; down, from the time's digits' top (their cap height above the baseline) to
// the heart rate's baseline.
//
// AM or PM stands as the mock has it, by its ink (owner, 2026-12-04): its ink starts GAP_LABELS
// after the ink of the widest last digit (the one reaching furthest right in its cell,
// DIGIT_RIGHT short of the cell's end), and it is drawn its first letter's left bearing (LEFT_A,
// LEFT_P) further left, so that AM's ink and PM's start in one column. The bitmaps give no ink at
// run time: these are fractions of the em, which tools/check-font-config.py holds to every
// family's bitmaps within a pixel.
//
// Every length follows the fonts' em, read from their ascent (Layout.em), as the line's do, so
// the block scales with the fonts on every screen.
module AlwaysOn {

    // The mock's gaps (round 2): between the time's baseline and the heart rate's digits' top,
    // 0.22 of the figures' em (20 px at 90); from the figures' ink to the labels' ink, 0.28 of the
    // labels' em (13 at 45).
    const GAP_LINES = 0.22;
    const GAP_LABELS = 0.28;
    // The heart: as tall as the mock's (0.62 x 0.78 of the em: 44 px at 90), its middle at half
    // the digits' cap height, and this far left of the heart rate's first glyph (0.17 of the
    // em, 15 px at 90: the mock's 11 px gap to the heart's box and the box's 4.5 px margin).
    const HEART_HEIGHT = 0.4836;
    const HEART_GAP = 0.17;
    // Saira Semi Condensed SemiBold's ink, measured in the bitmaps (alpha of half or more): the
    // furthest any digit's ink reaches in its cell falls this short of the cell's end (a 4, 4 px
    // at 90), in the figures' em; and the left bearings of A (1 px at 45) and of P (3 px), in
    // the labels' em.
    const DIGIT_RIGHT = 0.045;
    const LEFT_A = 0.022;
    const LEFT_P = 0.072;

    // What the fonts give, measured once when they are loaded (Face.measureAlwaysOn), and the
    // lengths that follow from their em.
    class Measures {
        var em as Number = 0;               // the figures' font's em (90 at 416)
        var cap as Number = 0;              // its digits' cap height (Layout.cap)
        var cell as Number = 0;             // the widest digit
        var digits as Array<Number> = [] as Array<Number>;  // each digit's own width, 0 to 9
        var colon as Number = 0;
        var dash as Number = 0;
        var am as Number = 0;               // AM's and PM's widths, in the labels' font
        var pm as Number = 0;
        var gapLines as Number = 0;
        var gapLabels as Number = 0;
        var heartGap as Number = 0;
        var heartH as Number = 0;           // the heart's height, its tip to its lobes' top
        var heartUnit as Float = 0.0;       // Heart's hs for that height
        var heartW as Number = 0;           // the heart's width, its polygon's rounded up to even
        var digitRight as Number = 0;       // DIGIT_RIGHT, LEFT_A and LEFT_P in pixels
        var leftA as Number = 0;
        var leftP as Number = 0;

        function initialize() {
        }
    }

    // The lengths for a figures' font of this em and a labels' font of that em; the widths
    // are the caller's to fill in.
    function measures(em as Number, labelEm as Number) as Measures {
        var m = new Measures();
        m.em = em;
        m.cap = Layout.cap(em);
        m.gapLines = Geometry.len(GAP_LINES, em);
        m.gapLabels = Geometry.len(GAP_LABELS, labelEm);
        m.heartGap = Geometry.len(HEART_GAP, em);
        m.heartH = Geometry.len(HEART_HEIGHT, em);
        m.heartUnit = Heart.unit(m.heartH);
        m.heartW = 2 * Math.ceil(Heart.HALF_WIDTH * m.heartUnit).toNumber();
        m.digitRight = Geometry.len(DIGIT_RIGHT, em);
        m.leftA = Geometry.len(LEFT_A, labelEm);
        m.leftP = Geometry.len(LEFT_P, labelEm);
        return m;
    }

    // How far into its cell a digit starts to be drawn: it is drawn centred in its cell
    // (LineLayout.centres, Graphics.TEXT_JUSTIFY_CENTER), from cell / 2 - width / 2.
    function leadOf(digit as Number, m as Measures) as Number {
        return m.cell / 2 - m.digits[digit] / 2;
    }

    // The same for a text in cells, by its first character; 0 for a dash, which fills its own.
    function lead(text as String, m as Measures) as Number {
        var c = text.toCharArray()[0];
        return LineLayout.isDigit(c) ? leadOf(c.toNumber() - '0'.toNumber(), m) : 0;
    }

    // The widest the figures can be drawn, from the first glyph's own box to the cells' right
    // edge: the time (on a 24-hour watch two hour digits, a 0, 1 or 2 first; on a 12-hour one with
    // two, a 1 first, or with one, any of 1 to 9), or the heart and the heart rate (three digits, a
    // 1 or a 2 first, since HeartRate.valid stops below 255; or else two digits, any first, which
    // "--" and one digit never pass), whichever is wider.
    function figuresWidest(twelve as Boolean, oneDigitHour as Boolean, threeDigitRate as Boolean, m as Measures)
        as Number {
        var anyFirst = leadOf(1, m);
        for (var d = 2; d <= 9; d++) {
            anyFirst = minimum(anyFirst, leadOf(d, m));
        }
        var first;
        var time;
        if (twelve && oneDigitHour) {
            time = 3 * m.cell + m.colon - anyFirst;
        } else {
            first = twelve ? leadOf(1, m) : minimum(minimum(leadOf(0, m), leadOf(1, m)), leadOf(2, m));
            time = 4 * m.cell + m.colon - first;
        }
        var rate = (threeDigitRate ? 3 * m.cell - minimum(leadOf(1, m), leadOf(2, m)) : 2 * m.cell - anyFirst)
            + m.heartGap + m.heartW;
        return (time > rate) ? time : rate;
    }

    // How far AM's or PM's drawn box reaches right of the column its ink starts in, the further
    // of the two.
    function labelsRight(m as Measures) as Number {
        return maximum(m.am - m.leftA, m.pm - m.leftP);
    }

    // The width of the widest form, which places the block: the figures, and on a 12-hour watch
    // AM or PM after them, from the widest last digit's ink GAP_LABELS on.
    function widest(twelve as Boolean, oneDigitHour as Boolean, threeDigitRate as Boolean, m as Measures) as Number {
        var figures = figuresWidest(twelve, oneDigitHour, threeDigitRate, m);
        return twelve ? figures - m.digitRight + m.gapLabels + labelsRight(m) : figures;
    }

    // The block centred on (cx, cy): time "H:MM" or "HH:MM"; meridiem "AM" or "PM", or null on
    // a 24-hour watch; rate the heart rate as drawn, digits or "--" (HeartRate.text). Placed by
    // its widest form for the hour's number of digits and the heart rate's class. In the order
    // drawn: the time, AM or PM, the heart, the heart rate. The roles are LineLayout's: TIME and
    // RATE in the figures' font, MERIDIEM in the labels'.
    function ops(cx as Number, cy as Number, time as String, meridiem as String?, rate as String, m as Measures)
        as Array<LineLayout.Op> {
        var twelve = meridiem != null;
        var oneDigitHour = time.length() == 4;
        var threeDigitRate = rate.length() == 3;
        var right = cx - widest(twelve, oneDigitHour, threeDigitRate, m) / 2
            + figuresWidest(twelve, oneDigitHour, threeDigitRate, m);
        var timeW = LineLayout.textWidth(time, m.cell, m.colon);
        var rateW = LineLayout.textWidth(rate, m.cell, m.dash);
        var base = cy - (2 * m.cap + m.gapLines) / 2 + m.cap;
        var rateBase = base + m.gapLines + m.cap;
        var rateX = right - rateW;
        // The heart's tip, its middle at half the digits' height.
        var heartTip = rateBase - m.cap / 2 + m.heartH / 2;
        var ops = [new LineLayout.Op(LineLayout.CELLS, LineLayout.TIME, time, right - timeW, base, Graphics.TEXT_JUSTIFY_LEFT)]
            as Array<LineLayout.Op>;
        if (meridiem != null) {
            var column = right - m.digitRight + m.gapLabels;
            var left = meridiem.equals("AM") ? m.leftA : m.leftP;
            ops.add(new LineLayout.Op(LineLayout.TEXT, LineLayout.MERIDIEM, meridiem, column - left, base,
                Graphics.TEXT_JUSTIFY_LEFT));
        }
        ops.add(new LineLayout.Op(LineLayout.HEART, LineLayout.HEART_RATE, "", rateX + lead(rate, m) - m.heartGap - m.heartW / 2,
            heartTip, Graphics.TEXT_JUSTIFY_CENTER));
        ops.add(new LineLayout.Op(LineLayout.CELLS, LineLayout.RATE, rate, rateX, rateBase, Graphics.TEXT_JUSTIFY_LEFT));
        return ops;
    }

    // The box the always-on mask covers (§14.2), [x, y, w, h]: exactly what ops draws, padded
    // by pad all round. Across, every operation as it is drawn: a text in cells from its first
    // glyph's left (lead) to its cells' end; AM and PM their own widths; the heart its polygon's
    // width about its middle. Down, every text's
    // font box (its baseline less the font's ascent, the font's height down from there) and the
    // heart from its lobes' top to its tip. figureFont and labelFont are the two fonts as
    // [ascent, height] (Graphics.getFontAscent, Dc.getFontHeight).
    function box(ops as Array<LineLayout.Op>, m as Measures, figureFont as [Number, Number],
                 labelFont as [Number, Number], pad as Number) as [Number, Number, Number, Number] {
        var left = 0;
        var right = 0;
        var top = 0;
        var bottom = 0;
        for (var i = 0; i < ops.size(); i++) {
            var op = ops[i];
            var a;
            var b;
            var t;
            var u;
            if (op.kind == LineLayout.HEART) {
                a = op.x - m.heartW / 2;
                b = a + m.heartW;
                t = op.base - m.heartH;
                u = op.base;
            } else {
                var font = (op.kind == LineLayout.CELLS) ? figureFont : labelFont;
                if (op.kind == LineLayout.CELLS) {
                    a = op.x + lead(op.text, m);
                    b = op.x + LineLayout.textWidth(op.text, m.cell, (op.role == LineLayout.TIME) ? m.colon : m.dash);
                } else {
                    a = op.x;
                    b = a + (op.text.equals("AM") ? m.am : m.pm);
                }
                t = Layout.top(op.base, font[0]);
                u = t + font[1];
            }
            left = (i == 0 || a < left) ? a : left;
            right = (i == 0 || b > right) ? b : right;
            top = (i == 0 || t < top) ? t : top;
            bottom = (i == 0 || u > bottom) ? u : bottom;
        }
        return [left - pad, top - pad, right - left + 2 * pad, bottom - top + 2 * pad];
    }

    function minimum(a as Number, b as Number) as Number {
        return (a < b) ? a : b;
    }

    function maximum(a as Number, b as Number) as Number {
        return (a > b) ? a : b;
    }

}
