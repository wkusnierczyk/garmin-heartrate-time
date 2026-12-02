using Toybox.ActivityMonitor;
using Toybox.Application.Storage;
using Toybox.Background;
using Toybox.SensorHistory;
using Toybox.System;
using Toybox.Time;

import Toybox.Lang;


// The development build's collectors (issue #29; design/DESIGN.md, sections 19 and 20):
// what the owner's day of wear is to measure, counted while the face runs.
//
// - Everything is counted in memory and stored in Application.Storage only from
//   onEnterSleep(), onHide() and onStop() (save), never from onUpdate(): a write a second
//   in high power would disturb what is being measured. The on-demand steps of the
//   measurements page (the probes, the reset) store their own results.
// - Nothing here may take the face down: every system call that can throw or return null
//   is guarded, a failure is recorded as a result, and each entry point catches what is
//   left and counts it (FAULTS).
// - Every loop is bounded, and no call walks more than MAX_WALK samples, except the two
//   explicit steps run from the page (the full walk and the watchdog step).
class DevStats {

    // The counters, DevKeys.COUNTERS. Times are epoch seconds, 0 for never.
    enum {
        RESET_TIME,
        STARTS,
        STOPS, STOP_TIME,
        SHOWS, SHOW_TIME,
        HIDES, HIDE_TIME,
        SLEEPS, SLEEP_TIME,         // onEnterSleep
        WAKES, WAKE_TIME,           // onExitSleep
        UPDATES, UPDATES_ASLEEP,    // onUpdate calls: all, and between the sleep callbacks
        MODE_HIGH, MODE_LOW, MODE_OFF, MODE_OTHER,  // System.getDisplayMode() per onUpdate
        MODE_NONE,                  // onUpdate calls on a product without getDisplayMode
        LAG,                        // onUpdate calls not asleep by the callbacks, display not in high power
        SAVES, SAVE_TIME, SAVE_FAILS, SAVE_MS, SAVE_MS_MAX,
        MEM_USED, MEM_FREE, MEM_TOTAL, MEM_USED_MAX, MEM_FREE_MIN, MEM_TIME,
        LAST_HOUR, LAST_MINUTE, LAST_ASLEEP_MINUTE, // MinuteCounts' state
        LOW_VALUE, LOW_NULL,        // low-power reads of the current value: a number, none
        STORAGE_CHANGED, STORAGE_CHANGED_TIME,  // onStorageChanged calls
        BACKGROUND_DATA, BACKGROUND_DATA_TIME,  // onBackgroundData calls
        SERVICE_SEQ,                // the service's last run the face has seen in storage
        SERVICE_SEEN,               // runs seen
        SERVICE_DELAY, SERVICE_DELAY_MAX,   // seconds from a run to the face's seeing it
        REGISTER_CODE, REGISTER_TIME,   // the temporal event: 1 registered, 2 was registered, 3 no symbol, 5 threw
        AGREE, AGREE_TIME,          // Hist.agree of the last two summaries
        FAULTS, FAULT_TIME,         // exceptions caught at an entry point
        COUNTERS
    }

    // Check A, DevKeys.CHECK_A: for each call, CALL_SIZE numbers.
    enum { CALL_CURRENT, CALL_SENSOR, CALL_MONITOR, CALLS }
    enum {
        CALL_CODE,      // the last DevCalls code
        CALL_VALUE,     // times the call worked and gave a value
        CALL_NO_VALUE,  // times it worked and gave none
        CALL_FAILED,    // times it did not work
        CALL_TIME,      // when it was last made
        CALL_SIZE
    }

    // The probes, DevKeys.PROBES.
    enum {
        PAGE_CODE, PAGE_WRITE_MS, PAGE_READ_MS, PAGE_WRITE_MEM, PAGE_READ_MEM, PAGE_TIME,
        BIG_CODE, BIG_WRITE_MS, BIG_READ_MS, BIG_WRITE_MEM, BIG_READ_MEM, BIG_TIME,
        LEASE_CODE, LEASE_WRITE_MS, LEASE_READ_MS, LEASE_WRITE_MEM, LEASE_READ_MEM, LEASE_TIME,
        WATCHDOG_TRYING, WATCHDOG_PASSED, WATCHDOG_SAMPLES, WATCHDOG_TIME,
        PROBES
    }
    const PROBE_SIZE = 6;

    // A storage probe's code.
    enum {
        PROBE_NOT_RUN,
        PROBE_OK,           // stored, read back, the same
        PROBE_WRITE_THREW,
        PROBE_READ_THREW,
        PROBE_WRONG_TYPE,   // what came back is not what went in
        PROBE_DIFFERENT     // the same type, another size or content
    }

