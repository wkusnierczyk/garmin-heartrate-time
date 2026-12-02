using Toybox.Test;

import Toybox.Lang;


// The design's tables (DESIGN.md §5.1, §5.2, §6.1) give every figure at 416 px; the other
// screens follow from the fractions.
(:test)
class LayoutTest {

    (:test)
    static function lengthsAreFractionsOfTheShorterSideInWholePixels(logger as Test.Logger) as Boolean {
        Test.assertEqual(Geometry.side(416, 416), 416);
        Test.assertEqual(Geometry.side(320, 360), 320);
        Test.assertEqual(Geometry.side(486, 448), 448);
        Test.assertEqual(Geometry.len(0.106, 416), 44);
        Test.assertEqual(Geometry.len(0.279, 260), 73);
        Test.assertEqualMessage(Geometry.stroke(0.0063, 416), 3, "2.6 px is a 3 px stroke");
        Test.assertEqualMessage(Geometry.stroke(0.001, 260), 1, "a stroke never goes below 1 px");
        Test.assertEqualMessage(Geometry.at(0.5, 320, 360), 180, "the square is centred: 20 px above it on 320 x 360");
        Test.assertEqualMessage(Geometry.at(0.0, 320, 360), 20, "and it starts 20 px down");
        Test.assertEqualMessage(Geometry.at(0.0, 320, 320), 0, "across, the square is the screen");
        return true;
    }

    (:test)
    static function thePlotInTheCentreAt416(logger as Test.Logger) as Boolean {
        var f = Layout.frame(416, 416, Layout.CENTRE, false);
        Test.assertMessage(!f.gauge, "the centre layout");
        Test.assertEqual(f.s, 416);
        Test.assertEqual(f.cx, 208);
        Test.assertEqual(f.cy, 208);
        Test.assertEqual(f.dateBase, 76);
        Test.assertEqual(f.lineBase, 116);
        Test.assertEqual(f.plotX, 62);
        Test.assertEqual(f.plotY, 140);
        Test.assertEqual(f.plotW, 296);
        Test.assertEqualMessage(f.plotH, 160, "without low / avg / high the plot is 160 high");
        Test.assertEqual(f.statsBase, 342);
        Test.assertEqual(f.timeSize, 44);
        Test.assertEqual(f.smallSize, 22);
        Test.assertEqualMessage(f.gaugeR, 0, "no gauge in this layout");
        Test.assertEqualMessage(Layout.frame(416, 416, Layout.CENTRE, true).plotH, 140,
            "with low / avg / high the plot is 140 high");
        return true;
    }

    (:test)
    static function thePlotAsAGaugeAt416(logger as Test.Logger) as Boolean {
        var f = Layout.frame(416, 416, Layout.GAUGE, true);
        Test.assertMessage(f.gauge, "the gauge layout");
        Test.assertEqual(f.gaugeR, 200);
        Test.assertEqual(f.gaugeD, 44);
        Test.assertEqual(f.dateBase, 172);
        Test.assertEqual(f.lineBase, 214);
        Test.assertEqual(f.statsBase, 258);
        Test.assertEqual(f.emptyBase, 300);
        Test.assertEqual(f.labelBase, 380);
        Test.assertEqual(f.labelStartX, 142);
        Test.assertEqual(f.labelEndX, 274);
        Test.assertEqualMessage(f.plotW, 0, "no plot rectangle in this layout");
        Test.assertEqualMessage(f.timeSize, 44, "the time is one size in both layouts");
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
        Test.assertEqual(tall.plotY, square.plotY + 20);
        Test.assertEqual(tall.statsBase, square.statsBase + 20);
        Test.assertEqual(tall.timeSize, 34);

        var gauge = Layout.frame(448, 486, Layout.GAUGE, true);
        Test.assertEqual(gauge.s, 448);
        Test.assertEqualMessage(gauge.lineBase, 19 + 230, "0.514 of 448, below the 19 px margin");
        Test.assertEqualMessage(gauge.gaugeR, 215, "the gauge's radius follows the shorter side");
        Test.assertEqual(gauge.labelStartX + gauge.labelEndX, 448);
        return true;
    }

    // Every screen in the manifest: the elements stay in their order, inside the square.
    (:test)
    static function theElementsKeepTheirOrderOnEveryScreen(logger as Test.Logger) as Boolean {
        var screens = [[260, 260], [280, 280], [360, 360], [390, 390], [416, 416], [454, 454], [466, 466],
                       [320, 360], [448, 486]] as Array<Array<Number> >;
        for (var i = 0; i < screens.size(); i++) {
            var w = screens[i][0];
            var h = screens[i][1];
            var top = (h - Geometry.side(w, h)) / 2;
            var c = Layout.frame(w, h, Layout.CENTRE, true);
            var ok = top < c.dateBase - c.smallSize && c.dateBase < c.lineBase - c.timeSize + c.smallSize
                && c.lineBase < c.plotY && c.plotY + c.plotH < c.statsBase && c.statsBase < h - top
                && c.plotX > 0 && c.plotX + c.plotW < w;
            if (!ok) {
                Test.assertMessage(false, "the centre layout is out of order at " + w + " x " + h);
            }
            var g = Layout.frame(w, h, Layout.GAUGE, true);
            ok = g.dateBase < g.lineBase - g.timeSize + g.smallSize && g.lineBase < g.statsBase
                && g.statsBase < g.emptyBase && g.emptyBase < g.labelBase && g.labelBase < h - top
                && g.cy - (g.gaugeR - g.gaugeD) < g.dateBase - g.smallSize
                && g.labelStartX < g.cx && g.cx < g.labelEndX;
            if (!ok) {
                Test.assertMessage(false, "the gauge layout is out of order at " + w + " x " + h);
            }
        }
        return true;
    }

    (:test)
    static function aBaselineIsTheTopPlusTheAscent(logger as Test.Logger) as Boolean {
        Test.assertEqual(Layout.top(116, 44), 72);
        return true;
    }

}
