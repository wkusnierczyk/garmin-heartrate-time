using Toybox.Test;

import Toybox.Lang;


// Stats (#48), the arithmetic of low / avg / high (DESIGN.md §11), against the design's figures
// at 416 and on every screen family.
(:test)
class StatsTest {

    static const SCREENS = [260, 280, 320, 360, 390, 416, 448, 454, 466] as Array<Number>;

    // §11 at 416, the values at 28 px and the symbols scaled with them (owner, 2026-12-04, #75):
    // the symbol 20 px wide, bars 4 px high with their tops 20, 12 and 4 px above the baseline,
    // 10 px to the value and twice that, 20, between the items.
    (:test)
    static function at416TheDesignsFigures(logger as Test.Logger) as Boolean {
        Test.assertEqual(Stats.symbolWidth(416), 20);
        Test.assertEqual(Stats.barHeight(416), 4);
        var r = Stats.rises(416);
        Test.assertMessage(r[0] == 20 && r[1] == 12 && r[2] == 4, "the bars' tops 20, 12 and 4 above the baseline: "
            + r[0] + " " + r[1] + " " + r[2]);
        // Values 52, 78 and 164 in cells of 17: items 20 + 10 + 34, 20 + 10 + 34 and 20 + 10 + 51
        // wide, 20 between, 249 in all, from 208 - 124.
        var g = Stats.group(208, 416, [52, 78, 164] as Array<Number>, 17);
        Test.assertEqual(g.width, 249);
        Test.assertMessage(g.symbolX[0] == 84 && g.symbolX[1] == 168 && g.symbolX[2] == 252,
            "the symbols at 84, 168, 252: " + g.symbolX[0] + " " + g.symbolX[1] + " " + g.symbolX[2]);
        Test.assertMessage(g.valueX[0] == 114 && g.valueX[1] == 198 && g.valueX[2] == 282,
            "the values at 114, 198, 282: " + g.valueX[0] + " " + g.valueX[1] + " " + g.valueX[2]);
        Test.assertMessage(g.texts[0].equals("52") && g.texts[1].equals("78") && g.texts[2].equals("164"), "the texts");
        return true;
    }

    // The gauge layout's baseline (#75): the frame's, 272 at 416, where the widest group in cells of
    // 17 px fits; at 280, in cells of 12, raised to 177 from the frame's 183, the lowest where its
    // box (196 px wide) is inside the gauge's inside (105).
    (:test)
    static function theGaugeRowClearsTheGaugesInside(logger as Test.Logger) as Boolean {
        Test.assertEqual(Stats.gaugeBase(Layout.frame(416, 416, Layout.GAUGE, true), 17), 272);
        var f = Layout.frame(280, 280, Layout.GAUGE, true);
        Test.assertEqual(f.statsBase, 183);
        Test.assertEqual(Stats.gaugeBase(f, 12), 177);
        Test.assertEqualMessage(Stats.gaugeBase(f, 8), 183, "a narrower group stays on the frame's baseline");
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
    // ending on or above the baseline, the items in order, the value after its symbol, and the
    // gap between the items twice the gap between a symbol and its value (#75).
    (:test)
    static function theSymbolHoldsOnEveryScreen(logger as Test.Logger) as Boolean {
        for (var i = 0; i < SCREENS.size(); i++) {
            var s = SCREENS[i];
            var r = Stats.rises(s);
            var h = Stats.barHeight(s);
            var ok = r[0] - h > r[1] && r[1] - h > r[2] && r[2] >= h && h >= 1 && Stats.symbolWidth(s) > h;
            var g = Stats.group(s / 2, s, [254, 254, 254] as Array<Number>, 10);
            for (var k = 0; k < 3; k++) {
                var gap = g.valueX[k] - g.symbolX[k] - Stats.symbolWidth(s);
                ok = ok && gap > 0 && (k == 0 || g.symbolX[k] - (g.valueX[k - 1] + 3 * 10) == 2 * gap);
            }
            if (!ok) {
                Test.assertMessage(false, "the symbol or the items do not hold at " + s + ": rises " + r[0] + " " + r[1]
                    + " " + r[2] + ", bar " + h);
            }
        }
        return true;
    }

}