    // A page of the store, and a larger value (design/DESIGN.md, section 16; issue #29).
    const PAGE_BYTES = 372;
    const BIG_BYTES = 5000;
    // Writes and reads timed per probe: one write is too short for a millisecond timer.
    const PROBE_REPEATS = 4;

    // No call walks more samples than this unless the page's explicit steps ask.
    const MAX_WALK = 360;
    // The explicit full walk's bound: a 48-hour history is 2880 samples.
    const MAX_FULL_WALK = 3000;
    const MAX_WATCHDOG_WALKS = 64;
    const LINES_KEPT = 8;
    const STARTS_KEPT = 8;

    // Steps waiting for an onUpdate: at most one runs per call.
    enum { STEP_SENSOR = 1, STEP_MONITOR = 2, STEP_FULL = 4 }

    // What has changed since the last save, beyond the counters and the minutes.
    enum { DIRTY_CALLS = 1, DIRTY_HISTORY = 2, DIRTY_LINES = 4, DIRTY_MATCH = 8, DIRTY_STARTS = 16, DIRTY_PROBES = 32, DIRTY_ALL = 63 }

    var counters as Array<Number>;
    var calls as Array<Number>;
    var minutes as MinuteCounts;
    var history as Array<Number>;
    var lines as Array<String>;
    // Check E: LowReads.TOTALS totals, then LowReads' pairs, then the time of the last scoring.
    var match as Array<Number>;
    var starts as Array<Number>;
    var probes as Array<Number>;
    // The service's runs as last read from storage, DevKeys.RUN_SIZE numbers each.
    var service as Array<Number>;
    var error as String = "";
    var serviceError as String = "";

    private var _reads as LowReads;
    private var _histogram as Array<Number>;
    private var _window as Array<Number>;
    private var _pending as Number = 0;
    private var _dirty as Number = 0;
    private var _halfHour as Number = 0;

    function initialize() {
        counters = zeros(COUNTERS);
        calls = zeros(CALLS * CALL_SIZE);
        minutes = new MinuteCounts();
        history = zeros(Hist.SLOTS * Hist.SIZE);
        lines = [] as Array<String>;
        _reads = new LowReads();
        match = zeros(matchSize());
        starts = [] as Array<Number>;
        probes = zeros(PROBES);
        service = [] as Array<Number>;
        _histogram = IntervalStats.create();
        _window = zeros(_reads.WINDOW);
    }

    function matchSize() as Number {
        return LowReads.TOTALS + _reads.PAIRS * _reads.PAIR_SIZE + 1;
    }

    static function zeros(size as Number) as Array<Number> {
        var array = new [size] as Array<Number>;
        for (var i = 0; i < size; i++) {
            array[i] = 0;
        }
        return array;
    }

    function pending() as Boolean {
        return _pending != 0;
    }

    // ---- The face's hooks ----

    // Once, when the face starts: what was stored comes back, and the start is counted.
    function start() as Void {
        try {
            load();
            var now = Time.now().value();
            counters[STARTS] += 1;
            if (counters[RESET_TIME] == 0) {
                counters[RESET_TIME] = now;
            }
            if (starts.size() >= STARTS_KEPT) {
                starts = starts.slice(1, null);
            }
            starts.add(now);
            _dirty |= DIRTY_STARTS;
            memory(now);
            register(now);
            // A summary now, and the next at the next half hour, not at the next minute.
            _pending |= STEP_SENSOR | STEP_MONITOR;
            _halfHour = now / 1800;
            System.println("HRT start #" + counters[STARTS] + " stops=" + counters[STOPS]
                + " used=" + counters[MEM_USED] + " free=" + counters[MEM_FREE]
                + " reg=" + counters[REGISTER_CODE]);
        } catch (e) {
            fault(e);
        }
    }

    // From every onUpdate of the face. asleep is the flag the sleep callbacks keep; mode is
    // System.getDisplayMode(), or null on a product without the call.
    function onUpdate(asleep as Boolean, mode as System.DisplayMode or Null) as Void {
        try {
            counters[UPDATES] += 1;
            if (asleep) {
                counters[UPDATES_ASLEEP] += 1;
            }
            var low = asleep;
            if (mode == null) {
                counters[MODE_NONE] += 1;
            } else if (mode == System.DISPLAY_MODE_HIGH_POWER) {
                counters[MODE_HIGH] += 1;
            } else {
                low = true;
                if (mode == System.DISPLAY_MODE_LOW_POWER) {
                    counters[MODE_LOW] += 1;
                } else if (mode == System.DISPLAY_MODE_OFF) {
                    counters[MODE_OFF] += 1;
                } else {
                    counters[MODE_OTHER] += 1;
                }
                if (!asleep) {
                    counters[LAG] += 1;
                }
            }

            var now = Time.now().value();
            var localMinute = (now + System.getClockTime().timeZoneOffset) / 60;
            if (minutes.tick(localMinute, asleep)) {
                everyMinute(now, low);
            }
            if (_pending != 0) {
                step(now);
            }
        } catch (e) {
            fault(e);
        }
    }

