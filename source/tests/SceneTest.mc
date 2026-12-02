using Toybox.System;
using Toybox.Test;

import Toybox.Lang;


(:test)
class SceneTest {

    // A MIP product: no getDisplayMode, so null, and the whole face whatever the flag says.
    (:test)
    static function withoutADisplayModeTheWholeFaceIsDrawn(logger as Test.Logger) as Boolean {
        Test.assertEqual(Scene.choose(null, false), Scene.WOKEN);
        Test.assertEqual(Scene.choose(null, true), Scene.WOKEN);
        return true;
    }

    // The DISPLAY_MODE constants exist only where getDisplayMode does, so on a MIP product
    // there is nothing to run here; the test above is that product's.
    (:test)
    static function theDisplayModeDecidesWithTheSleepFlag(logger as Test.Logger) as Boolean {
        if (!(System has :getDisplayMode)) {
            logger.debug("no System.getDisplayMode on this product: display modes not tested");
            return true;
        }
        Test.assertEqualMessage(Scene.choose(System.DISPLAY_MODE_HIGH_POWER, false), Scene.WOKEN,
            "high power and awake is the whole face");
        Test.assertEqualMessage(Scene.choose(System.DISPLAY_MODE_HIGH_POWER, true), Scene.LOW_POWER,
            "the sleep flag alone is enough for always-on");
        Test.assertEqualMessage(Scene.choose(System.DISPLAY_MODE_LOW_POWER, false), Scene.LOW_POWER,
            "the display mode alone is enough for always-on, before onEnterSleep arrives");
        Test.assertEqualMessage(Scene.choose(System.DISPLAY_MODE_LOW_POWER, true), Scene.LOW_POWER,
            "low power and asleep is always-on");
        Test.assertEqualMessage(Scene.choose(System.DISPLAY_MODE_OFF, false), Scene.OFF,
            "a display that is off draws nothing");
        Test.assertEqualMessage(Scene.choose(System.DISPLAY_MODE_OFF, true), Scene.OFF,
            "a display that is off draws nothing, asleep or not");
        return true;
    }

    // The blacked pixels are those with (x + y + minute) even, measured from the origin the
    // function returns, whose own x + y + minute must therefore be even; it never moves by
    // more than a pixel, and it flips from one minute to the next.
    (:test)
    static function theCheckerboardSwapsEveryMinute(logger as Test.Logger) as Boolean {
        for (var minute = 0; minute < 4; minute++) {
            for (var x = -3; x <= 3; x++) {
                for (var y = 0; y <= 1; y++) {
                    var ox = Scene.checkerOrigin(x, y, minute);
                    if ((ox + y + minute) % 2 != 0 || ox > x || ox < x - 1) {
                        Test.assertMessage(false, "origin " + ox + " for x " + x + ", y " + y + ", minute " + minute);
                    }
                    if (Scene.checkerOrigin(x, y, minute + 1) == ox) {
                        Test.assertMessage(false, "the origin did not move from minute " + minute + " at x " + x + ", y " + y);
                    }
                }
            }
        }
        Test.assertEqual(Scene.checkerOrigin(100, 50, 1439), 99);
        Test.assertEqual(Scene.checkerOrigin(100, 50, 0), 100);
        return true;
    }

    // Seconds only where the scene is redrawn every second: the whole face with the wrist
    // up. A MIP screen draws the whole face wrist down too, once a minute, without them.
    (:test)
    static function theSecondsAreDrawnOnlyWhileAwake(logger as Test.Logger) as Boolean {
        Test.assertMessage(Scene.secondsDrawn(Scene.WOKEN, false, true), "awake, with the setting on");
        Test.assertMessage(!Scene.secondsDrawn(Scene.WOKEN, false, false), "not with the setting off");
        Test.assertMessage(!Scene.secondsDrawn(Scene.WOKEN, true, true), "not on MIP with the wrist down");
        Test.assertMessage(!Scene.secondsDrawn(Scene.LOW_POWER, true, true), "not in always-on");
        Test.assertMessage(!Scene.secondsDrawn(Scene.LOW_POWER, false, true), "not in always-on before the callback");
        Test.assertMessage(!Scene.secondsDrawn(Scene.OFF, false, true), "not with the display off");
        return true;
    }

}
