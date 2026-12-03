using Toybox.Application.Properties;
using Toybox.System;

import Toybox.Lang;


// The plot's settings in the development menu (#16, #17), until the settings menu (#18) has
// them, in DESIGN.md §15.1's order: the plot, the theme and the distribution's bands, open in
// both editions; the period, the distribution's range, the layout and the colours, Premium's.
// Each row shows the
// derived value (DESIGN.md §15.2) and select steps it to the next; as Lite a Premium row reads
// what Lite draws, marked as Premium's, and select does nothing. And the plot's measurements,
// logged from DevView: what each update did with the plot and what it cost (#16).
module DevPlot {

    // The rows' labels, which are their ids. Not the bare setting names: Period, Layout and
    // Colours are module names too, which a store build's symbols hold (check-dev-leak).
    const KIND = "Plot shown";
    const THEME = "Plot theme";
    const PERIOD = "Plot period";
    const BANDS = "Plot bands";
    const RANGE = "Plot range";
    const LAYOUT = "Plot layout";
    const COLOURS = "Plot colours";
    const ROWS = [KIND, PERIOD, THEME, BANDS, RANGE, LAYOUT, COLOURS] as Array<String>;

    // The values' names, one literal each: the strings of a literal array are not held in the
    // binary as check-dev-leak looks for them.
    // "The timeline" and "The distribution", not the bare words: Timeline is a module name.
    function name(id as String, value as Number) as String {
        if (KIND.equals(id)) {
            return (value == Settings.PLOT_DISTRIBUTION) ? "The distribution" : "The timeline";
        }
        if (BANDS.equals(id)) {
            return (value == Distribution.ZONES) ? "Zones" : "10 bpm";
        }
        if (RANGE.equals(id)) {
            return (value == Distribution.ADAPTIVE) ? "Adaptive" : "Fixed";
        }
        if (THEME.equals(id)) {
            return (value == 1) ? "Curve" : "Bars";
        }
        if (PERIOD.equals(id)) {
            if (value == Period.HOUR) {
                return "Hour";
            }
            if (value == Period.DAY) {
                return "Day";
            }
            return (value == Period.WEEK) ? "Week" : "Last 24 h";
        }
        if (LAYOUT.equals(id)) {
            return (value == Layout.GAUGE) ? "Plot as a gauge" : "Plot in the centre";
        }
        if (value == Colours.ZONES) {
            return "Zones";
        }
        if (value == Colours.ICE) {
            return "Ice";
        }
        return (value == Colours.MONO) ? "Mono" : "Ember";
    }

    // How many values a row has.
    function count(id as String) as Number {
        if (PERIOD.equals(id) || COLOURS.equals(id)) {
            return 4;
        }
        return 2;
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

    // The property behind a row, or null for another row.
    function key(id as Object?) as String? {
        if (KIND.equals(id)) {
            return Settings.PLOT;
        }
        if (BANDS.equals(id)) {
            return Settings.BANDS;
        }
        if (RANGE.equals(id)) {
            return Settings.DIST_RANGE;
        }
        if (THEME.equals(id)) {
            return Settings.THEME;
        }
        if (PERIOD.equals(id)) {
            return Settings.PERIOD;
        }
        if (LAYOUT.equals(id)) {
            return Settings.LAYOUT;
        }
        if (COLOURS.equals(id)) {
            return Settings.COLOURS;
        }
        return null;
    }

    // Whether Lite locks the row (§15.3): all but the plot, the theme and the bands.
    function locked(id as String, premium as Boolean) as Boolean {
        return !premium && !THEME.equals(id) && !KIND.equals(id) && !BANDS.equals(id);
    }

    // The value drawn, from the derived settings.
    function value(id as String, drawn as Settings) as Number {
        if (KIND.equals(id)) {
            return drawn.plot;
        }
        if (BANDS.equals(id)) {
            return drawn.bands;
        }
        if (RANGE.equals(id)) {
            return drawn.distRange;
        }
        if (THEME.equals(id)) {
            return drawn.theme;
        }
        if (PERIOD.equals(id)) {
            return drawn.period;
        }
        return LAYOUT.equals(id) ? drawn.layout : drawn.colours;
    }

    // What a row reads under its label.
    function label(id as String, premium as Boolean) as String {
        var drawn = Settings.derive(Settings.read(), premium);
        var text = name(id, value(id, drawn));
        return locked(id, premium) ? text + ": Premium only" : text;
    }

    // Steps a row's stored value to the next, after the last back to the first, and tells the
    // face. A locked row writes nothing.
    function step(id as String) as Void {
        var premium = Edition.isPremium();
        var k = key(id);
        if (k == null || locked(id, premium)) {
            return;
        }
        var n = count(id);
        var stored = PropertyUtils.getChoice(k, defaultOf(id), n);
        try {
            Properties.setValue(k, (stored + 1) % n);
        } catch (e) {
        }
        Face.settingsChanged();
    }

    // A row's default (§15.1): the last 24 hours for the period, the first value otherwise.
    function defaultOf(id as String) as Number {
        return PERIOD.equals(id) ? Period.LAST_24H : 0;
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
            line += "; " + name(KIND, settings.plot) + ", " + name(PERIOD, settings.period) + ", "
                + name(LAYOUT, settings.layout) + ", " + name(THEME, settings.theme) + ", "
                + name(COLOURS, settings.colours);
            if (settings.plot == Settings.PLOT_DISTRIBUTION) {
                line += ", " + name(BANDS, settings.bands) + ", " + name(RANGE, settings.distRange);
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
