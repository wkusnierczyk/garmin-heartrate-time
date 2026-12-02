using Toybox.Activity;
using Toybox.SensorHistory;
using Toybox.Time;

import Toybox.Lang;


// Where the current heart rate comes from (DESIGN.md §6.6). The decisions are in
// source/utils/HeartRate.mc; here are the two system calls, each guarded as the development
// build's collectors guard them: by `has`, by a null check on everything returned, and by
// a catch, so that a product or a moment without the call draws "--" and nothing else.
//
// Nothing is stored from here: the recording (#15) reads the system's history itself.
class HeartRateSource {

    // The history's newest sample, as last read, and when that was (epoch seconds).
    private var _sample as Number? = null;
    private var _sampleAt as Number? = null;
    private var _readAt as Number? = null;

    function initialize() {
    }

    // The heart rate to draw now, or null for none: the current value, or while there is
    // none the system history's newest sample, read at most once a minute and good for
    // three.
    function read() as Number? {
        var bpm = current();
        if (bpm != null) {
            return bpm;
        }
        var now = Time.now().value();
        if (HeartRate.readDue(_readAt, now)) {
            _readAt = now;
            readHistory();
        }
        return HeartRate.fresh(_sample, _sampleAt, now);
    }

    // Activity.getActivityInfo().currentHeartRate: null off the wrist. It needs no permission.
    private function current() as Number? {
        try {
            if (!((Toybox has :Activity) && (Activity has :getActivityInfo))) {
                return null;
            }
            // Declared never null in this SDK, and null in earlier ones: the cast keeps the check.
            var info = Activity.getActivityInfo() as Activity.Info?;
            if (info == null) {
                return null;
            }
            return HeartRate.valid(info.currentHeartRate);
        } catch (e) {
            return null;
        }
    }

    // The newest sample of the system's history alone (:period => 1), under the
    // SensorHistory permission. A failed read forgets the sample: an old one must not
    // outlive the call that could have replaced it.
    private function readHistory() as Void {
        _sample = null;
        _sampleAt = null;
        try {
            if (!((Toybox has :SensorHistory) && (SensorHistory has :getHeartRateHistory))) {
                return;
            }
            var iterator = SensorHistory.getHeartRateHistory(
                { :period => 1, :order => SensorHistory.ORDER_NEWEST_FIRST })
                as SensorHistory.SensorHistoryIterator?;
            if (iterator == null) {
                return;
            }
            var sample = iterator.next();
            if (sample == null) {
                return;
            }
            var data = sample.data;
            var when = sample.when;
            if (data != null && when != null) {
                _sample = data.toNumber();
                _sampleAt = when.value();
            }
        } catch (e) {
        }
    }

}
