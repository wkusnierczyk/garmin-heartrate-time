using Toybox.ActivityMonitor;
using Toybox.Application.Properties;
using Toybox.Application.Storage;
using Toybox.Background;
using Toybox.SensorHistory;
using Toybox.System;
using Toybox.Time;

import Toybox.Lang;


// The development build's background service: the recorder's (#15, RecorderService.run), first,
// and then what it measures (design/recording.md, M7 and M11; design/DESIGN.md, section 20,
// questions 1, 10 and 12). Every 2 hours it runs the recorder and stores what that run did
// (DevKeys.RECORDER_SERVICE), then tries the three heart-rate calls, counts the samples the history
// gives, reads the memory it has, reads the key the face stores and writes its own, and notes how
// late it ran. The measurements page shows the last eight runs and the recorder's last.
//
// Everything here is loaded into the background process, which has half the face's memory
// or less: it holds nothing between calls and walks at most 360 samples per call.
(:background)
class DevService extends System.ServiceDelegate {

    private const MAX_SAMPLES = 360;

    function initialize() {
        ServiceDelegate.initialize();
    }

    function onTemporalEvent() as Void {
        record();
        Background.exit(run());
    }

    // The recorder's run, as the store builds' service makes it, and its figures stored. Its
    // samples come on top of the 720 the measurements walk below; the watch's service ran those in
    // about 310 ms (2026-12-04).
    function record() as Void {
        var started = System.getTimer();
        var store = new StorageStore();
        try {
            var rec = RecorderService.run(new Retention.Plan(Retention.week()), store, new SensorHistoryOpener(),
                new PropertySwitches(), Time.now().value());
            var figures = DevRecService.figures(rec, store, Time.now().value(), System.getTimer() - started);
            Storage.setValue(DevKeys.RECORDER_SERVICE, figures as Storage.ValueType);
            System.println("HRT service rec " + rec.outcome + " asked " + rec.asked + " walked " + rec.walked
                + " placed " + rec.placed + " written " + rec.written + " erased " + rec.erased
                + " free min " + store.freeMin + " ms " + (System.getTimer() - started));
        } catch (e) {
            DevCalls.lastError = "rec: " + e.getErrorMessage();
        }
    }

    // One run; returns its number. Apart from onTemporalEvent so that a test can call it:
    // Background.exit ends the process.
    function run() as Number {
        var started = System.getTimer();
        var now = Time.now().value();

        var store = 1;
        var runs = [] as Array<Number>;
        try {
            var stored = Storage.getValue(DevKeys.SERVICE_RUNS);
            if (stored instanceof Lang.Array && stored.size() % DevKeys.RUN_SIZE == 0
                    && stored.size() <= DevKeys.RUNS_KEPT * DevKeys.RUN_SIZE) {
                runs = stored as Array<Number>;
            }
        } catch (e) {
            store = 0;
            DevCalls.lastError = "get: " + e.getErrorMessage();
        }

        var seq = 1;
        var late = DevCalls.NONE;
        var size = runs.size();
        if (size >= DevKeys.RUN_SIZE) {
            var prevSeq = runs[size - DevKeys.RUN_SIZE + DevKeys.RUN_SEQ];
            var prevTime = runs[size - DevKeys.RUN_SIZE + DevKeys.RUN_TIME];
            if (prevSeq instanceof Lang.Number && prevTime instanceof Lang.Number) {
                seq = prevSeq + 1;
                late = now - prevTime - DevKeys.SERVICE_PERIOD;
            }
        }
        if (size >= DevKeys.RUNS_KEPT * DevKeys.RUN_SIZE) {
            runs = runs.slice(DevKeys.RUN_SIZE, null);
        }
        var at = runs.size();
        for (var i = 0; i < DevKeys.RUN_SIZE; i++) {
            runs.add(0);
        }
        runs[at + DevKeys.RUN_SEQ] = seq;
        runs[at + DevKeys.RUN_TIME] = now;
        runs[at + DevKeys.RUN_LATE] = late;
        runs[at + DevKeys.RUN_STORE] = store;
        runs[at + DevKeys.RUN_EVENT_AGE] = eventAge(now);
        runs[at + DevKeys.RUN_FACE_AGE] = faceAge(now);
        put(runs, at, 1, started);

        runs[at + DevKeys.RUN_CURRENT] = DevCalls.codeOf(DevCalls.current());
        put(runs, at, 2, started);

        var counted = sensorHistory();
        runs[at + DevKeys.RUN_SENSOR] = counted[0];
        runs[at + DevKeys.RUN_SENSOR_N] = counted[1];
        put(runs, at, 3, started);

        counted = activityMonitor();
        runs[at + DevKeys.RUN_MONITOR] = counted[0];
        runs[at + DevKeys.RUN_MONITOR_N] = counted[1];
        put(runs, at, 4, started);

        try {
            var stats = System.getSystemStats();
            runs[at + DevKeys.RUN_USED] = stats.usedMemory;
            runs[at + DevKeys.RUN_FREE] = stats.freeMemory;
            runs[at + DevKeys.RUN_TOTAL] = stats.totalMemory;
        } catch (e) {
            DevCalls.lastError = "mem: " + e.getErrorMessage();
        }
        put(runs, at, 5, started);

        // The face reads this small key every minute, and the runs only when it changes.
        try {
            Storage.setValue(DevKeys.SERVICE_BEAT, [seq, now] as Array<Storage.ValueType>);
        } catch (e) {
            DevCalls.lastError = "beat: " + e.getErrorMessage();
        }

        // Last, with every other figure already stored: writing a property from the
        // background is documented as not possible, and if that failure cannot be caught
        // the run ends here, at stage 5.
        runs[at + DevKeys.RUN_PROPERTIES] = properties();
        put(runs, at, 9, started);
        try {
            var error = DevCalls.lastError;
            if (error != null) {
                Storage.setValue(DevKeys.SERVICE_ERROR, error);
            }
        } catch (e) {
        }
        System.println("HRT service #" + seq + " late=" + late
            + " cur=" + runs[at + DevKeys.RUN_CURRENT]
            + " S=" + runs[at + DevKeys.RUN_SENSOR] + "/" + runs[at + DevKeys.RUN_SENSOR_N]
            + " A=" + runs[at + DevKeys.RUN_MONITOR] + "/" + runs[at + DevKeys.RUN_MONITOR_N]
            + " free=" + runs[at + DevKeys.RUN_FREE]);
        return seq;
    }

