using Toybox.Graphics;
using Toybox.Test;

import Toybox.Lang;


// The always-on block's arithmetic (AlwaysOn, #67) with the real fonts' measures at 416 written
// out, so that every figure below can be worked out by hand: Saira Semi Condensed SemiBold 90,
// its digits 52 32 48 48 51 49 52 45 54 52 wide (the cell 54), the colon 23, the dash 31; at 45,
// AM 63 and PM 62 wide. No BPM after the heart rate since #91 (owner, 2026-12-06). LowPowerTest
// draws the same block through the face in the real fonts.
(:test)
class AlwaysOnTest {

    static function measures() as AlwaysOn.Measures {
        var m = AlwaysOn.measures(90, 45);
        m.digits = [52, 32, 48, 48, 51, 49, 52, 45, 54, 52] as Array<Number>;
        m.cell = 54;
        m.colon = 23;
        m.dash = 31;
        m.am = 63;
        m.pm = 62;
        return m;
    }

    // Each operation as role@x/base, in order, to compare with a list worked out by hand.
    static function text(ops as Array<LineLayout.Op>) as String {
        var out = "";
        for (var i = 0; i < ops.size(); i++) {
            out += ops[i].role + "@" + ops[i].x + "/" + ops[i].base + " ";
        }
        return out;
    }

    static function expect(roles as Array<Number>, xs as Array<Number>, bases as Array<Number>) as String {
        var out = "";
        for (var i = 0; i < roles.size(); i++) {
            out += roles[i] + "@" + xs[i] + "/" + bases[i] + " ";
        }
        return out;
    }

    // The lengths follow the fonts' em: at 416 (90 and 45), 260 (56 and 28) and 466 (101 and 50):
    // the digits' cap height, the gap between the lines, the labels' gap, the heart's gap, its
    // height and its width (its polygon's half-width, 0.8174 hs, rounded up, twice), and the ink's
    // margins: the widest last digit's short of its cell, A's and P's left bearings.
    (:test)
    static function theLengthsFollowTheFonts(logger as Test.Logger) as Boolean {
        var table = [
            [90, 45, 62, 20, 13, 15, 44, 48, 4, 1, 3],      // hs 28.71, half-width 23.46
            [56, 28, 39, 12, 8, 10, 27, 30, 3, 1, 2],       // hs 17.61, 14.40
            [101, 50, 69, 22, 14, 17, 49, 54, 5, 1, 4]      // hs 31.97, 26.13
        ] as Array<Array<Number> >;
        for (var i = 0; i < table.size(); i++) {
            var t = table[i];
            var m = AlwaysOn.measures(t[0], t[1]);
            var got = [m.cap, m.gapLines, m.gapLabels, m.heartGap, m.heartH, m.heartW, m.digitRight, m.leftA, m.leftP]
                as Array<Number>;
            Test.assertEqualMessage(got.toString(), t.slice(2, null).toString(), "at " + t[0] + " and " + t[1]);
        }
        return true;
    }

