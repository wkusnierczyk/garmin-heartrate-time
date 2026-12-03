using Toybox.Application;
using Toybox.System;
using Toybox.WatchUi;

import Toybox.Lang;


// (:background), because the manifest asks for the Background permission (provisional, for
// the recorder's service): with that permission and nothing annotated, monkeyc loads the
// whole application as the background process and then refuses the view there. The app
// class is what a background run starts from; the service itself comes with the recorder.
//
// A member annotated (:store) is in the Lite and Premium builds, and one annotated (:dev)
// in the development build alone (issue #29), where the face is the same one with the
// collectors of dev/source run from its callbacks, an on-watch menu with the edition
// switch and the measurements page, and a service that only measures. A background run of
// the development build loads nothing of dev/source but what is (:background) there, so
// the (:dev) members below ask _foreground before they touch the collectors.
(:background)
class App extends Application.AppBase {

    // Set by getInitialView, which a background run never calls.
    (:dev)
    private var _foreground as Boolean = false;

    function initialize() {
        AppBase.initialize();
    }

    function onStart(state as Dictionary?) as Void {
    }

    (:store)
    function onStop(state as Dictionary?) as Void {
    }

    (:dev :typecheck(disableBackgroundCheck))
    function onStop(state as Dictionary?) as Void {
        if (_foreground) {
            Dev.get().onStop();
        }
    }

    // Never called in a background run, which has no view: the scope check is told so.
    (:store :typecheck(disableBackgroundCheck))
    function getInitialView() as [WatchUi.Views] or [WatchUi.Views, WatchUi.InputDelegates] {
        return [ new Face() ];
    }

    (:dev :typecheck(disableBackgroundCheck))
    function getInitialView() as [WatchUi.Views] or [WatchUi.Views, WatchUi.InputDelegates] {
        _foreground = true;
        Dev.get().start();
        return [ new DevView() ];
    }

    // The watch's own menu for the face: every setting is changeable on the watch, in every
    // edition (DESIGN.md §15.2; #18). The development build's menu is the same one with its
    // own rows after the face's.
    (:store :typecheck(disableBackgroundCheck))
    function getSettingsView() as [WatchUi.Views] or [WatchUi.Views, WatchUi.InputDelegates] or Null {
        return [ SettingsMenu.build(), new SettingsMenuDelegate() ];
    }

    (:dev :typecheck(disableBackgroundCheck))
    function getSettingsView() as [WatchUi.Views] or [WatchUi.Views, WatchUi.InputDelegates] or Null {
        return [ DevMenu.build(), new DevMenuDelegate() ];
    }

    (:dev)
    function getServiceDelegate() as [System.ServiceDelegate] {
        return [ new DevService() ];
    }

    (:dev :typecheck(disableBackgroundCheck))
    function onStorageChanged() as Void {
        if (_foreground) {
            Dev.get().onStorageChanged();
        }
    }

    (:dev :typecheck(disableBackgroundCheck))
    function onBackgroundData(data as Application.PersistableType) as Void {
        if (_foreground) {
            Dev.get().onBackgroundData();
        }
    }

    // A setting changed on the phone or in the simulator: the face reads them again, and the
    // settings menu, if it is open, shows the new values. In the development build that
    // includes its edition switch. Clear history set on the phone is the recorder's to carry
    // out and acknowledge (DESIGN.md §17.2, §17.4; #15): until it exists there is nothing to
    // erase, and the switch stays as the phone set it.
    (:store :typecheck(disableBackgroundCheck))
    function onSettingsChanged() as Void {
        Face.settingsChanged();
        SettingsMenu.refresh();
        WatchUi.requestUpdate();
    }

    (:dev :typecheck(disableBackgroundCheck))
    function onSettingsChanged() as Void {
        if (_foreground) {
            Face.settingsChanged();
            SettingsMenu.refresh();
            WatchUi.requestUpdate();
        }
    }

}
