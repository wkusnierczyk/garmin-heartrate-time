using Toybox.Application;
using Toybox.Application.Properties;
using Toybox.Application.Storage;
using Toybox.Graphics;
using Toybox.Test;
using Toybox.WatchUi;

import Toybox.Lang;


// The settings menu (DESIGN.md §15.2, §15.3; #18, #57, #82): its rows, their order, their kinds and
// values, what select does through the delegate, which rows Lite locks and how they are marked.
(:test)
class SettingsMenuTest {

    // Codex on #74, second round: the settings view running without the face (no getInitialView)
    // still tries a switch it could not store again when the app stops. Here a clearing is pending;
    // the app's onStop stores its floor. A new App, not the running one, whose getInitialView the
    // test runner has called. What it writes to storage is put back.
    (:test)
    static function theSettingsViewAloneRetriesAtStop(logger as Test.Logger) as Boolean {
        var app = new App();
        var source = Recording.source;
        var k = Storage.getValue(Recorder.KEEP_FLOOR);
        var t = Storage.getValue(Recorder.ERASURES);
        Recording.source = null;
        Recording.pendingClear = 29936802;
        app.getSettingsView();
        SettingsMenu.close();
        app.onStop(null);
        var stored = Storage.getValue(Recorder.KEEP_FLOOR) as Number?;
        var pending = Recording.pendingClear;
        Recording.source = source;
        Recording.pendingClear = -1;
        if (k == null) {
            Storage.deleteValue(Recorder.KEEP_FLOOR);
        } else {
            Storage.setValue(Recorder.KEEP_FLOOR, k);
        }
        if (t == null) {
            Storage.deleteValue(Recorder.ERASURES);
        } else {
            Storage.setValue(Recorder.ERASURES, t);
        }
        Test.assertMessage(pending == -1 && stored == 29936803, "the pending clearing stored at onStop");
        return true;
    }


    // §15.1's order, spelt out.
    static function designOrder() as Array<String> {
        return ["plot", "period", "theme", "bands", "distRange", "showStats", "statColours", "layout", "intervalNames",
            "colours", "rangeArc", "rangeArcEnds", "showDate", "recordHistory", "clearHistory"] as Array<String>;
    }

    static function designLocked() as Array<String> {
        return ["period", "distRange", "showStats", "statColours", "layout", "intervalNames", "colours", "rangeArc",
            "rangeArcEnds", "showDate"] as Array<String>;
    }

    (:test)
    static function theRowsAreTheDesignsInItsOrder(logger as Test.Logger) as Boolean {
        var keys = MenuRows.keys();
        var want = designOrder();
        Test.assertEqualMessage(keys.size(), want.size(), "fifteen rows");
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
        // Distribution range's values (owner, 2026-12-05, #82): "Fixed, " dropped, to fit with " · Premium".
        Test.assertEqual(Application.loadResource(MenuRows.labelsOf(Settings.DIST_RANGE)[0]) as String, "40 to max HR");
        Test.assertEqual(Application.loadResource(MenuRows.labelsOf(Settings.DIST_RANGE)[1]) as String, "Adaptive");
        Test.assertEqual(Application.loadResource(MenuRows.nameOf(Settings.INTERVAL_NAMES)) as String, "Interval names");
        Test.assertEqual(Application.loadResource(MenuRows.labelsOf(Settings.INTERVAL_NAMES)[0]) as String, "Short");
        Test.assertEqual(Application.loadResource(MenuRows.labelsOf(Settings.INTERVAL_NAMES)[1]) as String, "Long");
        Test.assertEqualMessage(MenuRows.kindOf(Settings.CLEAR_HISTORY), MenuRows.ACTION, "Clear history acts");
        Test.assertEqualMessage(MenuRows.count(Settings.CLEAR_HISTORY), 0, "and has no value");
        return true;
    }

