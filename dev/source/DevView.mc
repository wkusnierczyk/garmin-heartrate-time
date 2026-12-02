using Toybox.Graphics;
using Toybox.System;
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

    // The line-size trial (#43): what the last verdict was made for, and the verdict, so
    // that it is worked out, and logged, only when one of them changes.
    private var _fitWidths as LineLayout.Widths?;
    private var _fitFrame as Layout.Frame?;
    private var _fit24 as Boolean = false;
    private var _fitSeconds as Boolean = false;
    private var _tooWide as Boolean = false;

    function initialize() {
        Face.initialize();
    }

    // The trial's fonts and size in place of the design's.
    function lineFonts() as [ResourceId, ResourceId, ResourceId] {
        return DevLine.fonts(DevLine.current());
    }

    function lineSize() as Float {
        return DevLine.size(DevLine.current());
    }

    function lineCap(ascent as Number) as Number {
        return DevLine.capHeight(DevLine.current(), ascent);
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        Face.onUpdate(dc);
        var mode = (System has :getDisplayMode) ? System.getDisplayMode() : null;
        var frame = frame();
        if (frame != null && Scene.choose(mode, _asleep) == Scene.WOKEN) {
            dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
            dc.drawText(frame.cx, DevMenu.faceLabelTop(frame, dc.getFontHeight(Graphics.FONT_XTINY)), Graphics.FONT_XTINY,
                DevMenu.faceLabel(Edition.isPremium(), checkFit(frame)), Graphics.TEXT_JUSTIFY_CENTER);
        }
        Dev.get().onUpdate(_asleep, mode);
    }

    // Whether the widest line the settings can draw is wider than its room. Worked out again
    // when the fonts, the frame or the settings change, and then logged for both layouts: the
    // widths of the widest line in 24 and 12 hours, without and with the seconds.
    private function checkFit(frame as Layout.Frame) as Boolean {
        var widths = lineWidths();
        if (widths == null) {
            return false;
        }
        var is24 = System.getDeviceSettings().is24Hour;
        var seconds = drawnSettings().showSeconds;
        if (widths == _fitWidths && frame == _fitFrame && is24 == _fit24 && seconds == _fitSeconds) {
            return _tooWide;
        }
        _fitWidths = widths;
        _fitFrame = frame;
        _fit24 = is24;
        _fitSeconds = seconds;
        var round = System.getDeviceSettings().screenShape == System.SCREEN_SHAPE_ROUND;
        var plan = DevLine.widest(frame.cx, is24, seconds, widths);
        _tooWide = !DevLine.fits(plan, frame.cx, DevLine.room(frame, round, widths.cap));
        var n = DevLine.current();
        var stored = drawnSettings();
        for (var layout = Layout.CENTRE; layout <= Layout.GAUGE; layout++) {
            var f = Layout.frameFor(frame.width, frame.height, layout, stored.showStats, DevLine.size(n));
            System.println(DevLine.report(n, f, round, widths));
        }
        System.println("line " + DevLine.label(n) + " drawn: " + (frame.gauge ? "gauge" : "centre")
            + (is24 ? " 24h" : " 12h") + (seconds ? "+s" : "") + ", widest " + plan.width
            + (_tooWide ? ", too wide" : ", fits"));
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