    function onShow() as Void {
        try {
            var now = Time.now().value();
            counters[SHOWS] += 1;
            counters[SHOW_TIME] = now;
            // Back on screen after a while: a fresh look at the history, which is what the
            // steps "another face" and "an activity" of the procedure read.
            if (now - history[Hist.SENSOR * Hist.SIZE + Hist.TIME] > 600) {
                _pending |= STEP_SENSOR | STEP_MONITOR;
            }
        } catch (e) {
            fault(e);
        }
    }

    function onHide() as Void {
        var now = Time.now().value();
        counters[HIDES] += 1;
        counters[HIDE_TIME] = now;
        save(now);
    }

    function onEnterSleep() as Void {
        var now = Time.now().value();
        counters[SLEEPS] += 1;
        counters[SLEEP_TIME] = now;
        save(now);
    }

    function onExitSleep() as Void {
        counters[WAKES] += 1;
        counters[WAKE_TIME] = Time.now().value();
    }

    function onStop() as Void {
        var now = Time.now().value();
        counters[STOPS] += 1;
        counters[STOP_TIME] = now;
        save(now);
        System.println("HRT stop #" + counters[STOPS] + " updates=" + counters[UPDATES]);
    }

    function onStorageChanged() as Void {
        counters[STORAGE_CHANGED] += 1;
        counters[STORAGE_CHANGED_TIME] = Time.now().value();
    }

    function onBackgroundData() as Void {
        counters[BACKGROUND_DATA] += 1;
        counters[BACKGROUND_DATA_TIME] = Time.now().value();
    }

    // ---- The measurements page's steps ----

    // Asks for a summary of both calls now; the page's updates run it.
    function requestSummary() as Void {
        _pending |= STEP_SENSOR | STEP_MONITOR;
    }

    // The explicit step: the whole SensorHistory, with no period, in one call.
    function requestFullWalk() as Void {
        _pending |= STEP_FULL;
    }

    // Runs one waiting step, from the page's onUpdate.
    function pump() as Void {
        try {
            if (_pending != 0) {
                step(Time.now().value());
            }
        } catch (e) {
            fault(e);
        }
    }

    // Reads the service's runs again, for the page.
    function refreshService() as Void {
        service = loadNumbers(DevKeys.SERVICE_RUNS, -DevKeys.RUN_SIZE);
        serviceError = loadString(DevKeys.SERVICE_ERROR);
    }

    // Clears every measurement, in memory and in storage, the service's included.
    function reset() as Void {
        var keys = [
            DevKeys.CHECK_A, DevKeys.MINUTES_ALL, DevKeys.MINUTES_ASLEEP, DevKeys.SUMMARY_LINES,
            DevKeys.SERVICE_RUNS, DevKeys.COUNTERS, DevKeys.WATCHDOG, DevKeys.HISTORY, DevKeys.MATCH,
            DevKeys.STARTS, DevKeys.PROBES, DevKeys.ERROR, DevKeys.FACE_BEAT, DevKeys.SERVICE_BEAT,
            DevKeys.SERVICE_ERROR, DevKeys.SCRATCH
        ] as Array<String>;
        for (var i = 0; i < keys.size(); i++) {
            try {
                Storage.deleteValue(keys[i]);
            } catch (e) {
                fault(e);
            }
        }
        var now = Time.now().value();
        counters = zeros(COUNTERS);
        counters[RESET_TIME] = now;
        calls = zeros(CALLS * CALL_SIZE);
        minutes.clear();
        history = zeros(Hist.SLOTS * Hist.SIZE);
        lines = [] as Array<String>;
        _reads = new LowReads();
        match = zeros(matchSize());
        starts = [] as Array<Number>;
        probes = zeros(PROBES);
        service = [] as Array<Number>;
        error = "";
        serviceError = "";
        _pending = 0;
        _dirty = DIRTY_ALL;
        System.println("HRT reset");
        save(now);
    }

