using Toybox.Graphics;
using Toybox.Test;

import Toybox.Lang;


// The line's arithmetic with made-up font measures, so that every figure below can be
// worked out by hand: a time cell of 27, its colon 12; a figure cell of 26, a dash 15; "PM"
// 30 wide and "BPM" 44; and the gaps and the heart of the settled line's 52 px time (#43),
// 14 and 5 px and a heart box of 39. LineDrawnTest measures the same operations in the real
// fonts.
(:test)
class LineLayoutTest {

    static function widths() as LineLayout.Widths {
        var w = LineLayout.widths(52, 36);
        w.timeCell = 27;
        w.timeColon = 12;
        w.figureCell = 26;
        w.figureDash = 15;
        w.meridiem = 30;
        w.bpm = 44;
        return w;
    }

    // The operation of a role in a list, or null.
    static function find(ops as Array<LineLayout.Op>, role as Number) as LineLayout.Op? {
        for (var i = 0; i < ops.size(); i++) {
            if (ops[i].role == role) {
                return ops[i];
            }
        }
        return null;
    }

    // Each operation's x, as one text, to compare two lists.
    static function xs(ops as Array<LineLayout.Op>) as String {
        var out = "";
        for (var i = 0; i < ops.size(); i++) {
            out += ops[i].role + "@" + ops[i].x + "/" + ops[i].base + " ";
        }
        return out;
    }

    // The gaps grow with the time's em, and the heart with the digits' height: its unit hs
    // is the cap height over Heart.HEIGHT, and its box 1.64 hs, its own width. At 52 (416),
    // 32 (260) and 58 (466).
    (:test)
    static function theGapsAndTheHeartFollowTheTime(logger as Test.Logger) as Boolean {
        // em, cap height, then the heart's gap, the rate's and the heart's box.
        var table = [
            [52, 36, 14, 5, 39],        // 36 / 1.5328 = 23.49 hs, 1.64 hs = 38.5
            [32, 22, 9, 3, 24],         // 14.35 hs, 23.5
            [58, 40, 16, 5, 43]         // 26.10 hs, 42.8
        ] as Array<Array<Number> >;
        for (var i = 0; i < table.size(); i++) {
            var t = table[i];
            Test.assertEqualMessage(Layout.cap(t[0]), t[1], "the cap height of a " + t[0] + " px font");
            var w = LineLayout.widths(t[0], t[1]);
            Test.assertEqualMessage(w.gapHeart, t[2], "the heart's gap at " + t[0]);
            Test.assertEqualMessage(w.gapRate, t[3], "the rate's gap at " + t[0]);
            Test.assertEqualMessage(w.heartBox, t[4], "the heart's box at " + t[0]);
            Test.assertEqual(w.cap, t[1]);
            Test.assertMessage(w.heartUnit > 0.0 && (w.heartUnit * Heart.HEIGHT - t[1]).abs() < 0.001,
                "the heart's unit makes it the cap height tall at " + t[0]);
            Test.assertMessage(2 * Heart.HALF_WIDTH * w.heartUnit <= w.heartBox + 0.5,
                "and its box holds it at " + t[0]);
        }
        return true;
    }

    (:test)
    static function aDigitHasACellAndAnythingElseItsOwnWidth(logger as Test.Logger) as Boolean {
        Test.assertEqual(LineLayout.textWidth("09:05", 21, 12), 96);
        Test.assertEqual(LineLayout.textWidth("9:05", 21, 12), 75);
        Test.assertEqual(LineLayout.textWidth("--", 20, 13), 26);
        Test.assertEqual(LineLayout.textWidth("", 20, 13), 0);
        var c = LineLayout.centres("09:05", 93, 21, 12);
        Test.assertEqual(c.size(), 5);
        Test.assertEqual(c[0], 103);
        Test.assertEqual(c[1], 124);
        Test.assertEqual(c[2], 141);
        Test.assertEqual(c[3], 157);
        Test.assertEqual(c[4], 178);
        return true;
    }

