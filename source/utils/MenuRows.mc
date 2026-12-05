import Toybox.Lang;


// The settings menu's rows (DESIGN.md §15.2, §15.3; #18): which there are and in which order,
// what each one shows, what select does to it, and which ones Lite locks. The decisions only:
// SettingsMenu draws the rows and writes the properties.
//
// The phone's settings screens (resources and premium/resources-base settings.xml) list the
// same properties in the same order with the same names and values; tools/check-settings.py
// holds the two, and the properties' defaults, to DESIGN.md §15.1's table.
module MenuRows {

    // What select does to a row: steps a list to its next value, flips a switch, or, for Clear
    // history, asks first (§17.2).
    enum {
        LIST,
        SWITCH,
        ACTION
    }

    // The rows, each by the property it stands for, in §15.1's order (the simulator's
    // switches'). The same fifteen in every edition: Lite shows Premium's locked.
    function keys() as Array<String> {
        return [Settings.PLOT, Settings.PERIOD, Settings.THEME, Settings.BANDS, Settings.DIST_RANGE,
            Settings.SHOW_STATS, Settings.STAT_COLOURS, Settings.LAYOUT, Settings.INTERVAL_NAMES, Settings.COLOURS,
            Settings.RANGE_ARC, Settings.RANGE_ARC_ENDS, Settings.SHOW_DATE, Settings.RECORD_HISTORY,
            Settings.CLEAR_HISTORY] as Array<String>;
    }

    function kindOf(key as String) as Number {
        if (key.equals(Settings.CLEAR_HISTORY)) {
            return ACTION;
        }
        if (key.equals(Settings.SHOW_STATS) || key.equals(Settings.STAT_COLOURS) || key.equals(Settings.RANGE_ARC)
            || key.equals(Settings.SHOW_DATE) || key.equals(Settings.RECORD_HISTORY)) {
            return SWITCH;
        }
        return LIST;
    }

    // How many values a row has: a switch two, off and on; the action none.
    function count(key as String) as Number {
        if (key.equals(Settings.PERIOD) || key.equals(Settings.COLOURS)) {
            return 4;
        }
        if (key.equals(Settings.RANGE_ARC_ENDS)) {
            return 3;
        }
        return (kindOf(key) == ACTION) ? 0 : 2;
    }

    // Whether Lite locks the row (§15.3): every setting Lite fixes. Open in Lite: the plot, the
    // timeline's theme, the distribution's bands and the two rows about the recording. A locked
    // row reads its value then " · Premium" (#82) and does nothing on select (it is not dimmed:
    // the watch's menu cannot dim a row); nothing is locked in Premium.
    function locked(key as String, premium as Boolean) as Boolean {
        return !premium && !key.equals(Settings.PLOT) && !key.equals(Settings.THEME) && !key.equals(Settings.BANDS)
            && !key.equals(Settings.RECORD_HISTORY) && !key.equals(Settings.CLEAR_HISTORY);
    }

    // A row's value in a set of settings, as an index into labelsOf: a list's value, 0 for a
    // switch that is off and 1 for one that is on, and -1 for the action, which shows none.
    // Given the derived settings, it is what the row shows (§15.2); given the stored ones, what
    // select steps from.
    function value(key as String, s as Settings) as Number {
        if (key.equals(Settings.PLOT)) {
            return s.plot;
        }
        if (key.equals(Settings.PERIOD)) {
            return s.period;
        }
        if (key.equals(Settings.THEME)) {
            return s.theme;
        }
        if (key.equals(Settings.BANDS)) {
            return s.bands;
        }
        if (key.equals(Settings.DIST_RANGE)) {
            return s.distRange;
        }
        if (key.equals(Settings.LAYOUT)) {
            return s.layout;
        }
        if (key.equals(Settings.INTERVAL_NAMES)) {
            return s.intervalNames;
        }
        if (key.equals(Settings.COLOURS)) {
            return s.colours;
        }
        if (key.equals(Settings.RANGE_ARC_ENDS)) {
            return s.rangeArcEnds;
        }
        if (key.equals(Settings.CLEAR_HISTORY)) {
            return -1;
        }
        return switchOn(key, s) ? 1 : 0;
    }

    function switchOn(key as String, s as Settings) as Boolean {
        if (key.equals(Settings.SHOW_STATS)) {
            return s.showStats;
        }
        if (key.equals(Settings.STAT_COLOURS)) {
            return s.statColours;
        }
        if (key.equals(Settings.RANGE_ARC)) {
            return s.rangeArc;
        }
        if (key.equals(Settings.SHOW_DATE)) {
            return s.showDate;
        }
        return s.recordHistory;
    }

