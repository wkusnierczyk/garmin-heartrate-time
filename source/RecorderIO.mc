using Toybox.Application.Properties;
using Toybox.Application.Storage;
using Toybox.SensorHistory;
using Toybox.System;
using Toybox.Time;

import Toybox.Lang;


// The recorder's system calls (source/utils/Recorder.mc holds the routine): Application.Storage,
// SensorHistory and the two properties, each guarded so that a failure is an outcome, never a
// crash. (:background): the service runs the same recorder.


// Application.Storage, with free memory treated as a hard limit around every write: on the watch a
// Storage.setValue() of 5,000 bytes ended the face with an Out Of Memory error that no catch
// stops, while it had about 26 KB free (2026-12-04). So no value larger than a page (372 bytes) is
// ever stored here, and no write is tried with less than MIN_FREE bytes free: it is skipped, the
// run stops where it is, and the system's history still holds what it would have written.
//
// What the writes cost is kept for the development build's screens: the last and the largest time
// a write took, the free memory before the last write and the least seen, the writes skipped and
// those that threw.
(:background)
class StorageStore extends RecordStore {

    // At most a page is ever stored in one call, and a page needs a few hundred bytes to store.
    // 8 KB is twenty pages' worth: the watch's crash took a value of 5,000 bytes with 26 KB free.
    static const MIN_FREE = 8192;

    var writes as Number = 0;
    var writeMs as Number = 0;
    var writeMsMax as Number = 0;
    var free as Number = 0;
    var freeMin as Number = 0;
    var skipped as Number = 0;
    var failed as Number = 0;

    function initialize() {
        RecordStore.initialize();
    }

    function get(key as String) as Storage.ValueType {
        try {
            return Storage.getValue(key);
        } catch (e) {
            return null;
        }
    }

    function put(key as String, value as Storage.ValueType) as Boolean {
        var left = System.getSystemStats().freeMemory;
        free = left;
        if (freeMin == 0 || left < freeMin) {
            freeMin = left;
        }
        if (left < MIN_FREE) {
            skipped++;
            return false;
        }
        var started = System.getTimer();
        try {
            Storage.setValue(key, value);
        } catch (e) {
            failed++;
            return false;
        }
        writes++;
        writeMs = System.getTimer() - started;
        if (writeMs > writeMsMax) {
            writeMsMax = writeMs;
        }
        return true;
    }

    function remove(key as String) as Void {
        try {
            Storage.deleteValue(key);
        } catch (e) {
        }
    }

}


// SensorHistory.getHeartRateHistory, the newest `count` samples, newest first: a Number of entries,
// never a Duration, never without a cap (§16.4, step 4). Guarded by `has` and a null check.
(:background)
class SensorHistoryOpener extends History {

    function initialize() {
        History.initialize();
    }

    function open(count as Number) as SampleIterator? {
        if (!((Toybox has :SensorHistory) && (SensorHistory has :getHeartRateHistory))) {
            return null;
        }
        var iterator = SensorHistory.getHeartRateHistory(
            { :period => count, :order => SensorHistory.ORDER_NEWEST_FIRST })
            as SensorHistory.SensorHistoryIterator?;
        return (iterator == null) ? null : new SensorSamples(iterator);
    }

}


// SensorHistory's iterator as a SampleIterator.
(:background)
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


// Record history and Clear history as the properties hold them (DESIGN.md §15.1, §17). The service
// reads them (measured on the watch: it can) and writes neither.
(:background)
class PropertySwitches extends Switches {

    static const RECORD = "recordHistory";
    static const CLEAR = "clearHistory";

    function initialize() {
        Switches.initialize();
        record = PropertyUtils.getBoolean(RECORD, true);
        clear = PropertyUtils.getBoolean(CLEAR, false);
    }

}


// The face's: it sets Clear history back once it has carried it out, and Record history to what
// the watch last set when the property was never saved (§17.4). Properties set by the app are
// saved at onStop.
class FaceSwitches extends PropertySwitches {

    // Whether this process set Clear history back: then "q" may go at onStop (§17.4).
    static var reset as Boolean = false;

    function initialize() {
        PropertySwitches.initialize();
    }

    function resetClear() as Void {
        wrote = true;
        try {
            Properties.setValue(CLEAR, false);
            reset = true;
        } catch (e) {
        }
    }

    function setRecord(on as Boolean) as Void {
        wrote = true;
        try {
            Properties.setValue(RECORD, on);
        } catch (e) {
        }
    }

}
