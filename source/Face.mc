using Toybox.Graphics;
using Toybox.Math;
using Toybox.System;
using Toybox.Time;
using Toybox.Time.Gregorian;
using Toybox.WatchUi;

import Toybox.Lang;


// The face: so far the date and the line "time, heart, heart rate" (DESIGN.md §5, §6), and
// in always-on the time alone, in grey under the checkerboard (§14.2). The arithmetic and
// the decisions are pure modules under source/utils; this class reads the watch and draws.
//
// What the later issues add, and where:
//   - the recorder (#15): a step at the top of onUpdate, before the scene is chosen, since
//     it runs in every case, the display off included;
//   - the plot (#16 the timeline and the gauge, #17 the distribution) and low / avg / high:
//     in drawWoken, into the frame's plot rectangle or gauge, which are computed already;
//   - the always-on plot (#19): in drawLowPower, before mask(), which takes any box;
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

    // The fonts, and what was measured in them, both from the first update on.
    private var _timeFont as Graphics.FontType?;
    private var _figureFont as Graphics.FontType?;
    private var _labelFont as Graphics.FontType?;
    private var _widths as LineLayout.Widths?;

    private var _heartRate as HeartRateSource;
    // The heart's outline, kept while its centre does not move.
    private var _heart as Array<Graphics.Point2D>?;
    private var _heartX as Number = -1;
    private var _heartY as Number = -1;
    // The date's text, and the minute of the day it was made in.
    private var _date as String = "";
    private var _dateMinute as Number = -1;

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
        if (widths == null || timeFont == null || figureFont == null || labelFont == null) {
            return;
        }

        var clock = System.getClockTime();
        var is24Hour = System.getDeviceSettings().is24Hour;
        var time = TimeText.hoursAndMinutes(clock.hour, clock.min, is24Hour);
        var meridiem = is24Hour ? null : TimeText.meridiem(clock.hour);

        if (scene == Scene.LOW_POWER) {
            // The absolute minute, so that the checkerboard swaps at every minute's end, a
            // change of the clock's hour included.
            drawLowPower(dc, frame, widths, timeFont, labelFont, time, meridiem, Time.now().value() / 60);
            return;
        }

        if (_settings.showDate) {
            drawDate(dc, frame, labelFont, clock.hour * 60 + clock.min);
        }
        var seconds = Scene.secondsDrawn(scene, _asleep, _settings.showSeconds)
            ? TimeText.seconds(clock.sec) : null;
        drawLine(dc, frame, widths, timeFont, figureFont, labelFont, time, meridiem, seconds, _heartRate.read());
    }

    // The settings, the frame and the fonts, each made when it is first needed and again
    // only when what it follows has changed.
    private function prepare(dc as Graphics.Dc) as Layout.Frame {
        var frame = _frame;
        if (_stale || frame == null || frame.width != dc.getWidth() || frame.height != dc.getHeight()) {
            _stale = false;
            _settings = Settings.derive(Settings.read(), Edition.isPremium());
            frame = Layout.frame(dc.getWidth(), dc.getHeight(), _settings.layout, _settings.showStats);
            _frame = frame;
            _heart = null;
        }
        if (_widths == null) {
            var timeFont = WatchUi.loadResource(Rez.Fonts.Time) as Graphics.FontType;
            var figureFont = WatchUi.loadResource(Rez.Fonts.Figures) as Graphics.FontType;
            var labelFont = WatchUi.loadResource(Rez.Fonts.Labels) as Graphics.FontType;
            var w = LineLayout.widths(frame.s, frame.timeSize);
            w.timeCell = widestDigit(dc, timeFont);
            w.timeColon = dc.getTextWidthInPixels(":", timeFont);
            w.figureCell = widestDigit(dc, figureFont);
            w.figureColon = dc.getTextWidthInPixels(":", figureFont);
            w.figureDash = dc.getTextWidthInPixels("-", figureFont);
            w.meridiem = dc.getTextWidthInPixels("PM", labelFont);
            w.bpm = dc.getTextWidthInPixels("BPM", labelFont);
            _timeFont = timeFont;
            _figureFont = figureFont;
            _labelFont = labelFont;
            _widths = w;
        }
        return frame;
    }

    // A digit's cell: the widest of the ten digits in the font (§6.3).
    private function widestDigit(dc as Graphics.Dc, font as Graphics.FontType) as Number {
        var widest = 0;
        for (var d = 0; d < 10; d++) {
            var w = dc.getTextWidthInPixels(d.format("%d"), font);
            if (w > widest) {
                widest = w;
            }
        }
        return widest;
    }

    // "WED 2 DEC" above the line, centred, dim (§6.5). The calendar is asked once a minute,
    // not at every update: the day can only change when the minute does.
    private function drawDate(dc as Graphics.Dc, frame as Layout.Frame, font as Graphics.FontType, minute as Number) as Void {
        if (minute != _dateMinute) {
            _dateMinute = minute;
            var today = Gregorian.info(Time.now(), Time.FORMAT_SHORT);
            _date = DateText.format(today.day_of_week as Number, today.day, today.month as Number);
        }
        dc.setColor(Colours.dim(_mip), Graphics.COLOR_TRANSPARENT);
        dc.drawText(frame.cx, Layout.top(frame.dateBase, Graphics.getFontAscent(font)), font, _date,
            Graphics.TEXT_JUSTIFY_CENTER);
    }

    // The line, awake (§6): [AM|PM] time [:ss], the heart in the colour of the heart rate,
    // the heart rate, BPM. meridiem is null on a 24-hour watch and seconds null when they
    // are not drawn; the room for the seconds follows the setting alone, so that on a MIP
    // screen the line does not move when the wrist drops and they stop.
    private function drawLine(
        dc as Graphics.Dc, frame as Layout.Frame, widths as LineLayout.Widths,
        timeFont as Graphics.FontType, figureFont as Graphics.FontType, labelFont as Graphics.FontType,
        time as String, meridiem as String?, seconds as String?, bpm as Number?
    ) as Void {
        var rate = HeartRate.text(bpm);
        var plan = LineLayout.awake(frame.cx, time, meridiem != null, _settings.showSeconds, rate, widths);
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
        if (seconds != null) {
            drawCells(dc, seconds, plan.secondsX, figureTop, figureFont, widths.figureCell, widths.figureColon, dim);
        }

        var heartY = base - Math.round(LineLayout.HEART_RISE * frame.timeSize).toNumber();
        var heart = _heart;
        if (heart == null || plan.heartX != _heartX || heartY != _heartY) {
            heart = Heart.outline(plan.heartX.toFloat(), heartY.toFloat(), LineLayout.HEART_UNIT * frame.timeSize);
            _heart = heart;
            _heartX = plan.heartX;
            _heartY = heartY;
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
        dc.setColor(dim, Graphics.COLOR_TRANSPARENT);
        dc.drawText(plan.bpmX, labelTop, labelFont, "BPM", Graphics.TEXT_JUSTIFY_LEFT);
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
    // at its usual size and baseline, AM or PM after it at half size, and over it the
    // checkerboard that swaps its black and clear pixels every minute. Half the time's
    // pixels are lit, far below the burn-in protector's 10 % of the screen, and none is lit
    // two minutes running, where the protector allows three. No date, no seconds, no heart,
    // no heart rate. The plot's grey line is #19: it is drawn here, before the mask, and
    // the mask then takes its box too.
    private function drawLowPower(
        dc as Graphics.Dc, frame as Layout.Frame, widths as LineLayout.Widths,
        timeFont as Graphics.FontType, labelFont as Graphics.FontType,
        time as String, meridiem as String?, minute as Number
    ) as Void {
        var plan = LineLayout.lowPower(frame.cx, time, meridiem != null, widths);
        var top = Layout.top(frame.lineBase, Graphics.getFontAscent(timeFont));
        drawCells(dc, time, plan.timeX, top, timeFont, widths.timeCell, widths.timeColon, Colours.ALWAYS_ON);
        if (meridiem != null) {
            dc.drawText(plan.meridiemX, Layout.top(frame.lineBase, Graphics.getFontAscent(labelFont)),
                labelFont, meridiem, Graphics.TEXT_JUSTIFY_LEFT);
        }
        mask(dc, plan.left - MASK_PAD, top - MASK_PAD,
            plan.width + 2 * MASK_PAD, dc.getFontHeight(timeFont) + 2 * MASK_PAD, minute);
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
