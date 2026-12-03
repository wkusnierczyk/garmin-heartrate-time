using Toybox.Test;

import Toybox.Lang;


// The line's arithmetic with made-up font measures, so that every figure below can be
// worked out by hand: a time cell of 21, its colon 12; a figure cell of 20, a dash 13; "PM"
// 24 wide and "BPM" 36; and the gaps of the design's 44 px time, 6, 12 and 4, with a heart
// box of 16, the design's before the heart grew to the digits' height (#43).
(:test)
class LineLayoutTest {

    static function widths() as LineLayout.Widths {
        var w = LineLayout.widths(44, 31);
        w.heartBox = 16;
        w.timeCell = 21;
        w.timeColon = 12;
        w.figureCell = 20;
        w.figureDash = 13;
        w.meridiem = 24;
        w.bpm = 36;
        return w;
    }

    static function same(a as LineLayout.Plan, b as LineLayout.Plan) as Boolean {
        return a.left == b.left && a.width == b.width && a.meridiemX == b.meridiemX && a.timeX == b.timeX
            && a.heartX == b.heartX && a.rateX == b.rateX && a.bpmX == b.bpmX;
    }

    // The gaps grow with the time, and the heart with the digits' height (#43): its unit hs
    // is the cap height over Heart.HEIGHT, and its box 1.64 hs, its own width. At the design's 44 px the gaps
    // are §6.2's 6, 12 and 4 px; the first line trial's 52, 60 and 68 px at 416 follow, and
    // the 260 px screen's 28.
    (:test)
    static function theGapsAndTheHeartFollowTheTime(logger as Test.Logger) as Boolean {
        // size, cap height, then the small gap, the heart's, the rate's and the heart's box.
        var table = [
            [44, 31, 6, 12, 4, 33],     // 31 / 1.5328 = 20.22 hs, 1.64 hs = 33.2
            [52, 36, 7, 14, 5, 39],     // 23.49 hs, 38.5
            [60, 42, 8, 16, 5, 45],     // 27.40 hs, 44.9
            [68, 48, 9, 19, 6, 51],     // 31.32 hs, 51.4
            [28, 20, 4, 8, 3, 21]       // 13.05 hs, 21.4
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
            Test.assertMessage(2 * Heart.HALF_WIDTH * w.heartUnit <= w.heartBox + 0.5,
                "and its box holds it at " + t[0]);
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
    // heart rates of two digits and of three against the first of theirs: a ticking digit
    // moves nothing, only a change in the number of digits does.
    (:test)
    static function aChangingDigitMovesNothing(logger as Test.Logger) as Boolean {
        var w = widths();
        var first = LineLayout.centres("00:00", 93, w.timeCell, w.timeColon);
        var plan = LineLayout.awake(208, "00:00", false, "60", true, w);
        var oneDigit = LineLayout.awake(208, "1:00", true, "60", true, w);
        var twoDigits = LineLayout.awake(208, "10:00", true, "60", true, w);
        for (var minute = 0; minute < 1440; minute++) {
            var time = TimeText.hoursAndMinutes(minute / 60, minute % 60, true);
            var c = LineLayout.centres(time, 93, w.timeCell, w.timeColon);
            for (var i = 0; i < 5; i++) {
                if (c[i] != first[i]) {
                    Test.assertMessage(false, "character " + i + " of " + time + " moved to " + c[i]);
                }
            }
            if (!same(LineLayout.awake(208, time, false, (40 + minute % 60).format("%d"), true, w), plan)) {
                Test.assertMessage(false, "the line moved at " + time);
            }
            var twelve = TimeText.hoursAndMinutes(minute / 60, minute % 60, false);
            var p12 = LineLayout.awake(208, twelve, true, (40 + minute % 60).format("%d"), true, w);
            if (!same(p12, (twelve.length() == 4) ? oneDigit : twoDigits)) {
                Test.assertMessage(false, "the 12-hour line moved at " + twelve);
            }
        }
        var three = LineLayout.awake(208, "00:00", false, "100", true, w);
        for (var bpm = 100; bpm < 255; bpm += 11) {
            if (!same(LineLayout.awake(208, "23:59", false, bpm.format("%d"), true, w), three)) {
                Test.assertMessage(false, "the line moved at " + bpm + " bpm");
            }
        }
        return true;
    }

    // The group is centred on what is drawn (owner, 2026-12-03, #43): the heart rate's digits
    // as drawn, not three cells. A two-digit and a three-digit heart rate are each centred, and
    // between 99 and 100 the whole group moves left by half a cell, and BPM right by half a
    // cell; a missing heart rate is two dashes, centred too.
    (:test)
    static function theGroupIsCentredOnWhatIsDrawn(logger as Test.Logger) as Boolean {
        var w = widths();
        var two = LineLayout.awake(208, "09:05", false, "99", true, w);
        var three = LineLayout.awake(208, "09:05", false, "100", true, w);
        var none = LineLayout.awake(208, "09:05", false, "--", true, w);
        var plans = [two, three, none] as Array<LineLayout.Plan>;
        var rates = ["99", "100", "--"] as Array<String>;
        for (var i = 0; i < plans.size(); i++) {
            var p = plans[i];
            Test.assertEqualMessage(p.bpmX + w.bpm, p.left + p.width, rates[i] + ": BPM ends the group");
            Test.assertEqualMessage(p.timeX, p.left, rates[i] + ": the time starts it");
            Test.assertMessage((2 * p.left + p.width - 2 * 208).abs() <= 1, rates[i] + ": centred on cx");
            Test.assertEqualMessage(p.bpmX, p.rateX + LineLayout.textWidth(rates[i], w.figureCell, w.figureDash) + w.gapSmall,
                rates[i] + ": BPM follows the digits drawn");
        }
        Test.assertEqual(three.width - two.width, w.figureCell);
        Test.assertEqualMessage(two.left - three.left, w.figureCell / 2, "the group moves by half a cell");
        Test.assertEqualMessage(three.bpmX - two.bpmX, w.figureCell / 2, "and BPM the other half");
        Test.assertEqual(none.width, two.width - 2 * w.figureCell + 2 * w.figureDash);
        return true;
    }

    // Either label hidden (the development build's line trial, #43): the group is what is
    // drawn, still centred.
    (:test)
    static function aHiddenLabelTakesNoRoom(logger as Test.Logger) as Boolean {
        var w = widths();
        var both = LineLayout.awake(208, "10:05", true, "72", true, w);
        var noBpm = LineLayout.awake(208, "10:05", true, "72", false, w);
        var noMeridiem = LineLayout.awake(208, "10:05", false, "72", true, w);
        var neither = LineLayout.awake(208, "10:05", false, "72", false, w);
        Test.assertEqual(both.width, 240);
        Test.assertEqual(noBpm.width, 240 - 6 - 36);
        Test.assertEqual(noMeridiem.width, 240 - 24 - 6);
        Test.assertEqual(neither.width, 240 - 30 - 42);
        Test.assertEqualMessage(noBpm.rateX + 2 * w.figureCell, noBpm.left + noBpm.width, "the heart rate ends it");
        Test.assertEqualMessage(noMeridiem.timeX, noMeridiem.left, "the time starts it");
        var plans = [both, noBpm, noMeridiem, neither] as Array<LineLayout.Plan>;
        for (var i = 0; i < plans.size(); i++) {
            Test.assertMessage((2 * plans[i].left + plans[i].width - 2 * 208).abs() <= 1, "centred, " + i);
        }
        return true;
    }

    // The group's width follows the settings and how many digits the hour and the heart rate
    // have.
    (:test)
    static function theGroupIsCentredFromTheSettingsAndTheDigitCounts(logger as Test.Logger) as Boolean {
        var w = widths();
        // 24-hour: 96 + 12 + 16 + 4 + 40 + 6 + 36 = 210.
        var p = LineLayout.awake(208, "09:05", false, "72", true, w);
        Test.assertEqual(p.width, 210);
        Test.assertEqual(p.left, 103);
        Test.assertEqual(p.timeX, 103);
        Test.assertEqual(p.heartX, 219);
        Test.assertEqual(p.rateX, 231);
        Test.assertEqual(p.bpmX, 277);
        Test.assertEqualMessage(p.bpmX + w.bpm, p.left + p.width, "the group ends with BPM");

        // 12-hour: "PM" and its gap before the time, 30, and one or two hour digits.
        var one = LineLayout.awake(208, "9:05", true, "72", true, w);
        Test.assertEqual(one.width, 219);
        Test.assertEqual(one.left, 99);
        Test.assertEqual(one.meridiemX, 99);
        Test.assertEqual(one.timeX, 129);
        var two = LineLayout.awake(208, "10:05", true, "72", true, w);
        Test.assertEqual(two.width, 240);
        Test.assertEqual(two.timeX, two.left + 30);
        Test.assertEqual(two.left, 88);
        Test.assertMessage((2 * (one.left - two.left) - w.timeCell).abs() <= 1,
            "a second hour digit moves the group by half a cell, to the pixel");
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
