using Toybox.Application;
using Toybox.System;
using Toybox.WatchUi;

import Toybox.Lang;


// (:background), because the manifest asks for the Background permission, for the recorder's
// service (#15, RecorderService): with that permission and nothing annotated, monkeyc loads the
// whole application as the background process and then refuses the view there. The app class
// is what a background run starts from; a member that reaches the face's code asks
// _foreground first, since a background run has none of it loaded.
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
    private var _foreground as Boolean = false;
    // Set by getSettingsView: the settings view runs, perhaps without the face, and a switch it
    // could not store is tried again at onStop (Codex on #74, second round).
    private var _settings as Boolean = false;

    function initialize() {
        AppBase.initialize();
    }

    function onStart(state as Dictionary?) as Void {
    }

    // The recorder's lease released and its acknowledgement settled (§17.4), in the face; in a
    // background run, nothing.
    (:store :typecheck(disableBackgroundCheck))
    function onStop(state as Dictionary?) as Void {
        if (_foreground || _settings) {
            Recording.stop();
        }
    }

    (:dev :typecheck(disableBackgroundCheck))
    function onStop(state as Dictionary?) as Void {
        if (_foreground || _settings) {
            Recording.stop();
        }
        if (_foreground) {
            Dev.get().onStop();
        }
    }

    // Never called in a background run, which has no view: the scope check is told so. The
    // service's temporal event is registered here, once (R11).
    (:store :typecheck(disableBackgroundCheck))
    function getInitialView() as [WatchUi.Views] or [WatchUi.Views, WatchUi.InputDelegates] {
        _foreground = true;
        Recording.schedule();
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
    // own rows after the face's. The face's recorder lets go of a rebuild under way first
    // (Recording.yieldMemory), since the face is hidden only after the menu is made (#78): the menu
    // takes several kilobytes, and the face waits under it (Face.waiting).
    (:store :typecheck(disableBackgroundCheck))
    function getSettingsView() as [WatchUi.Views] or [WatchUi.Views, WatchUi.InputDelegates] or Null {
        _settings = true;
        Recording.yieldMemory();
        return [ SettingsMenu.build(), new SettingsMenuDelegate() ];
    }

    // The development build's collectors let go of the update times too (#79, DevStats.yieldPerf).
    (:dev :typecheck(disableBackgroundCheck))
    function getSettingsView() as [WatchUi.Views] or [WatchUi.Views, WatchUi.InputDelegates] or Null {
        _settings = true;
        Recording.yieldMemory();
        Dev.get().yieldPerf();
        return [ DevMenu.build(), new DevMenuDelegate() ];
    }

    // The recorder's service, every 2 hours (R11, §16.4); the development build's measures besides.
    (:store)
    function getServiceDelegate() as [System.ServiceDelegate] {
        return [ new RecorderService() ];
    }

    (:dev)
    function getServiceDelegate() as [System.ServiceDelegate] {
        return [ new DevService() ];
    }

    // The service wrote: the face brings its plot data up to date at its next update (§16.7).
    (:store :typecheck(disableBackgroundCheck))
    function onStorageChanged() as Void {
        if (_foreground) {
            Recording.storageChanged();
        }
    }

    (:dev :typecheck(disableBackgroundCheck))
    function onStorageChanged() as Void {
        if (_foreground) {
            Recording.storageChanged();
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
    // includes its edition switch. Record history and Clear history set on the phone are the
    // recorder's (DESIGN.md §17.2 to §17.4): it runs at the next update, carries a clearing out
    // and sets the switch back.
    (:store :typecheck(disableBackgroundCheck))
    function onSettingsChanged() as Void {
        Recording.settingsChanged();
        Face.settingsChanged();
        SettingsMenu.refresh();
        WatchUi.requestUpdate();
    }

    (:dev :typecheck(disableBackgroundCheck))
    function onSettingsChanged() as Void {
        if (_foreground) {
            Recording.settingsChanged();
            Face.settingsChanged();
            SettingsMenu.refresh();
            WatchUi.requestUpdate();
        }
    }

}