    // The texts of the rows Lite locks, measured as the watch lays a row out (DESIGN.md §15.2: the
    // name in FONT_SMALL, the value in FONT_TINY; a plain row has 343 px on the epix Pro (Gen 2)
    // 47 mm): each name, and each value as a locked row shows it, marked (#82); logged, for
    // §15.2's list of what the watch may shorten. Nothing is asserted: the watch shortens a text
    // too long, and the widths are the device's.
    (:test)
    static function theLockedRowsTextsAreMeasured(logger as Test.Logger) as Boolean {
        var dc = LineDrawnTest.measuringDc();
        if (dc == null) {
            return false;
        }
        var keys = MenuRows.keys();
        for (var i = 0; i < keys.size(); i++) {
            if (!MenuRows.locked(keys[i], false)) {
                continue;
            }
            var name = Application.loadResource(MenuRows.nameOf(keys[i])) as String;
            var line = name + ": " + dc.getTextWidthInPixels(name, Graphics.FONT_SMALL);
            var labels = MenuRows.labelsOf(keys[i]);
            for (var j = 0; j < labels.size(); j++) {
                var v = SettingsMenu.lockedLabel(Application.loadResource(labels[j]) as String);
                line += ", " + v + " " + dc.getTextWidthInPixels(v, Graphics.FONT_TINY);
            }
            logger.debug(line);
        }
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
        Test.assertEqualMessage(MenuRows.next(Settings.INTERVAL_NAMES, s), 1, "the short names, the default, to the long");
        s.intervalNames = Settings.NAMES_LONG;
        Test.assertEqualMessage(MenuRows.next(Settings.INTERVAL_NAMES, s), 0, "and back");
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
        Test.assertEqualMessage(MenuRows.value(Settings.INTERVAL_NAMES, lite), 0, "the short names");
        Test.assertEqualMessage(MenuRows.value(Settings.THEME, lite), 1, "the theme as stored: Lite's to choose");
        var premium = Settings.derive(stored, true);
        Test.assertEqualMessage(MenuRows.value(Settings.PERIOD, premium), 3, "Premium shows the week stored");
        Test.assertEqualMessage(MenuRows.value(Settings.COLOURS, premium), Colours.ICE, "and Ice");
        Test.assertEqualMessage(MenuRows.value(Settings.INTERVAL_NAMES, premium), 1, "and the long names");
        Test.assertEqualMessage(MenuRows.value(Settings.CLEAR_HISTORY, premium), -1, "the action shows no value");
        return true;
    }

    // Whether a row shows the text under its name, or nothing for null.
    static function shows(item as WatchUi.MenuItem, want as String?) as Boolean {
        var sub = item.getSubLabel();
        if (want == null) {
            return sub == null;
        }
        return (sub instanceof String) && want.equals(sub);
    }

    // Whether a row is a plain MenuItem: not one with an icon, a check or a toggle (#82: the star's
    // IconMenuItem is gone).
    static function plain(item as WatchUi.MenuItem) as Boolean {
        return !(item instanceof WatchUi.IconMenuItem) && !(item instanceof WatchUi.ToggleMenuItem)
            && !(item instanceof WatchUi.CheckboxMenuItem);
    }

    // Each row's kind and texts in an edition: every row a plain MenuItem (#82); a locked row
    // (Lite) Lite's value then " · Premium" under its name; an open list or switch its value (a
    // switch's On or Off), as before #18, never marked; Clear history nothing under it.
    static function checkRows(premium as Boolean) as Void {
        var stored = SettingsTest.everythingOn();
        var drawn = Settings.derive(stored, premium);
        var keys = MenuRows.keys();
        var edition = premium ? " in Premium" : " in Lite";
        for (var i = 0; i < keys.size(); i++) {
            var key = keys[i];
            var item = SettingsMenu.itemFor(key, drawn, premium);
            Test.assertMessage(key.equals(item.getId()), key + " is its row's id");
            Test.assertEqualMessage(item.getLabel(), Application.loadResource(MenuRows.nameOf(key)) as String,
                key + " is named as on the phone");
            var v = MenuRows.value(key, drawn);
            var want = (v < 0) ? null : Application.loadResource(MenuRows.labelsOf(key)[v]) as String;
            Test.assertMessage(plain(item), key + " is a plain row" + edition);
            if (MenuRows.locked(key, premium)) {
                Test.assertMessage(shows(item, (want == null) ? "Premium" : want + " · Premium"),
                    key + " shows Lite's value, marked Premium");
            } else {
                Test.assertMessage(shows(item, want), key + " shows its value, unmarked" + edition);
            }
        }
    }

