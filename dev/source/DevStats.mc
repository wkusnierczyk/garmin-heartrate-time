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
//   onEnterSleep(), onHide() and onStop() (save), and once after each round of history
//   summaries, at most every half hour, so that a night with no gesture is not lost to a
//   restart without onStop(). Never from every onUpdate(): a write a second in high power
//   would disturb what is being measured. The on-demand steps of the measurements page
//   (the probes, the reset) store their own results.
// - A set of collectors stores nothing until it has loaded what was stored (load, reset):
//   one made for the settings view alone must not write zeros over the day's counters.
// - Nothing here may take the face down: every system call that can throw or return null
//   is guarded, a failure is recorded as a result, and each entry point catches what is
//   left and counts it (FAULTS).
// - Every loop is bounded, and no call walks more than MAX_WALK samples, except the
//   watchdog step run from the page, which is there to find the limit.
//
// What a walk costs, measured in the simulator, which applies each product's watchdog to
// a normal run (not to the unit tests): 170 to 190 instructions a sample, the loop
// tripping between 630 and 720 samples on fr255 (watchdogCount 120,000) and between 1,260
// and 1,350 on epix2pro47mm (240,000). So one scheduled walk of MAX_WALK = 360 samples is
// about 65,000 instructions: 27 % of the budget of one call on a 240,000 product and 55 %
// on fr255, before the face draws. The two scheduled walks therefore never share a call,
// and the full walk takes FULL_CHUNK = 180 samples a call, about 33,000: 14 % and 28 %.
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
        SAVES_FAILED, SAVE_FAIL_TIME,   // saves in which a write failed, and the last one
        SAVE_SKIPS,                 // writes not tried because the save had failed enough
        MEM_USED, MEM_FREE, MEM_TOTAL, MEM_USED_MAX, MEM_FREE_MIN, MEM_TIME,
        LAST_HOUR, LAST_MINUTE, LAST_ASLEEP_MINUTE, // MinuteCounts' state
        LOW_VALUE, LOW_NULL,        // low-power reads of the current value: a number, none
        STORAGE_CHANGED, STORAGE_CHANGED_TIME,  // onStorageChanged calls
        BACKGROUND_DATA, BACKGROUND_DATA_TIME,  // onBackgroundData calls
        SERVICE_SEQ,                // the service's last run the face has seen in storage
        SERVICE_SEEN,               // runs seen
        SERVICE_DELAY, SERVICE_DELAY_MAX,   // seconds from a run to the face's seeing it
        REGISTER_CODE, REGISTER_TIME,   // the temporal event: 1 registered, 2 was registered, 3 no symbol, 5 threw
        AGREE, AGREE_N, AGREE_TIME, // Hist.compare of the last two summaries, and the samples compared
        DEPTH_CODE,                 // the history's depth, read off an iterator with no period and no walk
        DEPTH_OLDEST, DEPTH_NEWEST, // its getOldestSampleTime() and getNewestSampleTime(); 0 for none
        DEPTH_MEMORY, DEPTH_TIME,   // what that iterator took, and when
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
        FULL_STATE,     // the full walk: 0 never run, FULL_STARTED, FULL_DONE, FULL_THREW
        FULL_CALLS,     // the updates it took
        FULL_STARTED_AT,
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

    // The full walk's state. It is stored as FULL_STARTED before the first sample is
    // read: found so after a restart, the walk ended the face.
    enum { FULL_STARTED = 1, FULL_DONE, FULL_THREW }

    // A page of the store, and a larger value (design/DESIGN.md, section 16; issue #29).
    const PAGE_BYTES = 372;
    const BIG_BYTES = 5000;
    // Writes and reads timed per probe: one write is too short for a millisecond timer.
    const PROBE_REPEATS = 4;

    // No call walks more samples than this unless the page's explicit steps ask.
    const MAX_WALK = 360;
    // The explicit full walk: FULL_CHUNK samples per update, MAX_FULL_WALK in all (a
    // 48-hour history is 2880 samples).
    const FULL_CHUNK = 180;
    const MAX_FULL_WALK = 3000;
    // Check E's comparison against a wake: a wake this many seconds after a low-power read.
    const WAKE_WITHIN = 10;
    const MAX_WATCHDOG_WALKS = 64;
    const LINES_KEPT = 8;
    // Failing writes one save makes before it leaves the rest for the next: a store that
    // stays full must not make every onEnterSleep() a run of failing writes. The counters
    // are tried whatever happened, so a save makes at most one more.
    const MAX_FAILED_WRITES = 2;
    const STARTS_KEPT = 8;

    // Steps waiting for an onUpdate: at most one runs per call.
    enum { STEP_SENSOR = 1, STEP_MONITOR = 2, STEP_DEPTH = 4, STEP_FULL = 8 }
    const STEPS_SUMMARY = 7;

    // What has changed since the last save, beyond the counters and the minutes.
    enum { DIRTY_CALLS = 1, DIRTY_HISTORY = 2, DIRTY_LINES = 4, DIRTY_MATCH = 8, DIRTY_STARTS = 16, DIRTY_PROBES = 32, DIRTY_READS = 64, DIRTY_ALL = 127 }

    // DevStats.match: LowReads' totals, its last pairs, then the comparison against a
    // wake (pairs, the sum of their absolute differences, and the last pair: the low-power
    // value, the first value awake, the seconds between), then the time of the last scoring.
    enum { WAKE_N, WAKE_SUM, WAKE_LOW, WAKE_HIGH, WAKE_SECONDS, WAKE_SIZE }

    var counters as Array<Number>;
    var calls as Array<Number>;
    var minutes as MinuteCounts;
    var history as Array<Number>;
    var lines as Array<String>;
    var match as Array<Number>;
    var starts as Array<Number>;
    var probes as Array<Number>;
    // The service's runs as last read from storage, DevKeys.RUN_SIZE numbers each.
    var service as Array<Number>;
    // The recorder (#15): the face's figures (DevRec), the service's last run (DevRecService), and
    // what the store holds (DevRec's store figures, `stored`), each as last read.
    var recorder as Array<Number>;
    var serviceRecorder as Array<Number>;
    var stored as Array<Number>;
    var error as String = "";
    var serviceError as String = "";

    private var _reads as LowReads;
    private var _histogram as Array<Number>;
    private var _window as Array<Number>;
    private var _windowTimes as Array<Number>;
    private var _pending as Number = 0;
    private var _dirty as Number = 0;
    private var _halfHour as Number = 0;
    private var _loaded as Boolean = false;
    // Within one save: the writes that failed, and the flags of what was not stored.
    private var _failedWrites as Number = 0;
    private var _unsaved as Number = 0;
    // The SensorHistory walk of this round, kept for the comparison with ActivityMonitor's.
    private var _sensorWalk as HistoryWalk?;
    // The full walk under way, across updates.
    private var _fullIterator as SensorHistory.SensorHistoryIterator?;
    private var _fullWalk as HistoryWalk?;
    private var _fullHistogram as Array<Number>?;
    private var _fullMs as Number = 0;
    // The last low-power read with a value, and the wake that followed it closely.
    private var _lowTime as Number = 0;
    private var _lowValue as Number = 0;
    private var _wokeAt as Number = 0;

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
        recorder = zeros(DevRec.SIZE);
        serviceRecorder = zeros(DevRecService.SIZE);
        stored = zeros(DevRec.STORE_SIZE);
        _histogram = IntervalStats.create();
        _window = zeros(_reads.WINDOW);
        _windowTimes = zeros(_reads.WINDOW);
    }

    function matchPairs() as Number {
        return LowReads.TOTALS;
    }

    function matchWake() as Number {
        return LowReads.TOTALS + _reads.PAIRS * LowReads.PAIR_SIZE;
    }

    function matchSize() as Number {
        return matchWake() + WAKE_SIZE + 1;
    }

    function loaded() as Boolean {
        return _loaded;
    }

    // Is the full walk under way?
    function walking() as Boolean {
        return _fullIterator != null;
    }

    function waiting() as Number {
        return _reads.times.size();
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
            if (!_loaded) {
                load();
            }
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
            _pending |= STEPS_SUMMARY;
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
            if (_wokeAt != 0) {
                afterWake(now, low);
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
                _pending |= STEPS_SUMMARY;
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
        var now = Time.now().value();
        counters[WAKES] += 1;
        counters[WAKE_TIME] = now;
        if (_lowTime != 0 && now - _lowTime <= WAKE_WITHIN) {
            _wokeAt = now;
        }
    }

    // Check E against a wake: the first value read awake, within WAKE_WITHIN seconds of a
    // low-power read, beside that read. Two readings a few seconds apart agree within a
    // few beats if both are live.
    private function afterWake(now as Number, low as Boolean) as Void {
        if (now - _lowTime > WAKE_WITHIN) {
            _wokeAt = 0;
            return;
        }
        if (low) {
            return;
        }
        _wokeAt = 0;
        var rate = DevCalls.current();
        if (rate < 0) {
            return;
        }
        var at = matchWake();
        var difference = rate - _lowValue;
        match[at + WAKE_N] += 1;
        match[at + WAKE_SUM] += (difference < 0) ? -difference : difference;
        match[at + WAKE_LOW] = _lowValue;
        match[at + WAKE_HIGH] = rate;
        match[at + WAKE_SECONDS] = now - _lowTime;
        _dirty |= DIRTY_MATCH;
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

    // Asks for a summary of both calls and the depth now; the page's updates run it.
    function requestSummary() as Void {
        _pending |= STEPS_SUMMARY;
    }

    // The explicit step: the whole SensorHistory, with no period, FULL_CHUNK samples per
    // update. Nothing if one is under way.
    function requestFullWalk() as Void {
        if (_fullIterator == null) {
            _pending |= STEP_FULL;
        }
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

    // Reads the service's runs again, for the page, and its recorder's last run.
    function refreshService() as Void {
        service = loadNumbers(DevKeys.SERVICE_RUNS, -DevKeys.RUN_SIZE);
        serviceError = loadString(DevKeys.SERVICE_ERROR);
        serviceRecorder = loadNumbers(DevKeys.RECORDER_SERVICE, DevRecService.SIZE);
    }

    // The face's recorder's figures, for the page at each of its updates; and what the store holds,
    // read when the page is shown (every slot).
    function refreshRecorder(withStore as Boolean) as Void {
        try {
            recorder = DevRec.face();
            if (withStore) {
                stored = DevRec.store();
            }
        } catch (e) {
            fault(e);
        }
    }

    // Clears every measurement, in memory and in storage, the service's included. What is
    // true of this run stays: it has started once, and the temporal event is registered.
    // A round of summaries is queued, so the screens fill again at once.
    function reset() as Void {
        var keys = [
            DevKeys.CHECK_A, DevKeys.MINUTES_ALL, DevKeys.MINUTES_ASLEEP, DevKeys.SUMMARY_LINES,
            DevKeys.SERVICE_RUNS, DevKeys.COUNTERS, DevKeys.WATCHDOG, DevKeys.HISTORY, DevKeys.MATCH,
            DevKeys.STARTS, DevKeys.PROBES, DevKeys.ERROR, DevKeys.FACE_BEAT, DevKeys.SERVICE_BEAT,
            DevKeys.SERVICE_ERROR, DevKeys.SCRATCH, DevKeys.READS, DevKeys.RECORDER_SERVICE
        ] as Array<String>;
        for (var i = 0; i < keys.size(); i++) {
            try {
                Storage.deleteValue(keys[i]);
            } catch (e) {
                fault(e);
            }
        }
        var now = Time.now().value();
        var registerCode = counters[REGISTER_CODE];
        var registerTime = counters[REGISTER_TIME];
        var started = (starts.size() > 0) ? starts[starts.size() - 1] : 0;
        counters = zeros(COUNTERS);
        counters[RESET_TIME] = now;
        counters[REGISTER_CODE] = registerCode;
        counters[REGISTER_TIME] = registerTime;
        starts = [] as Array<Number>;
        if (started != 0) {
            counters[STARTS] = 1;
            starts.add(started);
        }
        calls = zeros(CALLS * CALL_SIZE);
        minutes.clear();
        history = zeros(Hist.SLOTS * Hist.SIZE);
        lines = [] as Array<String>;
        _reads = new LowReads();
        match = zeros(matchSize());
        probes = zeros(PROBES);
        service = [] as Array<Number>;
        serviceRecorder = zeros(DevRecService.SIZE);
        error = "";
        serviceError = "";
        _sensorWalk = null;
        _fullIterator = null;
        _fullWalk = null;
        _lowTime = 0;
        _wokeAt = 0;
        _pending = STEPS_SUMMARY;
        _dirty = DIRTY_ALL;
        _loaded = true;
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
    // matching "passed" is the first count that failed. By the cost in this file's header
    // one walk fits fr255's budget and two do not; two fit epix2pro47mm's and four do not.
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
            _dirty |= DIRTY_PROBES;
            Storage.setValue(DevKeys.PROBES, probes as Storage.ValueType);

            var samples = 0;
            for (var i = 0; i < trying; i++) {
                var walk = new HistoryWalk(_histogram);
                walkSensor(walk, MAX_WALK, Hist.SENSOR, false);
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

    // Public for the tests, which cannot wait a minute.
    function everyMinute(now as Number, low as Boolean) as Void {
        var rate = DevCalls.current();
        tally(CALL_CURRENT, DevCalls.codeOf(rate), now);
        if (low) {
            lowRead(now, rate);
        }
        memory(now);
        serviceBeat(now);
        var halfHour = now / 1800;
        if (halfHour != _halfHour) {
            _halfHour = halfHour;
            _pending |= STEPS_SUMMARY;
        }
    }

    // A low-power read of the current value at `time` (epoch seconds): a number waits,
    // with its second, for a SensorHistory summary to pair it with the history (check E).
    // Public for the tests, which have no low power to read in.
    function lowRead(time as Number, rate as Number) as Void {
        if (rate >= 0) {
            counters[LOW_VALUE] += 1;
            _reads.add(time, rate);
            _lowTime = time;
            _lowValue = rate;
            _dirty |= DIRTY_READS;
        } else {
            counters[LOW_NULL] += 1;
        }
    }

    private function tally(call as Number, code as Number, now as Number) as Void {
        var at = call * CALL_SIZE;
        // Every call changes a count and its time, the same outcome as the last included:
        // flagged every time, or a save between two changes of outcome would skip them.
        _dirty |= DIRTY_CALLS;
        if (calls[at + CALL_CODE] != code && code == DevCalls.EXCEPTION) {
            var text = DevCalls.lastError;
            if (text != null) {
                error = text;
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
        } else if ((_pending & STEP_DEPTH) != 0) {
            _pending &= ~STEP_DEPTH;
            depth(now);
            // The round is over: stored once, so that a night with no gesture keeps it.
            save(now);
        } else if ((_pending & STEP_FULL) != 0) {
            fullWalk(now);
        } else {
            _pending = 0;
        }
    }

    // A walk for a SensorHistory summary, watching the minutes check E's waiting reads need.
    function sensorWalk() as HistoryWalk {
        var walk = new HistoryWalk(_histogram);
        var base = _reads.windowBase();
        if (base > 0) {
            for (var i = 0; i < _window.size(); i++) {
                _window[i] = 0;
                _windowTimes[i] = 0;
            }
            walk.watch(_window, _windowTimes, base);
        }
        return walk;
    }

    // Pairs the waiting low-power reads with the history `walk`, made by sensorWalk, has
    // just been through. Apart from the system call so that a test can feed the walk.
    function pairReads(walk as HistoryWalk, now as Number) as Number {
        var base = _reads.windowBase();
        if (base <= 0 || walk.newest <= 0) {
            return 0;
        }
        var at = matchPairs();
        var size = _reads.PAIRS * LowReads.PAIR_SIZE;
        var pairs = match.slice(at, at + size) as Array<Number>;
        var waitingBefore = _reads.times.size();
        var scored = _reads.score(_window, _windowTimes, base, walk.newest, match, pairs);
        if (_reads.times.size() != waitingBefore) {
            _dirty |= DIRTY_READS | DIRTY_MATCH;
        }
        if (scored > 0) {
            for (var i = 0; i < size; i++) {
                match[at + i] = pairs[i];
            }
            match[match.size() - 1] = now;
            System.println("HRT E +" + scored
                + " -2=" + match[LowReads.MINUS_2 + 1] + "/" + match[LowReads.MINUS_2]
                + " -1=" + match[LowReads.MINUS_1 + 1] + "/" + match[LowReads.MINUS_1]
                + " 0=" + match[LowReads.ZERO + 1] + "/" + match[LowReads.ZERO]
                + " +1=" + match[LowReads.PLUS_1 + 1] + "/" + match[LowReads.PLUS_1]
                + " off=" + match[LowReads.OFFSET_SUM] + " none=" + match[LowReads.UNPAIRED]);
        }
        return scored;
    }

    private function summariseSensor(now as Number) as Void {
        var walk = sensorWalk();
        var code = walkSensor(walk, MAX_WALK, Hist.SENSOR, true);
        finish(Hist.SENSOR, CALL_SENSOR, walk, code, now, "S");
        _sensorWalk = DevCalls.worked(code) ? walk : null;
        if (DevCalls.worked(code)) {
            pairReads(walk, now);
        }
    }

    // The history's depth without a walk: an iterator over everything there is, asked
    // only for its oldest and newest sample's times.
    private function depth(now as Number) as Void {
        var code = DevCalls.NO_SYMBOL;
        var oldest = 0;
        var newest = 0;
        var before = used();
        var taken = 0;
        try {
            if ((Toybox has :SensorHistory) && (SensorHistory has :getHeartRateHistory)) {
                var iterator = SensorHistory.getHeartRateHistory({ :order => SensorHistory.ORDER_OLDEST_FIRST })
                    as SensorHistory.SensorHistoryIterator?;
                taken = used() - before;
                if (iterator == null) {
                    code = DevCalls.RETURNED_NULL;
                } else {
                    var first = iterator.getOldestSampleTime();
                    var last = iterator.getNewestSampleTime();
                    if (first != null) {
                        oldest = first.value();
                    }
                    if (last != null) {
                        newest = last.value();
                    }
                    code = (first != null) ? DevCalls.OK_VALUE : DevCalls.OK_NO_VALUE;
                }
            }
        } catch (e) {
            code = DevCalls.EXCEPTION;
            note("depth", e);
        }
        counters[DEPTH_CODE] = code;
        counters[DEPTH_OLDEST] = oldest;
        counters[DEPTH_NEWEST] = newest;
        counters[DEPTH_MEMORY] = taken;
        counters[DEPTH_TIME] = now;
        System.println("HRT depth c=" + code + " old=" + DevText.minutesAgo(now, oldest)
            + " new=" + DevText.secondsAgo(now, newest) + " mem=" + taken);
    }

    // The full walk, one call of it: the first opens the iterator and stores that the walk
    // has started; each one after reads FULL_CHUNK samples; the last writes the summary.
    private function fullWalk(now as Number) as Void {
        var started = System.getTimer();
        var at = Hist.FULL * Hist.SIZE;
        var iterator = _fullIterator;
        var walk = _fullWalk;
        try {
            if (iterator == null || walk == null) {
                probes[FULL_STATE] = FULL_STARTED;
                probes[FULL_CALLS] = 0;
                probes[FULL_STARTED_AT] = now;
                Storage.setValue(DevKeys.PROBES, probes as Storage.ValueType);
                var histogram = _fullHistogram;
                if (histogram == null) {
                    histogram = IntervalStats.create();
                    _fullHistogram = histogram;
                }
                _fullWalk = new HistoryWalk(histogram);
                _fullMs = 0;
                history[at + Hist.MEM_BEFORE] = used();
                if (!((Toybox has :SensorHistory) && (SensorHistory has :getHeartRateHistory))) {
                    endFullWalk(DevCalls.NO_SYMBOL, FULL_DONE, now);
                    return;
                }
                _fullIterator = SensorHistory.getHeartRateHistory({ :order => SensorHistory.ORDER_OLDEST_FIRST })
                    as SensorHistory.SensorHistoryIterator?;
                history[at + Hist.MEM_ITERATOR] = used();
                history[at + Hist.MEM_PEAK] = history[at + Hist.MEM_ITERATOR];
                if (_fullIterator == null) {
                    endFullWalk(DevCalls.RETURNED_NULL, FULL_DONE, now);
                    return;
                }
                _fullMs = System.getTimer() - started;
                System.println("HRT full walk started");
                return;
            }
            probes[FULL_CALLS] += 1;
            // The calls so far and the memory figures are worth a save that comes mid-walk:
            // after a trip they say how far the walk got.
            _dirty |= DIRTY_PROBES | DIRTY_HISTORY;
            var ended = false;
            for (var i = 0; i < FULL_CHUNK; i++) {
                var sample = iterator.next();
                if (sample == null) {
                    ended = true;
                    break;
                }
                var data = sample.data;
                var when = sample.when;
                walk.add((when != null) ? when.value() : null, (data != null) ? data.toNumber() : null);
            }
            var usedNow = used();
            if (usedNow > history[at + Hist.MEM_PEAK]) {
                history[at + Hist.MEM_PEAK] = usedNow;
            }
            _fullMs += System.getTimer() - started;
            if (ended || walk.n >= MAX_FULL_WALK) {
                var first = iterator.getOldestSampleTime();
                history[at + Hist.IT_OLDEST] = (first != null) ? first.value() : 0;
                history[at + Hist.IT_MIN] = DevCalls.NONE;
                history[at + Hist.IT_MAX] = DevCalls.NONE;
                // Released, so that MEM_AFTER is what the walk leaves behind.
                iterator = null;
                endFullWalk(walk.lastHadValue ? DevCalls.OK_VALUE : DevCalls.OK_NO_VALUE, FULL_DONE, now);
            }
        } catch (e) {
            note("full", e);
            endFullWalk(DevCalls.EXCEPTION, FULL_THREW, now);
        }
    }

    private function endFullWalk(code as Number, state as Number, now as Number) as Void {
        var at = Hist.FULL * Hist.SIZE;
        var walk = _fullWalk;
        _pending &= ~STEP_FULL;
        _fullIterator = null;
        _fullWalk = null;
        history[at + Hist.MEM_AFTER] = used();
        history[at + Hist.MS] = _fullMs;
        probes[FULL_STATE] = state;
        _dirty |= DIRTY_PROBES | DIRTY_HISTORY;
        if (walk != null) {
            finish(Hist.FULL, CALL_SENSOR, walk, code, now, "F");
        }
        try {
            Storage.setValue(DevKeys.PROBES, probes as Storage.ValueType);
        } catch (e) {
            note("set xp", e);
        }
    }

    private function summariseMonitor(now as Number) as Void {
        var walk = new HistoryWalk(_histogram);
        var first = _sensorWalk;
        if (first != null) {
            walk.bound(first.oldest, first.newest);
        }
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
        var result = [Hist.UNKNOWN, 0] as Array<Number>;
        if (first != null && DevCalls.worked(code)) {
            result = Hist.compare(first, walk);
        }
        _sensorWalk = null;
        counters[AGREE] = result[0];
        counters[AGREE_N] = result[1];
        counters[AGREE_TIME] = now;
        System.println("HRT S=A " + DevText.agreement(result[0]) + " over " + result[1]);
    }

    // SensorHistory.getHeartRateHistory, oldest first, walked into `walk` in this one
    // call: the last `limit` samples. Returns the DevCalls code; with `record`, the memory
    // and time figures go into the slot.
    private function walkSensor(walk as HistoryWalk, limit as Number, slot as Number, record as Boolean) as Number {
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
                var iterator = SensorHistory.getHeartRateHistory(
                    { :period => limit, :order => SensorHistory.ORDER_OLDEST_FIRST })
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
    // every time, the rest when it has changed. Called from onEnterSleep, onHide and onStop,
    // and after a round of summaries. A set that has not loaded stores nothing.
    function save(now as Number) as Void {
        if (!_loaded) {
            return;
        }
        var started = System.getTimer();
        counters[SAVES] += 1;
        counters[SAVE_TIME] = now;
        counters[LAST_HOUR] = minutes.lastHour;
        counters[LAST_MINUTE] = minutes.lastMinute;
        counters[LAST_ASLEEP_MINUTE] = minutes.lastAsleepMinute;
        // The flags are cleared before the writes, not after: note() sets one when a
        // write fails, for the error text, and that one must outlive this save. What a
        // failed or skipped write leaves unstored gets its flag back below, so the next
        // save tries it again.
        var dirty = _dirty;
        _dirty = 0;
        _failedWrites = 0;
        _unsaved = 0;
        write(0, DevKeys.MINUTES_ALL, minutes.all);
        write(0, DevKeys.MINUTES_ASLEEP, minutes.asleep);
        write(0, DevKeys.FACE_BEAT, now);
        if ((dirty & DIRTY_CALLS) != 0) {
            write(DIRTY_CALLS, DevKeys.CHECK_A, calls);
            write(DIRTY_CALLS, DevKeys.ERROR, error);
        }
        if ((dirty & DIRTY_HISTORY) != 0) {
            write(DIRTY_HISTORY, DevKeys.HISTORY, history);
        }
        if ((dirty & DIRTY_LINES) != 0) {
            write(DIRTY_LINES, DevKeys.SUMMARY_LINES, lines);
        }
        if ((dirty & DIRTY_MATCH) != 0) {
            write(DIRTY_MATCH, DevKeys.MATCH, match);
        }
        if ((dirty & DIRTY_STARTS) != 0) {
            write(DIRTY_STARTS, DevKeys.STARTS, starts);
        }
        if ((dirty & DIRTY_PROBES) != 0) {
            write(DIRTY_PROBES, DevKeys.PROBES, probes);
        }
        if ((dirty & DIRTY_READS) != 0) {
            // The waiting reads, as time and value in turn.
            var waitingReads = [] as Array<Number>;
            for (var i = 0; i < _reads.times.size(); i++) {
                waitingReads.add(_reads.times[i]);
                waitingReads.add(_reads.values[i]);
            }
            write(DIRTY_READS, DevKeys.READS, waitingReads);
        }
        if (_failedWrites > 0) {
            counters[SAVES_FAILED] += 1;
            counters[SAVE_FAIL_TIME] = now;
        }
        _dirty |= _unsaved;
        // The counters last, and whatever failed before: they say that writes are failing.
        // The time this save took is known only once it is done: it is in the next one.
        if (!put(DevKeys.COUNTERS, counters) && _failedWrites == 0) {
            counters[SAVES_FAILED] += 1;
            counters[SAVE_FAIL_TIME] = now;
        }
        var ms = System.getTimer() - started;
        counters[SAVE_MS] = ms;
        if (ms > counters[SAVE_MS_MAX]) {
            counters[SAVE_MS_MAX] = ms;
        }
    }

    // One write of a save. `flag` is the dirty flag of what the key holds, 0 for a key
    // written at every save. A write that fails, or is not tried because this save has
    // failed MAX_FAILED_WRITES times already, leaves its flag set for the next save.
    private function write(flag as Number, key as String, value as Number or String or Array<Number> or Array<String>) as Void {
        if (_failedWrites >= MAX_FAILED_WRITES) {
            counters[SAVE_SKIPS] += 1;
            _unsaved |= flag;
            return;
        }
        if (!put(key, value)) {
            _failedWrites += 1;
            _unsaved |= flag;
        }
    }

    // True when the value was stored. A failure is counted and its text kept.
    private function put(key as String, value as Number or String or Array<Number> or Array<String>) as Boolean {
        try {
            store(key, value as Storage.ValueType);
            return true;
        } catch (e) {
            counters[SAVE_FAILS] += 1;
            note("set " + key, e);
            return false;
        }
    }

    // The one call that stores for a save. Apart, and not private, so that a test can make
    // a write fail.
    function store(key as String, value as Storage.ValueType) as Void {
        Storage.setValue(key, value);
    }

    // What the last run stored. Anything missing, of another type or of another size (an
    // older build's) is left at zero.
    function load() as Void {
        _loaded = true;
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
        _reads = new LowReads();
        var waitingReads = loadNumbers(DevKeys.READS, -2);
        if (waitingReads.size() <= 2 * _reads.CAPACITY) {
            for (var i = 0; i + 1 < waitingReads.size(); i += 2) {
                _reads.add(waitingReads[i], waitingReads[i + 1]);
            }
        }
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


// The one set of collectors of a run of the app. Null in the background process, which
// loads none of this.
module Dev {

    var stats as DevStats? = null;

    // Loaded as it is made: the watch may start the app for the settings view alone, with
    // no getInitialView(), and the page must then show the day's figures, not zeros.
    function get() as DevStats {
        var s = stats;
        if (s == null) {
            s = new DevStats();
            s.load();
            stats = s;
        }
        return s;
    }

}
