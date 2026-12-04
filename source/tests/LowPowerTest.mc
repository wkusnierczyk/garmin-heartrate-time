using Toybox.Graphics;
using Toybox.Math;
using Toybox.System;
using Toybox.Test;
using Toybox.Time;

import Toybox.Lang;


// The face in always-on, driven through its own onUpdate after onEnterSleep, with settings, a
// plot source and a time and heart rate of the test's own (lineSample), its texts and heart
// recorded (RecordingFace) and the boxes it masks recorded at its one masking call
// (Face.maskAt).
(:test)
class LowPowerFace extends RecordingFace {

    var masks as Array<[Number, Number, Number, Number]> = [] as Array<[Number, Number, Number, Number]>;
    private var _given as Settings;
    private var _sample as [String, String, Number?];

    function initialize(settings as Settings, sample as [String, String, Number?]) {
        RecordingFace.initialize();
        _given = settings;
        _sample = sample;
        // Five hours of made-up minutes up to now, read in one step (PlotTest's FakeSource).
        _plot = new Plot(new FakeSource(Time.now().value() / 60 - 300, 3), new Period.Clock());
    }

    function readSettings() as Settings {
        return _given;
    }

    function lineSample(is24Hour as Boolean) as [String, String, Number?] or Null {
        return _sample;
    }

    function maskAt(dc as Graphics.Dc, x as Number, y as Number, w as Number, h as Number, minute as Number) as Void {
        masks.add([x, y, w, h] as [Number, Number, Number, Number]);
    }
}


// §14.2 (#67): in always-on the face draws the time over the heart rate, AM or PM and BPM after
// them and a heart before the heart rate, all in the always-on grey and the always-on fonts,
// centred on the screen, the same block in every layout and for every plot; nothing of the
// plot; and masks exactly the block's box, padded by Face.MASK_PAD, once. So every pixel it
// lights lies under the checkerboard, and none is lit two minutes running.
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

    // On a 416 buffer, in both layouts and for both plots, with low/avg/high on and off, for the
    // mock's sample (10:08 and 172 bpm), a narrow time under a wide heart rate (9:52, 72), 24-hour
    // times and no reading (--). AM or PM is drawn on a 12-hour simulator only.
    (:test)
    static function inAlwaysOnTheBlockAloneUnderTheMask(logger as Test.Logger) as Boolean {
        var buffer = Graphics.createBufferedBitmap({ :width => 416, :height => 416 }).get();
        if (buffer == null) {
            Test.assertMessage(false, "no 416 buffer");
            return false;
        }
        var dc = (buffer as Graphics.BufferedBitmap).getDc();
        var is24 = System.getDeviceSettings().is24Hour;
        var settings = System.getDeviceSettings();
        var s = Geometry.side(settings.screenWidth, settings.screenHeight);
        var figureEm = LayoutTest.scalerSize(Layout.ALWAYS_ON_SIZE, s);
        var labelEm = LayoutTest.scalerSize(Layout.ALWAYS_ON_LABEL_SIZE, s);
        var cap = Layout.cap(figureEm);
        var samples = [["10:08", "AM", 172], ["9:52", "PM", 72], ["22:08", "PM", 108], ["09:52", "AM", null],
                       ["12:59", "PM", null]] as Array<[String, String, Number?]>;
        var plots = [Settings.PLOT_TIMELINE, Settings.PLOT_TIMELINE, Settings.PLOT_DISTRIBUTION] as Array<Number>;
        var layouts = [Layout.GAUGE, Layout.CENTRE, Layout.CENTRE] as Array<Number>;
        var problems = [] as Array<String>;
        for (var k = 0; k < samples.size(); k++) {
            var first = null as String?;
            var sample = samples[k];
            for (var c = 0; c < plots.size(); c++) {
                for (var stats = 0; stats <= 1; stats++) {
                    var set = new Settings();
                    set.plot = plots[c];
                    set.layout = layouts[c];
                    set.showStats = stats == 1;
                    var face = new LowPowerFace(Settings.derive(set, true), sample);
                    face.onEnterSleep();
                    face.onUpdate(dc);
                    var what = sample[0] + " " + sample[2] + ", " + (layouts[c] == Layout.GAUGE ? "gauge" : "centre")
                        + " plot " + plots[c] + " stats " + stats;
                    var drawn = check(dc, face, sample, is24, figureEm, labelEm, cap, what, problems);
                    if (first == null) {
                        first = drawn;
                    } else if (!drawn.equals(first)) {
                        problems.add(what + ": not the block drawn in the first layout");
                    }
                }
            }
        }
        Colours.setZones(null);
        Test.assertEqualMessage(problems.size(), 0, problems.toString());
        return true;
    }

    // The checks of one face's always-on update; returns what it drew as one text.
    static function check(
        dc as Graphics.Dc, face as LowPowerFace, sample as [String, String, Number?], is24 as Boolean, figureEm as Number,
        labelEm as Number, cap as Number, what as String, problems as Array<String>
    ) as String {
        var masks = face.masks;
        if (masks.size() != 1) {
            problems.add(what + ": " + masks.size() + " boxes masked, not 1");
            return "";
        }
        if (face.rects.size() != 0 || face.plot().lastAction != Plot.NONE) {
            problems.add(what + ": something of the plot drawn");
        }
        if (face.hearts.size() != 1) {
            problems.add(what + ": " + face.hearts.size() + " hearts");
            return "";
        }
        var rate = HeartRate.text(sample[2]);
        var meridiem = is24 ? "" : sample[1];
        var want = sample[0] + meridiem + rate + "BPM";
        var got = "";
        var out = "";
        // The union of what was drawn: every text's box (its width in its font by its
        // justification, its font's height from its top) and the heart's polygon.
        var lo = 99999;
        var hi = -99999;
        var top = 99999;
        var bottom = -99999;
        var figureBase = [] as Array<Number>;
        var labelX = [] as Array<Number>;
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
            if (em != (label ? labelEm : figureEm)) {
                problems.add(what + ": '" + t.text + "' at " + em + " px");
            }
            if (label) {
                labelX.add(t.x);
            } else if (t.justify != Graphics.TEXT_JUSTIFY_CENTER) {
                problems.add(what + ": '" + t.text + "' not centred in its cell");
            }
            var base = t.top + Graphics.getFontAscent(t.font);
            if (!label && figureBase.indexOf(base) < 0) {
                figureBase.add(base);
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
        var m = masks[0];
        var block = [lo - MASK_PAD, top - MASK_PAD, hi - lo + 2 * MASK_PAD, bottom - top + 2 * MASK_PAD];
        if (!block.toString().equals(m.toString())) {
            problems.add(what + ": masked " + m.toString() + ", not the block " + block.toString());
        }
        // Centred: across on what is drawn, down on the time's digits' top and the heart rate's
        // baseline; the two baselines, and AM/PM and BPM in one column.
        if ((lo + hi - 2 * (dc.getWidth() / 2)).abs() > 1) {
            problems.add(what + ": drawn from " + lo + " to " + hi + ", not centred");
        }
        if (figureBase.size() != 2 || (figureBase[0] - cap + figureBase[1] - 2 * (dc.getHeight() / 2)).abs() > 1) {
            problems.add(what + ": the baselines " + figureBase.toString() + " not centred with the cap height " + cap);
        }
        if (labelX.size() != (is24 ? 1 : 2) || (labelX.size() == 2 && labelX[0] != labelX[1])) {
            problems.add(what + ": AM/PM and BPM at " + labelX.toString());
        }
        return out;
    }

}
