using Toybox.Graphics;
using Toybox.System;
using Toybox.Test;

import Toybox.Lang;


// The day's "now" mark as the face draws it (owner, 2026-12-04, #75; DESIGN.md §8.1, §8.2):
// TimelineDraw in both layouts through a RecordingFace (LineDrawnTest), whose fillCircleAt records
// each disk with the colour last set. On the screen the suite runs on, with bars and with the
// curve: in the day period exactly one disk, red, of radius 3.5 px at 416, 9 px beyond the open
// bucket's mean (above it in the centre, towards the centre in the gauge), or 9 px from the
// baseline or the base arc while that bucket has no data; in the hour, the last 24 hours and the
// week, none.
(:test)
class NowDiskTest {

    static const NOW = 29936802;   // Wed 2 Dec 2026, 10:42 UTC
    static const MIDNIGHT = 29936802 - 642;

    static function near(a as Float, b as Float) as Boolean {
        return (a - b).abs() < 0.01;
    }

    // A window's data: 60 bpm in its first bucket, and, with open, 120 in the open one; else 130
    // in a bucket before it.
    static function data(w as Period.Window, open as Boolean) as PlotData {
        var b = new PlotBuilder(w);
        b.add(w.start, 60);
        if (open) {
            b.add(NOW, 120);
        } else {
            b.add(w.start + w.len * 2, 130);
        }
        return b.finish();
    }

    // One drawing; what is wrong is added to problems.
    static function check(dc as Graphics.Dc, layout as Number, period as Number, theme as Number, open as Boolean,
                          problems as Array<String>) as Void {
        var settings = System.getDeviceSettings();
        var f = Layout.frame(settings.screenWidth, settings.screenHeight, layout, false);
        var w = Period.window(period, NOW, MIDNIGHT, MIDNIGHT + 1440);
        var d = data(w, open);
        var face = new RecordingFace();
        var p = new TimelineDraw(f, w);
        p.data = d;
        p.theme = theme;
        p.sink = face;
        p.awake(dc, f.gauge);
        var what = ((layout == Layout.GAUGE) ? "gauge" : "centre") + ", period " + period + ", theme " + theme
            + (open ? ", the open bucket with data" : ", the open bucket empty");
        if (period != Period.DAY) {
            if (face.circles.size() != 0) {
                problems.add(what + ": " + face.circles.size() + " disks, not none");
            }
            return;
        }
        if (face.circles.size() != 1) {
            problems.add(what + ": " + face.circles.size() + " disks, not one");
            return;
        }
        var k = w.openBucket();
        var v = d.means[k];
        if ((v != 0) != open) {
            problems.add(what + ": the open bucket's mean is " + v);
        }
        var sc = Timeline.scale(d.lowest, d.highest, false);
        var gap = 9.0 * f.s / 416;
        var want = (layout == Layout.GAUGE)
            ? Timeline.point(f.cx, f.cy, Timeline.midAngle(w.n, k),
                ((v != 0) ? Timeline.radius(v, sc[0], sc[1], f.gaugeR, f.gaugeD, Geometry.stroke(Timeline.INSET, f.s))
                    : f.gaugeR.toFloat()) - gap)
            : [Timeline.centreX(f.plotX, f.plotW, w.n, k),
               ((v != 0) ? Timeline.y(v, sc[0], sc[1], f.plotY, f.plotH) : (f.plotY + f.plotH).toFloat()) - gap];
        var c = face.circles[0];
        if (!near(c.x, want[0]) || !near(c.y, want[1]) || (c.r - 3.5 * f.s / 416).abs() > 0.01
                || c.colour != Colours.now(false)) {
            problems.add(what + ": a disk at " + c.x + "," + c.y + " r " + c.r + " in " + c.colour.format("%06X")
                + "; want " + want[0] + "," + want[1] + " r " + (3.5 * f.s / 416) + " in FF3B30");
        }
    }

    (:test)
    static function theDayHasOneRedDiskAndTheOtherPeriodsNone(logger as Test.Logger) as Boolean {
        var dc = LineDrawnTest.measuringDc();
        if (dc == null) {
            return false;
        }
        var problems = [] as Array<String>;
        for (var layout = Layout.CENTRE; layout <= Layout.GAUGE; layout++) {
            for (var period = Period.HOUR; period <= Period.WEEK; period++) {
                for (var theme = Timeline.BARS; theme <= Timeline.CURVE; theme++) {
                    check(dc, layout, period, theme, true, problems);
                    check(dc, layout, period, theme, false, problems);
                }
            }
        }
        for (var i = 0; i < problems.size(); i++) {
            logger.error(problems[i]);
        }
        Test.assertMessage(problems.size() == 0, problems.size() + " problems with the day's now disk");
        return true;
    }

}
