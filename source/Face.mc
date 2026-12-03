using Toybox.Graphics;
using Toybox.System;
using Toybox.Time;
using Toybox.WatchUi;

import Toybox.Lang;


// The face: the date, the line "time, heart, heart rate" (DESIGN.md §5, §6) and the timeline
// (§8, Plot), and in always-on the time and the timeline's line, in grey under the
// checkerboard (§14.2). The arithmetic and the decisions are pure modules under
// source/utils; this class reads the watch and draws.
//
// What the later issues add, and where:
//   - the recorder (#15): a step at the top of onUpdate, before the scene is chosen, since
//     it runs in every case, the display off included; it replaces the plot's source
//     (Plot, PlotSource), which reads the system's history for now;
//   - the distribution (#17) and low / avg / high: beside the timeline, where onUpdate asks
//     the plot to draw, from the same plot data;
//   - the settings menu (#18): its properties join Settings.read, and settingsChanged()
//     below is what it calls after a change made on the watch.
//
// Named Face, not View: a class that extends an application class named View overflows
// the stack in its initialiser (SDK 9.3.0), and the development build's DevView extends
// this one.
class Face extends WatchUi.WatchFace {

    // resources/drawables/checker.png, both sides even, so every tile keeps the phase.
    private const CHECKER_W = 258;
    private const CHECKER_H = 130;
    // What the always-on mask covers beyond the box of what was drawn.
    private const MASK_PAD = 2;

    // Set by settingsChanged(): the settings are read again at the next update, not at
    // every one.
    private static var _stale as Boolean = true;

    // Set between onEnterSleep and onExitSleep. It is one of two signals: Scene.choose
    // reads it together with the display mode, since on the epix Pro (Gen 2) the callbacks
    // lag behind the display.
    private var _asleep as Boolean = false;
    private var _checker as Graphics.BitmapType?;

    // A 64-colour MIP screen: told from AMOLED by the call it lacks (§10.3).
    private var _mip as Boolean;
    // The derived settings (Settings.derive): what is drawn.
    private var _settings as Settings;
    private var _frame as Layout.Frame?;

    // The fonts, and what was measured in them, both from the first update on and again
    // after a change of the settings. The date has the labels' font at the design's size
    // whatever the line's (#43).
    private var _timeFont as Graphics.FontType?;
    private var _figureFont as Graphics.FontType?;
    private var _labelFont as Graphics.FontType?;
    private var _dateFont as Graphics.FontType?;
    // The plot's axis: its end labels, the scale's values and the empty-history text.
    private var _axisFont as Graphics.FontType?;
    private var _widths as LineLayout.Widths?;

    // The timeline: its input, the buffer it is drawn into, and when each is brought up to date.
    private var _plot as Plot = new Plot(new HistorySource(), new GregorianClock());
    // The hour the wearer's heart-rate zones were last read in (§9.2): at start, after a change
    // of the settings, and once an hour.
    private var _zonesHour as Number = -1;

    private var _heartRate as HeartRateSource;
    // The heart's outline, kept while its centre does not move.
    private var _heart as Array<Graphics.Point2D>?;
    private var _heartX as Number = -1;
    private var _heartBase as Number = -1;
    // The date's text, made again when the absolute minute changes.
    private var _date as DateText.Cache = new DateText.Cache();

    function initialize() {
        WatchFace.initialize();
        _mip = !(System has :getDisplayMode);
        _settings = new Settings();
        _heartRate = new HeartRateSource();
    }

    // The settings changed, on the phone or on the watch: read at the next update.
    static function settingsChanged() as Void {
        _stale = true;
    }

    // The frame last drawn in, for the development build's label; null before the first update.
    function frame() as Layout.Frame? {
        return _frame;
    }

    // Whether the date and the line's labels share one loaded font, as they do whenever the
    // line has the store's labels: one Labels instance, never two (FaceTest).
    function sharesLabels() as Boolean {
        return _dateFont != null && _dateFont == _labelFont;
    }

    // The line's measures and the settings drawn, for the development build's line-size
    // trial (#43); null before the first update.
    function lineWidths() as LineLayout.Widths? {
        return _widths;
    }

    function drawnSettings() as Settings {
        return _settings;
    }

    // The timeline, for the development build's measurements (#16).
    function plot() as Plot {
        return _plot;
    }

    // The line's fonts, the time's, the figures' and the labels', and the time's size as a
    // fraction of s: the design's here. The development build's DevView answers with the
    // line-size trial's (#43).
    function lineFonts() as [ResourceId, ResourceId, ResourceId] {
        return [Rez.Fonts.Time, Rez.Fonts.Figures, Rez.Fonts.Labels];
    }

