using Toybox.Application.Properties;

import Toybox.Lang;


// The development build's trial of the plots' small texts (owner, 2026-12-03, #52): the owner
// reads them on the wrist and picks; then the chosen sizes go into the store builds and this goes.
//
//   - Legend size (devLegendSize): every small text of the plots, the axis's values, the
//     timeline's end labels in the centre layout and the empty-history text, at 1, 1.25, 1.5
//     or 2 times the axis's 14 px at 416. 1.5x is the default (the owner's choice, to be seen
//     on the wrist).
//   - Bottom lines size (devEndsSize): the gauge's two bottom lines at 16 (the store's), 20,
//     22, 24 or 26 px at 416 (26 is AM/PM's and BPM's size); 22 is the default.
//
// The sizes are pixels at 416, and the fonts of every size but the store's are dev/fonts', made
// for 416x416 alone (tools/check-font-config.py checks them against LEGEND and ENDS): on another
// screen the first entry is the store's font at that screen's size, the others the 416 pixels.
// Layout.resize moves what the sizes move.
module DevSizes {

    const LEGEND_ROW = "Legend size";
    const ENDS_ROW = "Bottom lines size";
    const LEGEND_PROPERTY = "devLegendSize";
    const ENDS_PROPERTY = "devEndsSize";

    const LEGEND = [14, 18, 21, 28] as Array<Number>;
    const ENDS = [16, 20, 22, 24, 26] as Array<Number>;
    const LEGEND_DEFAULT = 2;
    const ENDS_DEFAULT = 2;

    function legend() as Number {
        return PropertyUtils.getChoice(LEGEND_PROPERTY, LEGEND_DEFAULT, LEGEND.size());
    }

    function ends() as Number {
        return PropertyUtils.getChoice(ENDS_PROPERTY, ENDS_DEFAULT, ENDS.size());
    }

    // The trial's fonts; null for the first entry, the store's own.
    function legendFont(i as Number) as ResourceId? {
        switch (i) {
            case 1: return Rez.Fonts.AxisL18;
            case 2: return Rez.Fonts.AxisL21;
            case 3: return Rez.Fonts.AxisL28;
        }
        return null;
    }

    function endsFont(i as Number) as ResourceId? {
        switch (i) {
            case 1: return Rez.Fonts.EndsB20;
            case 2: return Rez.Fonts.EndsB22;
            case 3: return Rez.Fonts.EndsB24;
            case 4: return Rez.Fonts.EndsB26;
        }
        return null;
    }

    // What a row reads: the legend's factor, the bottom lines' pixels at 416.
    function label(id as Object?) as String {
        if (LEGEND_ROW.equals(id)) {
            switch (legend()) {
                case 0: return "1x";
                case 1: return "1.25x";
                case 3: return "2x";
            }
            return "1.5x";
        }
        return ENDS[ends()].format("%d") + " px at 416";
    }

    function isRow(id as Object?) as Boolean {
        return LEGEND_ROW.equals(id) || ENDS_ROW.equals(id);
    }

    // Steps a row to its next size, after the last back to the first, and tells the face, which
    // makes its frame and loads its fonts again.
    function step(id as Object?) as Void {
        var legendRow = LEGEND_ROW.equals(id);
        var key = legendRow ? LEGEND_PROPERTY : ENDS_PROPERTY;
        var next = legendRow ? (legend() + 1) % LEGEND.size() : (ends() + 1) % ENDS.size();
        try {
            Properties.setValue(key, next);
        } catch (e) {
        }
        Face.settingsChanged();
    }

}
