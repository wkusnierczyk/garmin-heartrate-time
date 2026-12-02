import Toybox.Lang;


// The face's settings (DESIGN.md §15.1) and the one function that decides what is drawn
// from them (§2): the stored settings and the edition go through derive(), and everything
// else reads its result. The simulator's derive() is the reference.
//
// 0.1.0 so far reads two of them from the property table, the date and the seconds, which
// the line needs; the rest stand at their defaults until the settings menu (#18) brings
// their properties, and are here so that derive() is whole and Lite's rules are in one place.
class Settings {

    // The property keys read so far.
    static const SHOW_DATE = "showDate";
    static const SHOW_SECONDS = "showSeconds";

    // The values of the list settings the rules below name.
    enum {
        PLOT_TIMELINE,
        PLOT_DISTRIBUTION
    }
    static const PERIOD_LAST_24H = 2;
    static const DIST_RANGE_FIXED = 0;

    // §15.1's defaults.
    var plot as Number = PLOT_TIMELINE;
    var period as Number = PERIOD_LAST_24H;
    var theme as Number = 0;
    var bands as Number = 0;
    var distRange as Number = DIST_RANGE_FIXED;
    var showStats as Boolean = false;
    var statColours as Boolean = false;
    var layout as Number = Layout.CENTRE;
    var colours as Number = Colours.EMBER;
    var rangeArc as Boolean = false;
    var rangeArcEnds as Number = 0;
    var showDate as Boolean = true;
    var showSeconds as Boolean = false;

    function initialize() {
    }

    // The stored settings: the properties there are, and the default for each one that is
    // missing or of another type. Lite declares neither of the two, so it reads the defaults
    // here and derive() then fixes them.
    static function read() as Settings {
        var s = new Settings();
        s.showDate = PropertyUtils.getBoolean(SHOW_DATE, s.showDate);
        s.showSeconds = PropertyUtils.getBoolean(SHOW_SECONDS, s.showSeconds);
        return s;
    }

    // What is drawn: a copy of the stored settings with what the edition fixes. Lite has
    // the last 24 hours, Ember, no date, no seconds, low / avg / high always shown and
    // uncoloured, the fixed distribution range and no range arc, and its layout follows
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
        o.showSeconds = stored.showSeconds;
        if (!premium) {
            o.period = PERIOD_LAST_24H;
            o.colours = Colours.EMBER;
            o.showDate = false;
            o.showSeconds = false;
            o.showStats = true;
            o.statColours = false;
            o.distRange = DIST_RANGE_FIXED;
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