    function lineSize() as Float {
        return Layout.TIME_SIZE;
    }

    // The digits' cap height of the line's time font, from its ascent: Barlow's ascent is its
    // size, and Layout.CAP of it.
    function lineCap(ascent as Number) as Number {
        return Layout.cap(ascent);
    }

    // Whether the line shows AM/PM (on a 12-hour watch) and BPM: always, here. The development
    // build's line trial can hide either (#43).
    function showsMeridiem() as Boolean {
        return true;
    }

    function showsBpm() as Boolean {
        return true;
    }

    // What the line shows in place of the clock and the heart rate, [time, AM or PM, heart
    // rate], or null for the real ones: null here. The development build's line trial answers
    // with the widest line the watch can draw (#43).
    function lineSample(is24Hour as Boolean) as [String, String, Number] or Null {
        return null;
    }

    // Told the line's fonts each time they are loaded, after they are measured: nothing to do
    // here. The development build measures its sample's glyphs (#43).
    function fontsLoaded(dc as Graphics.Dc, timeFont as Graphics.FontType, figureFont as Graphics.FontType,
        labelFont as Graphics.FontType) as Void {
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();

        // getDisplayMode is on the AMOLED products only: guarded, whatever minApiLevel says.
        var mode = (System has :getDisplayMode) ? System.getDisplayMode() : null;
        var scene = Scene.choose(mode, _asleep);
        if (scene == Scene.OFF) {
            return;
        }

        var frame = prepare(dc);
        var widths = _widths;
        var timeFont = _timeFont;
        var figureFont = _figureFont;
        var labelFont = _labelFont;
        var dateFont = _dateFont;
        if (widths == null || timeFont == null || figureFont == null || labelFont == null || dateFont == null) {
            return;
        }

        var clock = System.getClockTime();
        var is24Hour = System.getDeviceSettings().is24Hour;
        var time = TimeText.hoursAndMinutes(clock.hour, clock.min, is24Hour);
        var meridiem = (is24Hour || !showsMeridiem()) ? null : TimeText.meridiem(clock.hour);
        var sample = lineSample(is24Hour);
        if (sample != null) {
            time = sample[0];
            meridiem = (meridiem != null) ? sample[1] : null;
        }
        // The absolute UTC minute, and the local time's offset from UTC in minutes: the time
        // zone's with daylight saving time, as ClockTime gives it [assumed].
        var now = Time.now().value() / 60;
        var offset = clock.timeZoneOffset / 60;
        var timeline = (_settings.plot == Settings.PLOT_TIMELINE);
        if (_zonesHour != now / 60) {
            _zonesHour = now / 60;
            Colours.setZones(ZoneSource.read());
        }
        // The plot's input first, in every scene: a read takes the update's budget (§16.4).
        var heavy = timeline ? _plot.update(_settings, now, offset) : false;

        if (scene == Scene.LOW_POWER) {
            // The absolute minute, so that the checkerboard swaps at every minute's end, a
            // change of the clock's hour included.
            drawLowPower(dc, frame, widths, timeFont, labelFont, time, meridiem, now, offset, timeline, heavy);
            return;
        }

        var axisFont = _axisFont;
        if (timeline && axisFont != null) {
            // On MIP with the wrist down the plot is drawn straight to the screen (§16.8).
            _plot.draw(dc, frame, _settings, _mip, axisFont, now, offset, is24Hour, heavy, _mip && _asleep);
        }
        if (_settings.showDate) {
            drawDate(dc, frame, dateFont);
        }
        drawLine(dc, frame, widths, timeFont, figureFont, labelFont, time, meridiem,
            (sample != null) ? sample[2] : _heartRate.read());
    }

    // The settings, the frame and the fonts, each made when it is first needed and again
    // only when what it follows has changed.
    private function prepare(dc as Graphics.Dc) as Layout.Frame {
        var frame = _frame;
        if (_stale || frame == null || frame.width != dc.getWidth() || frame.height != dc.getHeight()) {
            _stale = false;
            _settings = Settings.derive(Settings.read(), Edition.isPremium());
            frame = Layout.frameFor(dc.getWidth(), dc.getHeight(), _settings.layout, _settings.showStats, lineSize());
            _frame = frame;
            _heart = null;
            _widths = null;
            _zonesHour = -1;
        }
        if (_axisFont == null) {
            _axisFont = WatchUi.loadResource(Rez.Fonts.Axis) as Graphics.FontType;
        }
        if (_widths == null) {
            var ids = lineFonts();
            // Dropped first, so that the old fonts and the new are never loaded together.
            _timeFont = null;
            _figureFont = null;
            _labelFont = null;
            _dateFont = null;
            var timeFont = WatchUi.loadResource(ids[0]) as Graphics.FontType;
            var figureFont = WatchUi.loadResource(ids[1]) as Graphics.FontType;
            var labelFont = WatchUi.loadResource(ids[2]) as Graphics.FontType;
            // The date has the store's Labels: the labels' own instance when the line has
            // them too, so that Labels is loaded once.
            _dateFont = (ids[2] == Rez.Fonts.Labels) ? labelFont
                : WatchUi.loadResource(Rez.Fonts.Labels) as Graphics.FontType;
            _timeFont = timeFont;
            _figureFont = figureFont;
            _labelFont = labelFont;
            _widths = measure(dc, frame.timeSize, lineCap(Graphics.getFontAscent(timeFont)), timeFont, figureFont, labelFont);
            fontsLoaded(dc, timeFont, figureFont, labelFont);
        }
        return frame;
    }

