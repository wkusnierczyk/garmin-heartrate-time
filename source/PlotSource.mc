import Toybox.Lang;


// Where the plot's input comes from (DESIGN.md §16.7): the plot data of a window, the mean of
// each bucket and a count of minutes per heart rate (source/utils/PlotData.mc). The plot asks
// a source to take a step at each update (step), and for the plot data of a window
// (plotData), and knows nothing else of where it comes from.
//
// The face's source is its own recording (RecorderSource, #15): the recorder copies the system's
// heart-rate history into the face's store, and the plot data is kept from the store, for the
// whole period. The tests have made-up sources.
class PlotSource {

    // What a step did.
    enum {
        IDLE,       // nothing was due
        WORKING,    // did part of what is due; more at the next update
        DONE,       // the plot data may have changed, or gone
        FAILED      // the read could not be made; what was held stands
    }

    // The samples the last step walked, and the minutes the last step or plotData went over:
    // what their costs are counted in (§16.4).
    var walked as Number = 0;
    var built as Number = 0;

    function initialize() {
    }

    // One update's worth of work. due says a read is due now (Period.readDue); window is the
    // selected period's window at now, the current UTC minute.
    function step(now as Number, due as Boolean, window as Period.Window) as Number {
        walked = 0;
        return IDLE;
    }

    // The plot data of a window, or null while there is none to draw.
    function plotData(window as Period.Window) as PlotData? {
        return null;
    }

    // Whether the plot data is being worked out from scratch: nothing of it is drawn meanwhile
    // (§16.7, §13), not even what was drawn before.
    function rebuilding() as Boolean {
        return false;
    }

    // A read at the next update, whatever the minute: the face is shown again (onShow).
    function force() as Void {
    }

}