    // The point of the cells: whatever the digits are, nothing moves. Every minute of a day,
    // in 24 and 12 hours, against the first of its length, with heart rates of two digits.
    (:test)
    static function aChangingDigitMovesNothing(logger as Test.Logger) as Boolean {
        var w = widths();
        var plan = xs(LineLayout.awake(208, 121, 145, "00:00", null, "60", w));
        var oneDigit = xs(LineLayout.awake(208, 121, 145, "1:00", "AM", "60", w));
        var twoDigits = xs(LineLayout.awake(208, 121, 145, "10:00", "AM", "60", w));
        for (var minute = 0; minute < 1440; minute++) {
            var rate = (40 + minute % 60).format("%d");
            var time = TimeText.hoursAndMinutes(minute / 60, minute % 60, true);
            if (!xs(LineLayout.awake(208, 121, 145, time, null, rate, w)).equals(plan)) {
                Test.assertMessage(false, "the line moved at " + time);
            }
            var twelve = TimeText.hoursAndMinutes(minute / 60, minute % 60, false);
            var p12 = xs(LineLayout.awake(208, 121, 145, twelve, TimeText.meridiem(minute / 60), rate, w));
            if (!p12.equals((twelve.length() == 4) ? oneDigit : twoDigits)) {
                Test.assertMessage(false, "the 12-hour line moved at " + twelve);
            }
        }
        var three = xs(LineLayout.awake(208, 121, 145, "00:00", null, "100", w));
        for (var bpm = 100; bpm < 255; bpm += 11) {
            if (!xs(LineLayout.awake(208, 121, 145, "23:59", null, bpm.format("%d"), w)).equals(three)) {
                Test.assertMessage(false, "the line moved at " + bpm + " bpm");
            }
        }
        return true;
    }

    // The settled line by hand, "09:52", 72 bpm, 24 hours: the time 4 x 27 + 12 = 120, the
    // heart's gap 14, its box 39, the rate's gap 5, the rate 52: 230 wide, from 93 to 323.
    // BPM is right-aligned to the rate's right edge on the labels' baseline; there is no
    // AM/PM. In 12 hours "9:52" PM: 203 wide, from 107; PM right-aligned to the minutes.
    (:test)
    static function theLineByHand(logger as Test.Logger) as Boolean {
        var w = widths();
        var ops = LineLayout.awake(208, 121, 145, "09:52", null, "72", w);
        Test.assertEqual(ops.size(), 4);
        var time = find(ops, LineLayout.TIME);
        var heart = find(ops, LineLayout.HEART_RATE);
        var rate = find(ops, LineLayout.RATE);
        var bpm = find(ops, LineLayout.BPM);
        Test.assertMessage(find(ops, LineLayout.MERIDIEM) == null, "no AM/PM in 24 hours");
        if (time == null || heart == null || rate == null || bpm == null) {
            Test.assertMessage(false, "the time, the heart, the rate and BPM");
            return false;
        }
        Test.assertEqual(LineLayout.lineWidth("09:52", "72", w), 230);
        Test.assertEqual(time.x, 93);
        Test.assertEqual(time.kind, LineLayout.CELLS);
        Test.assertEqual(time.base, 121);
        Test.assertEqualMessage(heart.x, 93 + 120 + 14 + 19, "the heart's centre, in its box");
        Test.assertEqual(heart.kind, LineLayout.HEART);
        Test.assertEqual(rate.x, 93 + 120 + 14 + 39 + 5);
        Test.assertEqual(bpm.x, 323);
        Test.assertEqual(bpm.base, 145);
        Test.assertEqual(bpm.justify, Graphics.TEXT_JUSTIFY_RIGHT);
        Test.assertEqual(bpm.text, "BPM");
        Test.assertEqual(LineLayout.extent(ops, w)[0], 93);
        Test.assertEqual(LineLayout.extent(ops, w)[1], 323);

        var twelve = LineLayout.awake(208, 121, 145, "9:52", "PM", "72", w);
        var t12 = find(twelve, LineLayout.TIME);
        var pm = find(twelve, LineLayout.MERIDIEM);
        if (t12 == null || pm == null) {
            Test.assertMessage(false, "the time and PM");
            return false;
        }
        Test.assertEqual(t12.x, 208 - 203 / 2);
        Test.assertEqualMessage(pm.x, t12.x + 93, "PM ends at the minutes' right edge");
        Test.assertEqual(pm.justify, Graphics.TEXT_JUSTIFY_RIGHT);
        Test.assertEqual(pm.base, 145);
        Test.assertEqual(pm.text, "PM");

        var date = LineLayout.date(208, 75, "WED 2 DEC", "9:52", "72", w);
        Test.assertEqualMessage(date.x, t12.x + 93, "the date ends at the minutes' right edge too");
        Test.assertEqual(date.justify, Graphics.TEXT_JUSTIFY_RIGHT);
        Test.assertEqual(date.role, LineLayout.DATE);
        Test.assertEqual(date.base, 75);
        return true;
    }

