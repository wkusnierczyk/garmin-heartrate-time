using Toybox.Application;
using Toybox.Application.Properties;
using Toybox.Graphics;
using Toybox.System;
using Toybox.WatchUi;

import Toybox.Lang;


// The face's settings on the watch (DESIGN.md §15.2, §15.3; #18), what getSettingsView()
// returns in every edition: one row per setting, the fourteen of §15.1 in that order (MenuRows),
// the name and under it the value the face draws by. Select steps a list, flips a switch, and on
// Clear history asks first. The phone and the watch read and write the same properties.
//
// A WatchUi.CustomMenu, not a Menu2, because a Menu2 cannot dim a row (§15.3), and Lite shows
// Premium's rows dimmed, with an amber star at their right and no text (owner, 2026-12-03). The
// face draws the inside of each row and the title, in Saira Semi Condensed as every other text
// of the face; the system lays the rows out, scrolls and says which one is focused.
//
// The development build's menu (DevMenu) is this one with its own rows after Clear history.
module SettingsMenu {

    // The menu's fonts while it is open, in this order: the title's, a label's, the focused
    // label's and a value's (MenuLook's sizes).
    var fonts as Array<Graphics.FontType>? = null;
    // The rows of the menu now open, so that a change shows at once.
    var items as Array<SettingsMenuItem> = [] as Array<SettingsMenuItem>;
    // A 64-colour MIP screen, told as Face tells it (§10.3).
    var mip as Boolean = false;
    // s of the screen, read once per menu rather than for every row it draws.
    var _side as Number = 0;

    function fontIds() as Array<ResourceId> {
        return [Rez.Fonts.MenuTitle, Rez.Fonts.MenuLabel, Rez.Fonts.MenuFocus, Rez.Fonts.MenuValue] as Array<ResourceId>;
    }

    // s of the screen (§4): every length of a row is a fraction of it.
    function side() as Number {
        if (_side <= 0) {
            var d = System.getDeviceSettings();
            _side = Geometry.side(d.screenWidth, d.screenHeight);
        }
        return _side;
    }

    // The menu with the face's rows, their texts up to date.
    function build() as WatchUi.CustomMenu {
        mip = !(System has :getDisplayMode);
        _side = 0;
        loadFonts();
        var h = Geometry.len(MenuLook.HEIGHT, side());
        var menu = new SettingsMenuView(h);
        items = [] as Array<SettingsMenuItem>;
        var keys = MenuRows.keys();
        for (var i = 0; i < keys.size(); i++) {
            add(menu, new SettingsMenuItem(keys[i], Application.loadResource(MenuRows.nameOf(keys[i])) as String));
        }
        refresh();
        return menu;
    }

    function add(menu as WatchUi.CustomMenu, item as SettingsMenuItem) as Void {
        menu.addItem(item);
        items.add(item);
    }

    function loadFonts() as Array<Graphics.FontType> {
        var f = fonts;
        if (f == null) {
            var ids = fontIds();
            f = [] as Array<Graphics.FontType>;
            for (var i = 0; i < ids.size(); i++) {
                f.add(WatchUi.loadResource(ids[i]) as Graphics.FontType);
            }
            fonts = f;
        }
        return f;
    }

    // The menu shown again (first, or back from the confirmation or a page of the development
    // build): its rows are the ones to keep up to date, with the settings as they are now.
    function attach(menu as WatchUi.CustomMenu) as Void {
        items = [] as Array<SettingsMenuItem>;
        for (var i = 0; ; i++) {
            var item = menu.getItem(i);
            if (item == null) {
                break;
            }
            items.add(item as SettingsMenuItem);
        }
        refresh();
    }

    // The menu hidden, by back, by the system or under another view: its rows and fonts are let
    // go. A row drawn again loads the fonts again (loadFonts), and attach takes the rows back.
    function close() as Void {
        items = [] as Array<SettingsMenuItem>;
        fonts = null;
    }