    // What the line's layout needs of its fonts, for a time of timeSize pixels whose digits
    // are cap high (lineCap: read from the time font's ascent), which the heart follows.
    static function measure(
        dc as Graphics.Dc, timeSize as Number, cap as Number,
        timeFont as Graphics.FontType, figureFont as Graphics.FontType, labelFont as Graphics.FontType
    ) as LineLayout.Widths {
        var w = LineLayout.widths(timeSize, cap);
        w.timeCell = widestDigit(dc, timeFont);
        w.timeColon = dc.getTextWidthInPixels(":", timeFont);
        w.figureCell = widestDigit(dc, figureFont);
        w.figureDash = dc.getTextWidthInPixels("-", figureFont);
        // The wider of the two: in Barlow Semi Condensed at 34 px AM is a pixel wider.
        var am = dc.getTextWidthInPixels("AM", labelFont);
        var pm = dc.getTextWidthInPixels("PM", labelFont);
        w.meridiem = (am > pm) ? am : pm;
        w.bpm = dc.getTextWidthInPixels("BPM", labelFont);
        return w;
    }

    // A digit's cell: the widest of the ten digits in the font (§6.3).
    static function widestDigit(dc as Graphics.Dc, font as Graphics.FontType) as Number {
        var widest = 0;
        for (var d = 0; d < 10; d++) {
            var w = dc.getTextWidthInPixels(d.format("%d"), font);
            if (w > widest) {
                widest = w;
            }
        }
        return widest;
    }

    // "WED 2 DEC" above the line, centred, dim (§6.5).
    private function drawDate(dc as Graphics.Dc, frame as Layout.Frame, font as Graphics.FontType) as Void {
        var date = _date.text(Time.now());
        dc.setColor(Colours.dim(_mip), Graphics.COLOR_TRANSPARENT);
        dc.drawText(frame.cx, Layout.top(frame.dateBase, Graphics.getFontAscent(font)), font, date,
            Graphics.TEXT_JUSTIFY_CENTER);
    }

    // The line, awake (§6): [AM|PM] time, the heart in the colour of the heart rate, the
    // heart rate, BPM. meridiem is null on a 24-hour watch, or when it is hidden. No seconds:
    // the owner removed them (#43).
    private function drawLine(
        dc as Graphics.Dc, frame as Layout.Frame, widths as LineLayout.Widths,
        timeFont as Graphics.FontType, figureFont as Graphics.FontType, labelFont as Graphics.FontType,
        time as String, meridiem as String?, bpm as Number?
    ) as Void {
        var rate = HeartRate.text(bpm);
        var showBpm = showsBpm();
        var plan = LineLayout.awake(frame.cx, time, meridiem != null, rate, showBpm, widths);
        var base = frame.lineBase;
        var top = Layout.top(base, Graphics.getFontAscent(timeFont));
        var figureTop = Layout.top(base, Graphics.getFontAscent(figureFont));
        var labelTop = Layout.top(base, Graphics.getFontAscent(labelFont));
        var dim = Colours.dim(_mip);

        if (meridiem != null) {
            dc.setColor(dim, Graphics.COLOR_TRANSPARENT);
            dc.drawText(plan.meridiemX, labelTop, labelFont, meridiem, Graphics.TEXT_JUSTIFY_LEFT);
        }
        drawCells(dc, time, plan.timeX, top, timeFont, widths.timeCell, widths.timeColon, Colours.WHITE);

        // The heart stands on the baseline, as tall as the digits (#43).
        var heart = _heart;
        if (heart == null || plan.heartX != _heartX || base != _heartBase) {
            var hs = widths.heartUnit;
            heart = Heart.outline(plan.heartX.toFloat(), base - Heart.rise(hs), hs);
            _heart = heart;
            _heartX = plan.heartX;
            _heartBase = base;
        }
        dc.setColor(Colours.heartRate(bpm, _settings.colours, _mip), Graphics.COLOR_TRANSPARENT);
        if (dc has :setAntiAlias) {
            dc.setAntiAlias(true);
        }
        dc.fillPolygon(heart);
        if (dc has :setAntiAlias) {
            dc.setAntiAlias(false);
        }

        drawCells(dc, rate, plan.rateX, figureTop, figureFont, widths.figureCell, widths.figureDash,
            (bpm != null) ? Colours.WHITE : Colours.noRate(_mip));
        if (showBpm) {
            dc.setColor(dim, Graphics.COLOR_TRANSPARENT);
            dc.drawText(plan.bpmX, labelTop, labelFont, "BPM", Graphics.TEXT_JUSTIFY_LEFT);
        }
    }

