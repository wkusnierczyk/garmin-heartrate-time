using Toybox.Graphics;
using Toybox.Test;
using Toybox.WatchUi;

import Toybox.Lang;


// Plot (#16) stepped through minutes as Face steps it, with a made-up source: when the source
// is read, when the plot data is worked out, when the buffer is drawn, and that a read never
// starves the drawing, on AMOLED and on MIP, awake and with the wrist down. In always-on the
// plot is not drawn (§14.2, #67), but its input is read all the same.
(:test)
class PlotTest {

    static const NOW = 29936802;   // Wed 2 Dec 2026, 10:42 UTC

    static function settings(period as Number) as Settings {
        var s = new Settings();
        s.period = period;
        return s;
    }

    static function dc() as Graphics.Dc? {
        var b = Graphics.createBufferedBitmap({ :width => 120, :height => 120 }).get();
        return (b == null) ? null : (b as Graphics.BufferedBitmap).getDc();
    }

    // One update: the step, then the drawing, as Face.onUpdate does: none in always-on.
    static function tick(plot as Plot, dc as Graphics.Dc, frame as Layout.Frame, s as Settings, now as Number,
                         mip as Boolean, asleep as Boolean) as Void {
        var font = WatchUi.loadResource(Rez.Fonts.Axis) as Graphics.FontType;
        var heavy = plot.update(s, now, 0);
        if (!asleep || mip) {
            plot.draw(dc, frame, s, mip, font, now, 0, false, heavy, mip && asleep);
        }
    }

    // The hour, a minute at a time, with a source that reads a few samples a minute: in every
    // combination, every minute's update ends with the plot data of that minute's window and,
    // but in always-on, with the plot drawn from it.
    (:test)
    static function theHourIsDrawnEveryMinute(logger as Test.Logger) as Boolean {
        var d = dc();
        if (d == null) {
            return false;
        }
        var frame = Layout.frame(120, 120, Layout.CENTRE, false);
        var s = settings(Period.HOUR);
        for (var c = 0; c < 4; c++) {
            var mip = (c % 2 == 1);
            var asleep = (c >= 2);
            var source = new FakeSource(NOW - 300, 3);
            var plot = new Plot(source, new Period.Clock());
            for (var now = NOW; now < NOW + 10; now++) {
                tick(plot, d, frame, s, now, mip, asleep);
                var data = plot.data();
                if (data == null || data.window.start != now - 59) {
                    Test.assertMessage(false, "minute " + (now - NOW) + ", mip " + mip + ", asleep " + asleep + ": the data is not this minute's");
                    return false;
                }
                var want = (asleep && !mip) ? Plot.NONE : (asleep || plot.bufferBytes < 0) ? Plot.DIRECT : Plot.REDRAW;
                if (plot.lastAction != want) {
                    Test.assertMessage(false, "minute " + (now - NOW) + ", mip " + mip + ", asleep " + asleep + ": " + plot.lastAction);
                    return false;
                }
            }
        }
        return true;
    }

    // A step that walks more than SHARE samples takes its update: the buffer as it was. The plot
    // data is worked out at the next, over more than BIG_BUILD minutes, so the redraw waits one
    // more. Then the buffer is only copied.
    (:test)
    static function aLongReadTakesItsUpdate(logger as Test.Logger) as Boolean {
        var d = dc();
        if (d == null) {
            return false;
        }
        var frame = Layout.frame(120, 120, Layout.GAUGE, false);
        var s = settings(Period.LAST_24H);
        var source = new FakeSource(NOW - 300, 200);
        var plot = new Plot(source, new Period.Clock());
        tick(plot, d, frame, s, NOW, false, false);
        Test.assertEqualMessage(plot.lastAction, Plot.READ, "the read's update");
        Test.assertMessage(plot.data() == null, "nothing worked out in it");
        tick(plot, d, frame, s, NOW, false, false);
        Test.assertMessage(plot.data() != null, "the next update works the data out");
        Test.assertEqualMessage(plot.lastAction, Plot.READ, "over 300 minutes, so the redraw waits");
        tick(plot, d, frame, s, NOW, false, false);
        Test.assertEqualMessage(plot.lastAction, Plot.REDRAW, "the next update draws");
        tick(plot, d, frame, s, NOW, false, false);
        Test.assertEqualMessage(plot.lastAction, Plot.COPY, "then copies");
        Test.assertEqualMessage(source.calls, 4, "the source is stepped at every update");
        Test.assertEqualMessage(source.due, 1, "but read only once in the minute");
        return true;
    }

