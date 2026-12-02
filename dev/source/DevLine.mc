using Toybox.Application.Properties;
using Toybox.Math;

import Toybox.Lang;


// The line-size trial (#43): the development build draws the line, the time, the heart rate,
// AM/PM and BPM, awake and in always-on, in one of twelve fonts and sizes, so that the owner
// can choose on the wrist. Three typefaces, Barlow Condensed (the design's), Barlow Semi
// Condensed and Saira Semi Condensed, each with the time at 44 (the design's), 52, 60 and
// 68 px at 416 (the em, as ttf2bmp's size is), and AM/PM and BPM at half that. The fonts are dev/fonts' (416x416 only, the development build being for
// the epix Pro (Gen 2) 47 mm), but for Barlow Condensed at 44, which is the store's own. The
// store builds keep the design's line until the choice is made.
//
// The choice is the devLineSize property, 0 to 11 (dev/resources-base), stepped through from
// the development menu's Line size entry.
//
// The fit (fits, room) is the trial's too: a line wider than the room it has is drawn as it
// is, and the face's label and the log say so.
module DevLine {

    const PROPERTY = "devLineSize";
    const COUNT = 12;

    // The time's size at 416, per entry: four in Barlow Condensed, four in Barlow Semi
    // Condensed, four in Saira Semi Condensed. tools/check-font-config.py reads these to
    // check dev/fonts.
    const SIZES = [44, 52, 60, 68, 44, 52, 60, 68, 44, 52, 60, 68] as Array<Number>;
    const TYPEFACES = ["Cond", "Semi", "Saira"] as Array<String>;
    const REFERENCE = 416;

    // Per typeface, from its TTF (tools/check-font-config.py reads both from the TTFs and
    // compares): the ascender and the digits' cap height, per em. Barlow's ascender is its em,
    // so a Barlow font's ascent is its size; Saira's is 1.135 em, so a Saira font at 44 has an
    // ascent of 50, and its digits are 0.688 em high, 30 px at 44.
    const ASCENDERS = [1.0, 1.0, 1.135] as Array<Float>;
    const CAPS = [0.70, 0.70, 0.688] as Array<Float>;

    // The entry the property holds; anything else, a missing key included, is the first,
    // the design's line.
    function current() as Number {
        var value = PropertyUtils.getPropertyElseDefault(PROPERTY, 0);
        return (value instanceof Lang.Number && value >= 0 && value < COUNT) ? value : 0;
    }

    // Steps to the next entry, after the last back to the first, and tells the face, which
    // loads the fonts again. Returns the entry now chosen.
    function next() as Number {
        var n = (current() + 1) % COUNT;
        try {
            Properties.setValue(PROPERTY, n);
        } catch (e) {
        }
        Face.settingsChanged();
        return current();
    }

    // "Cond 44" ... "Saira 68": what the menu and the log call an entry.
    function label(n as Number) as String {
        return TYPEFACES[n / 4] + " " + SIZES[n].format("%d");
    }

    // The digits' cap height of an entry's font with this ascent: the em, recovered from the
    // ascent as ttf2bmp rounded it up (floor(ascent / ascender), exact for these sizes), times
    // the cap height per em.
    function capHeight(n as Number, ascent as Number) as Number {
        var em = Math.floor(ascent / ASCENDERS[n / 4]).toNumber();
        return Math.round(CAPS[n / 4] * em).toNumber();
    }

    // The time's size as a fraction of s, as Layout.frameFor takes it.
    function size(n as Number) as Float {
        return SIZES[n].toFloat() / REFERENCE;
    }

