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
//   - Label typeface (devLabelFace): every label together, AM/PM, BPM, the date, the bottom
//     lines, the axis and the distribution's labels, in Barlow Semi Condensed (the default, the
//     store's) or Saira Semi Condensed, at the same sizes (owner, 2026-12-03: "let's also see
//     the date above time and the bpm below hr in saira"). Saira's are 416 fonts on every screen.
//
// The sizes are pixels at 416, and the fonts of every size but the store's are dev/fonts', made
// for 416x416 alone (tools/check-font-config.py checks them against LEGEND and ENDS): on another
// screen the first entry is the store's font at that screen's size, the others the 416 pixels.
// Layout.resize moves what the sizes move.
module DevSizes {

    const LEGEND_ROW = "Legend size";
    const ENDS_ROW = "Bottom lines size";
    const FACE_ROW = "Label typeface";
    const FACE_PROPERTY = "devLabelFace";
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

    // Whether the labels are Saira Semi Condensed rather than Barlow Semi Condensed.
    function saira() as Boolean {
        return PropertyUtils.getChoice(FACE_PROPERTY, 0, 2) == 1;
    }

    // The trial's fonts; null for the first entry in Barlow, the store's own.
    function legendFont(i as Number) as ResourceId? {
        if (saira()) {
            switch (i) {
                case 0: return Rez.Fonts.SairaAxis14;
                case 1: return Rez.Fonts.SairaAxis18;
                case 2: return Rez.Fonts.SairaAxis21;
            }
            return Rez.Fonts.SairaAxis28;
        }
        switch (i) {
            case 1: return Rez.Fonts.AxisL18;
            case 2: return Rez.Fonts.AxisL21;
            case 3: return Rez.Fonts.AxisL28;
        }
        return null;
    }

    function endsFont(i as Number) as ResourceId? {
        if (saira()) {
            switch (i) {
                case 0: return Rez.Fonts.SairaEnds16;
                case 1: return Rez.Fonts.SairaEnds20;
                case 2: return Rez.Fonts.SairaEnds22;
                case 3: return Rez.Fonts.SairaEnds24;
            }
            return Rez.Fonts.SairaEnds26;
        }
        switch (i) {
            case 1: return Rez.Fonts.EndsB20;
            case 2: return Rez.Fonts.EndsB22;
            case 3: return Rez.Fonts.EndsB24;
            case 4: return Rez.Fonts.EndsB26;
        }
        return null;
    }

    // AM/PM and BPM's font and the date's, in Saira (at 26 and 22 px, the store's sizes at
    // 416), or null for the store's.
    function labelFonts() as [ResourceId, ResourceId] or Null {
        return saira() ? [Rez.Fonts.SairaEnds26, Rez.Fonts.SairaEnds22] : null;
    }

    // What a row reads: the legend's factor, the bottom lines' pixels at 416, the typeface.
    function label(id as Object?) as String {
        if (FACE_ROW.equals(id)) {
            return saira() ? "Saira Semi Condensed" : "Barlow Semi Condensed";
        }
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
        return LEGEND_ROW.equals(id) || ENDS_ROW.equals(id) || FACE_ROW.equals(id);
    }

    // Steps a row to its next size, after the last back to the first, and tells the face, which
    // makes its frame and loads its fonts again.
    function step(id as Object?) as Void {
        var legendRow = LEGEND_ROW.equals(id);
        var faceRow = FACE_ROW.equals(id);
        var key = legendRow ? LEGEND_PROPERTY : faceRow ? FACE_PROPERTY : ENDS_PROPERTY;
        var next = legendRow ? (legend() + 1) % LEGEND.size() : faceRow ? (saira() ? 0 : 1) : (ends() + 1) % ENDS.size();
        try {
            Properties.setValue(key, next);
        } catch (e) {
        }
        Face.settingsChanged();
    }

}
