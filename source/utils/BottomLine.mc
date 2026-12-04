using Toybox.Math;

import Toybox.Lang;


// The gauge's bottom line (owner, 2026-12-04, #75; DESIGN.md §8.2; the design simulator's
// bottomLine): one line, centred on cx, on the frame's bottomBase, in the BottomLine font
// (Saira Semi Condensed Medium, 28 at 416):
//
//     {interval}  ♥ {lo}–{hi}
//
// the interval the period covers, white; a heart in the dim grey; the scale's bounds with an en
// dash and no spaces, white. It replaces the two lines `{start} to {end}` over `{lo} to {hi}`.
// The interval's names are a Premium setting (Settings.intervalNames): short, `1h`, `1d`,
// `24h`, `1w`, the default and Lite's, with the number and the unit drawn apart by a narrow gap
// (0.08 em: the font's space is a quarter of an em, and it has no thinner one); or long, `1 hour`,
// `1 day`, `24 hours`, `1 week`, one text with its space. The long names are drawn only on a
// screen of LONG_MIN px and more (owner, 2026-12-04, #42): on the 260 px screens the widest long
// line, `24 hours ♥ 200–240`, reaches past the round screen's edge, so there the short names are
// drawn whatever the setting says (drawsLong()).
//
// What to draw, with no screen: TimelineDraw measures the texts in the font, asks place() where
// each goes, and draws exactly that; BottomLineTest measures the same through a recording face.
module BottomLine {

    // In the size's em, as the simulator has them: the gap between a short name's number and
    // unit; between the interval and the heart, and between the heart and the bounds; the
    // heart's height as the simulator takes the digits' (0.70 em), its unit hs half of that, and
    // its box Heart's width (1.64 hs, as the line's, LineLayout.HEART_BOX).
    const UNIT_GAP = 0.08;
    const NAME_GAP = 0.55;
    const RANGE_GAP = 0.22;
    const HEART_CAP = 0.70;
    const HEART_BOX = 1.64;

    // Between the bounds: an en dash, no spaces (the owner's pick).
    const DASH = "–";

    // The interval's names, by Period: short, each [number, unit], drawn apart; long, one text.
    const SHORT = [["1", "h"], ["1", "d"], ["24", "h"], ["1", "w"]] as Array<[String, String]>;
    const LONG = ["1 hour", "1 day", "24 hours", "1 week"] as Array<String>;

    // The smallest screen, min(width, height) in px, that draws the long names.
    const LONG_MIN = 280;

    // Whether the long names are drawn: the setting asks for them and the screen, of side s
    // (Layout.Frame's s), has room for them.
    function drawsLong(setting as Boolean, s as Number) as Boolean {
        return setting && s >= LONG_MIN;
    }

    // The interval's texts for a period: the short name's number and unit, or the long name
    // alone.
    function interval(period as Number, long as Boolean) as Array<String> {
        if (long) {
            return [LONG[period]] as Array<String>;
        }
        var s = SHORT[period];
        return [s[0], s[1]] as Array<String>;
    }

    // The bounds, "40–160".
    function bounds(lo as Number, hi as Number) as String {
        return lo.format("%d") + DASH + hi.format("%d");
    }

    // Where the parts go, in pixels.
    class Place {
        var textX as Array<Number> = [] as Array<Number>;  // each interval text's left edge
        var heartX as Number = 0;                           // the heart's centre
        var heartY as Float = 0.0;                          // and its height, from the baseline
        var heartUnit as Float = 0.0;                       // hs, Heart.outline's unit
        var boundsX as Number = 0;                          // the bounds' left edge
        var left as Number = 0;                             // the line's ends
        var right as Number = 0;

        function initialize() {
        }
    }

    // The line for a font of this em (Layout.em of its ascent), centred on cx on the baseline
    // base: the interval's texts as wide as widths, one or two of them, and the bounds
    // boundsWidth wide. Two texts are a short name, the gap between them UNIT_GAP of the em.
    function place(cx as Number, base as Number, size as Number, widths as Array<Number>,
                   boundsWidth as Number) as Place {
        var p = new Place();
        var unitGap = Geometry.len(UNIT_GAP, size);
        var nameGap = Geometry.len(NAME_GAP, size);
        var rangeGap = Geometry.len(RANGE_GAP, size);
        var cap = HEART_CAP * size;
        p.heartUnit = (cap / 2).toFloat();
        var box = Math.round(HEART_BOX * p.heartUnit).toNumber();
        var name = 0;
        for (var i = 0; i < widths.size(); i++) {
            name += widths[i] + ((i > 0) ? unitGap : 0);
        }
        var total = name + nameGap + box + rangeGap + boundsWidth;
        var x = cx - total / 2;
        p.left = x;
        p.right = x + total;
        var xs = [] as Array<Number>;
        for (var i = 0; i < widths.size(); i++) {
            xs.add(x);
            x += widths[i] + unitGap;
        }
        p.textX = xs;
        x = p.left + name + nameGap;
        p.heartX = x + box / 2;
        p.heartY = (base - cap / 2).toFloat();
        p.boundsX = x + box + rangeGap;
        return p;
    }

}
