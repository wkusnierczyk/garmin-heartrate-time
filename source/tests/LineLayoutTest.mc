using Toybox.Test;

import Toybox.Lang;


// The line's arithmetic with made-up font measures, so that every figure below can be
// worked out by hand: a time cell of 21, its colon 12; a figure cell of 20, its colon 11, a
// dash 13; "PM" 24 wide and "BPM" 36; and the gaps of the design's 44 px time, 6, 12 and 4,
// with a heart box of 16, the design's before the heart grew to the digits' height (#43).
(:test)
class LineLayoutTest {

    static function widths() as LineLayout.Widths {
        var w = LineLayout.widths(44, 31);
        w.heartBox = 16;
        w.timeCell = 21;
        w.timeColon = 12;
        w.figureCell = 20;
        w.figureColon = 11;
        w.figureDash = 13;
        w.meridiem = 24;
        w.bpm = 36;
        return w;
    }

    static function same(a as LineLayout.Plan, b as LineLayout.Plan) as Boolean {
        return a.left == b.left && a.width == b.width && a.meridiemX == b.meridiemX && a.timeX == b.timeX
            && a.secondsX == b.secondsX && a.heartX == b.heartX && a.rateX == b.rateX && a.bpmX == b.bpmX;
    }

    // The gaps grow with the time, and the heart with the digits' height (#43): its unit hs
    // is the cap height over Heart.HEIGHT, and its box 2.2 hs. At the design's 44 px the gaps
    // are §6.2's 6, 12 and 4 px; the line-size trial's 52, 60 and 68 px at 416 follow, and
    // the 260 px screen's 28.
    (:test)
    static function theGapsAndTheHeartFollowTheTime(logger as Test.Logger) as Boolean {
        // size, cap height, then the small gap, the heart's, the rate's and the heart's box.
        var table = [
            [44, 31, 6, 12, 4, 44],     // 31 / 1.5328 = 20.22 hs, 2.2 hs = 44.5
            [52, 36, 7, 14, 5, 52],     // 23.49 hs, 51.7
            [60, 42, 8, 16, 5, 60],     // 27.40 hs, 60.3
            [68, 48, 9, 19, 6, 69],     // 31.32 hs, 68.9
            [28, 20, 4, 8, 3, 29]       // 13.05 hs, 28.7
        ] as Array<Array<Number> >;
        for (var i = 0; i < table.size(); i++) {
            var t = table[i];
            Test.assertEqualMessage(Layout.cap(t[0]), t[1], "the cap height of a " + t[0] + " px font");
            var w = LineLayout.widths(t[0], t[1]);
            Test.assertEqualMessage(w.gapSmall, t[2], "the small gap at " + t[0]);
            Test.assertEqualMessage(w.gapHeart, t[3], "the heart's gap at " + t[0]);
            Test.assertEqualMessage(w.gapRate, t[4], "the rate's gap at " + t[0]);
            Test.assertEqualMessage(w.heartBox, t[5], "the heart's box at " + t[0]);
            Test.assertEqual(w.cap, t[1]);
            Test.assertMessage(w.heartUnit > 0.0 && (w.heartUnit * Heart.HEIGHT - t[1]).abs() < 0.001,
                "the heart's unit makes it the cap height tall at " + t[0]);
        }
        return true;
    }

