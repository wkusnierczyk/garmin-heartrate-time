using Toybox.Graphics;
using Toybox.Math;

import Toybox.Lang;


// The always-on block (DESIGN.md §14.2; the owner's pick, mock round 2, 2026-12-04, #67): the
// time over the heart rate, both figures in the always-on figures' font (Saira Semi Condensed
// SemiBold, 90 at 416), right-aligned to one edge; AM or PM (12-hour only) and BPM in the
// always-on labels' font (SemiBold, 45) on their figure's baseline, in one column a small gap
// after that edge; a heart before the heart rate; the whole block centred on the screen. Strings
// and measures in, what to draw out, with no screen: the face draws exactly these operations
// (Face.drawAlwaysOn), and LowPowerTest and AlwaysOnDrawnTest measure them in the real fonts.
//
// The figures keep the face's fixed cells (§6.3): every digit centred in a cell of the widest
// digit's width, a colon or a dash its own width, so that a digit keeps its place whatever the
// others are. The block is centred as the mock centres it, by what is drawn: across, from the
// first glyph's own box (not its cell: a 1 is narrower than its cell) or the heart, whichever
// is further left, to the end of the labels' column; down, from the time's digits' top (their
// cap height above the baseline) to the heart rate's baseline. So the block moves by a few
// pixels only when the first digit of the hour or of the heart rate changes, or a digit is
// gained or lost, never with the minutes.
//
// Every length follows the fonts' em, read from their ascent (Layout.em), as the line's do, so
// the block scales with the fonts on every screen.
module AlwaysOn {

    // The mock's gaps (round 2): between the time's baseline and the heart rate's digits' top,
    // 0.22 of the figures' em (20 px at 90); from the figures' right edge to the labels' column,
    // 0.28 of the labels' em (13 at 45).
    const GAP_LINES = 0.22;
    const GAP_LABELS = 0.28;
    // The heart: as tall as the mock's (0.62 x 0.78 of the em: 44 px at 90), its middle at half
    // the digits' cap height, and this far left of the heart rate's first glyph (0.17 of the
    // em, 15 px at 90: the mock's 11 px gap to the heart's box and the box's 4.5 px margin).
    const HEART_HEIGHT = 0.4836;
    const HEART_GAP = 0.17;

    // What the fonts give, measured once when they are loaded (Face.measureAlwaysOn), and the
    // lengths that follow from their em.
    class Measures {
        var em as Number = 0;               // the figures' font's em (90 at 416)
        var cap as Number = 0;              // its digits' cap height (Layout.cap)
        var cell as Number = 0;             // the widest digit
        var digits as Array<Number> = [] as Array<Number>;  // each digit's own width, 0 to 9
        var colon as Number = 0;
        var dash as Number = 0;
        var meridiem as Number = 0;         // the wider of AM and PM, in the labels' font
        var bpm as Number = 0;              // BPM there
        var gapLines as Number = 0;
        var gapLabels as Number = 0;
        var heartGap as Number = 0;
        var heartH as Number = 0;           // the heart's height, its tip to its lobes' top
        var heartUnit as Float = 0.0;       // Heart's hs for that height
        var heartW as Number = 0;           // the heart's width, its polygon's rounded up to even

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
        return m;
    }

    // How far into its first cell a text in cells starts to be drawn, and how far short of
    // its last cell's end it stops: a digit is drawn centred in its cell (LineLayout.centres,
    // Graphics.TEXT_JUSTIFY_CENTER), so from cell / 2 - width / 2 to that plus its own width; a
    // dash or a colon fills its own.
    function lead(text as String, m as Measures) as Number {
        var c = text.toCharArray()[0];
        if (!LineLayout.isDigit(c)) {
            return 0;
        }
        return m.cell / 2 - m.digits[c.toNumber() - '0'.toNumber()] / 2;
    }

    function trail(text as String, m as Measures) as Number {
        var chars = text.toCharArray();
        var c = chars[chars.size() - 1];
        if (!LineLayout.isDigit(c)) {
            return 0;
        }
        var w = m.digits[c.toNumber() - '0'.toNumber()];
        return (m.cell - m.cell / 2) - (w - w / 2);
    }

    // The block centred on (cx, cy): time "H:MM" or "HH:MM"; meridiem "AM" or "PM", or null on
    // a 24-hour watch; rate the heart rate as drawn, digits or "--" (HeartRate.text). In the
    // order drawn: the time, AM or PM, the heart, the heart rate, BPM. The roles are
    // LineLayout's: TIME and RATE in the figures' font, MERIDIEM and BPM in the labels'.
    function ops(cx as Number, cy as Number, time as String, meridiem as String?, rate as String, m as Measures)
        as Array<LineLayout.Op> {
        var timeW = LineLayout.textWidth(time, m.cell, m.colon);
        var rateW = LineLayout.textWidth(rate, m.cell, m.dash);
        var timeInk = timeW - lead(time, m);
        var rateLead = lead(rate, m);
        var rateInk = rateW - rateLead + m.heartGap + m.heartW;
        var figures = (timeInk > rateInk) ? timeInk : rateInk;
        var labels = m.bpm;
        if (meridiem != null && m.meridiem > labels) {
            labels = m.meridiem;
        }
        var right = cx - (figures + m.gapLabels + labels) / 2 + figures;
        var base = cy - (2 * m.cap + m.gapLines) / 2 + m.cap;
        var rateBase = base + m.gapLines + m.cap;
        var rateX = right - rateW;
        var labelX = right + m.gapLabels;
        // The heart's tip, its middle at half the digits' height.
        var heartTip = rateBase - m.cap / 2 + m.heartH / 2;
        var ops = [new LineLayout.Op(LineLayout.CELLS, LineLayout.TIME, time, right - timeW, base, Graphics.TEXT_JUSTIFY_LEFT)]
            as Array<LineLayout.Op>;
        if (meridiem != null) {
            ops.add(new LineLayout.Op(LineLayout.TEXT, LineLayout.MERIDIEM, meridiem, labelX, base, Graphics.TEXT_JUSTIFY_LEFT));
        }
        ops.add(new LineLayout.Op(LineLayout.HEART, LineLayout.HEART_RATE, "", rateX + rateLead - m.heartGap - m.heartW / 2,
            heartTip, Graphics.TEXT_JUSTIFY_CENTER));
        ops.add(new LineLayout.Op(LineLayout.CELLS, LineLayout.RATE, rate, rateX, rateBase, Graphics.TEXT_JUSTIFY_LEFT));
        ops.add(new LineLayout.Op(LineLayout.TEXT, LineLayout.BPM, "BPM", labelX, rateBase, Graphics.TEXT_JUSTIFY_LEFT));
        return ops;
    }

    // The box the always-on mask covers (§14.2), [x, y, w, h]: exactly what ops draws, padded
    // by pad all round. Across, every operation as wide as it is drawn (a text in cells from its
    // first glyph's left to its last glyph's right, lead and trail; AM or PM at the wider of the
    // two, which BPM, under it and wider, outreaches; the heart its polygon's width about its
    // middle); down, every text's font box (its baseline less the font's ascent, the font's
    // height down from there) and the heart from its lobes' top to its tip. figureFont and
    // labelFont are the two fonts as [ascent, height] (Graphics.getFontAscent, Dc.getFontHeight).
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
                    b = op.x + LineLayout.textWidth(op.text, m.cell, (op.role == LineLayout.TIME) ? m.colon : m.dash)
                        - trail(op.text, m);
                } else {
                    a = op.x;
                    b = a + ((op.role == LineLayout.BPM) ? m.bpm : m.meridiem);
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

}
