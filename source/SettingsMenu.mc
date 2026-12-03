using Toybox.Application;
using Toybox.Application.Properties;
using Toybox.Graphics;
using Toybox.System;
using Toybox.WatchUi;

import Toybox.Lang;


// The face's settings on the watch (DESIGN.md §15.2, §15.3; #18, #57), what getSettingsView()
// returns in every edition: the watch's own menu, a WatchUi.Menu2, with one row per setting, the
// fourteen of §15.1 in that order (MenuRows), the name and under it the value the face draws by.
// Select steps a list, flips a switch, and on Clear history asks first. The phone and the watch
// read and write the same properties.
//
// The system draws the menu: its title, its rows' texts in the watch's fonts, the focus and the
// scrolling. The face picks the kind of each row:
//   - a list: a MenuItem, its value as the sub-label;
//   - a switch: a ToggleMenuItem, the system's toggle showing it;
//   - Clear history: a MenuItem with no sub-label, which opens a confirmation;
//   - in Lite, a setting Lite fixes (locked): an IconMenuItem with the amber star (StarIcon) at
//     its right and Lite's value as the sub-label; select does nothing. A Menu2 cannot dim a row,
//     so it is not dimmed (owner, 2026-12-03).
// The face's own drawn menu (a CustomMenu, #18) drew its rows small inside the system's larger
// rows, under the system's focus highlight (#57); the owner chose the standard menu.
//
// The development build's menu (DevMenu) is this one with its own rows after Clear history.
module SettingsMenu {

    // The menu now open, or just built, so that a change shows at once; null once it is hidden.
    var menu as SettingsMenuView? = null;
    // A 64-colour MIP screen, told as Face tells it (§10.3): the star's colour.
    var mip as Boolean = false;

    // The menu with the face's rows, their values up to date.
    function build() as SettingsMenuView {
        var m = new SettingsMenuView();
        menu = m;
        return m;
    }

    // The menu hidden, by back, by the system or under another view: it is let go. Shown again,
    // it is taken back (SettingsMenuView.onShow).
    function close() as Void {
        menu = null;
    }

    // Every row again, from the settings as they are now stored: after a step here, a change on
    // the phone while the menu is open, or the development build's edition switch.
    function refresh() as Void {
        var m = menu;
        if (m != null) {
            m.refresh();
        }
    }

    // The row for a setting: its kind (above), name and value; drawn is the settings as the face
    // draws by (Settings.derive).
    function itemFor(key as String, drawn as Settings, premium as Boolean) as WatchUi.MenuItem {
        var name = Application.loadResource(MenuRows.nameOf(key)) as String;
        if (MenuRows.locked(key, premium)) {
            return new WatchUi.IconMenuItem(name, valueOf(key, drawn), key, new StarIcon(),
                { :alignment => WatchUi.MenuItem.MENU_ITEM_LABEL_ALIGN_LEFT });
        }
        if (MenuRows.kindOf(key) == MenuRows.SWITCH) {
            return new WatchUi.ToggleMenuItem(name, null, key, MenuRows.value(key, drawn) == 1,
                { :alignment => WatchUi.MenuItem.MENU_ITEM_LABEL_ALIGN_LEFT });
        }
        return new WatchUi.MenuItem(name, valueOf(key, drawn), key, null);
    }

    // What a row shows under its name: the name of the value the face draws by, or null for the
    // action, which has none.
    function valueOf(key as String, drawn as Settings) as String? {
        var v = MenuRows.value(key, drawn);
        var labels = MenuRows.labelsOf(key);
        return (v >= 0 && v < labels.size()) ? Application.loadResource(labels[v]) as String : null;
    }

    // Brings a row to the settings: a locked row stays an IconMenuItem and an open one keeps its
    // kind, with the value now drawn; a row whose lock changed (the development build's edition
    // switch) is replaced.
    function update(m as WatchUi.Menu2, index as Number, key as String, drawn as Settings, premium as Boolean) as Void {
        var item = m.getItem(index);
        var locked = MenuRows.locked(key, premium);
        if (item == null || (item instanceof WatchUi.IconMenuItem) != locked) {
            m.updateItem(itemFor(key, drawn, premium), index);
        } else if (item instanceof WatchUi.ToggleMenuItem) {
            (item as WatchUi.ToggleMenuItem).setEnabled(MenuRows.value(key, drawn) == 1);
        } else {
            item.setSubLabel(valueOf(key, drawn));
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
    // the action, write nothing. Returns whether anything was written. A ToggleMenuItem has
    // already flipped itself when select is called; the switch it stands for flips here with it,
    // and refresh() holds the two together.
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

}


// The menu itself: the application's name as its title (Heartrate Time, Heartrate Time Premium),
// and the face's rows. It is let go whenever it is hidden, however it was dismissed (back, a
// timeout, the system), and taken back when shown again.
class SettingsMenuView extends WatchUi.Menu2 {

    function initialize() {
        Menu2.initialize({ :title => Application.loadResource(Rez.Strings.AppName) as String });
        SettingsMenu.mip = !(System has :getDisplayMode);
        var premium = Edition.isPremium();
        var drawn = Settings.derive(Settings.read(), premium);
        var keys = MenuRows.keys();
        for (var i = 0; i < keys.size(); i++) {
            addItem(SettingsMenu.itemFor(keys[i], drawn, premium));
        }
    }

    // The face's rows, the first fourteen, as the settings are now.
    function refresh() as Void {
        var premium = Edition.isPremium();
        var drawn = Settings.derive(Settings.read(), premium);
        var keys = MenuRows.keys();
        for (var i = 0; i < keys.size(); i++) {
            SettingsMenu.update(self, i, keys[i], drawn, premium);
        }
    }

    function onShow() as Void {
        Menu2.onShow();
        SettingsMenu.menu = self;
        refresh();
    }

    function onHide() as Void {
        Menu2.onHide();
        SettingsMenu.close();
    }

}


// The amber star of a row Lite locks (owner, 2026-12-03): centred in the icon's box, which the
// system sizes and places.
class StarIcon extends WatchUi.Drawable {

    function initialize() {
        Drawable.initialize({});
    }

    function draw(dc as Graphics.Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        dc.setColor(MenuLook.star(SettingsMenu.mip), Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon(MenuLook.starPoints(w / 2, h / 2, MenuLook.starRadius(w, h)));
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
        // Nothing written (a locked row, or a write refused): a toggle that flipped itself is put
        // back.
        if (!SettingsMenu.step(key)) {
            SettingsMenu.refresh();
        }
        WatchUi.requestUpdate();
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
