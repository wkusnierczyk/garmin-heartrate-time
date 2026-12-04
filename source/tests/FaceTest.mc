using Toybox.Graphics;
using Toybox.Test;
using Toybox.Time;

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

        // Asleep: always-on on an AMOLED product, the whole face on MIP.
        face.onEnterSleep();
        face.onUpdate(dc);
        face.onExitSleep();
        face.onUpdate(dc);
        return true;
    }

    // #78: with the settings open over the face (onHide), a setting changed there starts nothing:
    // no recorder run and no rebuild of the plot data (the source is not stepped), no settings read
    // again. Once the face is shown again, its first update does all of it.
    (:test)
    static function aSettingChangedWithTheMenuOpenWaitsForTheFace(logger as Test.Logger) as Boolean {
        var buffer = Graphics.createBufferedBitmap({ :width => 120, :height => 100 }).get();
        if (buffer == null) {
            Test.assertMessage(false, "no buffered bitmap to draw into");
            return false;
        }
        var dc = (buffer as Graphics.BufferedBitmap).getDc();
        var source = new FakeSource(Time.now().value() / 60 - 300, 3);
        var face = new SourcedFace(source);
        face.onUpdate(dc);
        Test.assertEqualMessage(source.calls, 1, "shown, the face steps its source at each update");
        var frame = face.frame();

        face.onHide();
        Test.assertMessage(face.waiting(), "under the settings the face waits");
        Face.settingsChanged();
        face.onUpdate(dc);
        face.onUpdate(dc);
        Test.assertEqualMessage(source.calls, 1, "a setting changed with the menu open starts no run and no rebuild");
        Test.assertMessage(face.frame() == frame, "nor reads the settings again");

        face.onShow();
        Test.assertMessage(!face.waiting(), "shown again, it does not");
        face.onUpdate(dc);
        Test.assertEqualMessage(source.calls, 2, "and its first update steps the source");
        return true;
    }

}


// The face with a plot source of the test's own.
(:test)
class SourcedFace extends Face {

    function initialize(source as PlotSource) {
        Face.initialize();
        _plot = new Plot(source, new Period.Clock());
    }

}
