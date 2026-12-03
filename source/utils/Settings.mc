import Toybox.Lang;


// The face's settings (DESIGN.md §15.1) and the one function that decides what is drawn
// from them (§2): the stored settings and the edition go through derive(), and everything
// else reads its result. The simulator's derive() is the reference.
//
// 0.1.0 so far reads ten of them from the property table: the date, which the line needs
// (the owner removed the seconds, #43), the timeline's theme, period, layout and colours
// (#16), the plot and the distribution's bands and range (#17), and whether low / avg / high
// is shown and coloured (#48). The rest stand at their
// defaults until the settings menu (#18) brings their properties, and are here so that
// derive() is whole and Lite's rules are in one place.
class Settings {

    // The property keys read so far. PLOT, THEME and BANDS are Lite's, declared in
    // resources/properties; the others are Premium's, declared in premium/resources-base, and
    // Lite reads their defaults.
    static const SHOW_DATE = "showDate";
    static const PLOT = "plot";
    static const THEME = "theme";
    static const BANDS = "bands";
    static const DIST_RANGE = "distRange";
    static const PERIOD = "period";
    static const LAYOUT = "layout";
    static const COLOURS = "colours";
    // Low / avg / high (#48): shown, and its symbols coloured. Premium's.
    static const SHOW_STATS = "showStats";
    static const STAT_COLOURS = "statColours";

    // The values of the list settings the rules below name.
    enum {
        PLOT_TIMELINE,
        PLOT_DISTRIBUTION
    }
    // The distribution's bands and range are Distribution's own values (BPM_10, ZONES; FIXED,
    // ADAPTIVE), not repeated here.
    static const PERIOD_LAST_24H = 2;

    // §15.1's defaults.
    var plot as Number = PLOT_TIMELINE;
    var period as Number = PERIOD_LAST_24H;
    var theme as Number = 0;
    var bands as Number = Distribution.BPM_10;
    var distRange as Number = Distribution.FIXED;
    var showStats as Boolean = false;
    var statColours as Boolean = false;
    var layout as Number = Layout.CENTRE;
    var colours as Number = Colours.EMBER;
    var rangeArc as Boolean = false;
    var rangeArcEnds as Number = 0;
    var showDate as Boolean = true;

    function initialize() {
    }

    // The stored settings: the properties there are, and the default for each one that is
    // missing, of another type or outside its list. Lite does not declare Premium's, so it
    // reads their defaults here and derive() then fixes them.
    static function read() as Settings {
        var s = new Settings();
        s.showDate = PropertyUtils.getBoolean(SHOW_DATE, s.showDate);
        s.plot = PropertyUtils.getChoice(PLOT, s.plot, 2);
        s.theme = PropertyUtils.getChoice(THEME, s.theme, 2);
        s.bands = PropertyUtils.getChoice(BANDS, s.bands, 2);
        s.distRange = PropertyUtils.getChoice(DIST_RANGE, s.distRange, 2);
        s.period = PropertyUtils.getChoice(PERIOD, s.period, 4);
        s.layout = PropertyUtils.getChoice(LAYOUT, s.layout, 2);
        s.colours = PropertyUtils.getChoice(COLOURS, s.colours, 4);
        s.showStats = PropertyUtils.getBoolean(SHOW_STATS, s.showStats);
        s.statColours = PropertyUtils.getBoolean(STAT_COLOURS, s.statColours);
        return s;
    }

    // What is drawn: a copy of the stored settings with what the edition fixes. Lite has
    // the last 24 hours, Ember, no date, low / avg / high always shown and uncoloured, the fixed distribution range and no range arc, and its layout follows
    // its plot: the timeline as the gauge, the distribution in the centre. In any edition
    // the gauge is for the timeline only.
    static function derive(stored as Settings, premium as Boolean) as Settings {
        var o = new Settings();
        o.plot = stored.plot;
        o.period = stored.period;
        o.theme = stored.theme;
        o.bands = stored.bands;
        o.distRange = stored.distRange;
        o.showStats = stored.showStats;
        o.statColours = stored.statColours;
        o.layout = stored.layout;
        o.colours = stored.colours;
        o.rangeArc = stored.rangeArc;
        o.rangeArcEnds = stored.rangeArcEnds;
        o.showDate = stored.showDate;
        if (!premium) {
            o.period = PERIOD_LAST_24H;
            o.colours = Colours.EMBER;
            o.showDate = false;
            o.showStats = true;
            o.statColours = false;
            o.distRange = Distribution.FIXED;
            o.rangeArc = false;
            o.rangeArcEnds = 0;
            o.layout = (o.plot == PLOT_TIMELINE) ? Layout.GAUGE : Layout.CENTRE;
        }
        if (o.plot == PLOT_DISTRIBUTION) {
            o.layout = Layout.CENTRE;
        }
        return o;
    }

}
