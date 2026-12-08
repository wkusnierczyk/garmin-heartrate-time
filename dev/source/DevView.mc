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
//
// Each update is timed (#79, DevPerf): all of drawFace, and its parts through the face's own calls,
// overridden here to time them and do nothing else: the line (drawOps), low / avg / high (drawStats),
// and the recorder with the plot data (TimedPlot.update); the plot's own time is Plot.lastMs. In
// always-on the update less the recorder is the scene. On a MIP watch with the wrist down the face
// draws its awake scene, the plot straight to the screen (Plot.DIRECT): those updates count as awake.
class DevView extends Face {

    // The face keeps its own flag, privately; this is the same one, for the collectors.
    private var _asleep as Boolean = false;
    // The plot, timed (#79); and this update's parts in milliseconds, -1 for none.
    private var _timed as TimedPlot? = null;
    private var _line as Number = -1;
    private var _stats as Number = -1;

    function initialize() {
        Face.initialize();
        // The face's plot again, on the same source, timed: the face made it with the source its
        // recorder runs on (Now.plotSource), and has drawn nothing with it yet.
        var source = Recording.source;
        if (source != null) {
            var timed = new TimedPlot(source, new GregorianClock());
            _plot = timed;
            _timed = timed;
        }
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        // Under the settings (Face.waiting, #78): the face does nothing, and the collectors count the
        // update but walk no history, on top of the menu's memory.
        var mode = (System has :getDisplayMode) ? System.getDisplayMode() : null;
        if (waiting()) {
            Dev.get().onCoveredUpdate(_asleep, mode);
            return;
        }
        var plot = plot();
        var drawn = plot.serial;
        _line = -1;
        _stats = -1;
        var started = System.getTimer();
        drawFace(dc);
        var total = System.getTimer() - started;
        var scene = Scene.choose(mode, _asleep);
        // The recorder's rescan took this update: nothing more is read here (#107, #79).
        var source = Recording.source;
        var busy = source != null && source.walked > RecorderSource.SHARE;
        var timed = _timed;
        Dev.get().timed(scene, busy, total, _line, (plot.serial != drawn) ? plot.lastMs : -1,
            plot.lastAction == Plot.REDRAW || plot.lastAction == Plot.DIRECT, _stats,
            (timed != null) ? timed.updateMs : 0);
        DevRec.log();
        var frame = frame();
        if (frame != null && scene == Scene.WOKEN) {
            dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
            dc.drawText(frame.cx, DevMenu.faceLabelTop(frame, dc.getFontHeight(Graphics.FONT_XTINY)), Graphics.FONT_XTINY,
                DevMenu.fittedLabel(dc, frame, Graphics.FONT_XTINY, Edition.isPremium()),
                Graphics.TEXT_JUSTIFY_CENTER);
        }
        Dev.get().onUpdate(_asleep, mode, busy);
    }

    // The parts of an update, timed (#79): each calls the face's own and keeps the time it took.
    function drawOps(dc as Graphics.Dc, ops as Array<LineLayout.Op>, widths as LineLayout.Widths,
                     fonts as Array<Graphics.FontType>, bpm as Number?) as Void {
        var started = System.getTimer();
        Face.drawOps(dc, ops, widths, fonts, bpm);
        _line = System.getTimer() - started;
    }

    function drawStats(dc as Graphics.Dc, frame as Layout.Frame, data as PlotData, coloured as Boolean,
                       mip as Boolean) as Void {
        var started = System.getTimer();
        Face.drawStats(dc, frame, data, coloured, mip);
        _stats = System.getTimer() - started;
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


// The face's plot, its input timed (#79): the recorder's step and the plot data worked out again
// (Plot.update), in every scene, the display off included. The drawing is timed by Plot itself
// (lastMs), as it was for the plot's log line until #95.
class TimedPlot extends Plot {

    var updateMs as Number = 0;

    function initialize(source as PlotSource, clock as Period.Clock) {
        Plot.initialize(source, clock);
    }

    function update(settings as Settings, now as Number, offset as Number) as Boolean {
        var started = System.getTimer();
        var heavy = Plot.update(settings, now, offset);
        updateMs = System.getTimer() - started;
        return heavy;
    }

}
