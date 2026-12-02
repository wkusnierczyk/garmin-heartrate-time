using Toybox.Graphics;
using Toybox.Test;

import Toybox.Lang;


(:test)
class HeartTest {

    static function near(a as Numeric, b as Numeric) as Boolean {
        var d = a - b;
        return d < 0.001 && d > -0.001;
    }

    // The simulator's path: the tip 0.8 hs under the centre, the notch 0.45 hs above it, the
    // right half the left one mirrored, and all of it inside the box the line keeps for it.
    (:test)
    static function theHeartIsTheSimulatorsPath(logger as Test.Logger) as Boolean {
        var hs = 7.48;
        var pts = Heart.outline(100.0, 50.0, hs);
        var n = Heart.STEPS;
        Test.assertEqual(pts.size(), 2 * n);
        Test.assertMessage(near(pts[0][0], 100.0) && near(pts[0][1], 50.0 + 0.8 * hs), "the tip");
        Test.assertMessage(near(pts[n][0], 100.0) && near(pts[n][1], 50.0 - 0.45 * hs), "the notch");
        for (var i = 1; i < n; i++) {
            var left = pts[n - i];
            var right = pts[n + i];
            if (!near(left[0] - 100.0, 100.0 - right[0]) || !near(left[1], right[1])) {
                Test.assertMessage(false, "point " + i + " from the notch is not mirrored");
            }
            if (left[0] >= 100.0) {
                Test.assertMessage(false, "the left curve crossed the middle at point " + (n - i));
            }
        }
        for (var i = 0; i < pts.size(); i++) {
            var dx = pts[i][0] - 100.0;
            var dy = pts[i][1] - 50.0;
            var half = LineLayout.HEART_BOX / 2 * hs;
            if (dx > half || dx < -half || dy > 0.8 * hs + 0.001 || dy < -1.25 * hs) {
                Test.assertMessage(false, "point " + i + " is outside the heart's box");
            }
        }
        // The top of the lobes, at t = 3/4: Heart.TOP above the centre.
        var top = 0.0;
        for (var i = 0; i < pts.size(); i++) {
            if (pts[i][1] < 50.0 - top * hs) {
                top = (50.0 - pts[i][1]) / hs;
            }
        }
        Test.assertMessage(near(top, Heart.TOP), "the top of the lobes is Heart.TOP above the centre");
        var wide = 0.0;
        for (var i = 0; i < pts.size(); i++) {
            var dx = (pts[i][0] - 100.0).abs();
            if (dx > wide) {
                wide = dx;
            }
        }
        Test.assertMessage(near(wide / hs, Heart.HALF_WIDTH), "the widest point is Heart.HALF_WIDTH from the middle");
        Test.assertMessage(2 * Heart.STEPS <= 64, "within fillPolygon's 64 points");
        Test.assertMessage(near(Heart.HEIGHT, Heart.TIP + Heart.TOP), "and the height is the two");
        // The curve at its middle, worked out by hand: (-0.7875, -0.5) in units of hs.
        Test.assertMessage(near(pts[n / 2][0], 100.0 - 0.7875 * hs) && near(pts[n / 2][1], 50.0 - 0.5 * hs),
            "the left curve's middle");
        return true;
    }

    // The heart stands on the baseline and is exactly as tall as the digits, the cap height,
    // at every size the line can have: the store's on every screen (28 to 49 px) and the
    // line-size trial's at 416 (44 to 68), #43.
    (:test)
    static function theHeartIsAsTallAsTheDigits(logger as Test.Logger) as Boolean {
        for (var size = 20; size <= 72; size++) {
            var cap = Layout.cap(size);
            var hs = Heart.unit(cap);
            var base = 200;
            var pts = Heart.outline(100.0, base - Heart.rise(hs), hs);
            var high = 1000.0;
            var low = -1000.0;
            for (var i = 0; i < pts.size(); i++) {
                if (pts[i][1] < high) {
                    high = pts[i][1];
                }
                if (pts[i][1] > low) {
                    low = pts[i][1];
                }
            }
            if (!near(low, base) || !near(base - high, cap)) {
                Test.assertMessage(false, "at " + size + " px the heart runs from " + high + " to " + low
                    + ", not from " + (base - cap) + " to the baseline " + base);
            }
        }
        return true;
    }

}
