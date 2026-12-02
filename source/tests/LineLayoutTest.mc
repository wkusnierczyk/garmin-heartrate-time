using Toybox.Test;

import Toybox.Lang;


// The line's arithmetic with made-up font measures, so that every figure below can be
// worked out by hand: a time cell of 21, its colon 12; a figure cell of 20, its colon 11, a
// dash 13; "PM" 24 wide and "BPM" 36; and the gaps of a 416 px screen, 6, 12 and 4, with a
// heart box of 16.
(:test)
class LineLayoutTest {

    static function widths() as LineLayout.Widths {
        var w = LineLayout.widths(416, 44);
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

    (:test)
    static function theGapsAndTheHeartFollowTheScreen(logger as Test.Logger) as Boolean {
        var w = LineLayout.widths(416, 44);
        Test.assertEqual(w.gapSmall, 6);
        Test.assertEqual(w.gapHeart, 12);
        Test.assertEqual(w.gapRate, 4);
        Test.assertEqualMessage(w.heartBox, 16, "2.2 x 0.17 x 44 = 16.5 px, in whole pixels");
        var small = LineLayout.widths(260, 28);
        Test.assertEqual(small.gapSmall, 4);
        Test.assertEqual(small.gapHeart, 8);
        Test.assertEqual(small.gapRate, 3);
        Test.assertEqual(small.heartBox, 10);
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