    // The fonts of an entry: the time's, the figures' and the labels'.
    function fonts(n as Number) as [ResourceId, ResourceId, ResourceId] {
        switch (n) {
            case 1: return [Rez.Fonts.TimeC52, Rez.Fonts.FiguresC52, Rez.Fonts.LabelsC52];
            case 2: return [Rez.Fonts.TimeC60, Rez.Fonts.FiguresC60, Rez.Fonts.LabelsC60];
            case 3: return [Rez.Fonts.TimeC68, Rez.Fonts.FiguresC68, Rez.Fonts.LabelsC68];
            case 4: return [Rez.Fonts.TimeS44, Rez.Fonts.FiguresS44, Rez.Fonts.LabelsS44];
            case 5: return [Rez.Fonts.TimeS52, Rez.Fonts.FiguresS52, Rez.Fonts.LabelsS52];
            case 6: return [Rez.Fonts.TimeS60, Rez.Fonts.FiguresS60, Rez.Fonts.LabelsS60];
            case 7: return [Rez.Fonts.TimeS68, Rez.Fonts.FiguresS68, Rez.Fonts.LabelsS68];
            case 8: return [Rez.Fonts.TimeSa44, Rez.Fonts.FiguresSa44, Rez.Fonts.LabelsSa44];
            case 9: return [Rez.Fonts.TimeSa52, Rez.Fonts.FiguresSa52, Rez.Fonts.LabelsSa52];
            case 10: return [Rez.Fonts.TimeSa60, Rez.Fonts.FiguresSa60, Rez.Fonts.LabelsSa60];
            case 11: return [Rez.Fonts.TimeSa68, Rez.Fonts.FiguresSa68, Rez.Fonts.LabelsSa68];
        }
        return [Rez.Fonts.Time, Rez.Fonts.Figures, Rez.Fonts.Labels];
    }

    // The widest line the settings can draw: a two-digit hour, the seconds if they are on, and
    // a three-digit heart rate. Its width follows the settings alone (DESIGN.md §6.2), so the
    // verdict does not change with the time or the heart rate.
    function widest(cx as Number, is24Hour as Boolean, seconds as Boolean, w as LineLayout.Widths) as LineLayout.Plan {
        return LineLayout.awake(cx, is24Hour ? "00:00" : "10:00", !is24Hour, seconds, "100", w);
    }

    // The room the line has: the width of the free circle round the centre, of radius r, at
    // the line's row farthest from the centre, from its top (the digits' and the heart's cap
    // height above the baseline) to its baseline. The digits, AM/PM and BPM have no descent.
    // In the gauge layout the circle is the inside of the gauge, where its highest values
    // reach; in the centre layout it is the round screen. On a rectangular screen the centre
    // layout has the screen's width. 0 when the line's rows are outside the circle.
    function room(f as Layout.Frame, round as Boolean, cap as Number) as Number {
        if (!f.gauge && !round) {
            return f.width;
        }
        var r = f.gauge ? f.gaugeR - f.gaugeD : f.s / 2;
        var dy = (f.lineBase - cap - f.cy).abs();
        var below = (f.lineBase - f.cy).abs();
        if (below > dy) {
            dy = below;
        }
        if (dy >= r) {
            return 0;
        }
        return 2 * Math.sqrt(r * r - dy * dy).toNumber();
    }

    // Whether a line, as LineLayout placed it, stands inside its room, centred on cx.
    function fits(p as LineLayout.Plan, cx as Number, room as Number) as Boolean {
        return p.left >= cx - room / 2 && p.left + p.width <= cx + room / 2;
    }

    // One line of the log: the entry, the layout and the room, then the widest line's width
    // in 24 and 12 hours, without and with the seconds, each marked "!" when it does not fit.
    function report(n as Number, f as Layout.Frame, round as Boolean, w as LineLayout.Widths) as String {
        var room = room(f, round, w.cap);
        var out = "line " + label(n) + " " + (f.gauge ? "gauge" : "centre") + " room " + room + ":";
        var hours = [true, false] as Array<Boolean>;
        for (var h = 0; h < 2; h++) {
            for (var s = 0; s < 2; s++) {
                var p = widest(f.cx, hours[h], s == 1, w);
                out += " " + (hours[h] ? "24h" : "12h") + (s == 1 ? "+s " : " ") + p.width
                    + (fits(p, f.cx, room) ? "" : "!");
            }
        }
        return out;
    }

}