    // On demand only: stores, reads back and times a value of `bytes` bytes as a
    // ByteArray (design/recording.md, M2 and M3; the store's fallback depends on whether a
    // ByteArray can be stored at all), or, with bytes 0, a lease: four numbers. slot is
    // PAGE_CODE, BIG_CODE or LEASE_CODE.
    function probeStorage(slot as Number, bytes as Number) as Void {
        var now = Time.now().value();
        var code = PROBE_OK;
        var writeMs = 0;
        var readMs = 0;
        var writeMem = 0;
        var readMem = 0;
        try {
            var value;
            if (bytes > 0) {
                var data = new [bytes]b;
                // Marks instead of a filled array: a loop over 5,000 bytes is a good part
                // of the watchdog's budget on fr255.
                data[0] = 0x48;
                data[1] = 0x52;
                data[bytes / 2] = 0xA5;
                data[bytes - 1] = 0x5A;
                value = data;
            } else {
                value = [now, 1, 2, 3] as Array<Number>;
            }
            var before = used();
            var t0 = System.getTimer();
            try {
                for (var i = 0; i < PROBE_REPEATS; i++) {
                    Storage.setValue(DevKeys.SCRATCH, value as Storage.ValueType);
                }
            } catch (e) {
                code = PROBE_WRITE_THREW;
                note("probe set", e);
            }
            var t1 = System.getTimer();
            writeMs = t1 - t0;
            writeMem = used() - before;
            if (code == PROBE_OK) {
                var back = null;
                try {
                    for (var i = 0; i < PROBE_REPEATS; i++) {
                        back = Storage.getValue(DevKeys.SCRATCH);
                    }
                } catch (e) {
                    code = PROBE_READ_THREW;
                    note("probe get", e);
                }
                readMs = System.getTimer() - t1;
                readMem = used() - before;
                if (code == PROBE_OK) {
                    code = compare(value, back);
                }
            }
            Storage.deleteValue(DevKeys.SCRATCH);
        } catch (e) {
            code = PROBE_WRITE_THREW;
            note("probe", e);
        }
        probes[slot] = code;
        probes[slot + 1] = writeMs;
        probes[slot + 2] = readMs;
        probes[slot + 3] = writeMem;
        probes[slot + 4] = readMem;
        probes[slot + 5] = now;
        _dirty |= DIRTY_PROBES;
        System.println("HRT probe " + bytes + "B code=" + code + " w" + PROBE_REPEATS + "=" + writeMs
            + "ms r" + PROBE_REPEATS + "=" + readMs + "ms mem=" + writeMem + "/" + readMem);
    }

    private function compare(sent as ByteArray or Array<Number>, back as Storage.ValueType) as Number {
        if (sent instanceof Lang.ByteArray) {
            if (!(back instanceof Lang.ByteArray)) {
                return PROBE_WRONG_TYPE;
            }
            var size = sent.size();
            if (back.size() != size || back[0] != sent[0] || back[1] != sent[1]
                    || back[size / 2] != sent[size / 2] || back[size - 1] != sent[size - 1]
                    || back[2] != 0 || back[size - 2] != 0) {
                return PROBE_DIFFERENT;
            }
            return PROBE_OK;
        }
        if (!(back instanceof Lang.Array)) {
            return PROBE_WRONG_TYPE;
        }
        if (back.size() != sent.size()) {
            return PROBE_DIFFERENT;
        }
        for (var i = 0; i < sent.size(); i++) {
            if (!sent[i].equals(back[i])) {
                return PROBE_DIFFERENT;
            }
        }
        return PROBE_OK;
    }

    // On demand only, and meant to end the app sooner or later: check F's bracket
    // (design/system-heart-rate.md). The watchdog cannot be read, only tripped. Each run
    // doubles the number of walks of the history made in ONE call, storing the count before
    // it tries and after it passes: a trip ends the app, and the stored "trying" without a
    // matching "passed" is the first count that failed.
    function watchdogStep() as Void {
        var now = Time.now().value();
        var passed = 0;
        try {
            var stored = Storage.getValue(DevKeys.WATCHDOG);
            if (stored instanceof Lang.Array && stored.size() == 2) {
                var p = stored[1];
                if (p instanceof Lang.Number) {
                    passed = p;
                }
            }
            var trying = (passed < 1) ? 1 : passed * 2;
            if (trying > MAX_WATCHDOG_WALKS) {
                trying = MAX_WATCHDOG_WALKS;
            }
            Storage.setValue(DevKeys.WATCHDOG, [trying, passed] as Array<Storage.ValueType>);
            probes[WATCHDOG_TRYING] = trying;
            probes[WATCHDOG_PASSED] = passed;
            probes[WATCHDOG_TIME] = now;
            Storage.setValue(DevKeys.PROBES, probes as Storage.ValueType);

            var samples = 0;
            for (var i = 0; i < trying; i++) {
                var walk = new HistoryWalk(_histogram, null, 0);
                walkSensor(walk, MAX_WALK, MAX_WALK, Hist.FULL, false);
                samples = walk.n;
            }

            Storage.setValue(DevKeys.WATCHDOG, [trying, trying] as Array<Storage.ValueType>);
            probes[WATCHDOG_PASSED] = trying;
            probes[WATCHDOG_SAMPLES] = samples;
            _dirty |= DIRTY_PROBES;
            System.println("HRT watchdog passed " + trying + " x " + samples);
        } catch (e) {
            note("watchdog", e);
        }
    }

