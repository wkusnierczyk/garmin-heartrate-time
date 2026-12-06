using Toybox.Math;
using Toybox.Test;

import Toybox.Lang;


// The design's tables (DESIGN.md §5.1, §5.2, §6.1) give every figure at 416 px, as the mock
// of the settled line (owner, 2026-12-03, #43) places them; the other
// screens follow from the fractions.
(:test)
class LayoutTest {

    (:test)
    static function lengthsAreFractionsOfTheShorterSideInWholePixels(logger as Test.Logger) as Boolean {
        Test.assertEqual(Geometry.side(416, 416), 416);
        Test.assertEqual(Geometry.side(320, 360), 320);
        Test.assertEqual(Geometry.side(486, 448), 448);
        Test.assertEqual(Geometry.len(0.125, 416), 52);
        Test.assertEqual(Geometry.len(0.279, 260), 73);
        Test.assertEqualMessage(Geometry.stroke(0.0063, 416), 3, "2.6 px is a 3 px stroke");
        Test.assertEqualMessage(Geometry.stroke(0.001, 260), 1, "a stroke never goes below 1 px");
        Test.assertEqualMessage(Geometry.at(0.5, 320, 360), 180, "the square is centred: 20 px above it on 320 x 360");
        Test.assertEqualMessage(Geometry.at(0.0, 320, 360), 20, "and it starts 20 px down");
        Test.assertEqualMessage(Geometry.at(0.0, 320, 320), 0, "across, the square is the screen");
        return true;
    }

    // The settled line (owner, 2026-12-03, #43), as its mock places it: the line's baseline
    // 85 + its cap height, the labels' row (AM/PM) 24 under it, the date 10 above the digits' top, the
    // plot 22 under the labels with its bottom where it was.
    (:test)
    static function thePlotInTheCentreAt416(logger as Test.Logger) as Boolean {
        var f = Layout.frame(416, 416, Layout.CENTRE, false);
        Test.assertMessage(!f.gauge, "the centre layout");
        Test.assertEqual(f.s, 416);
        Test.assertEqual(f.cx, 208);
        Test.assertEqual(f.cy, 208);
        Test.assertEqual(f.dateBase, 75);
        Test.assertEqual(f.lineBase, 121);
        Test.assertEqualMessage(f.lineBase - Layout.cap(52), 85, "the digits' top");
        Test.assertEqual(f.lineLabelBase, 145);
        Test.assertEqual(f.plotX, 62);
        Test.assertEqual(f.plotY, 167);
        Test.assertEqual(f.plotW, 296);
        Test.assertEqualMessage(f.plotY + f.plotH, 284, "without low / avg / high the plot ends at 284 (#52)");
        Test.assertEqual(f.statsBase, 342);
        Test.assertEqual(f.dateSize, 22);
        Test.assertEqualMessage(f.gaugeR, 0, "no gauge in this layout");
        var g = Layout.frame(416, 416, Layout.CENTRE, true);
        Test.assertEqualMessage(g.plotY + g.plotH, 264, "with low / avg / high the plot ends at 264 (#52)");
        return true;
    }

    (:test)
    static function thePlotAsAGaugeAt416(logger as Test.Logger) as Boolean {
        var f = Layout.frame(416, 416, Layout.GAUGE, true);
        Test.assertMessage(f.gauge, "the gauge layout");
        Test.assertEqual(f.gaugeR, 200);
        Test.assertEqual(f.gaugeD, 44);
        Test.assertEqual(f.dateBase, 166);
        Test.assertEqual(f.lineBase, 214);
        Test.assertEqual(f.lineLabelBase, 238);
        Test.assertEqualMessage(f.statsBase, 272, "6 px above the 278 of #48 (#75)");
        Test.assertEqual(f.emptyBase, 320);
        Test.assertEqualMessage(f.bottomBase, 370, "the bottom line where the upper of the two stood (#75)");
        Test.assertEqual(f.bottomSize, 28);
        Test.assertEqualMessage(f.valueSize, 28, "low / avg / high at the bottom line's size (#75)");
        Test.assertEqualMessage(f.plotW, 0, "no plot rectangle in this layout");
        return true;
    }

    // A rectangle is laid out in its centred square: across as a 320 px screen, and 20 px
    // further down than one.
    (:test)
    static function aRectangleIsLaidOutInItsCentredSquare(logger as Test.Logger) as Boolean {
        var square = Layout.frame(320, 320, Layout.CENTRE, true);
        var tall = Layout.frame(320, 360, Layout.CENTRE, true);
        Test.assertEqual(tall.s, 320);
        Test.assertEqual(tall.cx, 160);
        Test.assertEqual(tall.cy, 180);
        Test.assertEqual(tall.plotX, square.plotX);
        Test.assertEqual(tall.plotW, square.plotW);
        Test.assertEqual(tall.plotH, square.plotH);
        Test.assertEqual(tall.dateBase, square.dateBase + 20);
        Test.assertEqual(tall.lineBase, square.lineBase + 20);
        Test.assertEqual(tall.lineLabelBase, square.lineLabelBase + 20);
        Test.assertEqual(tall.plotY, square.plotY + 20);
        Test.assertEqual(tall.statsBase, square.statsBase + 20);

        var gauge = Layout.frame(448, 486, Layout.GAUGE, true);
        Test.assertEqual(gauge.s, 448);
        Test.assertEqualMessage(gauge.lineBase, 19 + 230, "0.514 of 448, below the 19 px margin");
        Test.assertEqualMessage(gauge.gaugeR, 215, "the gauge's radius follows the shorter side");
        Test.assertEqualMessage(gauge.bottomBase, 19 + 398, "0.8894 of 448, below the 19 px margin");
        return true;
    }

