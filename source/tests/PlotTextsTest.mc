using Toybox.Graphics;
using Toybox.System;
using Toybox.Test;
using Toybox.WatchUi;

import Toybox.Lang;


// The plots' texts at the sizes the owner chose on the wrist (2026-12-03, #52): every label in
// Saira Semi Condensed Medium, the plots' small texts at 21 px at 416 (Axis, 1.5 times the
// former 14) and the gauge's bottom lines at 24 (GaugeEnds). On the screen the suite runs on,
// the timeline and the distribution are drawn by TimelineDraw and DistributionDraw through a
// RecordingFace (LineDrawnTest), and every recorded text is measured in the font it was drawn
// in: in the centre layout no two of the axis's texts overlap, for the widest ends of every
// period and the distribution's every range, and the end labels stay under the marks along the
// axis; in the gauge the two bottom lines' texts stand clear of each other and each " to " is
// centred on cx (GaugeEndsTest.line). tools/check-font-config.py works the same out from every
// screen family's bitmaps.
(:test)
class PlotTextsTest {

    static const NOW = 29936802;   // Wed 2 Dec 2026, 10:42 UTC

    // A text's ink as [left, top, right, bottom]: from its x and justification, its width, and
    // from a capital's top (0.7 of the size, the em Layout.em reads back from the ascent) above
    // its baseline to Layout.descent below it.
    static function box(dc as Graphics.Dc, t as DrawnText) as [Number, Number, Number, Number] {
        var w = dc.getTextWidthInPixels(t.text, t.font);
        var left = (t.justify == Graphics.TEXT_JUSTIFY_RIGHT) ? t.x - w
            : (t.justify == Graphics.TEXT_JUSTIFY_CENTER) ? t.x - w / 2 : t.x;
        var ascent = Graphics.getFontAscent(t.font);
        var size = Layout.em(ascent);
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

    // Every pair of texts apart.
    static function allApart(dc as Graphics.Dc, texts as Array<DrawnText>, what as String, problems as Array<String>) as Void {
        for (var a = 0; a < texts.size(); a++) {
            for (var b = a + 1; b < texts.size(); b++) {
                if (!apart(box(dc, texts[a]), box(dc, texts[b]))) {
                    problems.add(what + ": '" + texts[a].text + "' and '" + texts[b].text + "' overlap");
                }
            }
        }
    }

    // Through Plot.draw, as the face draws (#52's review): the timeline in both layouts and the
    // distribution, into the buffer and straight to the screen, with the fonts the face loads
    // (Face.plotFontIds) and a RecordingFace as the plot's face. Every text but the gauge's two
    // bottom lines is in the axis font, at Layout.AXIS_SIZE as the scaler rounds it here; the
    // bottom lines, six texts on their two baselines, at ENDS_SIZE. A text in the wrong font, a
    // font id swapped in Face.plotFontIds, or a bottom line off its baseline fails here.
    (:test)
    static function thePlotsAreDrawnInTheirFonts(logger as Test.Logger) as Boolean {
        var settings = System.getDeviceSettings();
        var width = settings.screenWidth;
        var height = settings.screenHeight;
        var s = Geometry.side(width, height);
        var axisEm = LayoutTest.scalerSize(Layout.AXIS_SIZE, s);
        var endsEm = LayoutTest.scalerSize(Layout.ENDS_SIZE, s);
        var buffer = Graphics.createBufferedBitmap({ :width => 16, :height => 16 }).get();
        if (buffer == null) {
            return false;
        }
        var dc = (buffer as Graphics.BufferedBitmap).getDc();
        var ids = Face.plotFontIds();
        var problems = [] as Array<String>;
        // [layout, plot]: the timeline in the centre and as the gauge, the distribution (always
        // in the centre).
        var cases = [[Layout.CENTRE, Settings.PLOT_TIMELINE], [Layout.GAUGE, Settings.PLOT_TIMELINE],
                     [Layout.CENTRE, Settings.PLOT_DISTRIBUTION]] as Array<Array<Number> >;
        for (var c = 0; c < cases.size(); c++) {
            var layout = cases[c][0];
            var f = Layout.frame(width, height, layout, c == 2);
            var st = PlotTest.settings(Period.LAST_24H);
            st.plot = cases[c][1];
            st.layout = layout;
            for (var direct = 0; direct < 2; direct++) {
                var what = ((layout == Layout.GAUGE) ? "gauge" : "centre") + ((c == 2) ? " distribution" : " timeline")
                    + ((direct == 1) ? ", direct" : ", buffered");
                var face = new RecordingFace();
                // 150 minutes: under Plot.BIG_BUILD, so a buffered draw draws at once.
                var plot = new Plot(new FakeSource(PlotTest.NOW - 150, 3), new Period.Clock());
                var axis = WatchUi.loadResource(ids[0]) as Graphics.FontType;
                plot.endsFont = WatchUi.loadResource(ids[1]) as Graphics.FontType;
                plot.setSink(face);
                var heavy = plot.update(st, PlotTest.NOW, 0);
                plot.draw(dc, f, st, false, axis, PlotTest.NOW, 0, false, heavy, direct == 1);
                var axisTexts = 0;
                var endsTexts = 0;
                for (var i = 0; i < face.texts.size(); i++) {
                    var t = face.texts[i];
                    var ascent = Graphics.getFontAscent(t.font);
                    var em = Layout.em(ascent);
                    var base = t.top + ascent;
                    var bottomLine = f.gauge && (base == f.endsBase || base == f.scaleBase);
                    if (bottomLine) {
                        endsTexts++;
                    } else {
                        axisTexts++;
                    }
                    var want = bottomLine ? endsEm : axisEm;
                    if (em != want) {
                        problems.add(what + ": '" + t.text + "' at " + em + " px, not " + want);
                    }
                }
                // The scale's two and the ends' two, or the scale's two and at least two limits.
                var wantAxis = f.gauge ? 0 : 4;
                if (endsTexts != (f.gauge ? 6 : 0) || axisTexts < wantAxis) {
                    problems.add(what + ": " + axisTexts + " axis texts and " + endsTexts + " on the bottom lines");
                }
            }
        }
        for (var i = 0; i < problems.size(); i++) {
            logger.error(problems[i]);
        }
        Test.assertMessage(problems.size() == 0, problems.size() + " texts of the plots in the wrong font or place");
        return true;
    }

    (:test)
    static function nothingOfThePlotsOverlaps(logger as Test.Logger) as Boolean {
        var problems = [] as Array<String>;
        var buffer = Graphics.createBufferedBitmap({ :width => 16, :height => 16 }).get();
        if (buffer == null) {
            return false;
        }
        var dc = (buffer as Graphics.BufferedBitmap).getDc();
        var settings = System.getDeviceSettings();
        var s = Geometry.side(settings.screenWidth, settings.screenHeight);
        var axis = WatchUi.loadResource(Rez.Fonts.Axis) as Graphics.FontType;
        var ends = WatchUi.loadResource(Rez.Fonts.GaugeEnds) as Graphics.FontType;
        // The chosen sizes, as the scaler rounds them here.
        if (Layout.em(Graphics.getFontAscent(axis)) != LayoutTest.scalerSize(Layout.AXIS_SIZE, s)
            || Layout.em(Graphics.getFontAscent(ends)) != LayoutTest.scalerSize(Layout.ENDS_SIZE, s)) {
            problems.add("the axis and the bottom lines are not at Layout.AXIS_SIZE and ENDS_SIZE");
        }
        var rec = new RecordingFace();
        var w = Period.window(Period.LAST_24H, NOW, 0, 0);
        var pairs = [
            ["23:45", "23:45"], ["10:45 AM", "10:45 AM"], ["12:59 PM", "12:59 PM"], ["12:00 AM", "12:00 AM"],
            ["00:00", "24:00"], ["25 NOV", "2 DEC"]
        ] as Array<[String, String]>;

        // The centre layout, with and without low/avg/high.
        for (var stats = 0; stats < 2; stats++) {
            var f = Layout.frame(settings.screenWidth, settings.screenHeight, Layout.CENTRE, stats == 1);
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
                var what = pairs[i][0];
                if (texts.size() != 4) {
                    problems.add(what + ": " + texts.size() + " texts drawn in the centre, not 4");
                    continue;
                }
                // The end labels (the last two) under the marks along the axis.
                for (var e = 2; e < 4; e++) {
                    if (box(dc, texts[e])[1] <= marks) {
                        problems.add(what + ": '" + texts[e].text + "' reaches the marks along the axis");
                    }
                }
                allApart(dc, texts, what, problems);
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
                allApart(dc, rec.texts, "distribution " + k[2] + " to " + k[3], problems);
            }
        }

        // The gauge: the two bottom lines, each "to" centred, clear of each other.
        var g = Layout.frame(settings.screenWidth, settings.screenHeight, Layout.GAUGE, true);
        for (var i = 0; i < pairs.size(); i++) {
            var p = new TimelineDraw(g, w);
            p.data = data(w, 30, 250);
            p.font = axis;
            p.endsFont = ends;
            p.sink = rec;
            p.ends = pairs[i];
            rec.reset();
            p.drawGauge(dc);
            var what = pairs[i][0];
            if (rec.texts.size() != 6) {
                problems.add(what + ": " + rec.texts.size() + " texts drawn in the gauge, not 6");
                continue;
            }
            GaugeEndsTest.line(dc, rec.texts, 0, g, ends, pairs[i][0], pairs[i][1], g.endsBase, problems);
            GaugeEndsTest.line(dc, rec.texts, 3, g, ends, "30", "250", g.scaleBase, problems);
            for (var a = 0; a < 3; a++) {
                for (var b = 3; b < 6; b++) {
                    if (!apart(box(dc, rec.texts[a]), box(dc, rec.texts[b]))) {
                        problems.add(what + ": '" + rec.texts[a].text + "' and '" + rec.texts[b].text + "' overlap");
                    }
                }
            }
        }
        for (var i = 0; i < problems.size(); i++) {
            logger.error(problems[i]);
        }
        Test.assertMessage(problems.size() == 0, problems.size() + " problems in the plots' texts");
        return true;
    }

}
