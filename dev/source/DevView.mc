using Toybox.Graphics;
using Toybox.System;
using Toybox.Time;
using Toybox.WatchUi;

import Toybox.Lang;


// The development build's face: the face itself, with the collectors run from its
// callbacks and, while awake, the edition it is running as, small, so that the owner sees
// the switch took: under everything the face draws, in either layout. The always-on scene
// is the face's own, untouched. A callback the face gains later is inherited; one the
// collectors should hear of is overridden here.
class DevView extends Face {

    // The face keeps its own flag, privately; this is the same one, for the collectors.
    private var _asleep as Boolean = false;

    function initialize() {
        Face.initialize();
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        // Under the settings (Face.waiting, #78): the face does nothing, and the collectors count the
        // update but walk no history, on top of the menu's memory.
        var mode = (System has :getDisplayMode) ? System.getDisplayMode() : null;
        if (waiting()) {
            Dev.get().onCoveredUpdate(_asleep, mode);
            return;
        }
        var started = System.getTimer();
        drawFace(dc);
        var updateMs = System.getTimer() - started;
        var minute = Time.now().value() / 60;
        DevPlot.log(plot(), drawnSettings(), updateMs, minute);
        DevRec.log();
        var frame = frame();
        if (frame != null && Scene.choose(mode, _asleep) == Scene.WOKEN) {
            dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
            dc.drawText(frame.cx, DevMenu.faceLabelTop(frame, dc.getFontHeight(Graphics.FONT_XTINY)), Graphics.FONT_XTINY,
                DevMenu.fittedLabel(dc, frame, Graphics.FONT_XTINY, Edition.isPremium()),
                Graphics.TEXT_JUSTIFY_CENTER);
        }
        Dev.get().onUpdate(_asleep, mode);
    }

    // What decided a wait, counted for screen 12.
    function waited(reason as Number) as Void {
        Dev.get().waited(reason);
    }

    // The measurements page is one of the settings' views too.
    function settingsView(view as WatchUi.View) as Boolean {
        return Face.settingsView(view) || view instanceof DevPageView;
    }

    function onShow() as Void {
        Face.onShow();
        Dev.get().onShow();
    }

    function onHide() as Void {
        Face.onHide();
        Dev.get().onHide();
    }

    function onEnterSleep() as Void {
        _asleep = true;
        Face.onEnterSleep();
        Dev.get().onEnterSleep();
    }

    function onExitSleep() as Void {
        _asleep = false;
        Face.onExitSleep();
        Dev.get().onExitSleep();
    }

}
