using Toybox.Graphics;
using Toybox.System;
using Toybox.Test;
using Toybox.WatchUi;

import Toybox.Lang;


// The gauge's two bottom lines (#16, owner 2026-12-03) as the face draws them: TimelineDraw's
// gauge through a RecordingFace (LineDrawnTest), whose drawTextAt records each text. On the
// screen the suite runs on, for the ends of every period, in 12 and 24 hours, and scales of two
// and three digits: each line is three texts in the ends' font on its baseline, the values
// white and " to " dim; " to " is centred on cx within a pixel; the part before ends at its left
// and the part after starts at its right. The texts' widths are measured in the font they were
// drawn in.
(:test)
class GaugeEndsTest {

    static const NOW = 29936802;   // Wed 2 Dec 2026, 10:42 UTC

    (:test)
    static function eachToIsCentredOnTheScreensCentre(logger as Test.Logger) as Boolean {
        var buffer = Graphics.createBufferedBitmap({ :width => 16, :height => 16 }).get();
        if (buffer == null) {
            return false;
        }
        var dc = (buffer as Graphics.BufferedBitmap).getDc();
        var settings = System.getDeviceSettings();
        var f = Layout.frame(settings.screenWidth, settings.screenHeight, Layout.GAUGE, true);
        var axis = WatchUi.loadResource(Rez.Fonts.Axis) as Graphics.FontType;
        var ends = WatchUi.loadResource(Rez.Fonts.GaugeEnds) as Graphics.FontType;
        var face = new RecordingFace();
        var cases = [
            ["TUE 10:45 AM", "WED 10:45 AM", 40, 160], ["MON 10:00 AM", "TUE 10:00 AM", 70, 110],
            ["9:43 AM", "10:42 AM", 60, 100], ["00:00", "24:00", 100, 190], ["12:00 AM", "12:00 AM", 50, 90],
            ["25 NOV", "2 DEC", 40, 200], ["WED 23:45", "THU 23:45", 30, 250]
        ] as Array<Array>;
        var problems = [] as Array<String>;
        for (var i = 0; i < cases.size(); i++) {
            var c = cases[i];
            var lo = c[2] as Number;
            var hi = c[3] as Number;
            var w = Period.window(Period.LAST_24H, NOW, 0, 0);
            var b = new PlotBuilder(w);
            b.add(NOW, lo + 1);
            b.add(NOW - 1, hi - 1);
            var p = new TimelineDraw(f, w);
            p.data = b.finish();
            p.font = axis;
            p.endsFont = ends;
            p.sink = face;
            p.ends = [c[0] as String, c[1] as String];
            face.reset();
            p.drawGauge(dc);
            var sc = Timeline.scale(lo + 1, hi - 1, false);
            line(dc, face.texts, 0, f, ends, c[0] as String, c[1] as String, f.endsBase, problems);
            line(dc, face.texts, 3, f, ends, sc[0].format("%d"), sc[1].format("%d"), f.scaleBase, problems);
            if (face.texts.size() != 6) {
                problems.add((c[0] as String) + ": " + face.texts.size() + " texts drawn, not 6");
            }
        }
        for (var i = 0; i < problems.size(); i++) {
            logger.error(problems[i]);
        }
        Test.assertMessage(problems.size() == 0, problems.size() + " problems in the gauge's bottom lines");
        return true;
    }

    // The three texts from `at`: before, " to ", after.
    static function line(
        dc as Graphics.Dc, texts as Array<DrawnText>, at as Number, f as Layout.Frame, font as Graphics.FontType,
        before as String, after as String, base as Number, problems as Array<String>
    ) as Void {
        if (texts.size() < at + 3) {
            problems.add(before + ": the line is not drawn");
            return;
        }
        var a = texts[at];
        var t = texts[at + 1];
        var z = texts[at + 2];
        var want = [before, Timeline.TO, after] as Array<String>;
        var got = [a, t, z] as Array<DrawnText>;
        for (var i = 0; i < 3; i++) {
            if (!got[i].text.equals(want[i]) || got[i].font != font || got[i].top + Graphics.getFontAscent(font) != base) {
                problems.add(before + ": '" + got[i].text + "' is not '" + want[i] + "' in the ends' font on " + base);
            }
            var colour = (i == 1) ? Colours.dim(false) : Colours.WHITE;
            if (got[i].colour != colour) {
                problems.add(before + ": '" + got[i].text + "' is drawn in " + got[i].colour.format("%06X") + ", not "
                    + colour.format("%06X"));
            }
        }
        var tw = dc.getTextWidthInPixels(t.text, font);
        var tLeft = (t.justify == Graphics.TEXT_JUSTIFY_LEFT) ? t.x : -9999;
        var aw = dc.getTextWidthInPixels(a.text, font);
        var aRight = (a.justify == Graphics.TEXT_JUSTIFY_RIGHT) ? a.x : a.x + aw;
        var zLeft = (z.justify == Graphics.TEXT_JUSTIFY_LEFT) ? z.x : -9999;
        if ((2 * tLeft + tw - 2 * f.cx).abs() > 2) {
            problems.add(before + ": ' to ' is centred at " + (tLeft + tw / 2.0) + ", not " + f.cx);
        }
        if (aRight != tLeft || zLeft != tLeft + tw) {
            problems.add(before + ": the values do not stand against ' to '");
        }
    }

}