    // The line is centred on what is drawn (owner, 2026-12-03, #43): a missing, two- and
    // three-digit heart rate, a one- and two-digit hour, each centred within a pixel; between
    // 99 and 100 the line moves left by half a cell; the labels take no width.
    (:test)
    static function theLineIsCentredOnWhatIsDrawn(logger as Test.Logger) as Boolean {
        var w = widths();
        var times = ["9:52", "10:08", "09:52", "20:08"] as Array<String>;
        var meridiems = ["AM", "PM", null, null] as Array<String?>;
        var rates = ["--", "72", "128"] as Array<String>;
        for (var t = 0; t < times.size(); t++) {
            for (var r = 0; r < rates.size(); r++) {
                var ops = LineLayout.awake(208, 121, 145, times[t], meridiems[t], rates[r], w);
                var time = find(ops, LineLayout.TIME);
                var rate = find(ops, LineLayout.RATE);
                var bpm = find(ops, LineLayout.BPM);
                if (time == null || rate == null || bpm == null) {
                    Test.assertMessage(false, "the parts of the line");
                    return false;
                }
                var right = rate.x + LineLayout.textWidth(rates[r], w.figureCell, w.figureDash);
                var what = times[t] + " " + rates[r];
                Test.assertMessage((time.x + right - 416).abs() <= 1, what + ": centred on cx");
                Test.assertEqualMessage(right - time.x, LineLayout.lineWidth(times[t], rates[r], w), what + ": its width");
                Test.assertEqualMessage(bpm.x, right, what + ": BPM ends at the rate's right edge");
            }
        }
        var two = find(LineLayout.awake(208, 121, 145, "09:52", null, "99", w), LineLayout.TIME);
        var three = find(LineLayout.awake(208, 121, 145, "09:52", null, "100", w), LineLayout.TIME);
        if (two != null && three != null) {
            Test.assertEqualMessage(two.x - three.x, w.figureCell / 2, "the line moves by half a cell");
        }
        return true;
    }

    // Always-on: the time alone, centred, and AM or PM under it, right-aligned to the minutes.
    (:test)
    static function inLowPowerTheTimeStandsAloneWithAmOrPmUnderIt(logger as Test.Logger) as Boolean {
        var w = widths();
        var p = LineLayout.lowPower(208, 121, 145, "09:05", null, w);
        Test.assertEqual(p.size(), 1);
        Test.assertEqual(p[0].x, 148);
        Test.assertEqual(p[0].role, LineLayout.TIME);
        var q = LineLayout.lowPower(208, 121, 145, "9:05", "AM", w);
        Test.assertEqual(q.size(), 2);
        Test.assertEqual(q[0].x, 208 - 93 / 2);
        Test.assertEqual(q[1].role, LineLayout.MERIDIEM);
        Test.assertEqual(q[1].x, q[0].x + 93);
        Test.assertEqual(q[1].base, 145);
        Test.assertEqual(q[1].justify, Graphics.TEXT_JUSTIFY_RIGHT);
        var box = LineLayout.extent(q, w);
        Test.assertEqual(box[0], q[0].x);
        Test.assertEqual(box[1], q[0].x + 93);
        return true;
    }

    // §14.2: the mask's box over the always-on time, with a time font of ascent 60 and height
    // 82 and a labels' font of 30 and 41 (the real ones at 416): across, the time's cells;
    // down, from the time's top (121 - 60) to the bottom of AM/PM's box (145 - 30 + 41), or of
    // the time's (61 + 82) without it; padded by 2.
    (:test)
    static function theAlwaysOnMaskCoversTheTimeAndAmOrPm(logger as Test.Logger) as Boolean {
        var w = widths();
        var timeFont = [60, 82] as [Number, Number];
        var labelFont = [30, 41] as [Number, Number];
        var q = LineLayout.lowPowerBox(LineLayout.lowPower(208, 121, 145, "9:05", "AM", w), w, timeFont, labelFont, 2);
        Test.assertEqualMessage(q.toString(), [160, 59, 97, 99].toString(), "12-hour: the time and AM under it");
        var p = LineLayout.lowPowerBox(LineLayout.lowPower(208, 121, 145, "09:05", null, w), w, timeFont, labelFont, 2);
        Test.assertEqualMessage(p.toString(), [146, 59, 124, 86].toString(), "24-hour: the time's box alone");
        var tight = LineLayout.lowPowerBox(LineLayout.lowPower(208, 121, 145, "09:05", null, w), w, timeFont, labelFont, 0);
        Test.assertEqualMessage(tight.toString(), [148, 61, 120, 82].toString(), "no padding");
        // A label font whose box ends above the time's leaves the bottom at the time's.
        var short = LineLayout.lowPowerBox(LineLayout.lowPower(208, 121, 125, "9:05", "PM", w), w, timeFont, labelFont, 0);
        Test.assertEqualMessage(short.toString(), [162, 61, 93, 82].toString(), "AM/PM inside the time's box");
        return true;
    }

}
