using Toybox.Graphics;
using Toybox.System;
using Toybox.Test;
using Toybox.WatchUi;

import Toybox.Lang;


// The plot-text trial at its largest sizes (#52): the legend at 2x (28 px) and the gauge's bottom
// lines at 26 px, in each label typeface (Barlow Semi Condensed and Saira Semi Condensed), on the
// screen the suite runs on (the epix Pro (Gen 2) 47 mm, 416x416, the trial's fonts' size). The
// timeline and the distribution are drawn by TimelineDraw and DistributionDraw through a
// RecordingFace (LineDrawnTest), with the frame Layout.resize makes, and every recorded text is
// measured in the font it was drawn in: in the centre layout no two of the axis's texts overlap,
// for the widest ends of every period and for the distribution's every range, and the end labels
// stay under the marks along the axis; in the gauge the two bottom lines' texts stand clear of each
// other and each " to " is centred on cx (GaugeEndsTest.line). The 1x drawing is LineDrawnTest's,
// GaugeEndsTest's and DistributionDrawnTest's, unchanged.
(:test)
class DevSizesTest {

    static const NOW = 29936802;   // Wed 2 Dec 2026, 10:42 UTC

    // A text's ink as [left, top, right, bottom]: from its x and justification, its width, and
    // from a capital's top (0.7 of the size) above its baseline to Layout.descent below it. The
    // size is the ascent for Barlow, and for Saira the em Layout.em reads back from it.
    static function box(dc as Graphics.Dc, t as DrawnText, saira as Boolean) as [Number, Number, Number, Number] {
        var w = dc.getTextWidthInPixels(t.text, t.font);
        var left = (t.justify == Graphics.TEXT_JUSTIFY_RIGHT) ? t.x - w
            : (t.justify == Graphics.TEXT_JUSTIFY_CENTER) ? t.x - w / 2 : t.x;
        var ascent = Graphics.getFontAscent(t.font);
        var size = saira ? Layout.em(ascent) : ascent;
        var base = t.top + ascent;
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

    // Every pair of texts from `from` apart.
    static function allApart(dc as Graphics.Dc, texts as Array<DrawnText>, from as Number, saira as Boolean, what as String,
                             problems as Array<String>) as Void {
        for (var a = from; a < texts.size(); a++) {
            for (var b = a + 1; b < texts.size(); b++) {
                if (!apart(box(dc, texts[a], saira), box(dc, texts[b], saira))) {
                    problems.add(what + ": '" + texts[a].text + "' and '" + texts[b].text + "' overlap");
                }
            }
        }
    }

    (:test)
    static function atTheLargestSizesNothingOverlaps(logger as Test.Logger) as Boolean {
        var problems = [] as Array<String>;
        check(false, Rez.Fonts.AxisL28, Rez.Fonts.EndsB26, problems);
        check(true, Rez.Fonts.SairaAxis28, Rez.Fonts.SairaEnds26, problems);
        for (var i = 0; i < problems.size(); i++) {
            logger.error(problems[i]);
        }
        Test.assertMessage(problems.size() == 0, problems.size() + " problems at the largest sizes");
        return true;
    }

    static function check(saira as Boolean, axisId as ResourceId, endsId as ResourceId, problems as Array<String>) as Void {
        var buffer = Graphics.createBufferedBitmap({ :width => 16, :height => 16 }).get();
        if (buffer == null) {
            problems.add("no buffer");
            return;
        }
        var dc = (buffer as Graphics.BufferedBitmap).getDc();
        var settings = System.getDeviceSettings();
        var legend = DevSizes.LEGEND[DevSizes.LEGEND.size() - 1];
        var endsPx = DevSizes.ENDS[DevSizes.ENDS.size() - 1];
        var axis = WatchUi.loadResource(axisId) as Graphics.FontType;
        var ends = WatchUi.loadResource(endsId) as Graphics.FontType;
        var face = saira ? "Saira" : "Barlow";
        // The trial's fonts are the ones loaded, at their sizes, with the glyphs of " to ".
        var axisSize = saira ? Layout.em(Graphics.getFontAscent(axis)) : Graphics.getFontAscent(axis);
        var endsSize = saira ? Layout.em(Graphics.getFontAscent(ends)) : Graphics.getFontAscent(ends);
        if (axisSize != legend || endsSize != endsPx
            || dc.getTextWidthInPixels("o", ends) <= 0 || dc.getTextWidthInPixels("t", ends) <= 0) {
            problems.add(face + ": the trial's fonts are not " + legend + " and " + endsPx + " px with 'o' and 't'");
        }
        var rec = new RecordingFace();
        var w = Period.window(Period.LAST_24H, NOW, 0, 0);
        var pairs = [
            ["WED 23:45", "THU 23:45"], ["10:45 AM", "10:45 AM"], ["12:00 AM", "12:00 AM"],
            ["00:00", "24:00"], ["25 NOV", "2 DEC"]
        ] as Array<[String, String]>;

        // The centre layout, with and without low/avg/high.
        for (var stats = 0; stats < 2; stats++) {
            var f = Layout.frame(settings.screenWidth, settings.screenHeight, Layout.CENTRE, stats == 1);
            var h0 = f.plotH;
            var foot0 = f.plotY + h0 + Geometry.len(Timeline.HLABEL_DY, f.s) + Layout.descent(f.axisSize);
            Layout.resize(f, legend, endsPx);
            if (f.plotY + f.plotH + Geometry.len(Timeline.HLABEL_DY, f.s) + f.legendDrop + Layout.descent(legend) != foot0) {
                problems.add(face + ": the labels' foot moved; the plot is " + f.plotH + " high, " + h0 + " at 1x");
            }
            var marks = f.plotY + f.plotH + Geometry.len(Timeline.DISK_DY, f.s) + Geometry.stroke(Timeline.DISK_R, f.s);
            for (var i = 0; i < pairs.size(); i++) {
                var p = new TimelineDraw(f, w);
                p.data = data(w, 40, 190);
                p.font = axis;
                p.sink = rec;
                p.ends = pairs[i];
                rec.reset();
                p.drawCentre(dc);
                var texts = rec.texts;
                var what = face + " " + pairs[i][0];
                if (texts.size() != 4) {
                    problems.add(what + ": " + texts.size() + " texts drawn in the centre, not 4");
                    continue;
                }
                // The end labels (the last two) under the marks along the axis.
                for (var e = 2; e < 4; e++) {
                    if (box(dc, texts[e], saira)[1] <= marks) {
                        problems.add(what + ": '" + texts[e].text + "' reaches the marks along the axis");
                    }
                }
                allApart(dc, texts, 0, saira, what, problems);
            }
            // The distribution: 10 bpm over the fixed range and adaptive ranges up to 30 to 250,
            // and the zones.
            var cases = [[Distribution.BPM_10, Distribution.FIXED, 40, 190], [Distribution.BPM_10, Distribution.ADAPTIVE, 30, 250],
                         [Distribution.BPM_10, Distribution.ADAPTIVE, 41, 99], [Distribution.ZONES, Distribution.FIXED, 40, 190]]
                as Array<Array<Number> >;
            for (var c = 0; c < cases.size(); c++) {
                var k = cases[c];
                var dd = new DistributionDraw(f);
                dd.data = DistributionDrawnTest.dataOf(DistributionDrawnTest.spread(k[2], k[3], 60, (k[2] + k[3]) / 2, 30));
                dd.bands = k[0];
                dd.range = k[1];
                dd.zones = [120, 135, 150, 165, 180, 190] as Array<Number>;
                dd.font = axis;
                dd.sink = rec;
                rec.reset();
                dd.awake(dc);
                allApart(dc, rec.texts, 0, saira, face + " distribution " + k[2] + " to " + k[3], problems);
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
            p.sink = rec;
            p.ends = pairs[i];
            rec.reset();
            p.drawGauge(dc);
            var what = face + " " + pairs[i][0];
            if (rec.texts.size() != 6) {
                problems.add(what + ": " + rec.texts.size() + " texts drawn in the gauge, not 6");
                continue;
            }
            GaugeEndsTest.line(dc, rec.texts, 0, g, ends, pairs[i][0], pairs[i][1], g.endsBase, problems);
            GaugeEndsTest.line(dc, rec.texts, 3, g, ends, "30", "250", g.scaleBase, problems);
            for (var a = 0; a < 3; a++) {
                for (var b = 3; b < 6; b++) {
                    if (!apart(box(dc, rec.texts[a], saira), box(dc, rec.texts[b], saira))) {
                        problems.add(what + ": '" + rec.texts[a].text + "' and '" + rec.texts[b].text + "' overlap");
                    }
                }
            }
        }
    }

}
