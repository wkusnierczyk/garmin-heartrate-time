using Toybox.Graphics;
using Toybox.Test;

import Toybox.Lang;


// The always-on block's arithmetic (AlwaysOn, #67) with the real fonts' measures at 416 written
// out, so that every figure below can be worked out by hand: Saira Semi Condensed SemiBold 90,
// its digits 52 32 48 48 51 49 52 45 54 52 wide (the cell 54), the colon 23, the dash 31; at 45,
// AM 63, PM 62 and BPM 89 wide. LowPowerTest draws the same block through the face in the real
// fonts.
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
        m.bpm = 89;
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
    // margins: the widest last digit's short of its cell, A's and B's or P's left bearings.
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
            var got = [m.cap, m.gapLines, m.gapLabels, m.heartGap, m.heartH, m.heartW, m.digitRight, m.leftA, m.leftBP]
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
    // 238, either way. The labels reach 89 - 3 past their column (BPM; AM 63 - 1, PM 62 - 3).
    (:test)
    static function theWidestForms(logger as Test.Logger) as Boolean {
        var m = measures();
        Test.assertEqualMessage(AlwaysOn.figuresWidest(true, false, true, m), 228, "12-hour, two-digit hour, three-digit rate");
        Test.assertEqualMessage(AlwaysOn.figuresWidest(true, false, false, m), 228, "12-hour, two-digit hour, two-digit rate");
        Test.assertEqualMessage(AlwaysOn.figuresWidest(true, true, true, m), 222, "12-hour, one-digit hour, three-digit rate");
        Test.assertEqualMessage(AlwaysOn.figuresWidest(true, true, false, m), 185, "12-hour, one-digit hour, two-digit rate");
        Test.assertEqualMessage(AlwaysOn.figuresWidest(false, false, true, m), 238, "24-hour, three-digit rate");
        Test.assertEqualMessage(AlwaysOn.figuresWidest(false, false, false, m), 238, "24-hour, two-digit rate");
        Test.assertEqualMessage(AlwaysOn.labelsRight(true, m), 86, "12-hour labels");
        Test.assertEqualMessage(AlwaysOn.labelsRight(false, m), 86, "24-hour labels");
        return true;
    }

    // The block of the mock's sample, 10:08 AM and 172 bpm, a widest form, on a 416 screen: it is
    // 228 - 4 + 13 + 86 = 323 wide, so the figures end at 208 - 161 + 228 = 275, the time's cells
    // from 36 and the heart rate's from 113; the labels' ink at 275 - 4 + 13 = 284, AM drawn 1
    // left of it and BPM 3; the baselines 198 and 280, 62 + 20 + 62 = 144 centred on 208; the
    // heart's tip at 280 - 31 + 22, its middle the digits' middle, and its centre 15 + 24 left of
    // the 1's own left edge (113 + 11). What is drawn runs from the 1's left edge (36 + 11) to
    // BPM's end (281 + 89): 47 to 370, centred on 208.
    (:test)
    static function theSampleIsCentredAndRightAligned(logger as Test.Logger) as Boolean {
        var ops = AlwaysOn.ops(208, 208, "10:08", "AM", "172", measures());
        Test.assertEqualMessage(text(ops), expect(
            [LineLayout.TIME, LineLayout.MERIDIEM, LineLayout.HEART_RATE, LineLayout.RATE, LineLayout.BPM] as Array<Number>,
            [36, 283, 85, 113, 281] as Array<Number>, [198, 198, 271, 280, 280] as Array<Number>), "10:08 AM, 172");
        for (var i = 0; i < ops.size(); i++) {
            var want = (ops[i].kind == LineLayout.HEART) ? Graphics.TEXT_JUSTIFY_CENTER : Graphics.TEXT_JUSTIFY_LEFT;
            Test.assertEqualMessage(ops[i].justify, want, "role " + ops[i].role + "'s justification");
        }
        Test.assertEqualMessage(ops[0].text, "10:08", "the time");
        Test.assertEqualMessage(ops[3].text, "172", "the heart rate");
        return true;
    }

    // The block stands still but for the hour's and the heart rate's number of digits: a narrower
    // time or heart rate of the same class keeps the figures' right edge and the labels' column,
    // 275 and 284 under a two-digit hour (as 10:08 above, with any heart rate); under a one-digit
    // hour 208 - 317 / 2 + 222 = 272 and 281 with three digits, 208 - 280 / 2 + 185 = 253 and 262
    // with two or "--"; 280 and 289 on a 24-hour watch. The heart stays 15 + 24 left of the heart
    // rate's first glyph; PM is drawn 3 left of the column, as BPM. Off the screen's centre, the
    // whole block moves with it.
    (:test)
    static function theBlockMovesOnlyWithTheHoursDigits(logger as Test.Logger) as Boolean {
        var m = measures();
        var twelve = [LineLayout.TIME, LineLayout.MERIDIEM, LineLayout.HEART_RATE, LineLayout.RATE, LineLayout.BPM]
            as Array<Number>;
        var bases = [198, 198, 271, 280, 280] as Array<Number>;
        Test.assertEqualMessage(text(AlwaysOn.ops(208, 208, "9:52", "AM", "172", m)),
            expect(twelve, [87, 280, 82, 110, 278] as Array<Number>, bases), "9:52 AM, 172");
        Test.assertEqualMessage(text(AlwaysOn.ops(208, 208, "9:52", "PM", "--", m)),
            expect(twelve, [68, 259, 152, 191, 259] as Array<Number>, bases), "9:52 PM, --");
        Test.assertEqualMessage(text(AlwaysOn.ops(208, 208, "12:59", "PM", "72", m)),
            expect(twelve, [36, 281, 133, 167, 281] as Array<Number>, bases), "12:59 PM, 72: as 10:08");
        var roles = [LineLayout.TIME, LineLayout.HEART_RATE, LineLayout.RATE, LineLayout.BPM] as Array<Number>;
        Test.assertEqualMessage(text(AlwaysOn.ops(208, 208, "22:08", null, "172", m)),
            expect(roles, [41, 90, 118, 286] as Array<Number>, [198, 271, 280, 280] as Array<Number>), "22:08, 172");
        Test.assertEqualMessage(text(AlwaysOn.ops(160, 240, "22:08", null, "172", m)),
            expect(roles, [41 - 48, 90 - 48, 118 - 48, 286 - 48] as Array<Number>, [230, 303, 312, 312] as Array<Number>),
            "centred on (160, 240)");
        return true;
    }

    // §14.2: the mask's box is what the block draws, with the figures' font of ascent 103 and
    // height 142 and the labels' of 52 and 71 (the real ones at 416): across, the first glyph's
    // left (or the heart's) to BPM's end; down, the time's font box's top (198 - 103) to the
    // heart rate's bottom (280 - 103 + 142); padded.
    (:test)
    static function theMaskCoversExactlyTheBlock(logger as Test.Logger) as Boolean {
        var m = measures();
        var figures = [103, 142] as [Number, Number];
        var labels = [52, 71] as [Number, Number];
        var a = AlwaysOn.box(AlwaysOn.ops(208, 208, "10:08", "AM", "172", m), m, figures, labels, 0);
        Test.assertEqualMessage(a.toString(), [47, 95, 323, 224].toString(), "10:08 AM, 172: the 1's left edge to BPM's end");
        var d = AlwaysOn.box(AlwaysOn.ops(208, 208, "9:52", "AM", "172", m), m, figures, labels, 2);
        Test.assertEqualMessage(d.toString(), [56, 93, 313, 228].toString(), "9:52 AM, 172: from the heart's left edge, padded");
        var c = AlwaysOn.box(AlwaysOn.ops(208, 208, "9:52", "PM", "--", m), m, figures, labels, 0);
        Test.assertEqualMessage(c.toString(), [69, 95, 279, 224].toString(), "9:52 PM, --: the 9's left edge (68 + 1)");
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