    // ---- Once a minute ----

    private function everyMinute(now as Number, low as Boolean) as Void {
        var rate = DevCalls.current();
        tally(CALL_CURRENT, DevCalls.codeOf(rate), now);
        if (low) {
            lowRead(now / 60, rate);
        }
        memory(now);
        serviceBeat(now);
        var halfHour = now / 1800;
        if (halfHour != _halfHour) {
            _halfHour = halfHour;
            _pending |= STEP_SENSOR | STEP_MONITOR;
        }
    }

    // A low-power read of the current value, in epoch minute `minute`: a number waits for
    // the next SensorHistory summary, which pairs it with the history (check E). Public
    // for the tests, which have no low power to read in.
    function lowRead(minute as Number, rate as Number) as Void {
        if (rate >= 0) {
            counters[LOW_VALUE] += 1;
            _reads.add(minute, rate);
        } else {
            counters[LOW_NULL] += 1;
        }
    }

    private function tally(call as Number, code as Number, now as Number) as Void {
        var at = call * CALL_SIZE;
        if (calls[at + CALL_CODE] != code) {
            _dirty |= DIRTY_CALLS;
            if (code == DevCalls.EXCEPTION) {
                var text = DevCalls.lastError;
                if (text != null) {
                    error = text;
                }
            }
        }
        calls[at + CALL_CODE] = code;
        if (code == DevCalls.OK_VALUE) {
            calls[at + CALL_VALUE] += 1;
        } else if (code == DevCalls.OK_NO_VALUE) {
            calls[at + CALL_NO_VALUE] += 1;
        } else {
            calls[at + CALL_FAILED] += 1;
        }
        calls[at + CALL_TIME] = now;
    }

    private function used() as Number {
        return System.getSystemStats().usedMemory;
    }

    private function memory(now as Number) as Void {
        var stats = System.getSystemStats();
        var usedNow = stats.usedMemory;
        var freeNow = stats.freeMemory;
        counters[MEM_USED] = usedNow;
        counters[MEM_FREE] = freeNow;
        counters[MEM_TOTAL] = stats.totalMemory;
        counters[MEM_TIME] = now;
        if (usedNow > counters[MEM_USED_MAX]) {
            counters[MEM_USED_MAX] = usedNow;
        }
        if (counters[MEM_FREE_MIN] == 0 || freeNow < counters[MEM_FREE_MIN]) {
            counters[MEM_FREE_MIN] = freeNow;
        }
    }

    // Has the service run since the face last looked? Its beat is two numbers, read once a
    // minute; the runs themselves are read only when the beat has moved (M11: does one
    // process see the other's write, and how soon).
    private function serviceBeat(now as Number) as Void {
        try {
            var beat = Storage.getValue(DevKeys.SERVICE_BEAT);
            if (beat instanceof Lang.Array && beat.size() == 2) {
                var seq = beat[0];
                var time = beat[1];
                if (seq instanceof Lang.Number && time instanceof Lang.Number && seq != counters[SERVICE_SEQ]) {
                    var delay = now - time;
                    counters[SERVICE_SEQ] = seq;
                    counters[SERVICE_SEEN] += 1;
                    counters[SERVICE_DELAY] = delay;
                    if (delay > counters[SERVICE_DELAY_MAX]) {
                        counters[SERVICE_DELAY_MAX] = delay;
                    }
                    refreshService();
                    System.println("HRT saw service #" + seq + " after " + delay + "s");
                }
            }
        } catch (e) {
            note("beat", e);
        }
    }

    // The temporal event, once: registering again would start the two hours over, so a
    // face that restarts often would never see its service run.
    private function register(now as Number) as Void {
        var code = DevCalls.NO_SYMBOL;
        try {
            if ((Toybox has :Background) && (Background has :registerForTemporalEvent)) {
                var registered = Background.getTemporalEventRegisteredTime();
                if (registered instanceof Time.Duration && registered.value() == DevKeys.SERVICE_PERIOD) {
                    code = 2;
                } else {
                    Background.registerForTemporalEvent(new Time.Duration(DevKeys.SERVICE_PERIOD));
                    code = 1;
                    counters[REGISTER_TIME] = now;
                }
            }
        } catch (e) {
            code = DevCalls.EXCEPTION;
            note("register", e);
        }
        counters[REGISTER_CODE] = code;
    }

    // ---- The history summaries ----

