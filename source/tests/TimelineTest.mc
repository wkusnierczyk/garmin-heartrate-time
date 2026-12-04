using Toybox.Graphics;
using Toybox.Math;
using Toybox.Test;
using Toybox.WatchUi;

import Toybox.Lang;


// The timeline's arithmetic (DESIGN.md §7.3, §8) against the design's figures at 416 and the
// simulator's timelineRect, timelineGauge, ends and tickFracs.
(:test)
class TimelineTest {

    static const NOW = 29936802;   // Wed 2 Dec 2026, 10:42 UTC

    static function near(a as Float, b as Float) as Boolean {
        return (a - b).abs() < 0.01;
    }

    // §7.3.
    (:test)
    static function theScaleIsInTensAndAtLeast40Wide(logger as Test.Logger) as Boolean {
        var s = Timeline.scale(52, 148, false);
        Test.assertMessage(s[0] == 50 && s[1] == 150, "52 to 148 is 50 to 150");
        s = Timeline.scale(61, 79, false);
        Test.assertMessage(s[0] == 60 && s[1] == 100, "61 to 79 is 60 to 80, widened to 100");
        s = Timeline.scale(70, 70, false);
        Test.assertMessage(s[0] == 70 && s[1] == 110, "a single value");
        s = Timeline.scale(0, 0, true);
        Test.assertMessage(s[0] == 40 && s[1] == 120, "an empty history is 40 to 120");
        return true;
    }

    // §8.1 at 416: the plot rectangle 62, 140, 296 x 160.
    (:test)
    static function aBucketInTheCentre(logger as Test.Logger) as Boolean {
        Test.assertEqual(Timeline.edge(62, 296, 96, 0), 62);
        Test.assertEqualMessage(Timeline.edge(62, 296, 96, 96), 358, "the buckets share the width exactly");
        Test.assertEqual(Timeline.edge(62, 296, 96, 48), 210);
        var b = Timeline.bar(62, 296, 96, 0);
        Test.assertMessage(b[0] == 62 && b[1] == 2, "3.08 px buckets: a bar and one black pixel");
        b = Timeline.bar(62, 296, 168, 0);
        Test.assertMessage(b[0] == 62 && b[1] == 2, "1.76 px buckets touch");
        b = Timeline.bar(62, 296, 168, 1);
        Test.assertMessage(b[0] == 64 && b[1] == 2, "the next starts where it ends");
        b = Timeline.bar(62, 296, 60, 59);
        Test.assertMessage(b[0] + b[1] == 357, "the last bar ends a pixel short of the edge");
        Test.assertMessage(near(Timeline.centreX(62, 296, 96, 0), 63.5417), "a bucket's centre");
        Test.assertMessage(near(Timeline.centreX(62, 296, 60, 59), 355.5333), "the last of 60");
        Test.assertMessage(near(Timeline.y(50, 50, 150, 140, 160), 300.0), "lo on the baseline, at y + h");
        Test.assertMessage(near(Timeline.y(150, 50, 150, 140, 160), 140.0), "hi at the top");
        Test.assertMessage(near(Timeline.y(100, 50, 150, 140, 160), 220.0), "half way");
        return true;
    }

    // §8.2 at 416: GR 200, GD 44, the lowest value 3 px in.
    (:test)
    static function aBucketInTheGauge(logger as Test.Logger) as Boolean {
        Test.assertMessage(near(Timeline.angle(96, 0), 0.75 * Math.PI), "the start, 135 degrees");
        Test.assertMessage(near(Timeline.angle(96, 96), 2.25 * Math.PI), "the end, 405, that is 45 degrees");
        Test.assertMessage(near(Timeline.angle(96, 1) - Timeline.angle(96, 0), 2.8125 * Math.PI / 180), "2.8125 degrees a bucket");
        Test.assertMessage(near(Timeline.midAngle(60, 0), 0.75 * Math.PI + 2.25 * Math.PI / 180), "the middle of the hour's first");
        Test.assertMessage(near(Timeline.radius(50, 50, 150, 200, 44, 3), 197.0), "the lowest 3 px in");
        Test.assertMessage(near(Timeline.radius(150, 50, 150, 200, 44, 3), 156.0), "the highest at GR - GD");
        Test.assertMessage(near(Timeline.trim(96), 0.003) && near(Timeline.trim(168), 0.0), "bars narrowed up to 96");
        var p = Timeline.point(208, 208, Math.PI.toFloat(), 100.0);
        Test.assertMessage(near(p[0], 108.0) && near(p[1], 208.0), "9 o'clock");
        p = Timeline.point(208, 208, (0.5 * Math.PI).toFloat(), 100.0);
        Test.assertMessage(near(p[1], 308.0), "y points down: 90 degrees is 6 o'clock");
        var seg = Timeline.segment(208, 208, Math.PI.toFloat(), (1.5 * Math.PI).toFloat(), 150.0, 200.0);
        Test.assertMessage(seg.size() == 4 && near(seg[0][0], 8.0) && near(seg[1][1], 8.0) && near(seg[2][1], 58.0)
            && near(seg[3][0], 58.0), "a ring segment's corners, outer then inner");
        Test.assertEqualMessage(Timeline.arcDegrees(Timeline.START.toFloat()), 225, "drawArc's start");
        Test.assertEqualMessage(Timeline.arcDegrees((Timeline.START + Timeline.SWEEP).toFloat()), 315, "and end");
        return true;
    }

