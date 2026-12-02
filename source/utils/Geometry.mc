using Toybox.Math;

import Toybox.Lang;


// The design's units (DESIGN.md §4). Every length is a fraction of s = min(W, H), rounded to
// whole pixels after scaling, and positions are measured in the square of side s centred on
// the screen: on a round screen its bounding box, on a rectangular one the middle, with the
// margins outside it left black.
module Geometry {

    // s, the side of the centred square.
    function side(width as Number, height as Number) as Number {
        return (width < height) ? width : height;
    }

    // A length: the fraction of s in whole pixels.
    function len(fraction as Float, s as Number) as Number {
        return Math.round(fraction * s).toNumber();
    }

    // A stroke: a length that never goes below 1 px.
    function stroke(fraction as Float, s as Number) as Number {
        var n = len(fraction, s);
        return (n < 1) ? 1 : n;
    }

    // A position along one axis of a screen `extent` pixels long: the square starts at
    // (extent - s) / 2, and the fraction is measured from there.
    function at(fraction as Float, s as Number, extent as Number) as Number {
        return (extent - s) / 2 + len(fraction, s);
    }

}