    private function step(now as Number) as Void {
        if ((_pending & STEP_SENSOR) != 0) {
            _pending &= ~STEP_SENSOR;
            summariseSensor(now);
        } else if ((_pending & STEP_MONITOR) != 0) {
            _pending &= ~STEP_MONITOR;
            summariseMonitor(now);
            counters[AGREE] = Hist.agree(history, Hist.SENSOR, Hist.MONITOR);
            counters[AGREE_TIME] = now;
        } else if ((_pending & STEP_FULL) != 0) {
            _pending &= ~STEP_FULL;
            var walk = new HistoryWalk(_histogram, null, 0);
            finish(Hist.FULL, CALL_SENSOR, walk, walkSensor(walk, null, MAX_FULL_WALK, Hist.FULL, true), now, "F");
        } else {
            _pending = 0;
        }
    }

    private function summariseSensor(now as Number) as Void {
        // Check E's window: the history's minutes around the low-power reads that wait.
        var base = _reads.windowBase();
        var window = null;
        if (base > 0) {
            window = _window;
            for (var i = 0; i < window.size(); i++) {
                window[i] = 0;
            }
        }
        var walk = new HistoryWalk(_histogram, window, base);
        var code = walkSensor(walk, MAX_WALK, MAX_WALK, Hist.SENSOR, true);
        finish(Hist.SENSOR, CALL_SENSOR, walk, code, now, "S");
        if (window != null && DevCalls.worked(code) && walk.newest > 0) {
            var pairs = match.slice(LowReads.TOTALS, LowReads.TOTALS + _reads.PAIRS * _reads.PAIR_SIZE) as Array<Number>;
            var scored = _reads.score(window, base, walk.newest / 60, match, pairs);
            if (scored > 0) {
                for (var i = 0; i < pairs.size(); i++) {
                    match[LowReads.TOTALS + i] = pairs[i];
                }
                match[match.size() - 1] = now;
                _dirty |= DIRTY_MATCH;
                System.println("HRT E +" + scored
                    + " before=" + match[LowReads.BEFORE_SUM] + "/" + match[LowReads.BEFORE_N]
                    + " own=" + match[LowReads.OWN_SUM] + "/" + match[LowReads.OWN_N]
                    + " after=" + match[LowReads.AFTER_SUM] + "/" + match[LowReads.AFTER_N]);
            }
        }
    }

    private function summariseMonitor(now as Number) as Void {
        var walk = new HistoryWalk(_histogram, null, 0);
        var at = Hist.MONITOR * Hist.SIZE;
        var code = DevCalls.NO_SYMBOL;
        var started = System.getTimer();
        history[at + Hist.MEM_BEFORE] = used();
        history[at + Hist.MEM_ITERATOR] = history[at + Hist.MEM_BEFORE];
        history[at + Hist.MEM_PEAK] = history[at + Hist.MEM_BEFORE];
        history[at + Hist.IT_OLDEST] = 0;
        history[at + Hist.IT_MIN] = DevCalls.NONE;
        history[at + Hist.IT_MAX] = DevCalls.NONE;
        try {
            if ((Toybox has :ActivityMonitor) && (ActivityMonitor has :getHeartRateHistory)) {
                // Declared never null; the cast keeps the check below.
                var iterator = ActivityMonitor.getHeartRateHistory(MAX_WALK, false) as ActivityMonitor.HeartRateIterator?;
                var peak = used();
                history[at + Hist.MEM_ITERATOR] = peak;
                if (iterator == null) {
                    code = DevCalls.RETURNED_NULL;
                } else {
                    for (var i = 0; i < MAX_WALK; i++) {
                        var sample = iterator.next();
                        if (sample == null) {
                            break;
                        }
                        var rate = sample.heartRate;
                        if (rate != null && rate == ActivityMonitor.INVALID_HR_SAMPLE) {
                            rate = null;
                        }
                        var when = sample.when;
                        walk.add((when != null) ? when.value() : null, rate);
                        if ((i & 15) == 15) {
                            var now16 = used();
                            if (now16 > peak) {
                                peak = now16;
                            }
                        }
                    }
                    var least = iterator.getMin();
                    var most = iterator.getMax();
                    history[at + Hist.IT_MIN] = (least != null) ? least : DevCalls.NONE;
                    history[at + Hist.IT_MAX] = (most != null) ? most : DevCalls.NONE;
                    code = walk.lastHadValue ? DevCalls.OK_VALUE : DevCalls.OK_NO_VALUE;
                }
                history[at + Hist.MEM_PEAK] = peak;
                // Released, so that MEM_AFTER is what the walk leaves behind.
                iterator = null;
            }
        } catch (e) {
            code = DevCalls.EXCEPTION;
            note("A", e);
        }
        history[at + Hist.MEM_AFTER] = used();
        history[at + Hist.MS] = System.getTimer() - started;
        finish(Hist.MONITOR, CALL_MONITOR, walk, code, now, "A");
    }