    // §8.1's horizontal marks, as the simulator's tickFracs, and §7.4's for the day.
    (:test)
    static function theMarksAlongTheAxis(logger as Test.Logger) as Boolean {
        var f = Timeline.marks(Period.window(Period.LAST_24H, NOW, 0, 0), null);
        Test.assertMessage(f.size() == 3 && near(f[0], 0.25) && near(f[2], 0.75), "the quarter points");
        var week = Period.window(Period.WEEK, NOW, 0, 0);
        var utc = new Period.Clock();
        f = Timeline.marks(week, Period.midnights(week.start, week.start + week.span(), utc));
        Test.assertEqualMessage(f.size(), 7, "a week from 11:00 has seven midnights inside it");
        Test.assertMessage(near(f[0], 13.0 / 168), "the first, 13 hours after 11:00");
        f = Timeline.marks(week, Period.midnights(week.start, week.start + week.span(), new ZoneClock(60, 60, 0)));
        Test.assertMessage(near(f[0], 12.0 / 168), "an hour east, an hour earlier");
        f = Timeline.marks(week, Period.midnights(week.start, week.start + week.span(), new ZoneClock(-660, -660, 0)));
        Test.assertEqualMessage(f.size(), 6, "local midnight at the start is an end, not a mark");
        var midnight = NOW - 642;
        var day = Period.window(Period.DAY, NOW, midnight, midnight + 1440);
        f = Timeline.marks(day, [midnight + 360, midnight + 720, midnight + 1080] as Array<Number>);
        Test.assertMessage(f.size() == 3 && near(f[0], 0.25) && near(f[1], 0.5), "06:00, 12:00, 18:00");
        var long = Period.window(Period.DAY, NOW, midnight, midnight + 1500);
        f = Timeline.marks(long, [midnight + 420, midnight + 780, midnight + 1140] as Array<Number>);
        Test.assertMessage(near(f[0], 7.0 / 25), "the day the clocks go back: 06:00 is 7/25 of the way");
        return true;
    }

    // §14.2: the always-on mask covers every point the plot's line can reach, half its width
    // included, and through it no pixel of the box is lit two minutes running.
    (:test)
    static function theAlwaysOnMaskCoversThePlotsLine(logger as Test.Logger) as Boolean {
        var pad = 2;
        for (var layout = Layout.CENTRE; layout <= Layout.GAUGE; layout++) {
            var f = Layout.frame(416, 416, layout, false);
            var box = Timeline.lowPowerBox(f, pad);
            var half = (Geometry.stroke(Timeline.AOD_W, f.s) + 1) / 2;
            for (var period = Period.HOUR; period <= Period.WEEK; period++) {
                var w = Period.window(period, NOW, NOW - 642, NOW + 798);
                for (var k = 0; k < w.n; k++) {
                    for (var v = 40; v <= 200; v += 160) {
                        var x;
                        var y;
                        if (f.gauge) {
                            var p = Timeline.point(f.cx, f.cy, Timeline.midAngle(w.n, k), Timeline.radius(v, 40, 200, f.gaugeR, f.gaugeD, 3));
                            x = p[0];
                            y = p[1];
                        } else {
                            x = Timeline.centreX(f.plotX, f.plotW, w.n, k);
                            y = Timeline.y(v, 40, 200, f.plotY, f.plotH);
                        }
                        if (x - half < box[0] || x + half > box[0] + box[2] || y - half < box[1] || y + half > box[1] + box[3]) {
                            Test.assertMessage(false, "bucket " + k + " at " + v + " outside the mask");
                            return false;
                        }
                    }
                }
            }
            // The mask's phase over the box, as Face.mask tiles it from (checkerOrigin, box.y): a
            // pixel is black where (x - origin) + (y - box.y) is even.
            for (var minute = 1000; minute < 1002; minute++) {
                var ox = Scene.checkerOrigin(box[0], box[1], minute);
                for (var y = box[1]; y < box[1] + box[3]; y += 37) {
                    for (var x = box[0]; x < box[0] + box[2]; x += 23) {
                        var lit = ((x - ox) + (y - box[1])) % 2 != 0;
                        var litNext = ((x - Scene.checkerOrigin(box[0], box[1], minute + 1)) + (y - box[1])) % 2 != 0;
                        if (lit != ((x + y + minute) % 2 == 0) || (lit && litNext)) {
                            Test.assertMessage(false, "pixel " + x + ", " + y + " lit against the rule");
                            return false;
                        }
                    }
                }
            }
        }
        return true;
    }