    (:test)
    static function liteMarksWhatItLocksPremium(logger as Test.Logger) as Boolean {
        checkRows(false);
        var stored = SettingsTest.everythingOn();
        var item = SettingsMenu.itemFor(Settings.PERIOD, Settings.derive(stored, false), false);
        Test.assertMessage(shows(item, "Last 24 h · Premium"), "Lite's period, whatever is stored, marked");
        item = SettingsMenu.itemFor(Settings.DIST_RANGE, Settings.derive(stored, false), false);
        Test.assertMessage(shows(item, "40 to max HR · Premium"), "Lite's distribution range, marked");
        item = SettingsMenu.itemFor(Settings.THEME, Settings.derive(stored, false), false);
        Test.assertMessage(shows(item, "Curve"), "an open row unmarked");
        item = SettingsMenu.itemFor(Settings.CLEAR_HISTORY, Settings.derive(stored, false), false);
        Test.assertMessage(shows(item, null), "Clear history shows no value");
        // No locked row has no value today; one would read the mark alone.
        Test.assertEqualMessage(SettingsMenu.lockedLabel(null), "Premium", "a locked row with no value: Premium");
        Test.assertEqualMessage(SettingsMenu.lockedLabel("Off"), "Off · Premium", "with one: the value, marked");
        return true;
    }

    (:test)
    static function premiumMarksNothing(logger as Test.Logger) as Boolean {
        checkRows(true);
        var item = SettingsMenu.itemFor(Settings.PERIOD, Settings.derive(SettingsTest.everythingOn(), true), true);
        Test.assertMessage(shows(item, "Week"), "Premium's period as stored");
        return true;
    }

    // The menu this build shows: the fifteen rows in order, of the kinds its edition gives them,
    // then About (#66, AboutTest).
    (:test)
    static function theMenuHasTheRowsOfThisEdition(logger as Test.Logger) as Boolean {
        var menu = SettingsMenu.build();
        var keys = MenuRows.keys();
        var premium = Edition.isPremium();
        Test.assertMessage(SettingsMenu.menu == menu, "the menu is the one to keep up to date");
        for (var i = 0; i < keys.size(); i++) {
            var row = menu.getItem(i);
            Test.assertMessage(row != null && keys[i].equals(row.getId()), "row " + i + " is " + keys[i]);
            if (row != null) {
                var sub = row.getSubLabel();
                Test.assertMessage(plain(row), keys[i] + " is a plain row");
                Test.assertEqualMessage((sub instanceof String) && (sub.equals("Premium") || endsWith(sub, " · Premium")),
                    MenuRows.locked(keys[i], premium), keys[i] + " marked Premium as the edition locks it");
            }
        }
        var about = menu.getItem(keys.size());
        Test.assertMessage(about != null && About.ID.equals(about.getId()), "then About");
        Test.assertMessage(menu.getItem(keys.size() + 1) == null, "no other row");
        SettingsMenu.close();
        Test.assertMessage(SettingsMenu.menu == null, "let go when closed");
        return true;
    }

    // Whether a row's text ends with tail; false for no text.
    static function endsWith(s as Object?, tail as String) as Boolean {
        if (!(s instanceof String)) {
            return false;
        }
        var n = s.length();
        var t = tail.length();
        if (n < t) {
            return false;
        }
        var end = s.substring(n - t, n);
        return end != null && end.equals(tail);
    }

    // Clear history opens a confirmation in every edition; no other setting's row opens anything
    // (About's page: AboutTest).
    (:test)
    static function onlyClearHistoryAsks(logger as Test.Logger) as Boolean {
        var keys = MenuRows.keys();
        for (var i = 0; i < keys.size(); i++) {
            var page = SettingsMenu.pageFor(keys[i]);
            Test.assertEqualMessage(page != null, keys[i].equals(Settings.CLEAR_HISTORY), keys[i] + " opens a page");
        }
        return true;
    }