    // The widest forms, which place the block, by the hour's digits and the heart rate's class.
    // On a 12-hour watch under a two-digit hour, the time with a 1 first, 4 x 54 + 23 - 11 = 228,
    // wider than the heart and three digits (3 x 54 - 3 + 15 + 48 = 222) or two (2 x 54 + 63 = 171);
    // under a one-digit hour, the heart and three digits, 222, or with two digits or "--" the time
    // with an 8 first, 3 x 54 + 23 = 185. On a 24-hour watch the time with a 0 first, 239 - 1 =
    // 238, either way. On a 12-hour watch AM or PM follows, its box reaching 62 past its column
    // (AM 63 - 1; PM 62 - 3), which starts 13 after the widest last digit's ink, 4 short of the
    // cells' end: the block is 228 - 4 + 13 + 62 = 299 wide, 293 and 256 under a one-digit hour.
    // On a 24-hour watch nothing follows: the figures alone, 238.
    (:test)
    static function theWidestForms(logger as Test.Logger) as Boolean {
        var m = measures();
        Test.assertEqualMessage(AlwaysOn.figuresWidest(true, false, true, m), 228, "12-hour, two-digit hour, three-digit rate");
        Test.assertEqualMessage(AlwaysOn.figuresWidest(true, false, false, m), 228, "12-hour, two-digit hour, two-digit rate");
        Test.assertEqualMessage(AlwaysOn.figuresWidest(true, true, true, m), 222, "12-hour, one-digit hour, three-digit rate");
        Test.assertEqualMessage(AlwaysOn.figuresWidest(true, true, false, m), 185, "12-hour, one-digit hour, two-digit rate");
        Test.assertEqualMessage(AlwaysOn.figuresWidest(false, false, true, m), 238, "24-hour, three-digit rate");
        Test.assertEqualMessage(AlwaysOn.figuresWidest(false, false, false, m), 238, "24-hour, two-digit rate");
        Test.assertEqualMessage(AlwaysOn.labelsRight(m), 62, "AM or PM");
        Test.assertEqualMessage(AlwaysOn.widest(true, false, true, m), 299, "12-hour, two-digit hour, with AM or PM");
        Test.assertEqualMessage(AlwaysOn.widest(true, true, true, m), 293, "12-hour, one-digit hour, three-digit rate");
        Test.assertEqualMessage(AlwaysOn.widest(true, true, false, m), 256, "12-hour, one-digit hour, two-digit rate");
        Test.assertEqualMessage(AlwaysOn.widest(false, false, true, m), 238, "24-hour: the figures alone");
        return true;
    }

    // The block of the mock's sample, 10:08 AM and 172 bpm, a widest form, on a 416 screen: it is
    // 299 wide, so the figures end at 208 - 149 + 228 = 287, the time's cells from 48 and the
    // heart rate's from 125; AM's ink at 287 - 4 + 13 = 296, AM drawn 1 left of it; the baselines
    // 198 and 280, 62 + 20 + 62 = 144 centred on 208; the heart's tip at 280 - 31 + 22, its middle
    // the digits' middle, and its centre 15 + 24 left of the 1's own left edge (125 + 11). What is
    // drawn runs from the 1's left edge (48 + 11) to AM's end (295 + 63): 59 to 358, centred on
    // 208 within half a pixel. Nothing follows the heart rate (#91).
    (:test)
    static function theSampleIsCentredAndRightAligned(logger as Test.Logger) as Boolean {
        var ops = AlwaysOn.ops(208, 208, "10:08", "AM", "172", measures());
        Test.assertEqualMessage(text(ops), expect(
            [LineLayout.TIME, LineLayout.MERIDIEM, LineLayout.HEART_RATE, LineLayout.RATE] as Array<Number>,
            [48, 295, 97, 125] as Array<Number>, [198, 198, 271, 280] as Array<Number>), "10:08 AM, 172");
        for (var i = 0; i < ops.size(); i++) {
            var want = (ops[i].kind == LineLayout.HEART) ? Graphics.TEXT_JUSTIFY_CENTER : Graphics.TEXT_JUSTIFY_LEFT;
            Test.assertEqualMessage(ops[i].justify, want, "role " + ops[i].role + "'s justification");
        }
        Test.assertEqualMessage(ops[0].text, "10:08", "the time");
        Test.assertEqualMessage(ops[3].text, "172", "the heart rate");
        return true;
    }

