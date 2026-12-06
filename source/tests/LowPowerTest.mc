using Toybox.Graphics;
using Toybox.Math;
using Toybox.System;
using Toybox.Test;
using Toybox.Time;
using Toybox.WatchUi;

import Toybox.Lang;


// The face in always-on, driven through its own onUpdate after onEnterSleep, with settings, a
// plot source, a clock mode and a time and heart rate of the test's own (clock24, lineSample),
// its texts and heart recorded (RecordingFace) and the boxes it masks recorded at its one
// masking call (Face.maskAt), with whatever is drawn after a mask counted.
(:test)
class LowPowerFace extends RecordingFace {

    var masks as Array<[Number, Number, Number, Number]> = [] as Array<[Number, Number, Number, Number]>;
    var afterMask as Number = 0;
    private var _given as Settings;
    private var _sample as [String, String, Number?];
    private var _is24 as Boolean;

    function initialize(settings as Settings, sample as [String, String, Number?], is24 as Boolean) {
        RecordingFace.initialize();
        _given = settings;
        _sample = sample;
        _is24 = is24;
        // Five hours of made-up minutes up to now, read in one step (PlotTest's FakeSource).
        _plot = new Plot(new FakeSource(Time.now().value() / 60 - 300, 3), new Period.Clock());
    }

    function readSettings() as Settings {
        return _given;
    }

    function clock24() as Boolean {
        return _is24;
    }

    function lineSample(is24Hour as Boolean) as [String, String, Number?] or Null {
        return _sample;
    }

    function maskAt(dc as Graphics.Dc, x as Number, y as Number, w as Number, h as Number, minute as Number) as Void {
        masks.add([x, y, w, h] as [Number, Number, Number, Number]);
    }

    function drawTextAt(dc as Graphics.Dc, x as Number, top as Number, font as Graphics.FontType, text as String,
        justify as Number) as Void {
        afterMask += (masks.size() > 0) ? 1 : 0;
        RecordingFace.drawTextAt(dc, x, top, font, text, justify);
    }

    function fillPolygonAt(dc as Graphics.Dc, points as Array<Graphics.Point2D>) as Void {
        afterMask += (masks.size() > 0) ? 1 : 0;
        RecordingFace.fillPolygonAt(dc, points);
    }
}


// §14.2 (#67): in always-on the face draws the time over the heart rate, AM or PM after the time
// (no BPM after the heart rate since #91) and a heart before the heart rate, all in the always-on
// grey and the always-on fonts, the same block in every layout and for every plot, standing still for a given number of the hour's
// digits and heart rate class and centred on that widest form; nothing of the plot; and then masks exactly the block's box, padded by
// Face.MASK_PAD, once, with nothing drawn after it. So every pixel it lights lies under the
// checkerboard, and none is lit two minutes running.
(:test)
class LowPowerTest {

    // Face.MASK_PAD, which is private.
    static const MASK_PAD = 2;

    // Whether a box lies wholly inside one of the masked boxes.
    static function inside(masks as Array<[Number, Number, Number, Number]>, x as Number, y as Number, w as Number,
                           h as Number) as Boolean {
        for (var i = 0; i < masks.size(); i++) {
            var m = masks[i];
            if (x >= m[0] && y >= m[1] && x + w <= m[0] + m[2] && y + h <= m[1] + m[3]) {
                return true;
            }
        }
        return false;
    }