    // What select writes, from the stored settings: a list's next value, after the last back to
    // the first; a switch the other way. A value outside its list has been read as the default
    // (§15.1), so this steps from what the row showed.
    function next(key as String, stored as Settings) as Number {
        var n = count(key);
        return (n == 0) ? -1 : (value(key, stored) + 1) % n;
    }

    // The row's name: the phone's title for the same property.
    function nameOf(key as String) as ResourceId {
        if (key.equals(Settings.PLOT)) {
            return Rez.Strings.SettingPlot;
        }
        if (key.equals(Settings.PERIOD)) {
            return Rez.Strings.SettingPeriod;
        }
        if (key.equals(Settings.THEME)) {
            return Rez.Strings.SettingTheme;
        }
        if (key.equals(Settings.BANDS)) {
            return Rez.Strings.SettingBands;
        }
        if (key.equals(Settings.DIST_RANGE)) {
            return Rez.Strings.SettingDistRange;
        }
        if (key.equals(Settings.SHOW_STATS)) {
            return Rez.Strings.SettingShowStats;
        }
        if (key.equals(Settings.STAT_COLOURS)) {
            return Rez.Strings.SettingStatColours;
        }
        if (key.equals(Settings.LAYOUT)) {
            return Rez.Strings.SettingLayout;
        }
        if (key.equals(Settings.INTERVAL_NAMES)) {
            return Rez.Strings.SettingIntervalNames;
        }
        if (key.equals(Settings.COLOURS)) {
            return Rez.Strings.SettingColours;
        }
        if (key.equals(Settings.RANGE_ARC)) {
            return Rez.Strings.SettingRangeArc;
        }
        if (key.equals(Settings.RANGE_ARC_ENDS)) {
            return Rez.Strings.SettingRangeArcEnds;
        }
        if (key.equals(Settings.SHOW_DATE)) {
            return Rez.Strings.SettingShowDate;
        }
        if (key.equals(Settings.RECORD_HISTORY)) {
            return Rez.Strings.SettingRecordHistory;
        }
        return Rez.Strings.SettingClearHistory;
    }

    // The names of a row's values, index for index with value(): the phone's listEntry
    // strings, in the same order. Off and on for a switch; none for the action.
    function labelsOf(key as String) as Array<ResourceId> {
        if (key.equals(Settings.PLOT)) {
            return [Rez.Strings.PlotTimeline, Rez.Strings.PlotDistribution] as Array<ResourceId>;
        }
        if (key.equals(Settings.PERIOD)) {
            return [Rez.Strings.PeriodHour, Rez.Strings.PeriodDay, Rez.Strings.PeriodLast24h, Rez.Strings.PeriodWeek]
                as Array<ResourceId>;
        }
        if (key.equals(Settings.THEME)) {
            return [Rez.Strings.ThemeBars, Rez.Strings.ThemeCurve] as Array<ResourceId>;
        }
        if (key.equals(Settings.BANDS)) {
            return [Rez.Strings.Bands10, Rez.Strings.ValueZones] as Array<ResourceId>;
        }
        if (key.equals(Settings.DIST_RANGE)) {
            return [Rez.Strings.RangeFixed, Rez.Strings.ValueAdaptive] as Array<ResourceId>;
        }
        if (key.equals(Settings.LAYOUT)) {
            return [Rez.Strings.LayoutCentre, Rez.Strings.LayoutGauge] as Array<ResourceId>;
        }
        if (key.equals(Settings.INTERVAL_NAMES)) {
            return [Rez.Strings.NamesShort, Rez.Strings.NamesLong] as Array<ResourceId>;
        }
        if (key.equals(Settings.COLOURS)) {
            return [Rez.Strings.ColoursEmber, Rez.Strings.ValueZones, Rez.Strings.ColoursIce, Rez.Strings.ColoursMono]
                as Array<ResourceId>;
        }
        if (key.equals(Settings.RANGE_ARC_ENDS)) {
            return [Rez.Strings.ArcEnds40, Rez.Strings.ArcEnds50, Rez.Strings.ValueAdaptive] as Array<ResourceId>;
        }
        if (key.equals(Settings.CLEAR_HISTORY)) {
            return [] as Array<ResourceId>;
        }
        return [Rez.Strings.ValueOff, Rez.Strings.ValueOn] as Array<ResourceId>;
    }

}
