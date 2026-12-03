using Toybox.Test;

import Toybox.Lang;


// Stats (#48), the arithmetic of low / avg / high (DESIGN.md §11), against the design's figures
// at 416 and on every screen family.
(:test)
class StatsTest {

    static const SCREENS = [260, 280, 320, 360, 390, 416, 448, 454, 466] as Array<Number>;

    // §11 at 416: the symbol 14 px wide, bars 3 px high with their tops 14, 8 (the design's 8.5,
    // rounded down) and 3 px above the baseline, 7 px to the value and 26 between the items.
    (:test)
    static function at416TheDesignsFigures(logger as Test.Logger) as Boolean {
        Test.assertEqual(Stats.symbolWidth(416), 14);
        Test.assertEqual(Stats.barHeight(416), 3);
        var r = Stats.rises(416);
        Test.assertMessage(r[0] == 14 && r[1] == 8 && r[2] == 3, "the bars' tops 14, 8 and 3 above the baseline: "
            + r[0] + " " + r[1] + " " + r[2]);
        // Values 52, 78 and 164 in cells of 11: items 14 + 7 + 22, 14 + 7 + 22 and 14 + 7 + 33
        // wide, 26 between, 192 in all, from 208 - 96.
        var g = Stats.group(208, 416, [52, 78, 164] as Array<Number>, 11);
        Test.assertEqual(g.width, 192);
        Test.assertMessage(g.symbolX[0] == 112 && g.symbolX[1] == 181 && g.symbolX[2] == 250,
            "the symbols at 112, 181, 250: " + g.symbolX[0] + " " + g.symbolX[1] + " " + g.symbolX[2]);
        Test.assertMessage(g.valueX[0] == 133 && g.valueX[1] == 202 && g.valueX[2] == 271,
            "the values at 133, 202, 271: " + g.valueX[0] + " " + g.valueX[1] + " " + g.valueX[2]);
        Test.assertMessage(g.texts[0].equals("52") && g.texts[1].equals("78") && g.texts[2].equals("164"), "the texts");
        return true;
    }

    // The bottom bar is lit for the lowest, the middle for the average, the top for the highest.
    (:test)
    static function theLitBarMarksWhichItIs(logger as Test.Logger) as Boolean {
        Test.assertEqual(Stats.lit(Stats.LOWEST), Stats.BOTTOM);
        Test.assertEqual(Stats.lit(Stats.AVERAGE), Stats.MIDDLE);
        Test.assertEqual(Stats.lit(Stats.HIGHEST), Stats.TOP);
        return true;
    }

    // The group's width follows the values' digit counts, never their digits (owner, mock 4),
    // and it is centred on cx: its left edge cx - width / 2.
    (:test)
    static function theWidthFollowsTheDigitCountsAlone(logger as Test.Logger) as Boolean {
        var a = Stats.group(200, 416, [11, 11, 111] as Array<Number>, 12);
        var b = Stats.group(200, 416, [99, 88, 254] as Array<Number>, 12);
        Test.assertEqual(a.width, b.width);
        for (var i = 0; i < 3; i++) {
            Test.assertEqual(a.symbolX[i], b.symbolX[i]);
            Test.assertEqual(a.valueX[i], b.valueX[i]);
        }
        Test.assertEqual(a.symbolX[0], 200 - a.width / 2);
        var c = Stats.group(200, 416, [100, 120, 180] as Array<Number>, 12);
        Test.assertEqualMessage(c.width, a.width + 2 * 12, "two more digits, two more cells");
        Test.assertEqual(c.symbolX[0], 200 - c.width / 2);
        return true;
    }

    // On every screen family: the three bars a pixel or more apart, in order, the bottom one
    // ending on or above the baseline, and the items in order, the value after its symbol.
    (:test)
    static function theSymbolHoldsOnEveryScreen(logger as Test.Logger) as Boolean {
        for (var i = 0; i < SCREENS.size(); i++) {
            var s = SCREENS[i];
            var r = Stats.rises(s);
            var h = Stats.barHeight(s);
            var ok = r[0] - h > r[1] && r[1] - h > r[2] && r[2] >= h && h >= 1 && Stats.symbolWidth(s) > h;
            var g = Stats.group(s / 2, s, [254, 254, 254] as Array<Number>, 10);
            for (var k = 0; k < 3; k++) {
                ok = ok && g.valueX[k] > g.symbolX[k] + Stats.symbolWidth(s)
                    && (k == 0 || g.symbolX[k] > g.valueX[k - 1] + 3 * 10);
            }
            if (!ok) {
                Test.assertMessage(false, "the symbol or the items do not hold at " + s + ": rises " + r[0] + " " + r[1]
                    + " " + r[2] + ", bar " + h);
            }
        }
        return true;
    }

}
