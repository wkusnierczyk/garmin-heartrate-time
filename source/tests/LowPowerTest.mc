using Toybox.Graphics;
using Toybox.Test;
using Toybox.Time;

import Toybox.Lang;


// The face in always-on, driven through its own onUpdate after onEnterSleep, with settings and a
// plot source of the test's own, its texts and rectangles recorded (RecordingFace) and the boxes
// it masks recorded at its one masking call (Face.maskAt).
(:test)
class LowPowerFace extends RecordingFace {

    var masks as Array<[Number, Number, Number, Number]> = [] as Array<[Number, Number, Number, Number]>;
    private var _given as Settings;

    function initialize(settings as Settings) {
        RecordingFace.initialize();
        _given = settings;
        // Five hours of made-up minutes up to now, read in one step (PlotTest's FakeSource).
        _plot = new Plot(new FakeSource(Time.now().value() / 60 - 300, 3), new Period.Clock());
    }

    function readSettings() as Settings {
        return _given;
    }

    function maskAt(dc as Graphics.Dc, x as Number, y as Number, w as Number, h as Number, minute as Number) as Void {
        masks.add([x, y, w, h] as [Number, Number, Number, Number]);
    }
}


(:test)
class LowPowerTest {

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

    // §14.2: in always-on, every text and every rectangle the face draws, the time, AM or PM and
    // the distribution's outline, lies wholly inside a box the face masks, so that no pixel of it
    // is lit two minutes running. On a 416 buffer, in both layouts, with low/avg/high on and off,
    // for the timeline and the distribution. (The timeline's line is drawn on the Dc itself, not
    // recorded: TimelineTest checks it against the same box.)
    (:test)
    static function inAlwaysOnEverythingDrawnIsMasked(logger as Test.Logger) as Boolean {
        var buffer = Graphics.createBufferedBitmap({ :width => 416, :height => 416 }).get();
        if (buffer == null) {
            Test.assertMessage(false, "no 416 buffer");
            return false;
        }
        var dc = (buffer as Graphics.BufferedBitmap).getDc();
        var problems = [] as Array<String>;
        var plots = [Settings.PLOT_TIMELINE, Settings.PLOT_TIMELINE, Settings.PLOT_DISTRIBUTION] as Array<Number>;
        var layouts = [Layout.GAUGE, Layout.CENTRE, Layout.CENTRE] as Array<Number>;
        for (var c = 0; c < plots.size(); c++) {
            for (var stats = 0; stats <= 1; stats++) {
                var s = new Settings();
                s.plot = plots[c];
                s.layout = layouts[c];
                s.showStats = stats == 1;
                var face = new LowPowerFace(Settings.derive(s, true));
                face.onEnterSleep();
                face.onUpdate(dc);
                var what = (layouts[c] == Layout.GAUGE ? "gauge" : "centre") + " plot " + plots[c] + " stats " + stats;
                var masks = face.masks;
                var expected = (layouts[c] == Layout.GAUGE) ? 1 : 2;
                if (masks.size() != expected) {
                    problems.add(what + ": " + masks.size() + " boxes masked, not " + expected);
                }
                if (face.texts.size() == 0) {
                    problems.add(what + ": no time drawn");
                }
                for (var i = 0; i < face.texts.size(); i++) {
                    var t = face.texts[i];
                    var width = dc.getTextWidthInPixels(t.text, t.font);
                    var left = (t.justify == Graphics.TEXT_JUSTIFY_RIGHT) ? t.x - width
                        : (t.justify == Graphics.TEXT_JUSTIFY_CENTER) ? t.x - width / 2 : t.x;
                    if (!inside(masks, left, t.top, width, dc.getFontHeight(t.font))) {
                        problems.add(what + ": '" + t.text + "' at " + left + "," + t.top + " not masked");
                    }
                }
                for (var i = 0; i < face.rects.size(); i++) {
                    var r = face.rects[i];
                    if (!inside(masks, r.x, r.y, r.w, r.h)) {
                        problems.add(what + ": a rectangle at " + r.x + "," + r.y + " " + r.w + "x" + r.h + " not masked");
                    }
                }
                if (plots[c] == Settings.PLOT_DISTRIBUTION && face.rects.size() < 2) {
                    problems.add(what + ": no outline drawn");
                }
            }
        }
        Colours.setZones(null);
        Test.assertEqualMessage(problems.size(), 0, problems.toString());
        return true;
    }

}
