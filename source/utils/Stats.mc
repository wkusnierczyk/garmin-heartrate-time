using Toybox.Math;

import Toybox.Lang;


// The lowest, the average and the highest heart rate of the period (DESIGN.md §11; the design
// simulator's drawStats): where each of the three items goes, with no screen. An item is a
// symbol, three stacked bars with one lit, then its value; the three stand in the order lowest,
// average, highest, centred as a group on cx, on one baseline. The face draws what group()
// returns (Face.drawStatsWith), and a test draws it through a recording face (StatsDrawnTest).
//
// The values come from the plot data, the lowest and highest heart rate with a count and the
// weighted mean (PlotData.lowest, average, highest): nothing is read a second time.
//
// A value is drawn in cells, as the line's digits are (§6.3): every digit in a cell of one width,
// the widest of the ten in the values' font. So an item's width follows how many digits its value
// has, never which, and nothing moves when a digit changes (owner, mock 4).
module Stats {

    // §11 at 416, with the values at 28 px, the gauge's bottom line's size, and the symbols
    // scaled with them by 1.4 from the design's 20 (owner, 2026-12-04, #75): the symbol 19.6 px
    // wide, its bars 4.2 px high, their tops 19.6, 11.9 and 4.2 px above the baseline; 9.8 px
    // between the symbol and its value (20, 4, 20, 12 and 10 once rounded). Between the items,
    // twice that gap, as rounded (ITEMS_PER_GAP): 20 px.
    const SYMBOL_W = 0.04712;
    const BAR_H = 0.0101;
    const TOP_RISE = 0.04712;
    const GAP = 0.02356;
    const ITEMS_PER_GAP = 2;

    // The items, in the order drawn.
    enum {
        LOWEST,
        AVERAGE,
        HIGHEST
    }
    // The bars of a symbol, from the top.
    enum {
        TOP,
        MIDDLE,
        BOTTOM
    }

    // Where the three items go, in pixels: the symbols' left edges, the values' (each the left of
    // its first cell), the values as drawn, and the group's width.
    class Group {
        var symbolX as Array<Number> = [0, 0, 0] as Array<Number>;
        var valueX as Array<Number> = [0, 0, 0] as Array<Number>;
        var texts as Array<String> = ["", "", ""] as Array<String>;
        var width as Number = 0;

        function initialize() {
        }
    }

    // The bar lit in an item's symbol: the bottom for the lowest, the middle for the average,
    // the top for the highest.
    function lit(item as Number) as Number {
        return BOTTOM - item;
    }

    // How far above the baseline each bar's top stands, [top, middle, bottom]: 20, 12 and 4 px at
    // 416. The middle bar is halfway between the other two, rounded down where that falls on a
    // half pixel: at 416 the three bars stand 4 px apart.
    function rises(s as Number) as [Number, Number, Number] {
        var top = Geometry.len(TOP_RISE, s);
        var bottom = Geometry.stroke(BAR_H, s);
        return [top, (top + bottom) / 2, bottom];
    }

    // A bar's height, never under a pixel.
    function barHeight(s as Number) as Number {
        return Geometry.stroke(BAR_H, s);
    }

    function symbolWidth(s as Number) as Number {
        return Geometry.len(SYMBOL_W, s);
    }

    // The baseline in the gauge layout (owner, 2026-12-04, #75): the frame's, 6 px above where it
    // was at 416, or higher where the widest group, three three-digit values in cells this wide,
    // would still reach past the gauge's inside (GR - GD) at its lower corners: the lowest baseline
    // where they are inside it (177 in place of 183 at 280). From the widest group, not the values
    // shown, so that the row never moves as they change.
    function gaugeBase(f as Layout.Frame, cell as Number) as Number {
        var symbol = symbolWidth(f.s);
        var gap = Geometry.len(GAP, f.s);
        var width = 3 * (symbol + gap + 3 * cell) + 2 * ITEMS_PER_GAP * gap;
        var r = f.gaugeR - f.gaugeD;
        var half = width / 2.0;
        var room = r * r - half * half;
        var fit = (room > 0) ? f.cy + Math.floor(Math.sqrt(room)).toNumber() : f.cy;
        return (fit < f.statsBase) ? fit : f.statsBase;
    }

    // The three items for these values, [lowest, average, highest], each a whole number of beats
    // a minute, in the values' font whose widest digit is cell pixels wide: the group centred on
    // cx in a screen whose side is s.
    function group(cx as Number, s as Number, values as Array<Number>, cell as Number) as Group {
        var g = new Group();
        var symbol = symbolWidth(s);
        var gap = Geometry.len(GAP, s);
        var between = ITEMS_PER_GAP * gap;
        var widths = [0, 0, 0] as Array<Number>;
        var total = 0;
        for (var i = 0; i < 3; i++) {
            var text = values[i].format("%d");
            g.texts[i] = text;
            widths[i] = symbol + gap + text.length() * cell;
            total += widths[i] + ((i > 0) ? between : 0);
        }
        g.width = total;
        var x = cx - total / 2;
        for (var i = 0; i < 3; i++) {
            g.symbolX[i] = x;
            g.valueX[i] = x + symbol + gap;
            x += widths[i] + between;
        }
        return g;
    }

}
