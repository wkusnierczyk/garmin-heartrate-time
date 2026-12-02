using Toybox.Test;

import Toybox.Lang;


// Settings.derive against DESIGN.md §2 and the simulator's derive().
(:test)
class SettingsTest {

    // Everything a wearer could have set that Lite does not offer.
    static function everythingOn() as Settings {
        var s = new Settings();
        s.plot = Settings.PLOT_TIMELINE;
        s.period = 3;
        s.theme = 1;
        s.bands = 1;
        s.distRange = 1;
        s.showStats = false;
        s.statColours = true;
        s.layout = Layout.CENTRE;
        s.colours = Colours.ICE;
        s.rangeArc = true;
        s.rangeArcEnds = 2;
        s.showDate = true;
        s.showSeconds = true;
        return s;
    }

    (:test)
    static function theDefaultsAreTheDesigns(logger as Test.Logger) as Boolean {
        var s = new Settings();
        Test.assertEqual(s.plot, Settings.PLOT_TIMELINE);
        Test.assertEqual(s.period, 2);
        Test.assertEqual(s.layout, Layout.CENTRE);
        Test.assertEqual(s.colours, Colours.EMBER);
        Test.assertMessage(s.showDate, "the date is on by default");
        Test.assertMessage(!s.showSeconds, "the seconds are off by default");
        Test.assertMessage(!s.showStats, "low / avg / high is hidden by default");
        return true;
    }

    (:test)
    static function premiumDrawsWhatIsStored(logger as Test.Logger) as Boolean {
        var o = Settings.derive(everythingOn(), true);
        Test.assertEqual(o.period, 3);
        Test.assertEqual(o.theme, 1);
        Test.assertEqual(o.bands, 1);
        Test.assertEqual(o.distRange, 1);
        Test.assertEqual(o.colours, Colours.ICE);
        Test.assertEqual(o.rangeArcEnds, 2);
        Test.assertEqual(o.layout, Layout.CENTRE);
        Test.assertMessage(o.showDate && o.showSeconds && o.statColours && o.rangeArc && !o.showStats,
            "every switch as stored");
        return true;
    }

    (:test)
    static function liteFixesWhatItDoesNotOffer(logger as Test.Logger) as Boolean {
        var stored = everythingOn();
        var o = Settings.derive(stored, false);
        Test.assertMessage(!o.showDate, "Lite has no date");
        Test.assertMessage(!o.showSeconds, "Lite has no seconds");
        Test.assertMessage(o.showStats, "Lite always shows low / avg / high");
        Test.assertMessage(!o.statColours, "uncoloured");
        Test.assertMessage(!o.rangeArc, "Lite has no range arc");
        Test.assertEqual(o.rangeArcEnds, 0);
        Test.assertEqual(o.period, Settings.PERIOD_LAST_24H);
        Test.assertEqual(o.colours, Colours.EMBER);
        Test.assertEqual(o.distRange, Settings.DIST_RANGE_FIXED);
        Test.assertEqualMessage(o.theme, 1, "the timeline theme is Lite's to choose");
        Test.assertEqualMessage(o.bands, 1, "and the distribution's bands");
        Test.assertEqualMessage(o.layout, Layout.GAUGE, "Lite's timeline is the gauge");
        Test.assertMessage(stored.showDate && stored.showSeconds && stored.period == 3 && stored.layout == Layout.CENTRE,
            "the stored settings are left as they were: a move to Premium finds them");
        return true;
    }

    (:test)
    static function theGaugeIsForTheTimelineOnly(logger as Test.Logger) as Boolean {
        var s = everythingOn();
        s.plot = Settings.PLOT_DISTRIBUTION;
        s.layout = Layout.GAUGE;
        Test.assertEqualMessage(Settings.derive(s, true).layout, Layout.CENTRE, "Premium's distribution is in the centre");
        Test.assertEqualMessage(Settings.derive(s, false).layout, Layout.CENTRE, "and Lite's");
        s.plot = Settings.PLOT_TIMELINE;
        Test.assertEqualMessage(Settings.derive(s, true).layout, Layout.GAUGE, "Premium's timeline may be the gauge");
        return true;
    }

    // What is read is a boolean whatever the table holds, and what Lite derives from it is
    // off, in every build.
    (:test)
    static function whatIsReadDerivesToOffInLite(logger as Test.Logger) as Boolean {
        var o = Settings.derive(Settings.read(), false);
        Test.assertMessage(!o.showDate && !o.showSeconds, "as Lite, no date and no seconds, whatever is stored");
        return true;
    }

}


// Lite declares neither of the two Premium settings (DESIGN.md §15.3): each reads as its
// default, and the read does not fail, since the table itself is there.
(:test :lite)
function liteDeclaresNeitherTheDateNorTheSeconds(logger as Test.Logger) as Boolean {
    Test.assertEqualMessage(PropertyUtils.getPropertyElseDefault(Settings.SHOW_DATE, "missing"), "missing",
        "showDate is not in Lite's property table");
    Test.assertEqualMessage(PropertyUtils.getPropertyElseDefault(Settings.SHOW_SECONDS, "missing"), "missing",
        "showSeconds is not in Lite's property table");
    var s = Settings.read();
    Test.assertMessage(s.showDate && !s.showSeconds, "so Lite reads the defaults");
    return true;
}
