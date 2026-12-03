using Toybox.Graphics;
using Toybox.Math;

import Toybox.Lang;


// The one thing the face draws in its settings menu (DESIGN.md §15.3; #18, #57): the amber star
// on a row Lite locks. The menu is the watch's own (a WatchUi.Menu2), which lays the rows out and
// draws their texts; the star is an IconMenuItem's icon, drawn into the box the system gives it.
module MenuLook {

    // Five points, the outer radius STAR_SHARE of the icon's shorter side, so that the star
    // spans a little over half of its box; the inner radius 0.45 of the outer, as the design
    // simulator draws it.
    const STAR_SHARE = 0.3;
    const STAR_INNER = 0.45;
    // The star's amber (owner, 2026-12-03), and the 64-colour MIP palette's (§10.3).
    const STAR = 0xFFB020;
    const STAR_MIP = 0xFFAA00;

    function star(mip as Boolean) as Number {
        return mip ? STAR_MIP : STAR;
    }

    // The star's outer radius in a box w by h, at least 2 px.
    function starRadius(w as Number, h as Number) as Number {
        var r = Math.round(((w < h) ? w : h) * STAR_SHARE).toNumber();
        return (r < 2) ? 2 : r;
    }

    // The star's outline: ten points from the top one clockwise, outer and inner by turns.
    function starPoints(cx as Number, cy as Number, r as Number) as Array<Graphics.Point2D> {
        var points = [] as Array<Graphics.Point2D>;
        for (var k = 0; k < 10; k++) {
            var a = -Math.PI / 2 + k * Math.PI / 5;
            var rr = (k % 2 == 1) ? r * STAR_INNER : r;
            points.add([Math.round(cx + Math.cos(a) * rr).toNumber(), Math.round(cy + Math.sin(a) * rr).toNumber()]);
        }
        return points;
    }

}