    // On a 416 buffer, in both layouts and for both plots, with low/avg/high on and off, in both
    // clock modes, the widest form of each class among them (10:08 and 172, 12:59 and no reading,
    // 1:00 and 208, 8:08 and 72, each in AM, whose box reaches 3 px further than PM's; 08:08 and
    // 172, 09:52 and no reading), a narrow time under a wide heart rate with the heart leftmost
    // (9:52 and 172), no reading (--), and PM, a pixel and a half left of the centre.
    (:test)
    static function inAlwaysOnTheBlockAloneUnderTheMask(logger as Test.Logger) as Boolean {
        // A MIP product has no always-on scene: asleep, it draws the whole face (§14.3), which
        // SceneTest's first test holds it to. Nothing to run here (#42: CI runs the suite on fenix7).
        if (!(System has :getDisplayMode)) {
            logger.debug("no System.getDisplayMode on this product: no always-on scene to test");
            return true;
        }
        var buffer = Graphics.createBufferedBitmap({ :width => 416, :height => 416 }).get();
        if (buffer == null) {
            Test.assertMessage(false, "no 416 buffer");
            return false;
        }
        var dc = (buffer as Graphics.BufferedBitmap).getDc();
        var settings = System.getDeviceSettings();
        var s = Geometry.side(settings.screenWidth, settings.screenHeight);
        var ids = Face.alwaysOnFontIds();
        var m = Face.measureAlwaysOn(dc, WatchUi.loadResource(ids[0]) as Graphics.FontType,
            WatchUi.loadResource(ids[1]) as Graphics.FontType);
        var ems = [LayoutTest.scalerSize(Layout.ALWAYS_ON_SIZE, s), LayoutTest.scalerSize(Layout.ALWAYS_ON_LABEL_SIZE, s)]
            as [Number, Number];
        // [time, AM or PM, heart rate, whether it is a widest form]
        var twelve = [["10:08", "AM", 172, true], ["9:52", "AM", 172, false], ["9:52", "PM", 72, false],
                      ["12:59", "AM", null, true], ["12:59", "PM", null, false], ["1:00", "PM", null, false],
                      ["1:00", "AM", 208, true], ["8:08", "AM", 72, true]] as Array<Array>;
        var twentyFour = [["08:08", "", 172, true], ["09:52", "", null, true], ["22:08", "", 108, false],
                          ["20:08", "", 72, false]] as Array<Array>;
        var plots = [Settings.PLOT_TIMELINE, Settings.PLOT_TIMELINE, Settings.PLOT_DISTRIBUTION] as Array<Number>;
        var layouts = [Layout.GAUGE, Layout.CENTRE, Layout.CENTRE] as Array<Number>;
        var problems = [] as Array<String>;
        // Where the block stands, by clock mode and on a 12-hour watch the hour's number of digits.
        var anchors = {} as Dictionary<String, String>;
        for (var mode = 0; mode < 2; mode++) {
            var is24 = mode == 1;
            var cases = is24 ? twentyFour : twelve;
            for (var k = 0; k < cases.size(); k++) {
                var first = null as String?;
                var sample = [cases[k][0], cases[k][1], cases[k][2]] as [String, String, Number?];
                var short = HeartRate.text(sample[2]).length() < 3;
                var key = (is24 ? "24" : (sample[0].length() == 4) ? "12, one-digit hour" : "12, two-digit hour")
                    + (short ? ", short rate" : ", three-digit rate");
                for (var c = 0; c < plots.size(); c++) {
                    for (var stats = 0; stats <= 1; stats++) {
                        var set = new Settings();
                        set.plot = plots[c];
                        set.layout = layouts[c];
                        set.showStats = stats == 1;
                        var face = new LowPowerFace(Settings.derive(set, true), sample, is24);
                        face.onEnterSleep();
                        face.onUpdate(dc);
                        var what = (is24 ? "24h " : "12h ") + sample[0] + " " + sample[2] + ", "
                            + (layouts[c] == Layout.GAUGE ? "gauge" : "centre") + " plot " + plots[c] + " stats " + stats;
                        var drawn = check(dc, face, sample, is24, cases[k][3] as Boolean, m, ems, what, problems);
                        if (first == null) {
                            first = drawn[0];
                        } else if (!drawn[0].equals(first)) {
                            problems.add(what + ": not the block drawn in the first layout");
                        }
                        var anchor = anchors.get(key);
                        if (anchor == null) {
                            anchors.put(key, drawn[1]);
                        } else if (!drawn[1].equals(anchor)) {
                            problems.add(what + ": the block moved: " + drawn[1] + ", not " + anchor);
                        }
                    }
                }
            }
        }
        var one = anchors.get("12, one-digit hour, three-digit rate");
        if (one == null || one.equals(anchors.get("12, two-digit hour, three-digit rate"))
            || one.equals(anchors.get("12, one-digit hour, short rate"))) {
            problems.add("12h: the block stands in the same place under one- and two-digit hours, or both heart rate classes");
        }
        Colours.setZones(null);
        Test.assertEqualMessage(problems.size(), 0, problems.toString());
        return true;
    }

