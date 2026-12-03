using Toybox.Math;

import Toybox.Lang;


// The line "[AM|PM] time  heart  heart rate BPM" (DESIGN.md §6.2, §6.3; the simulator's
// drawLine, mono and monoW): strings and widths in, x positions out, with no screen.
//
// Every digit has a cell of one width, the widest of the ten digits in its font, and is
// drawn centred in it; a colon or a dash takes its own width. The group is centred on what
// is drawn (owner, 2026-12-03, #43): the time with as many hour digits as it has, AM/PM if
// shown, the heart, the heart rate's digits as drawn and BPM if shown. So its width follows
// the settings and how many digits the hour and the heart rate have, never which digits are
// shown: nothing moves when a digit changes, and the whole group moves by half a cell when
// the hour or the heart rate gains or loses a digit (or the reading becomes "--").
module LineLayout {

    // §6.2's gaps, as fractions of the time's size, so that they grow with it (#43): at the
    // design's 44 px at 416 they are its 6, 12 and 4 px, and on the other screens within a
    // pixel of what its 0.014, 0.029 and 0.010 of s give.
    const GAP_SMALL = 0.136;        // after AM/PM, and before BPM (6 px at 44)
    const GAP_HEART = 0.273;        // between the time and the heart (12 px)
    const GAP_RATE = 0.091;         // between the heart and the heart rate (4 px)
    // The heart's box, in hs: its own width (Heart.HALF_WIDTH twice, 1.635 hs) and a little,
    // where the design had 2.2 hs. The heart is as tall as the digits (Heart.unit), and the
    // gaps around it are the line's own (#43).
    const HEART_BOX = 1.64;

    // What the fonts and the screen give: measured once, when the fonts are loaded.
    class Widths {
        var timeCell as Number = 0;         // the widest digit of the time's font
        var timeColon as Number = 0;
        var figureCell as Number = 0;       // the same for the heart rate's font
        var figureDash as Number = 0;
        var meridiem as Number = 0;         // the width of "AM" or "PM", the wider, in the labels' font
        var bpm as Number = 0;              // the width of "BPM" there
        var gapSmall as Number = 0;
        var gapHeart as Number = 0;
        var gapRate as Number = 0;
        var heartBox as Number = 0;
        var heartUnit as Float = 0.0;       // hs, from the digits' cap height
        var cap as Number = 0;              // the digits' cap height, the heart's height

        function initialize() {
        }
    }

    // Where each part starts. A part that is not drawn has the x it would have had.
    class Plan {
        var left as Number = 0;         // the group's left edge
        var width as Number = 0;        // and its width; the group is centred on cx
        var meridiemX as Number = 0;    // AM or PM, left-aligned here
        var timeX as Number = 0;        // the time's first cell
        var heartX as Number = 0;       // the heart's centre
        var rateX as Number = 0;        // the heart rate's first cell
        var bpmX as Number = 0;         // BPM, left-aligned here

        function initialize() {
        }
    }

    // The gaps and the heart for a time of timeSize pixels whose digits are cap high (the
    // font's: Layout.cap of its ascent); the font measures are the caller's to fill in.
    function widths(timeSize as Number, cap as Number) as Widths {
        var w = new Widths();
        w.gapSmall = Geometry.len(GAP_SMALL, timeSize);
        w.gapHeart = Geometry.len(GAP_HEART, timeSize);
        w.gapRate = Geometry.len(GAP_RATE, timeSize);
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

    // The whole line, awake. time is "H:MM" or "HH:MM"; meridiem says whether AM or PM stands
    // before it (a 12-hour watch); rate is the heart rate as drawn, digits or "--"; bpm whether
    // BPM follows it (the store builds always; the development build's line trial can hide
    // either label, #43). The owner removed the seconds (#43): the line is one line, and they
    // made it too wide.
    function awake(
        cx as Number, time as String, meridiem as Boolean, rate as String, bpm as Boolean, w as Widths
    ) as Plan {
        var p = new Plan();
        var wa = meridiem ? w.meridiem + w.gapSmall : 0;
        var wm = textWidth(time, w.timeCell, w.timeColon);
        var wh = textWidth(rate, w.figureCell, w.figureDash);
        p.width = wa + wm + w.gapHeart + w.heartBox + w.gapRate + wh + (bpm ? w.gapSmall + w.bpm : 0);
        p.left = cx - p.width / 2;
        p.meridiemX = p.left;
        p.timeX = p.left + wa;
        var heartLeft = p.timeX + wm + w.gapHeart;
        p.heartX = heartLeft + w.heartBox / 2;
        p.rateX = heartLeft + w.heartBox + w.gapRate;
        p.bpmX = p.rateX + wh + w.gapSmall;
        return p;
    }

    // The always-on line (§14.2): the time alone, centred, and on a 12-hour watch AM or PM
    // after it, not before.
    function lowPower(cx as Number, time as String, meridiem as Boolean, w as Widths) as Plan {
        var p = new Plan();
        var wm = textWidth(time, w.timeCell, w.timeColon);
        p.width = wm + (meridiem ? w.gapSmall + w.meridiem : 0);
        p.left = cx - p.width / 2;
        p.timeX = p.left;
        p.meridiemX = p.left + wm + w.gapSmall;
        p.heartX = p.meridiemX;
        p.rateX = p.meridiemX;
        p.bpmX = p.meridiemX;
        return p;
    }

    function isDigit(c as Char) as Boolean {
        return c >= '0' && c <= '9';
    }

}
