using Toybox.SensorHistory;
using Toybox.Time;

import Toybox.Lang;


// Where the plot's input comes from (DESIGN.md §16.7): the plot data of a window, the mean of
// each bucket and a count of minutes per heart rate (source/utils/PlotData.mc). The plot asks
// a source to take a step of reading at each update (step), and for the plot data of a window
// (plotData), and knows nothing else of where it comes from.
//
// For now (#16) the one source is the system's own heart-rate history, SensorHistory, kept in
// memory for its last six hours: so the last six hours of the window are drawn and the older
// buckets are gaps. **The recorder (#15) replaces this source** with the face's own recording,
// which covers the whole period; nothing is stored here.
class PlotSource {

    // What a step did.
    enum {
        IDLE,       // nothing was due
        WORKING,    // read part of what is due; more at the next update
        DONE,       // finished a read: the plot data may have changed
        FAILED      // the read could not be made; what was held stands
    }

    // The samples the last step walked, and the minutes the last plotData went over: what
    // their costs are counted in (§16.4).
    var walked as Number = 0;
    var built as Number = 0;

    function initialize() {
    }

    // One update's worth of reading. due says a read is due now; a read under way goes on
    // whether or not it is. now is the current UTC minute.
    function step(now as Number, due as Boolean) as Number {
        walked = 0;
        return IDLE;
    }

    // The plot data of a window from what is held, or null before the first read finished.
    function plotData(window as Period.Window) as PlotData? {
        return null;
    }

}


// A history's samples, newest first, as (epoch seconds or null, value or null). Apart from
// SensorHistory so that a test can give any samples.
class SampleIterator {

    function initialize() {
    }

    // The next sample, or null at the end.
    function next() as [Number?, Number?]? {
        return null;
    }

}


// SensorHistory's iterator as a SampleIterator.
class SensorSamples extends SampleIterator {

    private var _iterator as SensorHistory.SensorHistoryIterator;

    function initialize(iterator as SensorHistory.SensorHistoryIterator) {
        SampleIterator.initialize();
        _iterator = iterator;
    }

    function next() as [Number?, Number?]? {
        var sample = _iterator.next();
        if (sample == null) {
            return null;
        }
        // Declared never null; a history's sample without a time is skipped (§16.4).
        var when = sample.when as Time.Moment?;
        var data = sample.data;
        return [(when != null) ? when.value() : null, (data != null) ? data.toNumber() : null];
    }

}


// The system's heart-rate history (SensorHistory.getHeartRateHistory), copied minute by minute
// into memory for the last HOLD minutes, the most the system's history holds, and read as the
// recorder will read it (§16.4, steps 3 to 6): from a cursor, the first minute not yet taken
// in, with count = now - cursor + 2 entries, at most HOLD, newest first; the walk stops at the
// cursor, and the cursor moves to the minute after the newest sample. So after the first read
// a read is a few samples.
//
// A read of more than STEP samples is walked over several updates, STEP a step, keeping the
// iterator, as the development build's full walk does (#33): a walk costs 170 to 190
// instructions a sample (measured for the development build, PR #33), so a step of 180 is
// about 34,000, inside §16.4's 60,000 an update. That an iterator kept across updates stays
// valid on the watch is §16.4's [measure]. Guarded by `has`, null checks and a catch; a failed
// read keeps what is held.
class HistorySource extends PlotSource {

    const HOLD = 360;
    const STEP = 180;

    // The minutes held: _values[i] is the minute _first + i, 0 for none.
    private var _values as ByteArray = new [HOLD]b;
    private var _first as Number = 0;
    private var _cursor as Number? = null;
    private var _ready as Boolean = false;
    // A read under way: its samples, how many it may still walk, the newest sample's minute
    // plus one (N, §16.4), and the minute it was started at.
    private var _samples as SampleIterator? = null;
    private var _left as Number = 0;
    private var _newest as Number? = null;
    private var _now as Number = 0;

    function initialize() {
        PlotSource.initialize();
    }

    // The history's newest `count` samples, or null where the call is not to be had. A test
    // overrides it.
    function open(count as Number) as SampleIterator? {
        if (!((Toybox has :SensorHistory) && (SensorHistory has :getHeartRateHistory))) {
            return null;
        }
        var iterator = SensorHistory.getHeartRateHistory(
            { :period => count, :order => SensorHistory.ORDER_NEWEST_FIRST })
            as SensorHistory.SensorHistoryIterator?;
        return (iterator == null) ? null : new SensorSamples(iterator);
    }

    function step(now as Number, due as Boolean) as Number {
        walked = 0;
        try {
            if (_samples == null) {
                if (!due) {
                    return IDLE;
                }
                hold(now);
                var cursor = _cursor;
                var count = (cursor == null) ? HOLD : now - cursor + 2;
                if (count > HOLD) {
                    count = HOLD;
                }
                if (count < 1) {
                    count = 1;
                }
                _samples = open(count);
                if (_samples == null) {
                    return FAILED;
                }
                _left = count;
                _newest = null;
                _now = now;
            }
            return walk();
        } catch (e) {
            _samples = null;
            return FAILED;
        }
    }

    // Up to STEP samples of the read under way.
    private function walk() as Number {
        var samples = _samples as SampleIterator;
        var floor = _first;
        var cursor = _cursor;
        if (cursor != null && cursor > floor) {
            floor = cursor;
        }
        var reached = false;
        while (walked < STEP && _left > 0) {
            var s = samples.next();
            if (s == null) {
                reached = true;
                break;
            }
            walked++;
            _left--;
            var when = s[0];
            if (when == null) {
                continue;
            }
            var minute = when / 60;
            if (minute > _now) {
                // From after a clock correction: not placed, not counted as reaching anything.
                continue;
            }
            if (minute < floor) {
                reached = true;
                break;
            }
            var newest = _newest;
            if (newest == null || minute + 1 > newest) {
                _newest = minute + 1;
            }
            var v = s[1];
            var i = minute - _first;
            if (v != null && v > 0 && v < 255 && i >= 0 && i < HOLD && _values[i] == 0) {
                _values[i] = v;
            }
        }
        if (!reached && _left > 0) {
            return WORKING;
        }
        _samples = null;
        var n = _newest;
        if (n != null && (cursor == null || n > cursor)) {
            _cursor = n;
        }
        _ready = true;
        return DONE;
    }

    // Moves what is held so that it ends at now: the minutes that leave are dropped.
    private function hold(now as Number) as Void {
        var first = now - HOLD + 1;
        var d = first - _first;
        if (d == 0) {
            return;
        }
        _first = first;
        if (d < 0 || d >= HOLD) {
            // The clock was set back, or the last read is older than what is held: nothing held
            // is kept, and the cursor goes with it, so that the next read asks for HOLD samples
            // and reloads whatever the system's history still has.
            _values = new [HOLD]b;
            _cursor = null;
            return;
        }
        var kept = _values.slice(d, null);
        kept.addAll(new [d]b);
        _values = kept;
        var cursor = _cursor;
        if (cursor != null && cursor < first) {
            _cursor = null;
        }
    }

    function plotData(window as Period.Window) as PlotData? {
        if (!_ready) {
            return null;
        }
        var b = new PlotBuilder(window);
        built = b.addBytes(_values, _first);
        return b.finish();
    }

}