    // The owner's rule (2026-12-04, #67): the block moves only when the hour's number of digits
    // changes (on a 12-hour watch at 9:59 to 10:00 and 12:59 to 1:00) or the heart rate's class
    // does (across 99 and 100; two digits and "--" are one class), and nowhere else; it does move
    // there wherever the widest form changes with it (every such hour; a class change under a
    // one-digit hour). Every minute of a day in both clock modes, through AlwaysOn.ops in the real
    // fonts' measures, the heart rate changing every minute (--, 58, 72, 99, 100, 172, 208, 254, so
    // within its class most minutes): where the figures end, which AM's or PM's column follows.
    (:test)
    static function theBlockMovesOnlyWithTheDigitsCounts(logger as Test.Logger) as Boolean {
        var dc = LineDrawnTest.measuringDc();
        if (dc == null) {
            Test.assertMessage(false, "no buffered bitmap for the fonts' measures");
            return false;
        }
        var ids = Face.alwaysOnFontIds();
        var m = Face.measureAlwaysOn(dc, WatchUi.loadResource(ids[0]) as Graphics.FontType,
            WatchUi.loadResource(ids[1]) as Graphics.FontType);
        var rates = ["--", "58", "72", "99", "100", "172", "208", "254"] as Array<String>;
        var problems = [] as Array<String>;
        var classMoves = 0;
        for (var mode = 0; mode < 2; mode++) {
            var is24 = mode == 1;
            var last = "";
            var lastTime = "";
            var lastRate = "";
            for (var minute = 0; minute <= 1440; minute++) {
                var h = (minute / 60) % 24;
                var time = TimeText.hoursAndMinutes(h, minute % 60, is24);
                var rate = rates[minute % rates.size()];
                var ops = AlwaysOn.ops(208, 208, time, is24 ? null : TimeText.meridiem(h), rate, m);
                var timeOp = ops[0];
                var at = (timeOp.x + LineLayout.textWidth(time, m.cell, m.colon)).toString();
                if (minute > 0) {
                    var moved = !at.equals(last);
                    var hourChange = time.length() != lastTime.length();
                    var classChange = (rate.length() == 3) != (lastRate.length() == 3);
                    var must = hourChange || (classChange && !is24 && time.length() == 4);
                    var what = (is24 ? "24h " : "12h ") + lastTime + " " + lastRate + " to " + time + " " + rate;
                    if (moved && !hourChange && !classChange) {
                        problems.add(what + ": moved");
                    } else if (must && !moved) {
                        problems.add(what + ": did not move");
                    }
                    if (moved && classChange && !hourChange) {
                        classMoves++;
                    }
                }
                last = at;
                lastTime = time;
                lastRate = rate;
            }
        }
        Test.assertEqualMessage(problems.size(), 0, problems.toString());
        Test.assertMessage(classMoves > 0, "the heart rate's class never moved the block");
        return true;
    }

