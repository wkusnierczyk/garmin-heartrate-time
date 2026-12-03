using Toybox.Graphics;
using Toybox.System;
using Toybox.Time;
using Toybox.WatchUi;

import Toybox.Lang;


// The development build's face: the face itself, with the collectors run from its
// callbacks and, while awake, the edition it is running as, small, so that the owner sees
// the switch took: under everything the face draws, in either layout. The always-on scene
// is the face's own, untouched. A callback the face gains later is inherited; one the
// collectors should hear of is overridden here.
class DevView extends Face {

    // The face keeps its own flag, privately; this is the same one, for the collectors.
    private var _asleep as Boolean = false;

    // The fit (#43): what the last verdict was made for, and the verdict, so that it is
    // worked out, and logged, only when one of them changes.
    private var _fitWidths as LineLayout.Widths?;
    private var _fitFrame as Layout.Frame?;
    private var _fit24 as Boolean = false;
    private var _tooWide as Boolean = false;

    // The Line sample, read when the fonts are loaded, which a change of any setting makes
    // the face do; and the widest line, measured in those fonts.
    private var _sampled as Boolean = false;
    private var _sample12 as [String, String, Number] = ["10:00", "PM", 100];
    private var _sample24 as [String, String, Number] = ["00:00", "PM", 100];

    function initialize() {
        Face.initialize();
    }

    // The plot-text trial (#52): the fonts and sizes DevSizes' rows ask for.
    function axisFontId() as ResourceId {
        var id = DevSizes.legendFont(DevSizes.legend());
        return (id != null) ? id : Face.axisFontId();
    }

    function endsFontId() as ResourceId {
        var id = DevSizes.endsFont(DevSizes.ends());
        return (id != null) ? id : Face.endsFontId();
    }

    function labelFontIds() as [ResourceId, ResourceId] {
        var ids = DevSizes.labelFonts();
        return (ids != null) ? ids : Face.labelFontIds();
    }

    function legendSize(frame as Layout.Frame) as Number {
        var i = DevSizes.legend();
        return (i == 0 && !DevSizes.saira()) ? frame.axisSize : DevSizes.LEGEND[i];
    }

    function endsSize(frame as Layout.Frame) as Number {
        var i = DevSizes.ends();
        return (i == 0 && !DevSizes.saira()) ? frame.endsSize : DevSizes.ENDS[i];
    }

    function lineSample(is24Hour as Boolean) as [String, String, Number] or Null {
        if (!_sampled) {
            return null;
        }
        return is24Hour ? _sample24 : _sample12;
    }

    // The sample, and the widest line in these fonts: the widest time from the widths of the
    // time font's digits, the widest heart rate from the figures', and the wider of AM and PM.
    function fontsLoaded(dc as Graphics.Dc, fonts as Array<Graphics.FontType>) as Void {
        _sampled = DevLine.sample() == 1;
        var timeFont = fonts[Face.fontFor(LineLayout.TIME)];
        var figureFont = fonts[Face.fontFor(LineLayout.RATE)];
        var labelFont = fonts[Face.fontFor(LineLayout.MERIDIEM)];
        var timeDigits = new [10] as Array<Number>;
        var figureDigits = new [10] as Array<Number>;
        for (var d = 0; d < 10; d++) {
            timeDigits[d] = dc.getTextWidthInPixels(d.format("%d"), timeFont);
            figureDigits[d] = dc.getTextWidthInPixels(d.format("%d"), figureFont);
        }
        var meridiem = (dc.getTextWidthInPixels("PM", labelFont) > dc.getTextWidthInPixels("AM", labelFont)) ? "PM" : "AM";
        var rate = DevLine.widestRate(figureDigits);
        _sample12 = [DevLine.widestTime(timeDigits, false), meridiem, rate];
        _sample24 = [DevLine.widestTime(timeDigits, true), meridiem, rate];
        System.println("line sample: 12h " + _sample12[0] + " " + meridiem + ", 24h " + _sample24[0] + ", " + rate + " bpm"
            + (_sampled ? ", shown" : ", not shown"));
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var started = System.getTimer();
        Face.onUpdate(dc);
        var updateMs = System.getTimer() - started;
        var minute = Time.now().value() / 60;
        DevPlot.log(plot(), drawnSettings(), updateMs, minute);
        var mode = (System has :getDisplayMode) ? System.getDisplayMode() : null;
        var frame = frame();
        if (frame != null && Scene.choose(mode, _asleep) == Scene.WOKEN) {
            dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
            dc.drawText(frame.cx, DevMenu.faceLabelTop(frame, dc.getFontHeight(Graphics.FONT_XTINY)), Graphics.FONT_XTINY,
                DevMenu.fittedLabel(dc, frame, Graphics.FONT_XTINY, Edition.isPremium(), checkFit(frame), _sampled),
                Graphics.TEXT_JUSTIFY_CENTER);
        }
        Dev.get().onUpdate(_asleep, mode);
    }

    // Whether the widest line the watch's 12- or 24-hour setting can draw is wider than its
    // room in either layout (owner, 2026-12-03: no overrun in the centre layout or the
    // gauge). Worked out again when the fonts (and so any setting), the frame or the
    // 12/24-hour setting change, and then logged for both layouts, in 24 and in 12 hours.
    private function checkFit(frame as Layout.Frame) as Boolean {
        var widths = lineWidths();
        if (widths == null) {
            return false;
        }
        var is24 = System.getDeviceSettings().is24Hour;
        if (widths == _fitWidths && frame == _fitFrame && is24 == _fit24) {
            return _tooWide;
        }
        _fitWidths = widths;
        _fitFrame = frame;
        _fit24 = is24;
        var round = System.getDeviceSettings().screenShape == System.SCREEN_SHAPE_ROUND;
        var stored = drawnSettings();
        _tooWide = !DevLine.fitsBoth(frame.width, frame.height, round, stored.showStats, is24, widths);
        for (var layout = Layout.CENTRE; layout <= Layout.GAUGE; layout++) {
            System.println(DevLine.report(Layout.frame(frame.width, frame.height, layout, stored.showStats), round, widths));
        }
        System.println("line drawn: " + (frame.gauge ? "gauge" : "centre") + (is24 ? " 24h" : " 12h")
            + (_tooWide ? ", too wide for a layout" : ", fits both layouts"));
        return _tooWide;
    }

    function onShow() as Void {
        Face.onShow();
        Dev.get().onShow();
    }

    function onHide() as Void {
        Face.onHide();
        Dev.get().onHide();
    }

    function onEnterSleep() as Void {
        _asleep = true;
        Face.onEnterSleep();
        Dev.get().onEnterSleep();
    }

    function onExitSleep() as Void {
        _asleep = false;
        Face.onExitSleep();
        Dev.get().onExitSleep();
    }

}
