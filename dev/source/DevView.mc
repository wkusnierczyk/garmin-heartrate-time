using Toybox.Graphics;
using Toybox.System;
using Toybox.WatchUi;

import Toybox.Lang;


// The development build's face: the face itself, with the collectors run from its
// callbacks and, while awake, the edition it is running as, small, so that the owner sees
// the switch took. The always-on scene is the face's own, untouched.
//
// It holds the face and passes every callback on, rather than extending it: a class that
// extends the face's, which is named View, never finishes its construction. WatchFace's
// own initialiser then finds the application's View where it looks for WatchUi.View, and
// calls it again without end (SDK 9.3.0, in the simulator: a stack of View's <init> and
// "Encountered an app crash"). So A CALLBACK ADDED TO View MUST BE PASSED ON HERE, or the
// development build does not have it.
class DevView extends WatchUi.WatchFace {

    // $.View: inside a WatchFace, plain View is WatchUi.View.
    private var _face as $.View;
    private var _stats as DevStats;
    // The face keeps its own flag, privately; this is the same one, for the collectors.
    private var _asleep as Boolean = false;

    function initialize(stats as DevStats) {
        WatchFace.initialize();
        _face = new $.View();
        _stats = stats;
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        _face.onUpdate(dc);
        var mode = (System has :getDisplayMode) ? System.getDisplayMode() : null;
        if (Scene.choose(mode, _asleep) == Scene.WOKEN) {
            dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
            dc.drawText(dc.getWidth() / 2, dc.getHeight() * 3 / 4, Graphics.FONT_XTINY,
                DevMenu.faceLabel(Edition.isPremium()), Graphics.TEXT_JUSTIFY_CENTER);
        }
        _stats.onUpdate(_asleep, mode);
    }

    function onShow() as Void {
        _face.onShow();
        _stats.onShow();
    }

    function onHide() as Void {
        _face.onHide();
        _stats.onHide();
    }

    function onEnterSleep() as Void {
        _asleep = true;
        _face.onEnterSleep();
        _stats.onEnterSleep();
    }

    function onExitSleep() as Void {
        _asleep = false;
        _face.onExitSleep();
        _stats.onExitSleep();
    }

}