    // The checks of one face's always-on update; returns what it drew as one text, and where its
    // figures end and AM's or PM's ink starts (-1 on a 24-hour watch).
    static function check(
        dc as Graphics.Dc, face as LowPowerFace, sample as [String, String, Number?], is24 as Boolean, widest as Boolean,
        m as AlwaysOn.Measures, ems as [Number, Number], what as String, problems as Array<String>
    ) as [String, String] {
        var masks = face.masks;
        if (masks.size() != 1) {
            problems.add(what + ": " + masks.size() + " boxes masked, not 1");
            return ["", ""];
        }
        if (face.afterMask != 0) {
            problems.add(what + ": " + face.afterMask + " drawn after the mask");
        }
        if (face.rects.size() != 0 || face.plot().lastAction != Plot.NONE) {
            problems.add(what + ": something of the plot drawn");
        }
        if (face.hearts.size() != 1) {
            problems.add(what + ": " + face.hearts.size() + " hearts");
            return ["", ""];
        }
        var want = sample[0] + (is24 ? "" : sample[1]) + HeartRate.text(sample[2]);
        var got = "";
        var out = "";
        // The union of what was drawn: every text's box (its width in its font by its
        // justification, its font's height from its top) and the heart's polygon.
        var lo = 99999;
        var hi = -99999;
        var top = 99999;
        var bottom = -99999;
        var figureBase = [] as Array<Number>;
        var inkX = [] as Array<Number>;
        var timeRight = 0;
        for (var i = 0; i < face.texts.size(); i++) {
            var t = face.texts[i];
            got += t.text;
            out += t.text + "@" + t.x + "," + t.top + " ";
            var width = dc.getTextWidthInPixels(t.text, t.font);
            var left = (t.justify == Graphics.TEXT_JUSTIFY_RIGHT) ? t.x - width
                : (t.justify == Graphics.TEXT_JUSTIFY_CENTER) ? t.x - width / 2 : t.x;
            var height = dc.getFontHeight(t.font);
            if (!inside(masks, left, t.top, width, height)) {
                problems.add(what + ": '" + t.text + "' at " + left + "," + t.top + " not masked");
            }
            if (t.colour != Colours.ALWAYS_ON) {
                problems.add(what + ": '" + t.text + "' not in the always-on grey");
            }
            var em = Layout.em(Graphics.getFontAscent(t.font));
            var label = t.text.length() > 1;
            if (em != (label ? ems[1] : ems[0])) {
                problems.add(what + ": '" + t.text + "' at " + em + " px");
            }
            if (label) {
                // Where its ink starts: past its first letter's left bearing.
                inkX.add(t.x + (t.text.equals("AM") ? m.leftA : m.leftP));
            } else if (t.justify != Graphics.TEXT_JUSTIFY_CENTER) {
                problems.add(what + ": '" + t.text + "' not centred in its cell");
            }
            var base = t.top + Graphics.getFontAscent(t.font);
            if (!label && figureBase.indexOf(base) < 0) {
                figureBase.add(base);
            }
            if (!label && base == figureBase[0] && LineLayout.isDigit(t.text.toCharArray()[0])) {
                timeRight = t.x - m.cell / 2 + m.cell;
            }
            lo = (left < lo) ? left : lo;
            hi = (left + width > hi) ? left + width : hi;
            top = (t.top < top) ? t.top : top;
            bottom = (t.top + height > bottom) ? t.top + height : bottom;
        }
        var pts = face.hearts[0];
        for (var i = 0; i < pts.size(); i++) {
            var x = pts[i][0] as Float;
            var y = pts[i][1] as Float;
            if (!inside(masks, x.toNumber(), y.toNumber(), 1, 1)) {
                problems.add(what + ": the heart's point " + x + "," + y + " not masked");
            }
            var x0 = Math.floor(x).toNumber();
            var x1 = Math.ceil(x).toNumber();
            lo = (x0 < lo) ? x0 : lo;
            hi = (x1 > hi) ? x1 : hi;
        }
        if (!got.equals(want)) {
            problems.add(what + ": drew " + got + ", not " + want);
        }
        // The mask is exactly the block, padded.
        var mask = masks[0];
        var block = [lo - MASK_PAD, top - MASK_PAD, hi - lo + 2 * MASK_PAD, bottom - top + 2 * MASK_PAD];
        if (!block.toString().equals(mask.toString())) {
            problems.add(what + ": masked " + mask.toString() + ", not the block " + block.toString());
        }
        // The widest form centred across on what is drawn; every form centred down on the time's
        // digits' top and the heart rate's baseline; AM's or PM's ink GAP_LABELS after the widest
        // last digit's ink.
        if (widest && (lo + hi - 2 * (dc.getWidth() / 2)).abs() > 1) {
            problems.add(what + ": the widest form drawn from " + lo + " to " + hi + ", not centred");
        }
        if (figureBase.size() != 2 || (figureBase[0] - m.cap + figureBase[1] - 2 * (dc.getHeight() / 2)).abs() > 1) {
            problems.add(what + ": the baselines " + figureBase.toString() + " not centred with the cap height " + m.cap);
        }
        if (inkX.size() != (is24 ? 0 : 1) || (inkX.size() == 1 && inkX[0] != timeRight - m.digitRight + m.gapLabels)) {
            problems.add(what + ": the labels' ink at " + inkX.toString() + ", the figures ending at " + timeRight);
        }
        return [out, timeRight + "/" + ((inkX.size() > 0) ? inkX[inkX.size() - 1] : -1)];
    }

}
