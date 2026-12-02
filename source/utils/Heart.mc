using Toybox.Graphics;

import Toybox.Lang;


// The heart of the line (DESIGN.md §6.6), as a polygon: the simulator draws it from two
// cubic curves, and the watch has no curve to fill, so each curve is walked in STEPS
// straight pieces. It never beats or animates.
module Heart {

    // Pieces per curve. Two curves of 16 give 32 points, half fillPolygon's 64, and at the
    // heart's size (hs 20 px at 416, the digits' height; 31 at the largest trial size) a
    // piece is under 4 px long, so the lobes do not look faceted (#43).
    const STEPS = 16;

    // The outline's extent in units of hs: the tip is TIP under the centre, and the top of
    // the lobes TOP above it, at the curve's t = 3/4, which is one of the polygon's points
    // (worked out by hand: 0.0125 - 0.028125 - 0.52734375 - 0.18984375). HEIGHT is the two.
    const TIP = 0.8;
    const TOP = 0.7328125;
    const HEIGHT = 1.5328125;
    // The polygon's half-width in units of hs, at t = 6/16 of each curve:
    // 4.5 x 0.625^2 x 0.375 + 1.8 x 0.625 x 0.375^2 (the curve itself reaches 0.821).
    const HALF_WIDTH = 0.8173828125;

    // The heart stands on the baseline as tall as the digits (#43): its unit for a height
    // in pixels, and the centre's height above the baseline for that unit.
    function unit(height as Number) as Float {
        return height / HEIGHT;
    }

    function rise(hs as Float) as Float {
        return TIP * hs;
    }

    // The outline of a heart centred on (x, y) with the half-width unit hs: from the tip at
    // (x, y + 0.8 hs), a curve through the control points (x - 1.5 hs, y - 0.2 hs) and
    // (x - 0.6 hs, y - 1.25 hs) to the notch at (x, y - 0.45 hs), and its mirror image back.
    function outline(x as Float, y as Float, hs as Float) as Array<Graphics.Point2D> {
        var pts = new [2 * STEPS] as Array<Graphics.Point2D>;
        for (var i = 0; i < STEPS; i++) {
            var t = i.toFloat() / STEPS;
            var u = 1.0 - t;
            // The left curve, from the tip up to the notch.
            var bx = 3.0 * u * u * t * -1.5 + 3.0 * u * t * t * -0.6;
            var by = u * u * u * 0.8 + 3.0 * u * u * t * -0.2 + 3.0 * u * t * t * -1.25 + t * t * t * -0.45;
            pts[i] = [x + bx * hs, y + by * hs];
            // The right curve runs back from the notch to the tip: the left one mirrored,
            // walked the other way, so point STEPS is the notch itself.
            var s = 1.0 - t;
            var v = 1.0 - s;
            var mx = 3.0 * v * v * s * 1.5 + 3.0 * v * s * s * 0.6;
            var my = v * v * v * 0.8 + 3.0 * v * v * s * -0.2 + 3.0 * v * s * s * -1.25 + s * s * s * -0.45;
            pts[STEPS + i] = [x + mx * hs, y + my * hs];
        }
        return pts;
    }

}