    // Every row's texts again, from the settings as they are now stored: after a step here, a
    // change on the phone while the menu is open, or the development build's edition switch.
    function refresh() as Void {
        var stored = Settings.read();
        var premium = Edition.isPremium();
        var drawn = Settings.derive(stored, premium);
        for (var i = 0; i < items.size(); i++) {
            items[i].update(stored, drawn, premium);
        }
    }

    // The page select on a row opens, or null for a row that select steps or flips, and for a
    // locked one. Apart from onSelect so that a test can check the routing: a watch face's tests
    // may not push a view.
    function pageFor(key as String) as [WatchUi.Views, WatchUi.InputDelegates] or Null {
        if (MenuRows.kindOf(key) != MenuRows.ACTION || MenuRows.locked(key, Edition.isPremium())) {
            return null;
        }
        return [new WatchUi.Confirmation(Application.loadResource(Rez.Strings.ClearHistoryAsk) as String),
                new ClearHistoryDelegate()];
    }

    // Select on a list or a switch: writes its next value and tells the face. A locked row, and
    // the action, write nothing. Returns whether anything was written.
    function step(key as String) as Boolean {
        var kind = MenuRows.kindOf(key);
        if (kind == MenuRows.ACTION || MenuRows.locked(key, Edition.isPremium())) {
            return false;
        }
        var value = MenuRows.next(key, Settings.read());
        try {
            if (kind == MenuRows.SWITCH) {
                Properties.setValue(key, value == 1);
            } else {
                Properties.setValue(key, value);
            }
        } catch (e) {
            return false;
        }
        // onSettingsChanged is for a change from the phone; one made here is passed on by hand.
        Face.settingsChanged();
        refresh();
        return true;
    }

    // Clear history, confirmed on the watch (§17.2). The face keeps no history of its own yet:
    // the recorder (#15) brings the store this erases, the keep floor and the acknowledgement of
    // a request from the phone, and takes this call over. Until then there is nothing to erase.
    function clearHistory() as Void {
        Face.settingsChanged();
    }

    // One row, drawn into its own Dc through a painter: the band and the bar when focused, the
    // label and the value, and the star on a locked row. The texts stand on their baselines
    // (MenuLook).
    function drawRow(dc as Graphics.Dc, p as MenuPainter, label as String, value as String, locked as Boolean,
        focused as Boolean) as Void {
        var f = loadFonts();
        var s = side();
        p.fill(dc, 0, 0, dc.getWidth(), dc.getHeight(), Graphics.COLOR_BLACK);
        if (focused) {
            var band = MenuLook.band(mip);
            if (band >= 0) {
                p.fill(dc, 0, 0, dc.getWidth(), dc.getHeight(), band);
            }
            p.fill(dc, Geometry.len(MenuLook.BAR_X, s), Geometry.len(MenuLook.BAR_TOP, s),
                Geometry.stroke(MenuLook.BAR_W, s), Geometry.len(MenuLook.BAR_H, s), MenuLook.bar(mip));
        }
        var colours = MenuLook.textColours(locked, focused, mip);
        var x = Geometry.len(MenuLook.TEXT_X, s);
        var labelFont = focused ? f[2] : f[1];
        var labelBase = Geometry.len(MenuLook.LABEL_BASE, s);
        p.text(dc, x, labelBase - Graphics.getFontAscent(labelFont), labelFont, label, colours[0]);
        if (value.length() > 0) {
            p.text(dc, x, Geometry.len(MenuLook.VALUE_BASE, s) - Graphics.getFontAscent(f[3]), f[3], value, colours[1]);
        }
        if (locked) {
            p.polygon(dc, MenuLook.starPoints(Geometry.len(MenuLook.STAR_X, s), labelBase,
                Geometry.len(MenuLook.STAR_R, s)), MenuLook.star(mip));
        }
    }

    // The painter the rows draw through; a test records through its own.
    var _painter as MenuPainter? = null;

    function painter() as MenuPainter {
        var p = _painter;
        if (p == null) {
            p = new MenuPainter();
            _painter = p;
        }
        return p;
    }

}