    // SensorHistory.getHeartRateHistory, oldest first, walked into `walk`: at most `limit`
    // samples of the `period` asked for (null: everything there is). Returns the DevCalls
    // code; with `record`, the memory and time figures go into the slot.
    private function walkSensor(
        walk as HistoryWalk, period as Number?, limit as Number, slot as Number, record as Boolean
    ) as Number {
        var at = slot * Hist.SIZE;
        var code = DevCalls.NO_SYMBOL;
        var started = System.getTimer();
        var before = used();
        var afterIterator = before;
        var peak = before;
        var itOldest = 0;
        var itMin = DevCalls.NONE;
        var itMax = DevCalls.NONE;
        try {
            if ((Toybox has :SensorHistory) && (SensorHistory has :getHeartRateHistory)) {
                var iterator = ((period != null)
                    ? SensorHistory.getHeartRateHistory({ :period => period, :order => SensorHistory.ORDER_OLDEST_FIRST })
                    : SensorHistory.getHeartRateHistory({ :order => SensorHistory.ORDER_OLDEST_FIRST }))
                    as SensorHistory.SensorHistoryIterator?;
                afterIterator = used();
                peak = afterIterator;
                if (iterator == null) {
                    code = DevCalls.RETURNED_NULL;
                } else {
                    for (var i = 0; i < limit; i++) {
                        var sample = iterator.next();
                        if (sample == null) {
                            break;
                        }
                        var data = sample.data;
                        var when = sample.when;
                        walk.add((when != null) ? when.value() : null, (data != null) ? data.toNumber() : null);
                        if ((i & 15) == 15) {
                            var now16 = used();
                            if (now16 > peak) {
                                peak = now16;
                            }
                        }
                    }
                    if (record) {
                        var first = iterator.getOldestSampleTime();
                        if (first != null) {
                            itOldest = first.value();
                        }
                        var least = iterator.getMin();
                        var most = iterator.getMax();
                        if (least != null) {
                            itMin = least.toNumber();
                        }
                        if (most != null) {
                            itMax = most.toNumber();
                        }
                    }
                    code = walk.lastHadValue ? DevCalls.OK_VALUE : DevCalls.OK_NO_VALUE;
                }
                // Released, so that MEM_AFTER is what the walk leaves behind.
                iterator = null;
            }
        } catch (e) {
            code = DevCalls.EXCEPTION;
            note("S", e);
        }
        if (record) {
            history[at + Hist.MEM_BEFORE] = before;
            history[at + Hist.MEM_ITERATOR] = afterIterator;
            history[at + Hist.MEM_PEAK] = peak;
            history[at + Hist.MEM_AFTER] = used();
            history[at + Hist.MS] = System.getTimer() - started;
            history[at + Hist.IT_OLDEST] = itOldest;
            history[at + Hist.IT_MIN] = itMin;
            history[at + Hist.IT_MAX] = itMax;
        }
        return code;
    }

    private function finish(
        slot as Number, call as Number, walk as HistoryWalk, code as Number, now as Number, tag as String
    ) as Void {
        var at = slot * Hist.SIZE;
        history[at + Hist.TIME] = now;
        history[at + Hist.CODE] = code;
        walk.into(history, slot);
        if (slot != Hist.FULL) {
            tally(call, code, now);
        }
        var line = DevText.summaryLine(history, slot, tag);
        if (lines.size() >= LINES_KEPT) {
            lines = lines.slice(1, null);
        }
        lines.add(line);
        _dirty |= DIRTY_HISTORY | DIRTY_LINES | DIRTY_CALLS;
        System.println("HRT " + line);
    }

    // ---- Storage ----

    // Everything the face has counted, written under its keys: the counters and the minutes
    // every time, the rest when it has changed. Called from onEnterSleep, onHide and onStop.
    function save(now as Number) as Void {
        var started = System.getTimer();
        counters[SAVES] += 1;
        counters[SAVE_TIME] = now;
        counters[LAST_HOUR] = minutes.lastHour;
        counters[LAST_MINUTE] = minutes.lastMinute;
        counters[LAST_ASLEEP_MINUTE] = minutes.lastAsleepMinute;
        put(DevKeys.MINUTES_ALL, minutes.all);
        put(DevKeys.MINUTES_ASLEEP, minutes.asleep);
        put(DevKeys.FACE_BEAT, now);
        if ((_dirty & DIRTY_CALLS) != 0) {
            put(DevKeys.CHECK_A, calls);
            put(DevKeys.ERROR, error);
        }
        if ((_dirty & DIRTY_HISTORY) != 0) {
            put(DevKeys.HISTORY, history);
        }
        if ((_dirty & DIRTY_LINES) != 0) {
            put(DevKeys.SUMMARY_LINES, lines);
        }
        if ((_dirty & DIRTY_MATCH) != 0) {
            put(DevKeys.MATCH, match);
        }
        if ((_dirty & DIRTY_STARTS) != 0) {
            put(DevKeys.STARTS, starts);
        }
        if ((_dirty & DIRTY_PROBES) != 0) {
            put(DevKeys.PROBES, probes);
        }
        _dirty = 0;
        // The time this save took is known only once it is done: it is in the next one.
        put(DevKeys.COUNTERS, counters);
        var ms = System.getTimer() - started;
        counters[SAVE_MS] = ms;
        if (ms > counters[SAVE_MS_MAX]) {
            counters[SAVE_MS_MAX] = ms;
        }
    }

