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
        m.meridiem = 63;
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
    // height and its width (its polygon's half-width, 0.8174 hs, rounded up, twice).
    (:test)
    static function theLengthsFollowTheFonts(logger as Test.Logger) as Boolean {
        var table = [
            [90, 45, 62, 20, 13, 15, 44, 48],     // hs 28.71, half-width 23.46
            [56, 28, 39, 12, 8, 10, 27, 30],      // hs 17.61, 14.40
            [101, 50, 69, 22, 14, 17, 49, 54]     // hs 31.97, 26.13
        ] as Array<Array<Number> >;
        for (var i = 0; i < table.size(); i++) {
            var t = table[i];
            var m = AlwaysOn.measures(t[0], t[1]);
            var got = [m.cap, m.gapLines, m.gapLabels, m.heartGap, m.heartH, m.heartW] as Array<Number>;
            Test.assertEqualMessage(got.toString(), t.slice(2, null).toString(), "at " + t[0] + " and " + t[1]);
        }
        return true;
    }

    // The block of the mock's sample, 10:08 AM and 172 bpm, on a 416 screen: the figures
    // right-aligned to x 271, the time's cells from 32, the heart rate's from 109; AM and BPM at
    // 271 + 13; the baselines 198 and 280, 62 + 20 + 62 = 144 centred on 208; the heart's tip at
    // 280 - 31 + 22, so its middle is the digits' middle, and its centre 15 + 24 left of the 1's
    // own left edge (109 + 11). Across, what is drawn runs from the 1's left edge (32 + 11) to
    // BPM's end (284 + 89): 43 to 373, centred on 208.
    (:test)
    static function theSampleIsCentredAndRightAligned(logger as Test.Logger) as Boolean {
        var ops = AlwaysOn.ops(208, 208, "10:08", "AM", "172", measures());
        Test.assertEqualMessage(text(ops), expect(
            [LineLayout.TIME, LineLayout.MERIDIEM, LineLayout.HEART_RATE, LineLayout.RATE, LineLayout.BPM] as Array<Number>,
            [32, 284, 81, 109, 284] as Array<Number>, [198, 198, 271, 280, 280] as Array<Number>), "10:08 AM, 172");
        for (var i = 0; i < ops.size(); i++) {
            var want = (ops[i].kind == LineLayout.HEART) ? Graphics.TEXT_JUSTIFY_CENTER : Graphics.TEXT_JUSTIFY_LEFT;
            Test.assertEqualMessage(ops[i].justify, want, "role " + ops[i].role + "'s justification");
        }
        Test.assertEqualMessage(ops[0].text, "10:08", "the time");
        Test.assertEqualMessage(ops[3].text, "172", "the heart rate");
        return true;
    }

    // 24 hours: no AM or PM, and the block centred on what is drawn, 22:08 from its first 2's left
    // edge (36 + 3) to BPM's end (288 + 89). 12 hours with a narrow time: the heart rate's line,
    // heart first, is the wider, and decides the left edge (74 - 24), and the figures' right edge
    // with it. No reading: "--" in the dashes' own widths, the heart 15 + 24 left of them.
    (:test)
    static function theWiderLineDecides(logger as Test.Logger) as Boolean {
        var m = measures();
        var roles = [LineLayout.TIME, LineLayout.HEART_RATE, LineLayout.RATE, LineLayout.BPM] as Array<Number>;
        Test.assertEqualMessage(text(AlwaysOn.ops(208, 208, "22:08", null, "172", m)),
            expect(roles, [36, 85, 113, 288] as Array<Number>, [198, 271, 280, 280] as Array<Number>), "22:08, 172");
        var twelve = [LineLayout.TIME, LineLayout.MERIDIEM, LineLayout.HEART_RATE, LineLayout.RATE, LineLayout.BPM]
            as Array<Number>;
        Test.assertEqualMessage(text(AlwaysOn.ops(208, 208, "9:52", "AM", "172", m)),
            expect(twelve, [79, 277, 74, 102, 277] as Array<Number>, [198, 198, 271, 280, 280] as Array<Number>), "9:52 AM, 172");
        Test.assertEqualMessage(text(AlwaysOn.ops(208, 208, "9:52", "PM", "--", m)),
            expect(twelve, [64, 262, 148, 187, 262] as Array<Number>, [198, 198, 271, 280, 280] as Array<Number>), "9:52 PM, --");
        // Off the screen's centre, the whole block moves with it.
        var moved = AlwaysOn.ops(160, 240, "22:08", null, "172", m);
        Test.assertEqualMessage(text(moved),
            expect(roles, [36 - 48, 85 - 48, 113 - 48, 288 - 48] as Array<Number>, [230, 303, 312, 312] as Array<Number>),
            "centred on (160, 240)");
        return true;
    }

    // §14.2: the mask's box is what the block draws, with the figures' font of ascent 103 and
    // height 142 and the labels' of 52 and 71 (the real ones at 416): across, the first glyph's
    // left to BPM's end; down, the time's font box's top (198 - 103) to the heart rate's bottom
    // (280 - 103 + 142); padded.
    (:test)
    static function theMaskCoversExactlyTheBlock(logger as Test.Logger) as Boolean {
        var m = measures();
        var figures = [103, 142] as [Number, Number];
        var labels = [52, 71] as [Number, Number];
        var a = AlwaysOn.box(AlwaysOn.ops(208, 208, "10:08", "AM", "172", m), m, figures, labels, 0);
        Test.assertEqualMessage(a.toString(), [43, 95, 330, 224].toString(), "10:08 AM, 172: the 1's left edge to BPM's end");
        var d = AlwaysOn.box(AlwaysOn.ops(208, 208, "9:52", "AM", "172", m), m, figures, labels, 2);
        Test.assertEqualMessage(d.toString(), [48, 93, 320, 228].toString(), "9:52 AM, 172: from the heart's left edge, padded");
        var c = AlwaysOn.box(AlwaysOn.ops(208, 208, "9:52", "PM", "--", m), m, figures, labels, 0);
        Test.assertEqualMessage(c.toString(), [65, 95, 286, 224].toString(), "9:52 PM, --: the 9's left edge (64 + 1)");
        return true;
    }

    // A digit is drawn centred in its cell: lead and trail are what its own width leaves of the
    // cell at each end, as the face's centring rounds it (the cell's half, 27, less the digit's,
    // rounded down); a dash fills its own width.
    (:test)
    static function leadAndTrail(logger as Test.Logger) as Boolean {
        var m = measures();
        Test.assertEqualMessage(AlwaysOn.lead("10:08", m), 11, "the 1: 27 - 16");
        Test.assertEqualMessage(AlwaysOn.trail("10:08", m), 0, "the 8 fills its cell");
        Test.assertEqualMessage(AlwaysOn.lead("72", m), 5, "the 7: 27 - 22");
        Test.assertEqualMessage(AlwaysOn.trail("172", m), 3, "the 2: 27 - 24");
        Test.assertEqualMessage(AlwaysOn.trail("47", m), 4, "the 7: 27 - 23");
        Test.assertEqualMessage(AlwaysOn.lead("--", m) + AlwaysOn.trail("--", m), 0, "the dashes");
        return true;
    }

}