    // A change of the settings draws the buffer again (#48): showing or hiding low / avg / high,
    // colouring it, and any other setting, since what Face derives after a change is a new
    // Settings (Plot.staleFor); while they stay as they were, the buffer is only copied.
    (:test)
    static function aChangeOfTheSettingsRedrawsTheBuffer(logger as Test.Logger) as Boolean {
        var d = dc();
        if (d == null) {
            return false;
        }
        var stored = new Settings();
        var s = Settings.derive(stored, true);
        var frame = Layout.frame(120, 120, s.layout, s.showStats);
        var plot = new Plot(new FakeSource(NOW - 100, 3), new Period.Clock());
        tick(plot, d, frame, s, NOW, false, false);
        Test.assertEqualMessage(plot.lastAction, Plot.REDRAW, "the first drawing");
        tick(plot, d, frame, s, NOW, false, false);
        Test.assertEqualMessage(plot.lastAction, Plot.COPY, "the same settings: copied");
        var changes = ["showStats", "statColours", "theme", "colours"] as Array<String>;
        for (var i = 0; i < changes.size(); i++) {
            var name = changes[i];
            if (name.equals("showStats")) {
                stored.showStats = !stored.showStats;
            } else if (name.equals("statColours")) {
                stored.statColours = !stored.statColours;
            } else if (name.equals("theme")) {
                stored.theme = 1 - stored.theme;
            } else {
                stored.colours = Colours.ICE;
            }
            s = Settings.derive(stored, true);
            tick(plot, d, frame, s, NOW, false, false);
            Test.assertEqualMessage(plot.lastAction, Plot.REDRAW, name + " changed: drawn again");
            tick(plot, d, frame, s, NOW, false, false);
            Test.assertEqualMessage(plot.lastAction, Plot.COPY, "then copied");
        }
        return true;
    }

    // A read that fails keeps the last good data, is not tried again before the next due minute,
    // and the buffer is drawn again from what is kept when the window moves.
    (:test)
    static function aFailedReadKeepsTheData(logger as Test.Logger) as Boolean {
        var d = dc();
        if (d == null) {
            return false;
        }
        var frame = Layout.frame(120, 120, Layout.CENTRE, false);
        var s = settings(Period.LAST_24H);
        var source = new FakeSource(NOW - 300, 3);
        var plot = new Plot(source, new Period.Clock());
        var now = NOW - 11;                     // 10:31: the first read
        tick(plot, d, frame, s, now, false, false);
        var good = plot.data();
        Test.assertMessage(good != null && !good.isEmpty(), "a first good read");
        source.status = PlotSource.FAILED;
        tick(plot, d, frame, s, now + 4, false, false);
        Test.assertMessage(plot.data() == good, "10:35: the read fails, the data stands");
        tick(plot, d, frame, s, now + 5, false, false);
        tick(plot, d, frame, s, now + 6, false, false);
        Test.assertEqualMessage(source.due, 2, "not tried again before 10:40");
        Test.assertMessage(plot.data() == good, "and the data still stands");
        tick(plot, d, frame, s, now + 9, false, false);
        Test.assertEqualMessage(source.due, 3, "10:40");
        tick(plot, d, frame, s, now + 14, false, false);
        Test.assertEqualMessage(plot.lastAction, Plot.READ, "10:45 closed the 10:30 bucket: worked out over 300 minutes");
        tick(plot, d, frame, s, now + 14, false, false);
        Test.assertEqualMessage(plot.lastAction, Plot.REDRAW, "and drawn again at the next update");
        var kept = plot.data();
        Test.assertMessage(kept != null && kept != good && kept.window.start == Period.window(Period.LAST_24H, now + 14, 0, 0).start,
            "from what was held, in the window that moved");
        return true;
    }

