using Toybox.Application;
using Toybox.Application.Properties;
using Toybox.WatchUi;

import Toybox.Lang;


// The face's settings on the watch (DESIGN.md §15.2, §15.3; #18, #57, #82), what getSettingsView()
// returns in every edition: the watch's own menu, a WatchUi.Menu2, with one row per setting, the
// thirteen of §15.1 in that order (MenuRows), the name and under it the value the face draws by,
// and last About (§15.4, #66), which is no setting. Select steps a list, flips a switch, on Clear
// history asks first, and on About opens its page. The phone and the watch read and write the same
// properties.
//
// The system draws the menu: its title, its rows' texts in the watch's fonts, the focus and the
// scrolling. Every row is a plain MenuItem, the name as its label:
//   - a list or a switch: its value (a switch's On or Off) as the sub-label, as the menu was
//     before #18;
//   - Clear history: no sub-label; it opens a confirmation;
//   - About, the last: Credits as its sub-label; it opens the About page (About.mc), which loads
//     its texts only while it is open;
//   - in Lite, a setting Lite fixes (locked): Lite's value then " · Premium" as the sub-label
//     (Last 24 h · Premium), from the string LockedValue, or Locked's Premium alone for a row
//     with no value; select does nothing. A Menu2 cannot dim a row, so it is not dimmed (owner,
//     2026-12-03). The amber star it had as an IconMenuItem's icon is gone (owner, 2026-12-05,
//     #82): on the watch that item draws its texts against the star (MENU_ITEM_LABEL_ALIGN_RIGHT)
//     or puts the star at the left and its texts larger (ALIGN_LEFT), and the watches' menu
//     fonts have no star character.
// The face's own drawn menu (a CustomMenu, #18) drew its rows small inside the system's larger
// rows, under the system's focus highlight (#57); the owner chose the standard menu.
//
// The development build's menu (DevMenu) is this one with its own rows after About.
module SettingsMenu {

    // The menu now open, or just built, so that a change shows at once; null once it is hidden.
    var menu as SettingsMenuView? = null;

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

    // The row for a setting: its name, and under it subLabelOf's text; drawn is the settings as
    // the face draws by (Settings.derive).
    function itemFor(key as String, drawn as Settings, premium as Boolean) as WatchUi.MenuItem {
        var name = Application.loadResource(MenuRows.nameOf(key)) as String;
        return new WatchUi.MenuItem(name, subLabelOf(key, drawn, premium), key, null);
    }

    // What a row shows under its name: its value (valueOf), marked as Premium's on a row the
    // edition locks (owner, 2026-12-05, #82).
    function subLabelOf(key as String, drawn as Settings, premium as Boolean) as String? {
        var value = valueOf(key, drawn);
        return MenuRows.locked(key, premium) ? lockedLabel(value) : value;
    }

    // A locked row's sub-label: the value then " · Premium" (Last 24 h · Premium), or Premium
    // alone where there is no value.
    function lockedLabel(value as String?) as String {
        if (value == null) {
            return Application.loadResource(Rez.Strings.Locked) as String;
        }
        return Lang.format(Application.loadResource(Rez.Strings.LockedValue) as String, [value]);
    }

    // What a row shows under its name: the name of the value the face draws by, or null for the
    // action, which has none.
    function valueOf(key as String, drawn as Settings) as String? {
        var v = MenuRows.value(key, drawn);
        var labels = MenuRows.labelsOf(key);
        return (v >= 0 && v < labels.size()) ? Application.loadResource(labels[v]) as String : null;
    }

    // Brings a row to the settings: the text under its name as it now is. Every row is a plain
    // MenuItem whatever the edition, so the development build's edition switch changes only that
    // text, marked or not.
    function update(m as WatchUi.Menu2, index as Number, key as String, drawn as Settings, premium as Boolean) as Void {
        var item = m.getItem(index);
        if (item != null) {
            item.setSubLabel(subLabelOf(key, drawn, premium));
        }
    }

    // The page select on a row opens: About's, or Clear history's confirmation; null for a row
    // that select steps or flips, and for a locked one. Apart from onSelect so that a test can
    // check the routing: a watch face's tests may not push a view.
    function pageFor(key as String) as [WatchUi.Views, WatchUi.InputDelegates] or Null {
        if (key.equals(About.ID)) {
            var view = new AboutView(false);
            return [view, new AboutDelegate(view)];
        }
        if (MenuRows.kindOf(key) != MenuRows.ACTION || MenuRows.locked(key, Edition.isPremium())) {
            return null;
        }
        return [new WatchUi.Confirmation(Application.loadResource(Rez.Strings.ClearHistoryAsk) as String),
                new ClearHistoryDelegate()];
    }

    // The key of the last row step() set out to write, before the write: a test reads it, since
    // in Lite a write of a Premium property would fail on its own, the property being undeclared.
    var tried as String? = null;

    // Select on a list or a switch: writes its next value and tells the face. A locked row, the
    // action and About write nothing. Returns whether anything was written.
    function step(key as String) as Boolean {
        var kind = MenuRows.kindOf(key);
        if (kind == MenuRows.ACTION || key.equals(About.ID) || MenuRows.locked(key, Edition.isPremium())) {
            return false;
        }
        tried = key;
        var value = MenuRows.next(key, Settings.read());
        if (key.equals(Settings.RECORD_HISTORY)) {
            // Mirrored in storage first: the property is saved only at onStop (§17.4).
            Recording.recordOnWatch(value == 1);
        }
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

    // Clear history, confirmed on the watch (§17.2): the recorder raises its erasure count and sets
    // the keep floor at once, so that nothing recorded before it is drawn or copied again; the
    // pages go at its next run.
    function clearHistory() as Void {
        Recording.clearOnWatch();
        Face.settingsChanged();
    }

}


// The menu itself: the application's name as its title (Heartrate Time, Heartrate Time Premium),
// and the face's rows. It is let go whenever it is hidden, however it was dismissed (back, a
// timeout, the system), and taken back when shown again.
class SettingsMenuView extends WatchUi.Menu2 {

    function initialize() {
        Menu2.initialize({ :title => Application.loadResource(Rez.Strings.AppName) as String });
        var premium = Edition.isPremium();
        var drawn = Settings.derive(Settings.read(), premium);
        var keys = MenuRows.keys();
        for (var i = 0; i < keys.size(); i++) {
            addItem(SettingsMenu.itemFor(keys[i], drawn, premium));
        }
        // About last (#66), its sub-label saying that it leads to a page rather than holding a
        // value; the development build's own rows follow it.
        addItem(new WatchUi.MenuItem(Application.loadResource(Rez.Strings.AboutTitle) as String,
            Application.loadResource(Rez.Strings.AboutSubLabel) as String, About.ID, null));
    }

    // The face's rows, the first thirteen, as the settings are now.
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
