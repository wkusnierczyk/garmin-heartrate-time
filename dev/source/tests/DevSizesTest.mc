using Toybox.Graphics;
using Toybox.System;
using Toybox.Test;
using Toybox.WatchUi;

import Toybox.Lang;


// The plot-text trial at its largest sizes (#52): the legend at 2x (28 px) and the gauge's bottom
// lines at 26 px, on the screen the suite runs on (the epix Pro (Gen 2) 47 mm, 416x416, the
// trial's fonts' size). The timeline is drawn by TimelineDraw through a RecordingFace
// (LineDrawnTest), with the frame Layout.resize makes, and every recorded text is measured in the
// font it was drawn in: in the centre layout no two of the axis's texts overlap (the scale's
// values and the end labels, for the widest ends of every period); in the gauge the two bottom
// lines' texts stand clear of each other and each " to " is centred on cx (GaugeEndsTest.line).
// The 1x drawing is LineDrawnTest's and GaugeEndsTest's, unchanged.
(:test)
class DevSizesTest {

    static const NOW = 29936802;   // Wed 2 Dec 2026, 10:42 UTC

    // A text's ink as [left, top, right, bottom]: from its x and justification, its width, and
    // from the cap height (Barlow Semi Condensed's, 0.7 of the size, which the font's ascent is)
    // above its baseline to Layout.descent below it.
    static function box(dc as Graphics.Dc, t as DrawnText) as [Number, Number, Number, Number] {
        var w = dc.getTextWidthInPixels(t.text, t.font);
        var left = (t.justify == Graphics.TEXT_JUSTIFY_RIGHT) ? t.x - w
            : (t.justify == Graphics.TEXT_JUSTIFY_CENTER) ? t.x - w / 2 : t.x;
        var size = Graphics.getFontAscent(t.font);
        var base = t.top + size;
        return [left, base - (size * 7 + 5) / 10, left + w, base + Layout.descent(size)];
    }

    static function apart(a as [Number, Number, Number, Number], b as [Number, Number, Number, Number]) as Boolean {
        return a[2] <= b[0] || b[2] <= a[0] || a[3] <= b[1] || b[3] <= a[1];
    }

    static function data(w as Period.Window, lo as Number, hi as Number) as PlotData {
        var b = new PlotBuilder(w);
        b.add(NOW, lo + 1);
        b.add(NOW - 1, hi - 1);
        return b.finish();
    }

    (:test)
    static function atTheLargestSizesNothingOverlaps(logger as Test.Logger) as Boolean {
        var buffer = Graphics.createBufferedBitmap({ :width => 16, :height => 16 }).get();
        if (buffer == null) {
            return false;
        }
        var dc = (buffer as Graphics.BufferedBitmap).getDc();
        var settings = System.getDeviceSettings();
        var legend = DevSizes.LEGEND[DevSizes.LEGEND.size() - 1];
        var endsPx = DevSizes.ENDS[DevSizes.ENDS.size() - 1];
        var axis = WatchUi.loadResource(DevSizes.legendFont(DevSizes.LEGEND.size() - 1) as ResourceId) as Graphics.FontType;
        var ends = WatchUi.loadResource(DevSizes.endsFont(DevSizes.ENDS.size() - 1) as ResourceId) as Graphics.FontType;
        var problems = [] as Array<String>;
        // The trial's fonts are the ones loaded, at their sizes, with the glyphs of " to ".
        if (Graphics.getFontAscent(axis) != legend || Graphics.getFontAscent(ends) != endsPx
            || dc.getTextWidthInPixels("o", ends) <= 0 || dc.getTextWidthInPixels("t", ends) <= 0) {
            problems.add("the trial's fonts are not " + legend + " and " + endsPx + " px with 'o' and 't'");
        }
        var face = new RecordingFace();
        var w = Period.window(Period.LAST_24H, NOW, 0, 0);
        var pairs = [
            ["WED 23:45", "THU 23:45"], ["10:45 AM", "10:45 AM"], ["12:00 AM", "12:00 AM"],
            ["00:00", "24:00"], ["25 NOV", "2 DEC"]
        ] as Array<[String, String]>;

        // The centre layout, with and without low/avg/high.
        for (var stats = 0; stats < 2; stats++) {
            var f = Layout.frame(settings.screenWidth, settings.screenHeight, Layout.CENTRE, stats == 1);
            var h0 = f.plotH;
            Layout.resize(f, legend, endsPx);
            if (f.plotH != h0 - (legend - Geometry.len(Layout.AXIS_SIZE, f.s))) {
                problems.add("the plot's height is " + f.plotH + ", not " + h0 + " less the labels' gain");
            }
            for (var i = 0; i < pairs.size(); i++) {
                var p = new TimelineDraw(f, w);
                p.data = data(w, 40, 190);
                p.font = axis;
                p.sink = face;
                p.ends = pairs[i];
                face.reset();
                p.drawCentre(dc);
                var texts = face.texts;
                if (texts.size() != 4) {
                    problems.add(pairs[i][0] + ": " + texts.size() + " texts drawn in the centre, not 4");
                    continue;
                }
                // The end labels (the last two) under the marks along the axis.
                var marks = f.plotY + f.plotH + Geometry.len(Timeline.DISK_DY, f.s) + Geometry.stroke(Timeline.DISK_R, f.s);
                for (var e = 2; e < 4; e++) {
                    if (box(dc, texts[e])[1] <= marks) {
                        problems.add(pairs[i][0] + ": '" + texts[e].text + "' reaches the marks along the axis");
                    }
                }
                for (var a = 0; a < texts.size(); a++) {
                    for (var b = a + 1; b < texts.size(); b++) {
                        if (!apart(box(dc, texts[a]), box(dc, texts[b]))) {
                            problems.add(pairs[i][0] + ": '" + texts[a].text + "' and '" + texts[b].text + "' overlap");
                        }
                    }
                }
            }
        }

        // The gauge: the two bottom lines, each "to" centred, clear of each other.
        var g = Layout.frame(settings.screenWidth, settings.screenHeight, Layout.GAUGE, true);
        Layout.resize(g, legend, endsPx);
        for (var i = 0; i < pairs.size(); i++) {
            var p = new TimelineDraw(g, w);
            p.data = data(w, 30, 250);
            p.font = axis;
            p.endsFont = ends;
            p.sink = face;
            p.ends = pairs[i];
            face.reset();
            p.drawGauge(dc);
            if (face.texts.size() != 6) {
                problems.add(pairs[i][0] + ": " + face.texts.size() + " texts drawn in the gauge, not 6");
                continue;
            }
            GaugeEndsTest.line(dc, face.texts, 0, g, ends, pairs[i][0], pairs[i][1], g.endsBase, problems);
            GaugeEndsTest.line(dc, face.texts, 3, g, ends, "30", "250", g.scaleBase, problems);
            for (var a = 0; a < 3; a++) {
                for (var b = 3; b < 6; b++) {
                    if (!apart(box(dc, face.texts[a]), box(dc, face.texts[b]))) {
                        problems.add(pairs[i][0] + ": '" + face.texts[a].text + "' and '" + face.texts[b].text + "' overlap");
                    }
                }
            }
        }
        for (var i = 0; i < problems.size(); i++) {
            logger.error(problems[i]);
        }
        Test.assertMessage(problems.size() == 0, problems.size() + " problems at the largest sizes");
        return true;
    }

}
