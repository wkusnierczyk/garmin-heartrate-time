using Toybox.Graphics;
using Toybox.Test;

import Toybox.Lang;


// The face drawn end to end, into a small buffered bitmap: a real Dc with the real fonts.
// Most of the face falls outside it and is clipped, which is fine: what is under test is
// that every scene draws without an error, from the fonts' loading to the mask, and that
// the frame is the screen's. What it looks like is the owner's to judge.
(:test)
class FaceTest {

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

}
