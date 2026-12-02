using Toybox.Application.Properties;
using Toybox.Graphics;
using Toybox.System;
using Toybox.Test;

import Toybox.Lang;


// The face drawn end to end, into a small buffered bitmap: a real Dc with the real fonts.
// Most of the face falls outside it and is clipped, which is fine: what is under test is
// that every scene draws without an error, from the fonts' loading to the mask, and that
// the frame is the screen's. What it looks like is the owner's to judge.
(:test)
class FaceTest {

    // Edition.DEV_PREMIUM, which exists in the development build alone: this file is in all three.
    static const DEV_PREMIUM = "devPremium";

    (:test)
    static function theFaceDrawsAwakeAndAsleep(logger as Test.Logger) as Boolean {
        var buffer = Graphics.createBufferedBitmap({ :width => 120, :height => 100 }).get();
        if (buffer == null) {
            Test.assertMessage(false, "no buffered bitmap to draw into");
            return false;
        }
        var dc = (buffer as Graphics.BufferedBitmap).getDc();
        var face = new Face();
        Test.assertMessage(face.frame() == null, "no frame before the first update");

        Face.settingsChanged();
        face.onUpdate(dc);
        var frame = face.frame();
        Test.assertMessage(frame != null, "a frame after the first update");
        if (frame != null) {
            Test.assertEqual(frame.width, 120);
            Test.assertEqual(frame.height, 100);
            Test.assertEqual(frame.s, 100);
            Test.assertEqualMessage(frame.gauge, !Edition.isPremium(),
                "Lite's timeline is the gauge, Premium's default the plot in the centre");
        }

        // Asleep: always-on on an AMOLED product, the whole face without seconds on MIP.
        face.onEnterSleep();
        face.onUpdate(dc);
        face.onExitSleep();
        face.onUpdate(dc);
        return true;
    }

    // With the seconds on, an awake update draws them, and an update asleep does not. The
    // development build is switched to Premium for it; the Lite build has no seconds to
    // switch on. What was stored is put back.
    (:test)
    static function theFaceDrawsTheSecondsWhileAwake(logger as Test.Logger) as Boolean {
        var dev = PropertyUtils.getPropertyElseDefault(DEV_PREMIUM, "missing") instanceof Lang.Boolean;
        if (!dev && !Edition.isPremium()) {
            logger.debug("Lite: no seconds to draw");
            return true;
        }
        var mode = (System has :getDisplayMode) ? System.getDisplayMode() : null;
        if (Scene.choose(mode, false) != Scene.WOKEN) {
            logger.debug("the simulator is not in high power: the seconds are not drawn awake");
            return true;
        }
        var buffer = Graphics.createBufferedBitmap({ :width => 120, :height => 100 }).get();
        if (buffer == null) {
            Test.assertMessage(false, "no buffered bitmap to draw into");
            return false;
        }
        var dc = (buffer as Graphics.BufferedBitmap).getDc();
        var edition = PropertyUtils.getPropertyElseDefault(DEV_PREMIUM, false);
        var seconds = PropertyUtils.getBoolean(Settings.SHOW_SECONDS, false);
        if (dev) {
            Properties.setValue(DEV_PREMIUM, true);
        }
        Properties.setValue(Settings.SHOW_SECONDS, true);
        Face.settingsChanged();

        var face = new Face();
        face.onUpdate(dc);
        var awake = face.drewSeconds();
        face.onEnterSleep();
        face.onUpdate(dc);
        var asleep = face.drewSeconds();

        Properties.setValue(Settings.SHOW_SECONDS, seconds);
        if (dev) {
            Properties.setValue(DEV_PREMIUM, edition as Lang.Boolean);
        }
        Face.settingsChanged();
        Test.assertMessage(awake, "awake, with the seconds on, they are drawn");
        Test.assertMessage(!asleep, "asleep they are not");
        return true;
    }

}
