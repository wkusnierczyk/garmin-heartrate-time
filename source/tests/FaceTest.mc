using Toybox.Graphics;
using Toybox.Test;
using Toybox.Time;
using Toybox.WatchUi;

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

    // #78: either signal makes the face wait: onHide, whatever WatchUi.getCurrentView() names (the
    // face itself, even); or a settings view named on top with no onHide, trusted for COVER_BOUND and
    // then taken as stale, so that it can never keep the face from drawing; onShow trusts it again.
    // What decided is told to waited().
    (:test)
    static function eitherSignalMakesTheFaceWaitAndAStaleMenuCannotFreezeIt(logger as Test.Logger) as Boolean {
        var face = new SourcedFace(new FakeSource(Time.now().value() / 60 - 300, 3));
        Test.assertMessage(!face.waiting(), "shown, nothing on top: the face draws");
        face.top = face;
        Test.assertMessage(!face.waiting(), "the face itself on top: it draws");

        face.onHide();
        Test.assertMessage(face.waiting(), "hidden, it waits, though the call names the face");
        Test.assertEqualMessage(face.reasons[face.reasons.size() - 1], Face.WAIT_HIDDEN, "because it was hidden");
        face.onShow();

        face.top = new WatchUi.Menu2({ :title => "Settings" });
        face.now = 1000;
        Test.assertMessage(face.waiting(), "shown, with the menu named on top and no onHide: it waits");
        Test.assertEqualMessage(face.reasons[face.reasons.size() - 1], Face.WAIT_VIEW, "because of the view on top");
        face.now = 1000 + Face.COVER_BOUND;
        Test.assertMessage(face.waiting(), "for COVER_BOUND");
        face.now = 1001 + Face.COVER_BOUND;
        Test.assertMessage(!face.waiting(), "and no longer: a menu named that long is stale, and the face draws");
        Test.assertEqualMessage(face.reasons[face.reasons.size() - 1], Face.WAIT_STALE, "said as stale");
        face.onHide();
        face.onShow();
        Test.assertMessage(face.waiting(), "shown again, the menu named on top is trusted again");
        face.top = null;
        Test.assertMessage(!face.waiting(), "gone, the face draws");
        face.top = new WatchUi.Menu2({ :title => "Settings" });
        face.now += 10 * Face.COVER_BOUND;
        Test.assertMessage(face.waiting(), "named again after a gap, the bound starts again");
        return true;
    }

}


// The face with a plot source of the test's own; the view on top and the clock waiting() reads are
// the test's (null: the test runner's own, as the simulator names it), and what decided each wait is
// kept.
(:test)
class SourcedFace extends Face {

    var top as WatchUi.View? = null;
    var now as Number = 0;
    var reasons as Array<Number> = [] as Array<Number>;

    function initialize(source as PlotSource) {
        Face.initialize();
        _plot = new Plot(source, new Period.Clock());
    }

    function topView() as WatchUi.View? {
        return top;
    }

    function timer() as Number {
        return now;
    }

    function waited(reason as Number) as Void {
        reasons.add(reason);
    }

}
