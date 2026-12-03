using Toybox.Application;
using Toybox.Application.Properties;
using Toybox.Graphics;
using Toybox.Math;
using Toybox.Test;
using Toybox.WatchUi;

import Toybox.Lang;


// What a row drew, through the painter: the texts, the fills and the polygons, each with its
// colour.
(:test)
class RecordingPainter extends MenuPainter {

    var texts as Array<String> = [] as Array<String>;
    var textColours as Array<Number> = [] as Array<Number>;
    var textX as Array<Number> = [] as Array<Number>;
    var fills as Array<Number> = [] as Array<Number>;
    var polygons as Array<Array<Graphics.Point2D> > = [] as Array<Array<Graphics.Point2D> >;
    var polygonColours as Array<Number> = [] as Array<Number>;

    function initialize() {
        MenuPainter.initialize();
    }

    function fill(dc as Graphics.Dc, x as Number, y as Number, w as Number, h as Number, colour as Number) as Void {
        fills.add(colour);
    }

    function text(dc as Graphics.Dc, x as Number, top as Number, font as Graphics.FontType, text as String,
        colour as Number) as Void {
        texts.add(text);
        textColours.add(colour);
        textX.add(x);
    }

    function polygon(dc as Graphics.Dc, points as Array<Graphics.Point2D>, colour as Number) as Void {
        polygons.add(points);
        polygonColours.add(colour);
    }

}


// The settings menu (DESIGN.md §15.2, §15.3; #18): its rows, their order, their values, what
// select does, which rows Lite locks and how a locked row is drawn.
(:test)
class SettingsMenuTest {

    // §15.1's order, spelt out.
    static function designOrder() as Array<String> {
        return ["plot", "period", "theme", "bands", "distRange", "showStats", "statColours", "layout", "colours",
            "rangeArc", "rangeArcEnds", "showDate", "recordHistory", "clearHistory"] as Array<String>;
    }

    static function designLocked() as Array<String> {
        return ["period", "distRange", "showStats", "statColours", "layout", "colours", "rangeArc", "rangeArcEnds",
            "showDate"] as Array<String>;
    }

    (:test)
    static function theRowsAreTheDesignsInItsOrder(logger as Test.Logger) as Boolean {
        var keys = MenuRows.keys();
        var want = designOrder();
        Test.assertEqualMessage(keys.size(), want.size(), "fourteen rows");
        for (var i = 0; i < want.size(); i++) {
            Test.assertMessage(want[i].equals(keys[i]), "row " + i + " is " + want[i]);
        }
        return true;
    }

    // Lite locks exactly what it fixes (§15.3); Premium locks nothing.
    (:test)
    static function liteLocksWhatItFixesAndPremiumNothing(logger as Test.Logger) as Boolean {
        var keys = MenuRows.keys();
        var locked = designLocked();
        for (var i = 0; i < keys.size(); i++) {
            Test.assertEqualMessage(MenuRows.locked(keys[i], false), locked.indexOf(keys[i]) >= 0,
                keys[i] + " in Lite");
            Test.assertMessage(!MenuRows.locked(keys[i], true), keys[i] + " is open in Premium");
        }
        return true;
    }

    // Every row has a name, and a name for each of its values, which load; a switch's are Off
    // and On, and the action has none.
    (:test)
    static function everyRowHasItsNameAndItsValues(logger as Test.Logger) as Boolean {
        var keys = MenuRows.keys();
        for (var i = 0; i < keys.size(); i++) {
            var key = keys[i];
            var name = Application.loadResource(MenuRows.nameOf(key)) as String;
            Test.assertMessage(name.length() > 0, key + " has a name");
            var labels = MenuRows.labelsOf(key);
            Test.assertEqualMessage(labels.size(), MenuRows.count(key), key + " has a name per value");
            for (var j = 0; j < labels.size(); j++) {
                Test.assertMessage((Application.loadResource(labels[j]) as String).length() > 0, key + " value " + j);
            }
            if (MenuRows.kindOf(key) == MenuRows.SWITCH) {
                Test.assertEqual(Application.loadResource(labels[0]) as String, "Off");
                Test.assertEqual(Application.loadResource(labels[1]) as String, "On");
            }
        }
        Test.assertEqual(Application.loadResource(MenuRows.nameOf(Settings.SHOW_STATS)) as String, "Low/avg/high");
        Test.assertEqual(Application.loadResource(MenuRows.labelsOf(Settings.PERIOD)[2]) as String, "Last 24 h");
        Test.assertEqual(Application.loadResource(MenuRows.labelsOf(Settings.COLOURS)[1]) as String, "Zones");
        Test.assertEqual(Application.loadResource(MenuRows.labelsOf(Settings.RANGE_ARC_ENDS)[2]) as String, "Adaptive");
        Test.assertEqualMessage(MenuRows.kindOf(Settings.CLEAR_HISTORY), MenuRows.ACTION, "Clear history acts");
        Test.assertEqualMessage(MenuRows.count(Settings.CLEAR_HISTORY), 0, "and has no value");
        return true;
    }

