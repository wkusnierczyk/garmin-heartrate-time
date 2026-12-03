using Toybox.SensorHistory;
using Toybox.Time;

import Toybox.Lang;


// Where the plot's input comes from (DESIGN.md §16.7): the plot data of a window, the mean of
// each bucket and a count of minutes per heart rate (source/utils/PlotData.mc). The plot asks
// a source for it and knows nothing else of where it comes from.
//
// For now (#16) the one source is the system's own heart-rate history, SensorHistory, read
// afresh each time: it holds about six hours, so the last six hours of the window are drawn
// and the older buckets are gaps. **The recorder (#15) replaces this source** with the face's
// own recording, which covers the whole period; nothing is stored here.
class PlotSource {

    function initialize() {
    }

    // The plot data of the window, or null when there is none to be had now (the call is not
    // on this product, or failed). An empty history is plot data with no minute, not null.
    function read(window as Period.Window) as PlotData? {
        return null;
    }

}


// The system's heart-rate history, at most MAX_SAMPLES samples, newest first, read in one call
// as §16.4 budgets it against the watchdog: a walk costs 170 to 190 instructions a sample
// (measured for the development build, PR #33), so 360 is about 65,000, which fits one call on
// every product (120,000 on fr255, 240,000 elsewhere) but not two. The read is a Number of
// entries, never a Duration and never unbounded (R10). Guarded as the development build's
// collectors are (dev/source/DevStats.mc): by `has`, a null check on everything returned and a
// catch.
class HistorySource extends PlotSource {

    const MAX_SAMPLES = 360;

    function initialize() {
        PlotSource.initialize();
    }

    function read(window as Period.Window) as PlotData? {
        // The minutes from the window's start to now, counted as the recorder counts its read
        // from its cursor (§16.4, step 4), and at most MAX_SAMPLES.
        var count = window.now - window.start + 2;
        if (count > MAX_SAMPLES) {
            count = MAX_SAMPLES;
        }
        try {
            if (!((Toybox has :SensorHistory) && (SensorHistory has :getHeartRateHistory))) {
                return null;
            }
            var iterator = SensorHistory.getHeartRateHistory(
                { :period => count, :order => SensorHistory.ORDER_NEWEST_FIRST })
                as SensorHistory.SensorHistoryIterator?;
            if (iterator == null) {
                return null;
            }
            var builder = new PlotBuilder(window);
            for (var i = 0; i < count; i++) {
                var sample = iterator.next();
                if (sample == null) {
                    break;
                }
                // Declared never null; a history's sample without a time is skipped (§16.4).
                var when = sample.when as Time.Moment?;
                if (when == null) {
                    continue;
                }
                var minute = when.value() / 60;
                if (minute < window.start) {
                    break;
                }
                var data = sample.data;
                builder.add(minute, (data != null) ? data.toNumber() : null);
            }
            return builder.finish();
        } catch (e) {
            return null;
        }
    }

}
