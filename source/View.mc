using Toybox.Graphics;
using Toybox.System;
using Toybox.WatchUi;

import Toybox.Lang;


// The scaffold's face: a black screen with the time in a system font, centred. The real
// face (the heart rate, the plot, the always-on scene) comes in later issues.
class View extends WatchUi.WatchFace {

    // Set between onEnterSleep and onExitSleep. In low power the time is drawn smaller and
    // grey, so that few pixels are lit; the real always-on scene, chosen from the display
    // mode as well as from this flag, comes with the face.
    private var _lowPower as Boolean = false;

    function initialize() {
        WatchFace.initialize();
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();

        var clock = System.getClockTime();
        var text = TimeText.hoursAndMinutes(
            clock.hour, clock.min, System.getDeviceSettings().is24Hour);

        dc.setColor(
            _lowPower ? Graphics.COLOR_DK_GRAY : Graphics.COLOR_WHITE,
            Graphics.COLOR_TRANSPARENT);
        dc.drawText(
            dc.getWidth() / 2, dc.getHeight() / 2,
            _lowPower ? Graphics.FONT_NUMBER_MILD : Graphics.FONT_NUMBER_HOT,
            text,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    function onEnterSleep() as Void {
        _lowPower = true;
        WatchUi.requestUpdate();
    }

    function onExitSleep() as Void {
        _lowPower = false;
        WatchUi.requestUpdate();
    }

}
