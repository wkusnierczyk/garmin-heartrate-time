using Toybox.Application.Properties;
using Toybox.WatchUi;

import Toybox.Lang;


// The development build's on-watch menu, what getSettingsView() returns: the edition
// switch and the measurements page. A plain Menu2 for now; the real settings menu, with
// its dimmed rows (#18), takes these two entries in as its last.
module DevMenu {

    const TITLE = "Heartrate Time Dev";
    const EDITION = "Edition";
    const MEASUREMENTS = "Measurements";

    function build() as WatchUi.Menu2 {
        var menu = new WatchUi.Menu2({ :title => TITLE });
        menu.addItem(new WatchUi.MenuItem(EDITION, editionLabel(Edition.isPremium()), EDITION, null));
        menu.addItem(new WatchUi.MenuItem(MEASUREMENTS, "What the watch measured", MEASUREMENTS, null));
        return menu;
    }

    function editionLabel(premium as Boolean) as String {
        return premium ? "Premium" : "Lite";
    }

    // What the face shows of the switch while awake.
    function faceLabel(premium as Boolean) as String {
        return "DEV " + editionLabel(premium);
    }

    // Flips the master switch and returns what the build now is.
    function toggleEdition() as Boolean {
        try {
            Properties.setValue(Edition.DEV_PREMIUM, !Edition.isPremium());
        } catch (e) {
        }
        return Edition.isPremium();
    }

    // The page an entry opens, or null for the switch, which select flips. Apart from
    // onSelect so that a test can check the routing: a watch face's tests may not push a view.
    function pageFor(id as Object?) as [WatchUi.Views, WatchUi.InputDelegates] or Null {
        if (MEASUREMENTS.equals(id)) {
            var view = new DevPageView(Dev.get());
            return [view, new DevPageDelegate(view)];
        }
        return null;
    }

}


class DevMenuDelegate extends WatchUi.Menu2InputDelegate {

    function initialize() {
        Menu2InputDelegate.initialize();
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId();
        var page = DevMenu.pageFor(id);
        if (page != null) {
            WatchUi.pushView(page[0], page[1], WatchUi.SLIDE_LEFT);
        } else if (DevMenu.EDITION.equals(id)) {
            item.setSubLabel(DevMenu.editionLabel(DevMenu.toggleEdition()));
            WatchUi.requestUpdate();
        }
    }

}
