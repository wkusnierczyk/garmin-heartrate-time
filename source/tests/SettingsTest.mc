using Toybox.Application.Properties;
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
        Test.assertMessage(o.showDate && o.statColours && o.rangeArc && !o.showStats,
            "every switch as stored");
        return true;
    }

    (:test)
    static function liteFixesWhatItDoesNotOffer(logger as Test.Logger) as Boolean {
        var stored = everythingOn();
        var o = Settings.derive(stored, false);
        Test.assertMessage(!o.showDate, "Lite has no date");
        Test.assertMessage(o.showStats, "Lite always shows low / avg / high");
        Test.assertMessage(!o.statColours, "uncoloured");
        Test.assertMessage(!o.rangeArc, "Lite has no range arc");
        Test.assertEqual(o.rangeArcEnds, 0);
        Test.assertEqual(o.period, Settings.PERIOD_LAST_24H);
        Test.assertEqual(o.colours, Colours.EMBER);
        Test.assertEqual(o.distRange, Distribution.FIXED);
        Test.assertEqualMessage(o.theme, 1, "the timeline theme is Lite's to choose");
        Test.assertEqualMessage(o.bands, 1, "and the distribution's bands");
        Test.assertEqualMessage(o.layout, Layout.GAUGE, "Lite's timeline is the gauge");
        Test.assertMessage(stored.showDate && stored.period == 3 && stored.layout == Layout.CENTRE,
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
        Test.assertMessage(!o.showDate, "as Lite, no date, whatever is stored");
        return true;
    }

}


// Lite does not declare Premium's date setting (DESIGN.md §15.3): it reads as its default,
// and the read does not fail, since the table itself is there. The seconds are gone (#43).
(:test :lite)
function liteDeclaresNeitherTheDateNorTheSeconds(logger as Test.Logger) as Boolean {
    Test.assertEqualMessage(PropertyUtils.getPropertyElseDefault(Settings.SHOW_DATE, "missing"), "missing",
        "showDate is not in Lite's property table");
    Test.assertEqualMessage(PropertyUtils.getPropertyElseDefault("showSeconds", "missing"), "missing",
        "showSeconds is in no property table");
    var s = Settings.read();
    Test.assertMessage(s.showDate, "so Lite reads the default");
    return true;
}


// A list setting outside its list, or of another type, is read as the default (§15.1).
(:test)
function aChoiceOutsideItsListIsTheDefault(logger as Test.Logger) as Boolean {
    Test.assertEqualMessage(PropertyUtils.getChoice("noSuchSetting", 2, 4), 2, "a missing key");
    Test.assertEqualMessage(PropertyUtils.getChoice("settingsSchema", 0, 1), 0, "1 is outside 0 to 0");
    Test.assertEqualMessage(PropertyUtils.getChoice("settingsSchema", 0, 2), 1, "and inside 0 to 1");
    return true;
}

// The timeline's theme is Lite's and Premium's; its period, layout and colours Premium's alone
// (#16), and so is the distribution's range (#17): Lite's table does not have them, and reads
// their defaults. The development build has
// Premium's resources.
(:test)
function everyEditionDeclaresTheTheme(logger as Test.Logger) as Boolean {
    Test.assertMessage(PropertyUtils.getPropertyElseDefault(Settings.THEME, "missing") instanceof Lang.Number,
        "the theme is in every table");
    // The plot and the distribution's bands too (#17): Lite's settings.
    Test.assertMessage(PropertyUtils.getPropertyElseDefault(Settings.PLOT, "missing") instanceof Lang.Number
        && PropertyUtils.getPropertyElseDefault(Settings.BANDS, "missing") instanceof Lang.Number,
        "the plot and the bands are in every table");
    return true;
}

(:test :lite)
function liteDeclaresNoPeriodLayoutOrColours(logger as Test.Logger) as Boolean {
    return TimelineSettings.declared(false);
}