    private function put(key as String, value as Number or String or Array<Number> or Array<String>) as Void {
        try {
            Storage.setValue(key, value as Storage.ValueType);
        } catch (e) {
            counters[SAVE_FAILS] += 1;
            note("set " + key, e);
        }
    }

    // What the last run stored. Anything missing, of another type or of another size (an
    // older build's) is left at zero.
    function load() as Void {
        counters = loadNumbers(DevKeys.COUNTERS, COUNTERS);
        calls = loadNumbers(DevKeys.CHECK_A, CALLS * CALL_SIZE);
        minutes.all = loadNumbers(DevKeys.MINUTES_ALL, 24);
        minutes.asleep = loadNumbers(DevKeys.MINUTES_ASLEEP, 24);
        minutes.lastHour = counters[LAST_HOUR];
        minutes.lastMinute = counters[LAST_MINUTE];
        minutes.lastAsleepMinute = counters[LAST_ASLEEP_MINUTE];
        history = loadNumbers(DevKeys.HISTORY, Hist.SLOTS * Hist.SIZE);
        match = loadNumbers(DevKeys.MATCH, matchSize());
        probes = loadNumbers(DevKeys.PROBES, PROBES);
        starts = loadNumbers(DevKeys.STARTS, -1);
        if (starts.size() > STARTS_KEPT) {
            starts = [] as Array<Number>;
        }
        error = loadString(DevKeys.ERROR);
        lines = [] as Array<String>;
        try {
            var stored = Storage.getValue(DevKeys.SUMMARY_LINES);
            if (stored instanceof Lang.Array && stored.size() <= LINES_KEPT) {
                for (var i = 0; i < stored.size(); i++) {
                    var line = stored[i];
                    if (line instanceof Lang.String) {
                        lines.add(line);
                    }
                }
            }
        } catch (e) {
            note("get xh", e);
        }
        // The watchdog bracket is written by the step itself, which a trip ends: what is
        // in storage is the truth, not what the probes array last held.
        var bracket = loadNumbers(DevKeys.WATCHDOG, 2);
        if (bracket[0] != 0) {
            probes[WATCHDOG_TRYING] = bracket[0];
            probes[WATCHDOG_PASSED] = bracket[1];
        }
        refreshService();
    }

    // An array of numbers from storage: of exactly `size` numbers; of any size up to 256
    // when size is -1; or of a multiple of -size when size is below -1. Otherwise zeros (or
    // an empty array, for the open sizes).
    function loadNumbers(key as String, size as Number) as Array<Number> {
        var fallback = (size > 0) ? zeros(size) : ([] as Array<Number>);
        try {
            var stored = Storage.getValue(key);
            if (!(stored instanceof Lang.Array)) {
                return fallback;
            }
            var count = stored.size();
            if (size > 0 && count != size) {
                return fallback;
            }
            if (size < 0 && (count > 256 || count % (-size) != 0)) {
                return fallback;
            }
            for (var i = 0; i < count; i++) {
                if (!(stored[i] instanceof Lang.Number)) {
                    return fallback;
                }
            }
            return stored as Array<Number>;
        } catch (e) {
            note("get " + key, e);
            return fallback;
        }
    }

    private function loadString(key as String) as String {
        try {
            var stored = Storage.getValue(key);
            if (stored instanceof Lang.String) {
                return stored;
            }
        } catch (e) {
            note("get " + key, e);
        }
        return "";
    }

    // ---- Failures, recorded ----

    private function note(what as String, e as Lang.Exception) as Void {
        var message = e.getErrorMessage();
        error = what + ": " + ((message != null) ? message : "?");
        _dirty |= DIRTY_CALLS;
    }

    private function fault(e as Lang.Exception) as Void {
        counters[FAULTS] += 1;
        counters[FAULT_TIME] = Time.now().value();
        note("fault", e);
        System.println("HRT " + error);
    }

}


// The one set of collectors of a run of the face. Null in the background process, which
// loads none of this.
module Dev {

    var stats as DevStats? = null;

    function get() as DevStats {
        var s = stats;
        if (s == null) {
            s = new DevStats();
            stats = s;
        }
        return s;
    }

}