    // Select, through the menu's delegate: on an open list it writes the next value and the row
    // shows it; on an open switch it flips the switch and the row reads the other way; on a
    // locked row (Lite) no write is even tried. What was stored is put back.
    (:test)
    static function selectStepsAnOpenRowOnly(logger as Test.Logger) as Boolean {
        var theme = PropertyUtils.getChoice(Settings.THEME, 0, 2);
        var record = PropertyUtils.getBoolean(Settings.RECORD_HISTORY, true);
        var period = PropertyUtils.getChoice(Settings.PERIOD, 2, 4);
        var mirrored = Storage.getValue(Recorder.WATCH_RECORD);
        var menu = SettingsMenu.build();
        var delegate = new SettingsMenuDelegate();

        var at = menu.findItemById(Settings.THEME);
        var row = menu.getItem(at);
        Test.assertMessage(row != null, "the theme's row");
        if (row != null) {
            delegate.onSelect(row);
            Test.assertEqualMessage(PropertyUtils.getChoice(Settings.THEME, 0, 2), 1 - theme, "the theme is open in every edition");
            row = menu.getItem(at);
            Test.assertMessage(row != null && shows(row, (theme == 0) ? "Curve" : "Bars"), "and its row shows it at once");
            if (row != null) {
                delegate.onSelect(row);
            }
            Test.assertEqual(PropertyUtils.getChoice(Settings.THEME, 0, 2), theme);
        }

        at = menu.findItemById(Settings.RECORD_HISTORY);
        row = menu.getItem(at);
        Test.assertMessage(row != null && !(row instanceof WatchUi.ToggleMenuItem) && shows(row, record ? "On" : "Off"),
            "Record history is a plain row reading On or Off, in every edition");
        if (row != null) {
            delegate.onSelect(row);
            Test.assertEqualMessage(PropertyUtils.getBoolean(Settings.RECORD_HISTORY, true), !record, "the switch flips");
            Test.assertMessage((Storage.getValue(Recorder.WATCH_RECORD) as Number?) == (record ? 1 : 2),
                "and is mirrored in storage for the recorder, 1 off and 2 on (§17.4)");
            row = menu.getItem(at);
            Test.assertMessage(row != null && shows(row, record ? "Off" : "On"), "and its row reads the other way");
            if (row != null) {
                delegate.onSelect(row);
            }
            Test.assertEqual(PropertyUtils.getBoolean(Settings.RECORD_HISTORY, true), record);
        }
        if (mirrored == null) {
            Storage.deleteValue(Recorder.WATCH_RECORD);
        } else {
            Storage.setValue(Recorder.WATCH_RECORD, mirrored);
        }

        Test.assertMessage(!SettingsMenu.step(Settings.CLEAR_HISTORY), "Clear history is never stepped");
        if (!Edition.isPremium()) {
            // In Lite, Premium's properties are not declared, so a write of one would fail on its
            // own: what is checked is that select never sets out to write a locked row.
            var keys = MenuRows.keys();
            for (var i = 0; i < keys.size(); i++) {
                if (MenuRows.locked(keys[i], false)) {
                    row = menu.getItem(menu.findItemById(keys[i]));
                    SettingsMenu.tried = null;
                    if (row != null) {
                        delegate.onSelect(row);
                    }
                    Test.assertMessage(SettingsMenu.tried == null, keys[i] + ": a locked row tries no write");
                    row = menu.getItem(menu.findItemById(keys[i]));
                    Test.assertMessage(row != null && plain(row) && endsWith(row.getSubLabel(), " · Premium"),
                        keys[i] + " stays a plain row marked Premium");
                }
            }
            Test.assertEqualMessage(PropertyUtils.getChoice(Settings.PERIOD, 2, 4), period, "a locked row writes nothing");
        }
        SettingsMenu.tried = null;
        row = menu.getItem(menu.findItemById(Settings.THEME));
        if (row != null) {
            delegate.onSelect(row);
            delegate.onSelect(row);
        }
        Test.assertMessage(Settings.THEME.equals(SettingsMenu.tried), "whereas an open row does (the check can fail)");
        Test.assertEqual(PropertyUtils.getChoice(Settings.THEME, 0, 2), theme);
        SettingsMenu.close();
        return true;
    }

}
