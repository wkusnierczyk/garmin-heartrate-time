using Toybox.Application;
using Toybox.System;

import Toybox.Lang;


// The plot's measurements, logged from DevView: what each update did with the plot and what it
// cost (#16), with the settings it was drawn by, named. The plot's settings were rows of the
// development menu until the face's settings menu (#18) took them over.
module DevPlot {

    // A setting's value as the settings menu names it (MenuRows), by the setting's key: the
    // face's own strings, so that the log adds none.
    function name(key as String, value as Number) as String {
        var labels = MenuRows.labelsOf(key);
        return (value >= 0 && value < labels.size()) ? Application.loadResource(labels[value]) as String : "?";
    }

    function action(a as Number) as String {
        if (a == Plot.READ) {
            return "read";
        }
        if (a == Plot.REDRAW) {
            return "redraw";
        }
        if (a == Plot.COPY) {
            return "copy";
        }
        return (a == Plot.DIRECT) ? "direct" : "none";
    }

    // What was last logged: the plot's serial, and the minute of the last routine line.
    var loggedSerial as Number = -1;
    var loggedMinute as Number = -1;

    // One line of the log for an update that read the source or drew the buffer again, and
    // once a minute for one that only copied it or drew straight to the screen: what the plot
    // did, the plot's own time and the whole update's, the samples walked, the minutes and the
    // buckets gone over, and the face's memory after it. With what was drawn when the buffer was
    // drawn again. Nothing for an update in which the plot did nothing (the display off).
    function log(plot as Plot, settings as Settings, updateMs as Number, minute as Number) as Void {
        var done = plot.lastAction;
        var routine = (done == Plot.COPY || done == Plot.DIRECT) && plot.lastWalked == 0;
        if (done == Plot.NONE || plot.serial == loggedSerial || (routine && minute == loggedMinute)) {
            return;
        }
        loggedSerial = plot.serial;
        if (routine) {
            loggedMinute = minute;
        }
        var stats = System.getSystemStats();
        var line = "HRT plot " + action(done) + ": plot " + plot.lastMs + " ms, update " + updateMs + " ms, used "
            + stats.usedMemory + " of " + stats.totalMemory + " B, buffer " + plot.bufferBytes + " B";
        line += ", walked " + plot.lastWalked + " in " + plot.readMs + " ms, built " + plot.lastBuilt
            + " minutes, drew " + plot.lastBuckets + " buckets";
        if (done == Plot.REDRAW || done == Plot.READ) {
            var d = plot.data();
            line += "; " + name(Settings.PLOT, settings.plot) + ", " + name(Settings.PERIOD, settings.period) + ", "
                + name(Settings.LAYOUT, settings.layout) + ", " + name(Settings.THEME, settings.theme) + ", "
                + name(Settings.COLOURS, settings.colours);
            if (settings.plot == Settings.PLOT_DISTRIBUTION) {
                line += ", " + name(Settings.BANDS, settings.bands) + ", " + name(Settings.DIST_RANGE, settings.distRange);
            }
            if (d == null) {
                line += ", no data yet";
            } else {
                var filled = 0;
                for (var k = 0; k < d.means.size(); k++) {
                    if (d.means[k] != 0) {
                        filled++;
                    }
                }
                var sc = Timeline.scale(d.lowest, d.highest, d.isEmpty());
                line += ", " + d.window.n + " buckets, " + filled + " with data, " + d.minutes + " minutes, "
                    + d.lowest + " to " + d.highest + " bpm, scale " + sc[0] + " to " + sc[1]
                    + ", ends " + plot.lastEnds[0] + " / " + plot.lastEnds[1];
            }
        }
        System.println(line);
    }

}
