using Toybox.Application;
using Toybox.WatchUi;

import Toybox.Lang;


// (:background), because the manifest asks for the Background permission (provisional, for
// the recorder's service): with that permission and nothing annotated, monkeyc loads the
// whole application as the background process and then refuses the view there. The app
// class is what a background run starts from; the service itself comes with the recorder.
(:background)
class App extends Application.AppBase {

    function initialize() {
        AppBase.initialize();
    }

    function onStart(state as Dictionary?) as Void {
    }

    function onStop(state as Dictionary?) as Void {
    }

    // Never called in a background run, which has no view: the scope check is told so.
    (:typecheck(disableBackgroundCheck))
    function getInitialView() as [WatchUi.Views] or [WatchUi.Views, WatchUi.InputDelegates] {
        return [ new View() ];
    }

}
