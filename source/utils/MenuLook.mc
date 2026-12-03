using Toybox.Graphics;
using Toybox.Math;

import Toybox.Lang;


// How a row of the settings menu looks (DESIGN.md §15.3; the simulator's Settings menu screen,
// drawMenu): where its texts and the Premium star stand, and in which colours. Lengths are
// fractions of s = min(W, H) of the screen, as everywhere (§4), measured from the row's top;
// the figures in brackets are the 416 px screen's.
module MenuLook {

    // The row (52), asked of the CustomMenu for every row, the focused one too.
    const HEIGHT = 0.125;
    // The label and the value, left-aligned (72), the label's baseline (28 under the row's top)
    // and the value's (46).
    const TEXT_X = 0.173;
    const LABEL_BASE = 0.0673;
    const VALUE_BASE = 0.1106;
    // The Premium star (owner, 2026-12-03): five points, its outer radius (10) and its centre at
    // x 336, on the label's baseline, so that its right point stands at 346, where the tag of
    // §15.3 ended. Its inner radius is 0.45 of the outer.
    const STAR_X = 0.8077;
    const STAR_R = 0.024;
    const STAR_INNER = 0.45;
    // The focused row's bar (4 x 40 at x 54, 6 under the row's top).
    const BAR_X = 0.130;
    const BAR_TOP = 0.0144;
    const BAR_W = 0.0096;
    const BAR_H = 0.0962;

    // The fonts' sizes (Saira Semi Condensed): the title 16, Medium; a label 20, Medium, and the
    // focused one 24, SemiBold; a value 14, Medium. Each is the size over 416, cut so that it
    // rounds as garmin-font-scaler rounds the size on every screen (tools/check-font-config.py).
    const TITLE_SIZE = 0.0385;
    const LABEL_SIZE = 0.0480769;
    const FOCUS_SIZE = 0.05769;
    const VALUE_SIZE = 0.0337;

    // The colours on AMOLED: a label white at 80 %, focused at 100 %, locked at 35 %; a value the
    // dim colour (Colours.DIM) at the same shares; the focused row's band and bar (Ember's
    // orange); the star's amber, as the simulator draws it.
    const LABEL = 0xCCCCCC;
    const LABEL_FOCUSED = 0xFFFFFF;
    const LABEL_LOCKED = 0x595959;
    const VALUE = 0x727B76;
    const VALUE_FOCUSED = 0x8F9A94;
    const VALUE_LOCKED = 0x323634;
    const BAND = 0x1D2220;
    const BAR = 0xFF5A1F;
    const STAR = 0xFFB020;
    // On a 64-colour MIP screen (§10.3): no shares, so white and the light grey, locked in the
    // dark grey; no band; the palette's orange and amber.
    const LABEL_MIP = 0xFFFFFF;
    const VALUE_MIP = 0xAAAAAA;
    const LOCKED_MIP = 0x555555;
    const BAR_MIP = 0xFF5500;
    const STAR_MIP = 0xFFAA00;

    // [the label's colour, the value's].
    function textColours(locked as Boolean, focused as Boolean, mip as Boolean) as [Number, Number] {
        if (mip) {
            return locked ? [LOCKED_MIP, LOCKED_MIP] : [LABEL_MIP, VALUE_MIP];
        }
        if (locked) {
            return [LABEL_LOCKED, VALUE_LOCKED];
        }
        return focused ? [LABEL_FOCUSED, VALUE_FOCUSED] : [LABEL, VALUE];
    }

    // The focused row's band, or -1 for none.
    function band(mip as Boolean) as Number {
        return mip ? -1 : BAND;
    }

    function bar(mip as Boolean) as Number {
        return mip ? BAR_MIP : BAR;
    }

    function star(mip as Boolean) as Number {
        return mip ? STAR_MIP : STAR;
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