// The menu itself: a CustomMenu that lets its resources go whenever it is hidden, however it
// was dismissed (back, a timeout, the system), and takes its rows back when shown again.
class SettingsMenuView extends WatchUi.CustomMenu {

    function initialize(rowHeight as Number) {
        CustomMenu.initialize(rowHeight, Graphics.COLOR_BLACK, {
            :focusItemHeight => rowHeight,
            :title => new SettingsMenuTitle()
        });
    }

    function onShow() as Void {
        CustomMenu.onShow();
        SettingsMenu.attach(self);
    }

    function onHide() as Void {
        CustomMenu.onHide();
        SettingsMenu.close();
    }

}


// What a row is drawn with: three calls on the Dc, which a test replaces to record them.
class MenuPainter {

    function initialize() {
    }

    function fill(dc as Graphics.Dc, x as Number, y as Number, w as Number, h as Number, colour as Number) as Void {
        dc.setColor(colour, colour);
        dc.fillRectangle(x, y, w, h);
    }

    function text(dc as Graphics.Dc, x as Number, top as Number, font as Graphics.FontType, text as String,
        colour as Number) as Void {
        dc.setColor(colour, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, top, font, text, Graphics.TEXT_JUSTIFY_LEFT);
    }

    function polygon(dc as Graphics.Dc, points as Array<Graphics.Point2D>, colour as Number) as Void {
        dc.setColor(colour, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon(points);
    }

}


// A row of the menu: a setting, by its property's key. What it shows is set by update().
class SettingsMenuItem extends WatchUi.CustomMenuItem {

    var label as String;
    var value as String = "";
    var locked as Boolean = false;

    function initialize(id as String, label as String) {
        CustomMenuItem.initialize(id, {});
        self.label = label;
    }

    // The value the face draws by, which in Lite is Lite's for a locked row (§15.2, §15.3).
    function update(stored as Settings, drawn as Settings, premium as Boolean) as Void {
        var key = getId() as String;
        locked = MenuRows.locked(key, premium);
        var v = MenuRows.value(key, drawn);
        var labels = MenuRows.labelsOf(key);
        value = (v >= 0 && v < labels.size()) ? Application.loadResource(labels[v]) as String : "";
    }

    function draw(dc as Graphics.Dc) as Void {
        SettingsMenu.drawRow(dc, SettingsMenu.painter(), label, value, locked, isFocused());
    }

}


// The menu's title: the application's name, Heartrate Time or Heartrate Time Premium, dim and
// centred in the place the system gives it.
class SettingsMenuTitle extends WatchUi.Drawable {

    private var _title as String;

    function initialize() {
        Drawable.initialize({});
        _title = Application.loadResource(Rez.Strings.AppName) as String;
    }

    function draw(dc as Graphics.Dc) as Void {
        var font = SettingsMenu.loadFonts()[0];
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();
        dc.setColor(Colours.dim(SettingsMenu.mip), Graphics.COLOR_TRANSPARENT);
        dc.drawText(dc.getWidth() / 2, (dc.getHeight() - dc.getFontHeight(font)) / 2, font, _title,
            Graphics.TEXT_JUSTIFY_CENTER);
    }

}


class SettingsMenuDelegate extends WatchUi.Menu2InputDelegate {

    function initialize() {
        Menu2InputDelegate.initialize();
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var key = item.getId() as String;
        var page = SettingsMenu.pageFor(key);
        if (page != null) {
            WatchUi.pushView(page[0], page[1], WatchUi.SLIDE_IMMEDIATE);
            return;
        }
        if (SettingsMenu.step(key)) {
            WatchUi.requestUpdate();
        }
    }

    function onBack() as Void {
        SettingsMenu.close();
        WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
    }

}


// Clear history? Yes clears (§17.2); either answer goes back to the menu.
class ClearHistoryDelegate extends WatchUi.ConfirmationDelegate {

    function initialize() {
        ConfirmationDelegate.initialize();
    }

    function onResponse(response as WatchUi.Confirm) as Boolean {
        if (response == WatchUi.CONFIRM_YES) {
            SettingsMenu.clearHistory();
        }
        return true;
    }

}
