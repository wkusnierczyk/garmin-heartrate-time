using Toybox.Graphics;
using Toybox.System;
using Toybox.WatchUi;

import Toybox.Lang;


// The scaffold's face: a black screen with the time in a system font, centred. The real
// face (the heart rate, the plot) comes in later issues, and the real always-on scene with
// #19, which replaces the placeholder one here.
//
// Named Face, not View: a class that extends an application class named View overflows
// the stack in its initialiser (SDK 9.3.0), and the development build's DevView extends
// this one.
class Face extends WatchUi.WatchFace {

    // resources/drawables/checker.png, both sides even, so every tile keeps the phase.
    private const CHECKER_W = 258;
    private const CHECKER_H = 130;

    // Set between onEnterSleep and onExitSleep. It is one of two signals: Scene.choose
    // reads it together with the display mode, since on the epix Pro (Gen 2) the callbacks
    // lag behind the display.
    private var _asleep as Boolean = false;
    private var _checker as Graphics.BitmapType?;

    function initialize() {
        WatchFace.initialize();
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

        var clock = System.getClockTime();
        var text = TimeText.hoursAndMinutes(
            clock.hour, clock.min, System.getDeviceSettings().is24Hour);
        var cx = dc.getWidth() / 2;
        var cy = dc.getHeight() / 2;
        var justify = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;

        if (scene == Scene.WOKEN) {
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, cy, Graphics.FONT_NUMBER_HOT, text, justify);
            return;
        }

        // The placeholder always-on scene, safe for an AMOLED screen until #19 replaces it,
        // done as Climber Time does it: the time small and grey, under a checkerboard that
        // swaps its black and clear pixels every minute. So half the time's pixels are lit,
        // far below the burn-in protector's 10 % of the screen, and none is lit two minutes
        // running, where the protector allows three.
        var font = Graphics.FONT_NUMBER_MILD;
        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, cy, font, text, justify);

        var checker = _checker;
        if (checker == null) {
            checker = WatchUi.loadResource(Rez.Drawables.Checker) as Graphics.BitmapType;
            _checker = checker;
        }
        // The time's box with a margin, since a glyph may overhang the size the font reports.
        var size = dc.getTextDimensions(text, font);
        var w = size[0] + 8;
        var h = size[1] + 8;
        var x0 = cx - w / 2;
        var y0 = cy - h / 2;
        var ox = Scene.checkerOrigin(x0, y0, clock.hour * 60 + clock.min);
        dc.setClip(x0, y0, w, h);
        for (var ty = y0; ty < y0 + h; ty += CHECKER_H) {
            for (var tx = ox; tx < x0 + w; tx += CHECKER_W) {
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