    (:test)
    static function aDigitHasACellAndAnythingElseItsOwnWidth(logger as Test.Logger) as Boolean {
        Test.assertEqual(LineLayout.textWidth("09:05", 21, 12), 96);
        Test.assertEqual(LineLayout.textWidth("9:05", 21, 12), 75);
        Test.assertEqual(LineLayout.textWidth(":07", 20, 11), 51);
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

    // The point of the cells: whatever the digits are, each stands where the one before it
    // stood. Every minute of a day, in 24 and 12 hours, against the first of its length, and
    // heart rates of two digits and of three against the first of theirs.
    (:test)
    static function aChangingDigitMovesNothing(logger as Test.Logger) as Boolean {
        var w = widths();
        var first = LineLayout.centres("00:00", 93, w.timeCell, w.timeColon);
        var plan = LineLayout.awake(208, "00:00", false, true, "60", w);
        var oneDigit = LineLayout.awake(208, "1:00", true, true, "60", w);
        var twoDigits = LineLayout.awake(208, "10:00", true, true, "60", w);
        for (var minute = 0; minute < 1440; minute++) {
            var time = TimeText.hoursAndMinutes(minute / 60, minute % 60, true);
            var c = LineLayout.centres(time, 93, w.timeCell, w.timeColon);
            for (var i = 0; i < 5; i++) {
                if (c[i] != first[i]) {
                    Test.assertMessage(false, "character " + i + " of " + time + " moved to " + c[i]);
                }
            }
            if (!same(LineLayout.awake(208, time, false, true, (40 + minute % 60).format("%d"), w), plan)) {
                Test.assertMessage(false, "the line moved at " + time);
            }
            var twelve = TimeText.hoursAndMinutes(minute / 60, minute % 60, false);
            var p12 = LineLayout.awake(208, twelve, true, true, (40 + minute % 60).format("%d"), w);
            if (!same(p12, (twelve.length() == 4) ? oneDigit : twoDigits)) {
                Test.assertMessage(false, "the 12-hour line moved at " + twelve);
            }
        }
        var seconds = LineLayout.centres(":00", plan.secondsX, w.figureCell, w.figureColon);
        var other = LineLayout.centres(":59", plan.secondsX, w.figureCell, w.figureColon);
        Test.assertMessage(seconds[1] == other[1] && seconds[2] == other[2], "the seconds' digits keep their cells");

        var three = LineLayout.awake(208, "00:00", false, true, "100", w);
        for (var bpm = 100; bpm < 255; bpm += 11) {
            if (!same(LineLayout.awake(208, "23:59", false, true, bpm.format("%d"), w), three)) {
                Test.assertMessage(false, "the line moved at " + bpm + " bpm");
            }
        }
        return true;
    }

    // BPM follows the digits drawn, and it alone moves between 99 and 100; a missing heart
    // rate is two dashes.
    (:test)
    static function onlyBpmMovesWhenTheHeartRateGainsADigit(logger as Test.Logger) as Boolean {
        var w = widths();
        var two = LineLayout.awake(208, "09:05", false, false, "99", w);
        var three = LineLayout.awake(208, "09:05", false, false, "100", w);
        var none = LineLayout.awake(208, "09:05", false, false, "--", w);
        Test.assertEqual(three.bpmX - two.bpmX, w.figureCell);
        Test.assertEqual(two.bpmX, two.rateX + 2 * w.figureCell + w.gapSmall);
        Test.assertEqual(none.bpmX, none.rateX + 2 * w.figureDash + w.gapSmall);
        three.bpmX = two.bpmX;
        none.bpmX = two.bpmX;
        Test.assertMessage(same(two, three), "nothing but BPM moved between 99 and 100");
        Test.assertMessage(same(two, none), "nothing but BPM moved when the reading went");
        return true;
    }

    (:test)
    static function theGroupIsCentredFromTheSettingsAndTheHoursDigitCount(logger as Test.Logger) as Boolean {
        var w = widths();
        // 24-hour, no seconds: 96 + 12 + 16 + 4 + 60 + 6 + 36 = 230.
        var p = LineLayout.awake(208, "09:05", false, false, "72", w);
        Test.assertEqual(p.width, 230);
        Test.assertEqual(p.left, 93);
        Test.assertEqual(p.timeX, 93);
        Test.assertEqual(p.secondsX, 189);
        Test.assertEqual(p.heartX, 209);
        Test.assertEqual(p.rateX, 221);
        Test.assertEqual(p.bpmX, 267);
        Test.assertEqualMessage(p.bpmX + w.bpm, p.left + p.width - w.figureCell,
            "a two-digit heart rate leaves its third cell free at the right");

        // With seconds: the colon and two cells more, 51.
        var s = LineLayout.awake(208, "09:05", false, true, "72", w);
        Test.assertEqual(s.width, 281);
        Test.assertEqual(s.left, 68);
        Test.assertEqual(s.secondsX, s.timeX + 96);
        Test.assertEqual(s.heartX, s.secondsX + 51 + 12 + 8);

        // 12-hour: "PM" and its gap before the time, 30, and one or two hour digits.
        var one = LineLayout.awake(208, "9:05", true, false, "72", w);
        Test.assertEqual(one.width, 239);
        Test.assertEqual(one.left, 89);
        Test.assertEqual(one.meridiemX, 89);
        Test.assertEqual(one.timeX, 119);
        var two = LineLayout.awake(208, "10:05", true, false, "72", w);
        Test.assertEqual(two.width, 260);
        Test.assertEqual(two.timeX, two.left + 30);
        return true;
    }

    // Always-on: the time alone, and AM or PM after it.
    (:test)
    static function inLowPowerTheTimeStandsAloneWithAmOrPmAfterIt(logger as Test.Logger) as Boolean {
        var w = widths();
        var p = LineLayout.lowPower(208, "09:05", false, w);
        Test.assertEqual(p.width, 96);
        Test.assertEqual(p.left, 160);
        Test.assertEqual(p.timeX, 160);
        var q = LineLayout.lowPower(208, "9:05", true, w);
        Test.assertEqual(q.width, 75 + 6 + 24);
        Test.assertEqual(q.timeX, q.left);
        Test.assertEqual(q.meridiemX, q.left + 75 + 6);
        Test.assertEqual(q.meridiemX + w.meridiem, q.left + q.width);
        return true;
    }

}
