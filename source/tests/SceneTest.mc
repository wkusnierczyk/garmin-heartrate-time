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

    // DESIGN.md §14.2: a pixel (x, y) stays lit only where x + y + minute is even. The
    // bitmap blacks the pixels with an even x + y counted from its own corner, which is
    // (checkerOrigin, y); so each pixel of a box is checked for being black exactly when the
    // design says it is dark, over consecutive minutes, and the origin never moves by more
    // than a pixel.
    (:test)
    static function theCheckerboardLeavesLitWhatTheDesignSays(logger as Test.Logger) as Boolean {
        for (var minute = 27000000; minute < 27000004; minute++) {
            for (var x0 = -3; x0 <= 3; x0++) {
                for (var y0 = 0; y0 <= 1; y0++) {
                    var ox = Scene.checkerOrigin(x0, y0, minute);
                    if (ox > x0 || ox < x0 - 1) {
                        Test.assertMessage(false, "origin " + ox + " for x " + x0);
                    }
                    for (var x = x0; x < x0 + 4; x++) {
                        for (var y = y0; y < y0 + 3; y++) {
                            var black = (x - ox + y - y0) % 2 == 0;
                            var lit = (x + y + minute) % 2 == 0;
                            if (black == lit) {
                                Test.assertMessage(false, "pixel " + x + "," + y + " at minute " + minute
                                    + (lit ? " is blacked, and the design has it lit" : " is left lit, and the design has it dark"));
                            }
                        }
                    }
                }
            }
        }
        Test.assertEqual(Scene.checkerOrigin(100, 50, 0), 99);
        Test.assertEqual(Scene.checkerOrigin(100, 50, 1), 100);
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
