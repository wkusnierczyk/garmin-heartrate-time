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
    // right half the left one mirrored, and all of it inside the 2.2 hs the line keeps.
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
            if (dx > 1.1 * hs || dx < -1.1 * hs || dy > 0.8 * hs + 0.001 || dy < -1.25 * hs) {
                Test.assertMessage(false, "point " + i + " is outside the heart's box");
            }
        }
        // The curve at its middle, worked out by hand: (-0.7875, -0.5) in units of hs.
        Test.assertMessage(near(pts[n / 2][0], 100.0 - 0.7875 * hs) && near(pts[n / 2][1], 50.0 - 0.5 * hs),
            "the left curve's middle");
        return true;
    }

}