    // Every screen family of the production fonts: the elements stay in their order, inside
    // the square; the date's top stays above the digits', the labels' row (AM/PM) above the plot or
    // low / avg / high; and in the gauge layout the line's block (the digits' top to the
    // labels' baseline) stays centred on cy within 2 px, as the mock centres it.
    (:test)
    static function theElementsKeepTheirOrderOnEveryScreen(logger as Test.Logger) as Boolean {
        var screens = [[260, 260], [280, 280], [360, 360], [390, 390], [416, 416], [454, 454], [466, 466],
                       [320, 360], [448, 486]] as Array<Array<Number> >;
        for (var i = 0; i < screens.size(); i++) {
            var w = screens[i][0];
            var h = screens[i][1];
            var top = (h - Geometry.side(w, h)) / 2;
            var c = Layout.frame(w, h, Layout.CENTRE, true);
            var cap = Layout.cap(scalerSize(Layout.TIME_SIZE, Geometry.side(w, h)));
            var ok = top < c.dateBase - c.dateSize && c.dateBase < c.lineBase - cap
                && c.lineLabelBase < c.plotY && c.plotY + c.plotH < c.statsBase && c.statsBase < h - top
                && c.plotX > 0 && c.plotX + c.plotW < w;
            if (!ok) {
                Test.assertMessage(false, "the centre layout is out of order at " + w + " x " + h);
            }
            var g = Layout.frame(w, h, Layout.GAUGE, true);
            ok = g.dateBase < g.lineBase - cap && g.lineLabelBase < g.statsBase - g.valueSize
                && g.statsBase < g.emptyBase && g.emptyBase < g.bottomBase - g.bottomSize
                && g.bottomBase < h - top
                && g.cy - (g.gaugeR - g.gaugeD) < g.dateBase - g.dateSize
                && (g.lineBase - cap + g.lineLabelBase - 2 * g.cy).abs() <= 4;
            if (!ok) {
                Test.assertMessage(false, "the gauge layout is out of order at " + w + " x " + h);
            }
        }
        return true;
    }

    // The line's em comes back from its font's ascent, which ttf2bmp rounds up from em x
    // 1.135, at every size the production fonts have (tools/check-font-config.py checks the
    // bitmaps' bases), and the cap height is 0.688 of it.
    // A font's size as garmin-font-scaler makes it from a fraction of s: rounded half to even,
    // as Python's round, where Geometry.len rounds half up. They differ where the size falls on
    // a half pixel: the time at 260 (32.5, so 32) and the line's labels at 360 (22.5, so 22).
    // The face reads its line's size from the font (Layout.em), so a test that compares a
    // loaded font with the design takes this.
    static function scalerSize(fraction as Float, s as Number) as Number {
        var x = fraction * s;
        var f = Math.floor(x).toNumber();
        var d = x - f;
        if ((d - 0.5).abs() < 0.0001) {
            return (f % 2 == 0) ? f : f + 1;
        }
        return (d > 0.5) ? f + 1 : f;
    }

    (:test)
    static function theScalerRoundsHalfToEven(logger as Test.Logger) as Boolean {
        Test.assertEqualMessage(scalerSize(Layout.TIME_SIZE, 260), 32, "the time at 260: 32.5 to 32");
        Test.assertEqualMessage(Geometry.len(Layout.TIME_SIZE, 260), 33, "where Geometry.len gives 33");
        Test.assertEqualMessage(scalerSize(Layout.LABEL_SIZE, 360), 22, "the labels at 360: 22.5 to 22");
        Test.assertEqualMessage(scalerSize(Layout.LABEL_SIZE, 280), 18, "the labels at 280: 17.5 to 18");
        Test.assertEqual(scalerSize(Layout.TIME_SIZE, 416), 52);
        Test.assertEqual(scalerSize(Layout.TIME_SIZE, 454), 57);
        Test.assertEqual(scalerSize(Layout.DATE_SIZE, 466), 25);
        return true;
    }

    (:test)
    static function theEmComesBackFromTheAscent(logger as Test.Logger) as Boolean {
        var sizes = [16, 18, 20, 22, 24, 26, 28, 29, 32, 35, 40, 45, 49, 52, 56, 57, 58] as Array<Number>;
        for (var i = 0; i < sizes.size(); i++) {
            var ascent = Math.ceil(sizes[i] * Layout.ASCENDER - 0.0001).toNumber();
            Test.assertEqualMessage(Layout.em(ascent), sizes[i], "the em of an ascent of " + ascent);
        }
        Test.assertEqual(Layout.em(60), 52);
        Test.assertEqual(Layout.cap(52), 36);
        Test.assertEqual(Layout.cap(32), 22);
        return true;
    }

    (:test)
    static function aBaselineIsTheTopPlusTheAscent(logger as Test.Logger) as Boolean {
        Test.assertEqual(Layout.top(121, 60), 61);
        return true;
    }

}