    // §8.1's end labels, as the simulator's ends().
    (:test)
    static function theTextsAtTheEnds(logger as Test.Logger) as Boolean {
        var tue = [3, 1, 12, 11, 0] as Timeline.Local;
        var wed = [4, 2, 12, 11, 0] as Timeline.Local;
        var now = [4, 2, 12, 10, 42] as Timeline.Local;
        var hourAgo = [4, 2, 12, 9, 43] as Timeline.Local;
        var nov = [4, 25, 11, 11, 0] as Timeline.Local;
        assertEnds(Timeline.ends(Period.LAST_24H, tue, wed, true), "11:00", "11:00");
        assertEnds(Timeline.ends(Period.LAST_24H, tue, wed, false), "11:00 AM", "11:00 AM");
        assertEnds(Timeline.ends(Period.HOUR, hourAgo, now, true), "09:43", "10:42");
        assertEnds(Timeline.ends(Period.HOUR, hourAgo, now, false), "9:43 AM", "10:42 AM");
        assertEnds(Timeline.ends(Period.DAY, tue, now, true), "00:00", "24:00");
        assertEnds(Timeline.ends(Period.DAY, tue, now, false), "12:00 AM", "12:00 AM");
        assertEnds(Timeline.ends(Period.WEEK, nov, now, true), "25 NOV", "2 DEC");
        assertEnds(Timeline.ends(Period.LAST_24H, [1, 1, 1, 23, 45] as Timeline.Local, [2, 2, 1, 23, 45] as Timeline.Local, false),
            "11:45 PM", "11:45 PM");
        return true;
    }

    static function assertEnds(got as [String, String], first as String, last as String) as Void {
        if (!got[0].equals(first) || !got[1].equals(last)) {
            Test.assertMessage(false, "ends " + got[0] + " / " + got[1] + ", not " + first + " / " + last);
        }
    }

    // The day's "now" mark (owner, 2026-12-04, #75) at 416: a red disk of radius 3.5, 9 px above
    // the open bucket's mean in the centre layout, or above the baseline with no data there yet;
    // in the gauge 9 px in from its mean's radius, or from the base arc, at the bucket's middle.
    (:test)
    static function theDaysNowDisk(logger as Test.Logger) as Boolean {
        var c = Timeline.nowCentre(62, 296, 96, 40, 100, 50, 150, 140, 160, 416);
        Test.assertMessage(near(c[0], Timeline.centreX(62, 296, 96, 40)) && near(c[1], 211.0),
            "over the bucket's middle, 9 px above 220: " + c[0] + ", " + c[1]);
        c = Timeline.nowCentre(62, 296, 96, 40, 0, 50, 150, 140, 160, 416);
        Test.assertMessage(near(c[1], 291.0), "no data yet: 9 px above the baseline, 300");
        var g = Timeline.nowGauge(208, 208, 96, 40, 100, 50, 150, 200, 44, 3, 416);
        var a = Timeline.midAngle(96, 40);
        // R(100) = 200 - 3 - 0.5 x 41 = 176.5, less 9.
        Test.assertMessage(near(g[0], (208 + 167.5 * Math.cos(a)).toFloat()) && near(g[1], (208 + 167.5 * Math.sin(a)).toFloat()),
            "at the bucket's middle angle, 9 px in from its mean's radius");
        g = Timeline.nowGauge(208, 208, 96, 40, 0, 50, 150, 200, 44, 3, 416);
        Test.assertMessage(near(g[0], (208 + 191.0 * Math.cos(a)).toFloat()) && near(g[1], (208 + 191.0 * Math.sin(a)).toFloat()),
            "no data yet: 9 px inside the base arc");
        Test.assertMessage(near(Timeline.nowRadius(416), 3.5), "radius 3.5");
        Test.assertEqual(Colours.now(false), 0xFF3B30);
        Test.assertEqual(Colours.now(true), 0xFF0000);
        return true;
    }