    // A text in cells, one character at a time, each centred where LineLayout puts it: never
    // as one string, so that a digit keeps its place whatever the others are (§6.3).
    private function drawCells(
        dc as Graphics.Dc, text as String, x as Number, top as Number, font as Graphics.FontType,
        cell as Number, other as Number, colour as Number
    ) as Void {
        var chars = text.toCharArray();
        var centres = LineLayout.centres(text, x, cell, other);
        dc.setColor(colour, Graphics.COLOR_TRANSPARENT);
        for (var i = 0; i < chars.size(); i++) {
            dc.drawText(centres[i], top, font, chars[i].toString(), Graphics.TEXT_JUSTIFY_CENTER);
        }
    }

    // The always-on scene (§14.2), safe for an AMOLED screen: the time alone, filled in grey
    // at its usual size and baseline, AM or PM after it at half size, the timeline as a grey
    // line over a dim baseline or base arc, and over it all the checkerboard that swaps its
    // black and clear pixels every minute. Half the drawn pixels are lit, far below the
    // burn-in protector's 10 % of the screen, and none is lit two minutes running, where the
    // protector allows three. No date, no heart, no heart rate, nothing of the plot but its
    // line. The mask covers the whole screen in the gauge layout, and in the centre layout
    // the time's box and the plot's rectangle, each padded by MASK_PAD.
    private function drawLowPower(
        dc as Graphics.Dc, frame as Layout.Frame, widths as LineLayout.Widths,
        timeFont as Graphics.FontType, labelFont as Graphics.FontType,
        time as String, meridiem as String?, minute as Number, offset as Number, timeline as Boolean,
        heavy as Boolean
    ) as Void {
        if (timeline) {
            _plot.drawLowPower(dc, frame, _settings, minute, offset, heavy);
        }
        var plan = LineLayout.lowPower(frame.cx, time, meridiem != null, widths);
        var top = Layout.top(frame.lineBase, Graphics.getFontAscent(timeFont));
        drawCells(dc, time, plan.timeX, top, timeFont, widths.timeCell, widths.timeColon, Colours.ALWAYS_ON);
        if (meridiem != null) {
            dc.drawText(plan.meridiemX, Layout.top(frame.lineBase, Graphics.getFontAscent(labelFont)),
                labelFont, meridiem, Graphics.TEXT_JUSTIFY_LEFT);
        }
        var box = Timeline.lowPowerBox(frame, MASK_PAD);
        if (timeline && frame.gauge) {
            mask(dc, box[0], box[1], box[2], box[3], minute);
            return;
        }
        mask(dc, plan.left - MASK_PAD, top - MASK_PAD,
            plan.width + 2 * MASK_PAD, dc.getFontHeight(timeFont) + 2 * MASK_PAD, minute);
        if (timeline) {
            mask(dc, box[0], box[1], box[2], box[3], minute);
        }
    }

    // Blacks out every other pixel of a box, as a checkerboard fixed to the screen: a pixel
    // stays lit only where x + y + minute is even, and the other half the next minute.
    private function mask(dc as Graphics.Dc, x as Number, y as Number, w as Number, h as Number, minute as Number) as Void {
        var checker = _checker;
        if (checker == null) {
            checker = WatchUi.loadResource(Rez.Drawables.Checker) as Graphics.BitmapType;
            _checker = checker;
        }
        var ox = Scene.checkerOrigin(x, y, minute);
        dc.setClip(x, y, w, h);
        for (var ty = y; ty < y + h; ty += CHECKER_H) {
            for (var tx = ox; tx < x + w; tx += CHECKER_W) {
                dc.drawBitmap(tx, ty, checker);
            }
        }
        dc.clearClip();
    }

    // The callbacks only keep the flag and ask for a redraw: onUpdate decides the scene.
    function onEnterSleep() as Void {
        _asleep = true;
        WatchUi.requestUpdate();
    }

    function onExitSleep() as Void {
        _asleep = false;
        WatchUi.requestUpdate();
    }

}