    // Select steps a list to its next value, after the last back to the first, and flips a
    // switch; the action has no next value.
    (:test)
    static function selectStepsAListAndFlipsASwitch(logger as Test.Logger) as Boolean {
        var s = new Settings();
        Test.assertEqualMessage(MenuRows.next(Settings.PLOT, s), 1, "the timeline to the distribution");
        s.plot = 1;
        Test.assertEqualMessage(MenuRows.next(Settings.PLOT, s), 0, "and back");
        s.period = 3;
        Test.assertEqualMessage(MenuRows.next(Settings.PERIOD, s), 0, "the week to the hour");
        s.rangeArcEnds = 1;
        Test.assertEqualMessage(MenuRows.next(Settings.RANGE_ARC_ENDS, s), 2, "50 to 170 to adaptive");
        Test.assertEqualMessage(MenuRows.next(Settings.SHOW_DATE, s), 0, "the date, on by default, off");
        Test.assertEqualMessage(MenuRows.next(Settings.SHOW_STATS, s), 1, "low / avg / high, off by default, on");
        Test.assertEqualMessage(MenuRows.next(Settings.RECORD_HISTORY, s), 0, "recording, on by default, off");
        Test.assertEqualMessage(MenuRows.next(Settings.CLEAR_HISTORY, s), -1, "Clear history steps nothing");
        return true;
    }

    // A row shows the derived value (§15.2): in Lite, a locked row the value Lite uses, whatever
    // is stored.
    (:test)
    static function aLockedRowShowsWhatLiteUses(logger as Test.Logger) as Boolean {
        var stored = SettingsTest.everythingOn();
        var lite = Settings.derive(stored, false);
        Test.assertEqualMessage(MenuRows.value(Settings.PERIOD, lite), 2, "Last 24 h");
        Test.assertEqualMessage(MenuRows.value(Settings.SHOW_DATE, lite), 0, "no date");
        Test.assertEqualMessage(MenuRows.value(Settings.SHOW_STATS, lite), 1, "low / avg / high on");
        Test.assertEqualMessage(MenuRows.value(Settings.LAYOUT, lite), 1, "the timeline as the gauge");
        Test.assertEqualMessage(MenuRows.value(Settings.COLOURS, lite), 0, "Ember");
        Test.assertEqualMessage(MenuRows.value(Settings.THEME, lite), 1, "the theme as stored: Lite's to choose");
        var premium = Settings.derive(stored, true);
        Test.assertEqualMessage(MenuRows.value(Settings.PERIOD, premium), 3, "Premium shows the week stored");
        Test.assertEqualMessage(MenuRows.value(Settings.COLOURS, premium), Colours.ICE, "and Ice");
        Test.assertEqualMessage(MenuRows.value(Settings.CLEAR_HISTORY, premium), -1, "the action shows no value");
        return true;
    }

    // The menu this build shows: the fourteen rows in order, locked as its edition locks them,
    // each with its name and the value it shows.
    (:test)
    static function theMenuHasTheRowsOfThisEdition(logger as Test.Logger) as Boolean {
        var menu = SettingsMenu.build();
        var keys = MenuRows.keys();
        var premium = Edition.isPremium();
        var drawn = Settings.derive(Settings.read(), premium);
        for (var i = 0; i < keys.size(); i++) {
            var row = menu.getItem(i) as SettingsMenuItem?;
            Test.assertMessage(row != null, "row " + i);
            if (row != null) {
                Test.assertMessage(keys[i].equals(row.getId()), "row " + i + " is " + keys[i]);
                Test.assertEqualMessage(row.locked, MenuRows.locked(keys[i], premium), keys[i] + " locked as the edition locks it");
                Test.assertEqual(row.label, Application.loadResource(MenuRows.nameOf(keys[i])) as String);
                var v = MenuRows.value(keys[i], drawn);
                var want = (v < 0) ? "" : Application.loadResource(MenuRows.labelsOf(keys[i])[v]) as String;
                Test.assertEqualMessage(row.value, want, keys[i] + " shows the value drawn");
            }
        }
        Test.assertMessage(menu.getItem(keys.size()) == null, "no other row");
        SettingsMenu.close();
        return true;
    }

    // Clear history opens a confirmation in every edition; no other row opens anything.
    (:test)
    static function onlyClearHistoryAsks(logger as Test.Logger) as Boolean {
        var keys = MenuRows.keys();
        for (var i = 0; i < keys.size(); i++) {
            var page = SettingsMenu.pageFor(keys[i]);
            Test.assertEqualMessage(page != null, keys[i].equals(Settings.CLEAR_HISTORY), keys[i] + " opens a page");
        }
        return true;
    }