    // The ends, the scale's values and the empty-history text are in the axis font.
    (:test)
    static function theAxisFontHoldsEveryText(logger as Test.Logger) as Boolean {
        var glyphs = "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 :.<hmacdefginorstw";
        var texts = [Timeline.EMPTY_TEXT, "SUN 12:00 AM", "25 NOV", "24:00", "190"] as Array<String>;
        for (var i = 0; i < texts.size(); i++) {
            var chars = texts[i].toCharArray();
            for (var j = 0; j < chars.size(); j++) {
                if (glyphs.find(chars[j].toString()) == null) {
                    Test.assertMessage(false, texts[i] + ": no " + chars[j]);
                }
            }
        }
        return true;
    }

    // Every period, theme and layout drawn end to end into a small buffer, with a full history,
    // a gappy one, an empty one and none yet, awake and in always-on, in every colour set and on
    // both display types: nothing throws. What it looks like is the owner's to judge.
    (:test)
    static function everyTimelineDrawsInTheCentre(logger as Test.Logger) as Boolean {
        return drawAll(Layout.CENTRE);
    }

    (:test)
    static function everyTimelineDrawsAsTheGauge(logger as Test.Logger) as Boolean {
        return drawAll(Layout.GAUGE);
    }

    static function drawAll(layout as Number) as Boolean {
        var buffer = Graphics.createBufferedBitmap({ :width => 140, :height => 140 }).get();
        if (buffer == null) {
            Test.assertMessage(false, "no buffered bitmap to draw into");
            return false;
        }
        var dc = (buffer as Graphics.BufferedBitmap).getDc();
        var font = WatchUi.loadResource(Rez.Fonts.Axis) as Graphics.FontType;
        var bottom = WatchUi.loadResource(Rez.Fonts.BottomLine) as Graphics.FontType;
        var midnight = NOW - 642;
        var frame = Layout.frame(140, 140, layout, false);
        for (var period = Period.HOUR; period <= Period.WEEK; period++) {
            var w = Period.window(period, NOW, midnight, midnight + 1440);
            // Every seventh minute of the longer periods, to keep the suite inside the watchdog.
            var stride = (w.len > 1) ? 7 : 1;
            for (var history = 0; history < 4; history++) {
                var b = new PlotBuilder(w);
                for (var m = NOW; m >= w.start; m -= stride) {
                    if (history == 0 || (history == 1 && (m / 47) % 3 != 0)) {
                        b.add(m, 50 + (m * 7) % 120);
                    }
                }
                var data = (history == 3) ? null : b.finish();
                for (var theme = Timeline.BARS; theme <= Timeline.CURVE; theme++) {
                    var p = new TimelineDraw(frame, w);
                    p.data = data;
                    p.theme = theme;
                    p.colours = (history + 2 * theme) % 4;
                    p.mip = (period % 2 == 1);
                    p.font = font;
                    p.bottomFont = bottom;
                    p.longNames = (theme == Timeline.CURVE);
                    p.ends = ["TUE 11:00", "WED 11:00"];
                    p.marks = Timeline.marks(w, [midnight + 360] as Array<Number>);
                    p.awake(dc, frame.gauge);
                    if (frame.gauge) {
                        p.gaugeLowPower(dc);
                    } else {
                        p.centreLowPower(dc);
                    }
                }
            }
        }
        return true;
    }

}


// A made-up time zone for the tests: `before` minutes from UTC until the UTC minute `change`,
// `after` from it on.
(:test)
class ZoneClock extends Period.Clock {

    private var _before as Number;
    private var _after as Number;
    private var _change as Number;

    function initialize(before as Number, after as Number, change as Number) {
        Clock.initialize();
        _before = before;
        _after = after;
        _change = change;
    }

    function minuteOfDay(minute as Number) as Number {
        var local = minute + ((minute < _change) ? _before : _after);
        return ((local % 1440) + 1440) % 1440;
    }

}