(:test :premium)
function premiumDeclaresPeriodLayoutAndColours(logger as Test.Logger) as Boolean {
    return TimelineSettings.declared(true);
}

(:test :dev)
function theDevelopmentBuildDeclaresPeriodLayoutAndColours(logger as Test.Logger) as Boolean {
    return TimelineSettings.declared(true);
}

(:test)
class TimelineSettings {

    static function declared(want as Boolean) as Boolean {
        var keys = [Settings.PERIOD, Settings.LAYOUT, Settings.COLOURS, Settings.DIST_RANGE] as Array<String>;
        for (var i = 0; i < keys.size(); i++) {
            var declared = PropertyUtils.getPropertyElseDefault(keys[i], "missing") instanceof Lang.Number;
            Test.assertEqualMessage(declared, want, keys[i] + (want ? " must" : " must not") + " be in this edition's table");
        }
        return true;
    }

}


// Low / avg / high's two settings (#48) are Premium's: Lite declares neither, reads their
// defaults, and derives the line shown and uncoloured.
(:test :lite)
function liteDeclaresNeitherOfLowAvgHighsSettings(logger as Test.Logger) as Boolean {
    Test.assertEqualMessage(PropertyUtils.getPropertyElseDefault(Settings.SHOW_STATS, "missing"), "missing",
        "showStats is not in Lite's property table");
    Test.assertEqualMessage(PropertyUtils.getPropertyElseDefault(Settings.STAT_COLOURS, "missing"), "missing",
        "statColours is not in Lite's property table");
    var s = Settings.read();
    Test.assertMessage(!s.showStats && !s.statColours, "so Lite reads the defaults");
    var o = Settings.derive(s, false);
    Test.assertMessage(o.showStats && !o.statColours, "and draws it, uncoloured");
    return true;
}


// Premium declares both, as booleans, and draws what is stored.
(:test :premium)
function premiumDeclaresLowAvgHighsSettings(logger as Test.Logger) as Boolean {
    Test.assertMessage(PropertyUtils.getPropertyElseDefault(Settings.SHOW_STATS, "missing") instanceof Lang.Boolean,
        "showStats is a boolean in Premium's property table");
    Test.assertMessage(PropertyUtils.getPropertyElseDefault(Settings.STAT_COLOURS, "missing") instanceof Lang.Boolean,
        "and statColours");
    var s = Settings.read();
    var o = Settings.derive(s, true);
    Test.assertMessage(o.showStats == s.showStats && o.statColours == s.statColours, "Premium draws them as stored");
    return true;
}


// Settings.read reads low / avg / high's two properties (#48) where they are declared (Premium and
// the development build): each set to the value that is not its default, read back, and restored.
// Lite declares neither (liteDeclaresNeitherOfLowAvgHighsSettings).
(:test)
function settingsReadsLowAvgHighsTwoProperties(logger as Test.Logger) as Boolean {
    var keys = [Settings.SHOW_STATS, Settings.STAT_COLOURS] as Array<String>;
    var was = [] as Array<Boolean>;
    for (var i = 0; i < keys.size(); i++) {
        var v = PropertyUtils.getPropertyElseDefault(keys[i], "missing");
        if (!(v instanceof Lang.Boolean)) {
            logger.debug(keys[i] + " is not declared here (Lite): nothing to read");
            return true;
        }
        was.add(v as Boolean);
    }
    var ok = true;
    for (var pass = 0; pass < 2; pass++) {
        var on = (pass == 0);
        Properties.setValue(Settings.SHOW_STATS, on);
        Properties.setValue(Settings.STAT_COLOURS, !on);
        var s = Settings.read();
        if (s.showStats != on || s.statColours != !on) {
            ok = false;
            logger.error("set " + on + " and " + !on + ", read " + s.showStats + " and " + s.statColours);
        }
    }
    for (var i = 0; i < keys.size(); i++) {
        Properties.setValue(keys[i], was[i]);
    }
    Test.assertMessage(ok, "Settings.read reads showStats and statColours as stored");
    return true;
}