    // Select on an open row writes it and the row shows it; on a locked one nothing is written.
    // What was stored is put back.
    (:test)
    static function selectWritesAnOpenRowOnly(logger as Test.Logger) as Boolean {
        var theme = PropertyUtils.getChoice(Settings.THEME, 0, 2);
        var menu = SettingsMenu.build();
        var row = menu.getItem(menu.findItemById(Settings.THEME)) as SettingsMenuItem?;
        Test.assertMessage(SettingsMenu.step(Settings.THEME), "the theme is open in every edition");
        Test.assertEqual(PropertyUtils.getChoice(Settings.THEME, 0, 2), 1 - theme);
        if (row != null) {
            Test.assertEqualMessage(row.value, (theme == 0) ? "Curve" : "Bars", "and its row shows it at once");
        }
        Test.assertMessage(SettingsMenu.step(Settings.THEME), "and back");
        Test.assertEqual(PropertyUtils.getChoice(Settings.THEME, 0, 2), theme);
        Test.assertMessage(!SettingsMenu.step(Settings.CLEAR_HISTORY), "Clear history is never stepped");
        if (!Edition.isPremium()) {
            Test.assertMessage(!SettingsMenu.step(Settings.PERIOD), "a locked row writes nothing");
        }
        SettingsMenu.close();
        return true;
    }

    // A locked row: its two texts, dimmed, and the amber star at its right; no other text, no
    // "Premium" (owner, 2026-12-03). An open row has no star; a focused one its band and bar.
    (:test)
    static function aLockedRowIsDimmedAndStarred(logger as Test.Logger) as Boolean {
        var dc = (Graphics.createBufferedBitmap({:width => 64, :height => 64}).get() as Graphics.BufferedBitmap).getDc();
        var s = SettingsMenu.side();
        var p = new RecordingPainter();
        SettingsMenu.drawRow(dc, p, "Period", "Last 24 h", true, false);
        Test.assertEqualMessage(p.texts.size(), 2, "the label and the value, nothing else");
        Test.assertMessage("Period".equals(p.texts[0]) && "Last 24 h".equals(p.texts[1]), "in that order");
        var mip = SettingsMenu.mip;
        var dimmed = MenuLook.textColours(true, false, mip);
        Test.assertMessage(p.textColours[0] == dimmed[0] && p.textColours[1] == dimmed[1], "both dimmed");
        Test.assertMessage(dimmed[0] != MenuLook.textColours(false, false, mip)[0] || mip, "dimmer than an open row's");
        Test.assertEqualMessage(p.polygons.size(), 1, "one star");
        // The design's figures as literals (§15.3; the simulator's drawMenu), not the code's
        // constants: the star amber #FFB020 (#FFAA00 on MIP), its right point at x 346 of 416
        // (0.832), its top point 10 above the label's baseline at 28 (0.0673); a locked label
        // white at 35 % and its value the dim colour at 35 %.
        Test.assertEqualMessage(MenuLook.star(false), 0xFFB020, "the star is #FFB020");
        Test.assertEqualMessage(MenuLook.star(true), 0xFFAA00, "and #FFAA00 on MIP");
        Test.assertEqualMessage(p.polygonColours[0], mip ? 0xFFAA00 : 0xFFB020, "drawn so");
        var lockedColours = MenuLook.textColours(true, false, false);
        Test.assertMessage(lockedColours[0] == 0x595959 && lockedColours[1] == 0x323634, "dimmed to 35 %");
        var star = p.polygons[0];
        Test.assertEqualMessage(star.size(), 10, "five points");
        var right = -1;
        var top = 100000;
        for (var i = 0; i < star.size(); i++) {
            if (star[i][0] > right) {
                right = star[i][0].toNumber();
            }
            if (star[i][1] < top) {
                top = star[i][1].toNumber();
            }
        }
        Test.assertEqualMessage(right, Math.round(0.832 * s).toNumber(), "its right point at 0.832 of s");
        Test.assertEqualMessage(top, Math.round(28.0 / 416 * s).toNumber() - Math.round(10.0 / 416 * s).toNumber(),
            "its top point 10 above the label's baseline at 28");
        var cx = Geometry.len(MenuLook.STAR_X, s);
        var r = Geometry.len(MenuLook.STAR_R, s);
        for (var i = 0; i < star.size(); i++) {
            var x = star[i][0];
            if (x < cx - r || x > cx + r) {
                Test.assertMessage(false, "the star stands at its place, x " + x);
            }
        }
        Test.assertMessage(cx - r > p.textX[0] + s / 3, "at the row's right, clear of the texts' start");

        p = new RecordingPainter();
        SettingsMenu.drawRow(dc, p, "Plot", "Timeline", false, false);
        Test.assertEqualMessage(p.polygons.size(), 0, "an open row has no star");
        Test.assertEqualMessage(p.textColours[0], MenuLook.textColours(false, false, mip)[0], "and is not dimmed");

        p = new RecordingPainter();
        SettingsMenu.drawRow(dc, p, "Clear history", "", false, true);
        Test.assertEqualMessage(p.texts.size(), 1, "no value under the action");
        Test.assertMessage(p.fills.indexOf(MenuLook.bar(mip)) >= 0, "the focused row's bar");
        SettingsMenu.close();
        return true;
    }

}