    // The block stands still but for the hour's and the heart rate's number of digits: a narrower
    // time or heart rate of the same class keeps the figures' right edge and AM's or PM's column,
    // 287 and 296 under a two-digit hour (as 10:08 above, with any heart rate); under a one-digit
    // hour 208 - 293 / 2 + 222 = 284 and 293 with three digits, 208 - 256 / 2 + 185 = 265 and 274
    // with two or "--"; on a 24-hour watch 208 - 238 / 2 + 238 = 327, with no column. The heart
    // stays 15 + 24 left of the heart rate's first glyph; PM is drawn 3 left of the column. Off the
    // screen's centre, the whole block moves with it.
    (:test)
    static function theBlockMovesOnlyWithTheHoursDigits(logger as Test.Logger) as Boolean {
        var m = measures();
        var twelve = [LineLayout.TIME, LineLayout.MERIDIEM, LineLayout.HEART_RATE, LineLayout.RATE] as Array<Number>;
        var bases = [198, 198, 271, 280] as Array<Number>;
        Test.assertEqualMessage(text(AlwaysOn.ops(208, 208, "9:52", "AM", "172", m)),
            expect(twelve, [99, 292, 94, 122] as Array<Number>, bases), "9:52 AM, 172");
        Test.assertEqualMessage(text(AlwaysOn.ops(208, 208, "9:52", "PM", "--", m)),
            expect(twelve, [80, 271, 164, 203] as Array<Number>, bases), "9:52 PM, --");
        Test.assertEqualMessage(text(AlwaysOn.ops(208, 208, "12:59", "PM", "72", m)),
            expect(twelve, [48, 293, 145, 179] as Array<Number>, bases), "12:59 PM, 72: as 10:08");
        var roles = [LineLayout.TIME, LineLayout.HEART_RATE, LineLayout.RATE] as Array<Number>;
        Test.assertEqualMessage(text(AlwaysOn.ops(208, 208, "22:08", null, "172", m)),
            expect(roles, [88, 137, 165] as Array<Number>, [198, 271, 280] as Array<Number>), "22:08, 172");
        Test.assertEqualMessage(text(AlwaysOn.ops(160, 240, "22:08", null, "172", m)),
            expect(roles, [88 - 48, 137 - 48, 165 - 48] as Array<Number>, [230, 303, 312] as Array<Number>),
            "centred on (160, 240)");
        return true;
    }

    // §14.2: the mask's box is what the block draws, with the figures' font of ascent 103 and
    // height 142 and the labels' of 52 and 71 (the real ones at 416): across, the first glyph's
    // left (or the heart's) to AM's or PM's end, or on a 24-hour watch the figures' right edge;
    // down, the time's font box's top (198 - 103) to the heart rate's bottom (280 - 103 + 142);
    // padded.
    (:test)
    static function theMaskCoversExactlyTheBlock(logger as Test.Logger) as Boolean {
        var m = measures();
        var figures = [103, 142] as [Number, Number];
        var labels = [52, 71] as [Number, Number];
        var a = AlwaysOn.box(AlwaysOn.ops(208, 208, "10:08", "AM", "172", m), m, figures, labels, 0);
        Test.assertEqualMessage(a.toString(), [59, 95, 299, 224].toString(), "10:08 AM, 172: the 1's left edge to AM's end");
        var d = AlwaysOn.box(AlwaysOn.ops(208, 208, "9:52", "AM", "172", m), m, figures, labels, 2);
        Test.assertEqualMessage(d.toString(), [68, 93, 289, 228].toString(), "9:52 AM, 172: from the heart's left edge, padded");
        var c = AlwaysOn.box(AlwaysOn.ops(208, 208, "9:52", "PM", "--", m), m, figures, labels, 0);
        Test.assertEqualMessage(c.toString(), [81, 95, 252, 224].toString(), "9:52 PM, --: the 9's left edge (80 + 1) to PM's end");
        var e = AlwaysOn.box(AlwaysOn.ops(208, 208, "22:08", null, "172", m), m, figures, labels, 0);
        Test.assertEqualMessage(e.toString(), [91, 95, 236, 224].toString(), "22:08, 172: the 2's left edge (88 + 3) to the figures' end");
        return true;
    }

    // A digit is drawn centred in its cell: its lead is what its own width leaves of the cell's
    // left half, as the face's centring rounds it (the cell's half, 27, less the digit's, rounded
    // down); a dash fills its own width.
    (:test)
    static function theLead(logger as Test.Logger) as Boolean {
        var m = measures();
        Test.assertEqualMessage(AlwaysOn.lead("10:08", m), 11, "the 1: 27 - 16");
        Test.assertEqualMessage(AlwaysOn.lead("72", m), 5, "the 7: 27 - 22");
        Test.assertEqualMessage(AlwaysOn.lead("08:08", m), 1, "the 0: 27 - 26");
        Test.assertEqualMessage(AlwaysOn.lead("--", m), 0, "the dashes");
        return true;
    }

}