    // Stores the runs with the stage reached. A write that throws leaves the stage behind,
    // which is how the page shows it.
    private function put(runs as Array<Number>, at as Number, stage as Number, started as Number) as Void {
        runs[at + DevKeys.RUN_STAGE] = stage;
        runs[at + DevKeys.RUN_MS] = System.getTimer() - started;
        try {
            Storage.setValue(DevKeys.SERVICE_RUNS, runs as Storage.ValueType);
        } catch (e) {
            DevCalls.lastError = "set: " + e.getErrorMessage();
        }
    }

    private function eventAge(now as Number) as Number {
        try {
            var last = Background.getLastTemporalEventTime();
            if (last != null) {
                return now - last.value();
            }
        } catch (e) {
            DevCalls.lastError = "event: " + e.getErrorMessage();
        }
        return DevCalls.NONE;
    }

    private function faceAge(now as Number) as Number {
        try {
            var beat = Storage.getValue(DevKeys.FACE_BEAT);
            if (beat instanceof Lang.Number) {
                return now - beat;
            }
        } catch (e) {
            DevCalls.lastError = "beat: " + e.getErrorMessage();
        }
        return DevCalls.NONE;
    }

    // [code, samples counted], newest first, so that the first sample says whether a value
    // is there now.
    private function sensorHistory() as Array<Number> {
        var n = 0;
        try {
            if (!((Toybox has :SensorHistory) && (SensorHistory has :getHeartRateHistory))) {
                return [DevCalls.NO_SYMBOL, 0];
            }
            // Declared never null; the cast keeps the check below, which costs nothing.
            var iterator = SensorHistory.getHeartRateHistory(
                { :period => MAX_SAMPLES, :order => SensorHistory.ORDER_NEWEST_FIRST })
                as SensorHistory.SensorHistoryIterator?;
            if (iterator == null) {
                return [DevCalls.RETURNED_NULL, 0];
            }
            var code = DevCalls.OK_NO_VALUE;
            for (var i = 0; i < MAX_SAMPLES; i++) {
                var sample = iterator.next();
                if (sample == null) {
                    break;
                }
                if (i == 0 && sample.data != null) {
                    code = DevCalls.OK_VALUE;
                }
                n++;
            }
            return [code, n];
        } catch (e) {
            DevCalls.lastError = "S: " + e.getErrorMessage();
            return [DevCalls.EXCEPTION, n];
        }
    }

    private function activityMonitor() as Array<Number> {
        var n = 0;
        try {
            if (!((Toybox has :ActivityMonitor) && (ActivityMonitor has :getHeartRateHistory))) {
                return [DevCalls.NO_SYMBOL, 0];
            }
            var iterator = ActivityMonitor.getHeartRateHistory(MAX_SAMPLES, true) as ActivityMonitor.HeartRateIterator?;
            if (iterator == null) {
                return [DevCalls.RETURNED_NULL, 0];
            }
            var code = DevCalls.OK_NO_VALUE;
            for (var i = 0; i < MAX_SAMPLES; i++) {
                var sample = iterator.next();
                if (sample == null) {
                    break;
                }
                var rate = sample.heartRate;
                if (i == 0 && rate != null && rate != ActivityMonitor.INVALID_HR_SAMPLE) {
                    code = DevCalls.OK_VALUE;
                }
                n++;
            }
            return [code, n];
        } catch (e) {
            DevCalls.lastError = "A: " + e.getErrorMessage();
            return [DevCalls.EXCEPTION, n];
        }
    }

    // Question 12: can the service read a property, and write one? It writes back the value
    // it read, so the switch does not move.
    private function properties() as Number {
        var result = 0;
        var value = null;
        try {
            value = Properties.getValue("devPremium");
            result = 1;
        } catch (e) {
            DevCalls.lastError = "prop get: " + e.getErrorMessage();
        }
        if (value instanceof Lang.Boolean) {
            try {
                Properties.setValue("devPremium", value);
                result = 3;
            } catch (e) {
                DevCalls.lastError = "prop set: " + e.getErrorMessage();
            }
        }
        return result;
    }

}
