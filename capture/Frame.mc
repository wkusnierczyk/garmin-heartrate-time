import Toybox.Lang;

// The moment one capture build shows (#21). tools/make-graphics.py writes a copy of this file
// for each frame it captures, over a copy of the tree, and never into the repository; this
// one is for building the capture by hand:
//
//   monkeyc -f "monkey.jungle;graphics.jungle;lite.jungle" ...
module Frame {

    // Seconds since 1970-01-01 00:00 UTC: Thursday 2026-12-03 10:08, which the face shows as
    // its local time when the simulator runs at UTC, as the capture's does.
    const MOMENT = 1796292480;

    // A 12-hour watch, the owner's: 10:08 with AM under it.
    const IS_24_HOUR = false;

    // Draw the always-on scene.
    const ALWAYS_ON = false;

    // The line's current heart rate: capture/Day.mc's at 10:08.
    const HEART_RATE = 72;

}