    // The face's own hand-off (#16, #75): Plot gives TimelineDraw the bottom line's font, the
    // interval names the settings choose and the face to draw through, so the gauge drawn by
    // Plot.draw records the bottom line's texts in the BottomLine font, white, the short name's
    // number and unit apart or the long name whole, then the bounds, and its heart, awake through
    // the buffer and drawn directly.
    (:test)
    static function theGaugeDrawsItsBottomLineThroughTheFace(logger as Test.Logger) as Boolean {
        var d = dc();
        if (d == null) {
            return false;
        }
        // 280 px, the smallest frame that draws the long names (BottomLine.LONG_MIN, #42).
        var frame = Layout.frame(280, 280, Layout.GAUGE, false);
        var bottom = WatchUi.loadResource(Rez.Fonts.BottomLine) as Graphics.FontType;
        var axis = WatchUi.loadResource(Rez.Fonts.Axis) as Graphics.FontType;
        for (var k = 0; k < 4; k++) {
            var direct = k % 2;
            var s = settings(Period.LAST_24H);
            s.intervalNames = (k < 2) ? Settings.NAMES_SHORT : Settings.NAMES_LONG;
            var face = new RecordingFace();
            var plot = new Plot(new FakeSource(NOW - 100, 3), new Period.Clock());
            plot.bottomFont = bottom;
            plot.setSink(face);
            var heavy = plot.update(s, NOW, 0);
            plot.draw(d, frame, s, false, axis, NOW, 0, false, heavy, direct == 1);
            var drawn = "";
            var count = 0;
            for (var i = 0; i < face.texts.size(); i++) {
                if (face.texts[i].font == bottom) {
                    drawn += "|" + face.texts[i].text;
                    count++;
                    Test.assertEqualMessage(face.texts[i].colour, Colours.WHITE, "'" + face.texts[i].text + "' white");
                }
            }
            var data = plot.data();
            var sc = (data != null) ? Timeline.scale(data.lowest, data.highest, false) : [0, 0];
            var want = ((k < 2) ? "|24|h|" : "|24 hours|") + sc[0] + "–" + sc[1];
            Test.assertMessage(drawn.equals(want), "the bottom line drew " + drawn + ", not " + want
                + ((direct == 1) ? ", drawn directly" : ", into the buffer"));
            Test.assertEqualMessage(face.hearts.size(), 1, "and its heart");
        }
        return true;
    }

}


// A source whose minutes are made up from `first` on, one a minute, that walks `walk` samples
// at each due step and reports `status`.
(:test)
class FakeSource extends PlotSource {

    var status as Number = DONE;
    var calls as Number = 0;
    var due as Number = 0;
    private var _first as Number;
    private var _walk as Number;
    private var _ready as Boolean = false;

    function initialize(first as Number, walk as Number) {
        PlotSource.initialize();
        _first = first;
        _walk = walk;
    }

    function step(now as Number, isDue as Boolean, window as Period.Window) as Number {
        calls++;
        walked = 0;
        built = 0;
        if (!isDue) {
            return IDLE;
        }
        due++;
        walked = _walk;
        if (status == DONE) {
            _ready = true;
        }
        return status;
    }

    function plotData(window as Period.Window) as PlotData? {
        if (!_ready) {
            return null;
        }
        var values = new [window.now - _first + 1]b;
        for (var i = 0; i < values.size(); i++) {
            values[i] = 60 + (_first + i) % 50;
        }
        var b = new PlotBuilder(window);
        built = b.addBytes(values, _first);
        return b.finish();
    }

}
