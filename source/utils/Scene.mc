using Toybox.System;

import Toybox.Lang;


// Which scene onUpdate draws, decided from what the watch reports and nothing else, so that
// it can be tested without a screen.
module Scene {

    enum {
        OFF,        // the display is off: nothing is drawn
        LOW_POWER,  // always-on: the burn-in-safe scene
        WOKEN       // the whole face
    }

    // displayMode is System.getDisplayMode(), or null on a product without that call; asleep
    // is the flag the sleep callbacks keep.
    //
    // - Without getDisplayMode the product is MIP: every MIP product lacks the call, whatever
    //   its API level, and calling it crashes the face (wkusnierczyk/garmin-climber-time#56).
    //   MIP has no burn-in and no always-on scene, so the whole face is drawn, wrist down too.
    // - DISPLAY_MODE_OFF draws nothing. onUpdate is called while the display is off and what
    //   it draws is shown, all night in sleep mode (wkusnierczyk/garmin-matrix-time#212).
    // - Otherwise always-on unless BOTH signals say awake. The flag alone lags on the epix
    //   Pro (Gen 2): onUpdate arrives in always-on before onEnterSleep, the woken scene is
    //   drawn, and the burn-in protector turns the screen off for good
    //   (wkusnierczyk/garmin-matrix-time#191).
    //
    // The DISPLAY_MODE constants are read only past the null check: a product without the
    // call is not known to have them.
    function choose(displayMode as System.DisplayMode or Null, asleep as Boolean) as Number {
        if (displayMode == null) {
            return WOKEN;
        }
        if (displayMode == System.DISPLAY_MODE_OFF) {
            return OFF;
        }
        if (asleep || displayMode != System.DISPLAY_MODE_HIGH_POWER) {
            return LOW_POWER;
        }
        return WOKEN;
    }

    // Whether the seconds are drawn (DESIGN.md §14.1): only in a scene that is redrawn every
    // second. That is the whole face on an AMOLED screen, which is high power by then, and on
    // a MIP screen only with the wrist up: wrist down it still draws the whole face, but once
    // a minute, so the seconds would stand still.
    function secondsDrawn(scene as Number, asleep as Boolean, showSeconds as Boolean) as Boolean {
        return showSeconds && scene == WOKEN && !asleep;
    }

    // Where the always-on checkerboard's first tile goes, at or one pixel left of x, for a
    // tile whose top is y: the bitmap blacks the pixels with an even x + y from its own
    // origin, and this moves the origin so that a screen pixel stays lit only where
    // x + y + minute is even (DESIGN.md §14.2), minute being the absolute minute. The lit
    // pixels therefore swap every minute, and none is lit two minutes running.
    function checkerOrigin(x as Number, y as Number, minute as Number) as Number {
        var phase = (x + y + minute + 1) % 2;
        if (phase < 0) {
            phase += 2;
        }
        return x - phase;
    }

}
