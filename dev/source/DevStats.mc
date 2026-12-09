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
//   onEnterSleep(), onHide() and onStop() (save), and once after each history summary, at most
//   every half hour, so that a night with no gesture is not lost to a restart without onStop().
//   Never from every onUpdate(): a write a second in high power would disturb what is being
//   measured. The reset, on demand from the measurements page, stores its own.
// - A set of collectors stores nothing until it has loaded what was stored (load, reset):
//   one made for the settings view alone must not write zeros over the day's counters.
// - Nothing here may take the face down: every system call that can throw or return null
//   is guarded, a failure is recorded as a result, and each entry point catches what is
//   left and counts it (FAULTS).
// - Every loop is bounded, and no call walks more than MAX_WALK samples.
//
// What a walk costs, measured in the simulator, which applies each product's watchdog to
// a normal run (not to the unit tests): 170 to 190 instructions a sample, the loop
// tripping between 630 and 720 samples on fr255 (watchdogCount 120,000) and between 1,260
// and 1,350 on epix2pro47mm (240,000). So one scheduled walk of MAX_WALK = 360 samples is
// about 65,000 instructions: 27 % of the budget of one call on a 240,000 product and 55 %
// on fr255, before the face draws.
//
// Memory (#78, #95, #79): what is answered is no longer collected, and what only the page shows is
// read by the page for the screen shown (DevScreen). Gone with #79, the owner's memory decision of
// 2026-12-08 (the build needed about 1.5 KB more before the day of #76, #79 and #107): check E (the
// low-power reads against the history, screen 6), the watchdog step (screen 11 keeps the faults), the
// history's depth and the minutes per hour (screens 12 and 4), and the ActivityMonitor summary
// (screen 3); the face and its service no longer read ActivityMonitor. Their keys (xu, xl, xw, xe,
// xp, xo) stay in the storage of a watch that ran an earlier build, unread. Every counter keeps its
// place, so that a sideload over an earlier build loads the day's counters.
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
        SAVE_SKIPS,                 // writes not tried because the save had failed enough, or saves for want of memory
        MEM_USED, MEM_FREE, MEM_TOTAL, MEM_USED_MAX, MEM_FREE_MIN, MEM_TIME,
        LAST_HOUR, LAST_MINUTE, LAST_ASLEEP_MINUTE, // the minutes per hour's state, unused since #79
        LOW_VALUE, LOW_NULL,        // check E's low-power reads, unused since #79
        STORAGE_CHANGED, STORAGE_CHANGED_TIME,  // onStorageChanged calls
        BACKGROUND_DATA, BACKGROUND_DATA_TIME,  // onBackgroundData calls
        SERVICE_SEQ,                // the service's last run the face has seen in storage
        SERVICE_SEEN,               // runs seen
        SERVICE_DELAY, SERVICE_DELAY_MAX,   // seconds from a run to the face's seeing it
        REGISTER_CODE, REGISTER_TIME,   // the temporal event: 1 registered, 2 was registered, 3 no symbol, 5 threw
        // Updates the face waited through under the settings (Face.waiting, #78), by what decided:
        // it was hidden; a settings view was named on top; such a view, named too long, was taken
        // as stale. These slots held the comparison of the two history calls (check B, answered).
        WAIT_HIDDEN, WAIT_VIEW, WAIT_STALE,
        DEPTH_CODE,                 // the history's depth (screen 12), unused since #79
        DEPTH_OLDEST, DEPTH_NEWEST,
        DEPTH_MEMORY, DEPTH_TIME,
        FAULTS, FAULT_TIME,         // exceptions caught at an entry point
        COUNTERS
    }

    // No call walks more samples than this.
    const MAX_WALK = 360;
    // Failing writes one save makes before it leaves the rest for the next: a store that
    // stays full must not make every onEnterSleep() a run of failing writes. The counters
    // are tried whatever happened, so a save makes at most one more.
    const MAX_FAILED_WRITES = 2;
    const STARTS_KEPT = 8;
    // The face away this long (seconds) when it is shown again: an activity, say. The history's shape
    // is taken again (#107), as the recorder rescans (RecorderSource.RESCAN_AFTER).
    const AWAY = 600;

    // What has changed since the last save, beyond the counters. 1 is the error text; 4 the update
    // times since #79 (DIRTY_PERF): they change at every update, so they are stored with the
    // half-hourly summary, at onHide() and at onStop(), not at every onEnterSleep(). 8, 32 and 64 were
    // check E's and the watchdog step's (#79: gone).
    enum { DIRTY_ERROR = 1, DIRTY_HISTORY = 2, DIRTY_PERF = 4, DIRTY_STARTS = 16, DIRTY_ALL = 23 }

    var counters as Array<Number>;
    var history as Array<Number>;
    var starts as Array<Number>;
    // The time per update and the recorder's runs (#79, DevPerf).
    var perf as ByteArray;
    // The update times go to the log at the next update that is free (#79).
    private var _perfLog as Boolean = false;
    // The last failure noted, shown on screen 11 with the faults (since #95; screen 1 until then)
    // and stored under DevKeys.ERROR.
    var error as String = "";

    // A SensorHistory summary is due; and with it the history's shape (#107).
    private var _pending as Boolean = false;
    private var _shapeDue as Boolean = false;
    private var _dirty as Number = 0;
    private var _halfHour as Number = 0;
    // The absolute minute of the last update, for the once-a-minute work.
    private var _minute as Number = 0;
    private var _loaded as Boolean = false;
    // Within one save: the writes that failed, and the flags of what was not stored.
    private var _failedWrites as Number = 0;
    private var _unsaved as Number = 0;

    function initialize() {
        counters = zeros(COUNTERS);
        history = zeros(Hist.SLOTS * Hist.SIZE);
        starts = [] as Array<Number>;
        perf = new [DevPerf.LENGTH]b;
    }

    function loaded() as Boolean {
        return _loaded;
    }

    static function zeros(size as Number) as Array<Number> {
        var array = new [size] as Array<Number>;
        for (var i = 0; i < size; i++) {
            array[i] = 0;
        }
        return array;
    }

    function pending() as Boolean {
        return _pending;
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
            // A summary now, with the history's shape, and the next at the next half hour, not at
            // the next minute.
            _pending = true;
            _shapeDue = true;
            _halfHour = now / 1800;
            System.println("HRT start #" + counters[STARTS] + " stops=" + counters[STOPS]
                + " used=" + counters[MEM_USED] + " free=" + counters[MEM_FREE]
                + " reg=" + counters[REGISTER_CODE]);
            // Before the recorder's first run of this process, which may place minutes again (#132).
            DevRec.look("start");
        } catch (e) {
            fault(e);
        }
    }

    // From every onUpdate of the face. asleep is the flag the sleep callbacks keep; mode is
    // System.getDisplayMode(), or null on a product without the call. busy: the face's recorder
    // walked more than RecorderSource.SHARE samples in this update (a rescan), and a summary's walk
    // (with the history's shape) waits for the next, so that the two never share an update's
    // watchdog budget (#107).
    function onUpdate(asleep as Boolean, mode as System.DisplayMode or Null, busy as Boolean) as Void {
        update(asleep, mode, !busy);
    }

    // From an onUpdate the face waited through under the settings (Face.waiting, #78): counted as
    // any other (screen 5), but no summary walks the history on top of the menu's memory; one asked
    // for waits for the next update the face makes.
    function onCoveredUpdate(asleep as Boolean, mode as System.DisplayMode or Null) as Void {
        update(asleep, mode, false);
    }

    // The update times as stored: none, or of another size or type (an earlier build's), is zeros.
    function loadPerf() as ByteArray {
        var stored = null;
        try {
            stored = Storage.getValue(DevKeys.PERF);
        } catch (e) {
            note("get " + DevKeys.PERF, e);
        }
        return (stored instanceof Lang.ByteArray && stored.size() == DevPerf.LENGTH) ? stored : new [DevPerf.LENGTH]b;
    }

    // A wait of the face, by what decided it (Face.waited).
    function waited(reason as Number) as Void {
        counters[WAIT_HIDDEN + reason] += 1;
    }

    // The time one update of the face took (#79), from DevView, in the scene it drew (Scene): all of it,
    // and its parts, each -1 when the update had none: the line, the plot with low / avg / high in it,
    // whether that was a redraw, low / avg / high, and the recorder with the plot data. With the display
    // off the face draws nothing: such an update counts for the recorder alone (screen 5 counts them).
    function timed(scene as Number, total as Number, line as Number, plot as Number, redraw as Boolean,
                   stats as Number, rec as Number) as Void {
        try {
            var p = perf;
            if (scene != Scene.OFF) {
                DevPerf.add(p, (scene == Scene.WOKEN) ? DevPerf.AWAKE : DevPerf.LOW, total);
            }
            DevPerf.add(p, DevPerf.REC, rec);
            if (line >= 0) {
                DevPerf.add(p, DevPerf.LINE, line);
            }
            if (stats >= 0) {
                DevPerf.add(p, DevPerf.STATS, stats);
            }
            if (plot >= 0) {
                DevPerf.add(p, redraw ? DevPerf.REDRAW : DevPerf.COPY, (stats > 0) ? plot - stats : plot);
            }
        } catch (e) {
            fault(e);
        }
    }

    private function update(asleep as Boolean, mode as System.DisplayMode or Null, steps as Boolean) as Void {
        try {
            counters[UPDATES] += 1;
            if (asleep) {
                counters[UPDATES_ASLEEP] += 1;
            }
            if (mode == null) {
                counters[MODE_NONE] += 1;
            } else if (mode == System.DISPLAY_MODE_HIGH_POWER) {
                counters[MODE_HIGH] += 1;
            } else {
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
            if (now / 60 != _minute) {
                _minute = now / 60;
                everyMinute(now);
            }
            if (steps && _pending) {
                _pending = false;
                summariseSensor(now);
                // Stored once, so that a night with no gesture keeps it.
                save(now);
            } else if (steps && _perfLog) {
                // Screens 1 and 16's figures, every two hours, in DevPerf.figures' order (about 240 bytes).
                _perfLog = false;
                System.println("HRT P " + DevPerf.figures(perf, now, counters[RESET_TIME]));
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
                _pending = true;
            }
            // Back after an activity: what the history holds now (#107).
            if (counters[HIDE_TIME] > 0 && now - counters[HIDE_TIME] >= AWAY) {
                _pending = true;
                _shapeDue = true;
            }
        } catch (e) {
            fault(e);
        }
    }

    function onHide() as Void {
        var now = Time.now().value();
        counters[HIDES] += 1;
        counters[HIDE_TIME] = now;
        _dirty |= DIRTY_PERF;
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
    }

    function onStop() as Void {
        var now = Time.now().value();
        counters[STOPS] += 1;
        counters[STOP_TIME] = now;
        _dirty |= DIRTY_PERF;
        save(now);
        DevRec.look("stop");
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

    // Asks for a summary and the history's shape now; the page's updates run it.
    function requestSummary() as Void {
        _pending = true;
        _shapeDue = true;
    }

    // Runs the summary waiting, from the page's onUpdate.
    function pump() as Void {
        try {
            if (_pending) {
                _pending = false;
                var now = Time.now().value();
                summariseSensor(now);
                save(now);
            }
        } catch (e) {
            fault(e);
        }
    }

    // Clears every measurement, in memory and in storage, the service's included. What is
    // true of this run stays: it has started once, and the temporal event is registered.
    // A summary is queued, so the screens fill again at once.
    function reset() as Void {
        var keys = [
            DevKeys.SERVICE_RUNS, DevKeys.COUNTERS, DevKeys.HISTORY, DevKeys.STARTS, DevKeys.ERROR, DevKeys.FACE_BEAT,
            DevKeys.SERVICE_BEAT, DevKeys.SERVICE_ERROR, DevKeys.RECORDER_SERVICE, DevKeys.FACE_FILLS, DevKeys.SHAPE,
            DevKeys.PERF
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
        history = zeros(Hist.SLOTS * Hist.SIZE);
        perf = new [DevPerf.LENGTH]b;
        error = "";
        _pending = true;
        _shapeDue = true;
        _dirty = DIRTY_ALL;
        _loaded = true;
        System.println("HRT reset");
        save(now);
    }

    // ---- Once a minute ----

    // Public for the tests, which cannot wait a minute.
    function everyMinute(now as Number) as Void {
        memory(now);
        serviceBeat(now);
        var halfHour = now / 1800;
        if (halfHour != _halfHour) {
            _pending = true;
            // The update times are stored with the summary, and logged every two hours (#79).
            _dirty |= DIRTY_PERF;
            if (halfHour / 4 != _halfHour / 4) {
                // A two-hour boundary crossed: logged at the next update that is free, never cleared
                // before it is.
                _perfLog = true;
            }
            _halfHour = halfHour;
        }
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
    // minute (M11: does one process see the other's write, and how soon); the runs themselves
    // are read by the page, on the screens that show them.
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
                    System.println("HRT saw service #" + seq + " after " + delay + "s");
                    DevRec.look("seen");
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

    // ---- The history summary ----

    // SensorHistory.getHeartRateHistory, oldest first, the last MAX_WALK samples walked in this one
    // call, with the history's shape when it is due (#107).
    private function summariseSensor(now as Number) as Void {
        var walk = new HistoryWalk(IntervalStats.create());
        var shaping = _shapeDue ? new HistoryShape() : null;
        walk.shape = shaping;
        _shapeDue = false;
        var code = DevCalls.NO_SYMBOL;
        var started = System.getTimer();
        try {
            if ((Toybox has :SensorHistory) && (SensorHistory has :getHeartRateHistory)) {
                var iterator = SensorHistory.getHeartRateHistory(
                    { :period => MAX_WALK, :order => SensorHistory.ORDER_OLDEST_FIRST })
                    as SensorHistory.SensorHistoryIterator?;
                if (iterator == null) {
                    code = DevCalls.RETURNED_NULL;
                } else {
                    for (var i = 0; i < MAX_WALK; i++) {
                        var sample = iterator.next();
                        if (sample == null) {
                            break;
                        }
                        var data = sample.data;
                        var when = sample.when;
                        walk.add((when != null) ? when.value() : null, (data != null) ? data.toNumber() : null);
                    }
                    code = walk.lastHadValue ? DevCalls.OK_VALUE : DevCalls.OK_NO_VALUE;
                }
            }
        } catch (e) {
            code = DevCalls.EXCEPTION;
            note("S", e);
        }
        var at = Hist.SENSOR * Hist.SIZE;
        history[at + Hist.MS] = System.getTimer() - started;
        history[at + Hist.TIME] = now;
        history[at + Hist.CODE] = code;
        walk.into(history, Hist.SENSOR);
        _dirty |= DIRTY_HISTORY;
        System.println("HRT " + DevText.summaryLine(history, Hist.SENSOR, "S"));
        if (shaping != null) {
            shaped(shaping, walk, now);
        }
    }

    // The history's shape (#107), from the summary's walk: one line of the log after the summary's,
    // and screen 13's lines, stored at once (a start or a return is rare): when it was taken, the
    // newest entry's age in seconds, + for a value and - for none, and the newest three lines of runs.
    private function shaped(shaping as HistoryShape, walk as HistoryWalk, now as Number) as Void {
        shaping.close();
        var lines = shaping.lines;
        var n = lines.size();
        var shape = [DevText.clock(now) + " n" + DevText.secondsAgo(now, walk.newest) + (walk.lastHadValue ? "+" : "-")]
            as Array<String>;
        shape.addAll(lines.slice((n > 3) ? n - 3 : 0, null));
        keep(DevKeys.SHAPE, shape);
        var line = "HRT H" + ((shaping.more > 0) ? " +" + shaping.more : "");
        for (var i = 0; i < n; i++) {
            line += " " + lines[i];
        }
        System.println(line);
    }

    // A write outside the saves, made only with the free memory a save needs (#107: screen 13's).
    function keep(key as String, value as Array<Number> or Array<String>) as Void {
        if (System.getSystemStats().freeMemory >= StorageStore.MIN_FREE) {
            put(key, value);
        }
    }

    // ---- Storage ----

    // Everything the face has counted, written under its keys: the counters every time, the rest
    // when it has changed. Called from onEnterSleep, onHide and onStop, and after a summary. A set
    // that has not loaded stores nothing.
    function save(now as Number) as Void {
        if (!_loaded) {
            return;
        }
        // Not with too little memory free (#78): the face is hidden when the settings menu opens,
        // after the menu is made, and a write is no place to run out. Left for the next save, as
        // the recorder leaves a write (StorageStore.MIN_FREE), and counted as one skip.
        if (System.getSystemStats().freeMemory < StorageStore.MIN_FREE) {
            counters[SAVE_SKIPS] += 1;
            return;
        }
        var started = System.getTimer();
        counters[SAVES] += 1;
        counters[SAVE_TIME] = now;
        // The flags are cleared before the writes, not after: note() sets DIRTY_ERROR when a
        // write fails, for the error text, and that one must outlive this save. What a
        // failed or skipped write leaves unstored gets its flag back below, so the next
        // save tries it again.
        var dirty = _dirty;
        _dirty = 0;
        _failedWrites = 0;
        _unsaved = 0;
        write(0, DevKeys.FACE_BEAT, now);
        if ((dirty & DIRTY_ERROR) != 0) {
            write(DIRTY_ERROR, DevKeys.ERROR, error);
        }
        if ((dirty & DIRTY_HISTORY) != 0) {
            write(DIRTY_HISTORY, DevKeys.HISTORY, history);
        }
        if ((dirty & DIRTY_STARTS) != 0) {
            write(DIRTY_STARTS, DevKeys.STARTS, starts);
        }
        // The update times: one value of DevPerf.LENGTH bytes, under a page's 372 (#79).
        if ((dirty & DIRTY_PERF) != 0) {
            write(DIRTY_PERF, DevKeys.PERF, perf);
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
    private function write(flag as Number, key as String, value as Number or String or Array<Number> or Array<String>
                           or ByteArray) as Void {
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
    private function put(key as String, value as Number or String or Array<Number> or Array<String> or ByteArray)
                         as Boolean {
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
        history = loadNumbers(DevKeys.HISTORY, Hist.SLOTS * Hist.SIZE);
        perf = loadPerf();
        starts = loadNumbers(DevKeys.STARTS, -1);
        if (starts.size() > STARTS_KEPT) {
            starts = [] as Array<Number>;
        }
        error = loadString(DevKeys.ERROR);
    }

    // An array of numbers from storage: of exactly `size` numbers; of any size up to 256
    // when size is -1; or of a multiple of -size when size is below -1. Otherwise zeros (or
    // an empty array, for the open sizes).
    function loadNumbers(key as String, size as Number) as Array<Number> {
        var stored = null;
        try {
            stored = Storage.getValue(key);
        } catch (e) {
            note("get " + key, e);
        }
        if (stored instanceof Lang.Array) {
            var count = stored.size();
            var fits = (size > 0) ? count == size : (count <= 256 && count % (-size) == 0);
            for (var i = 0; fits && i < count; i++) {
                fits = stored[i] instanceof Lang.Number;
            }
            if (fits) {
                return stored as Array<Number>;
            }
        }
        // Made only now, so that a stored value and its fallback are never held together.
        stored = null;
        return (size > 0) ? zeros(size) : ([] as Array<Number>);
    }

    function loadString(key as String) as String {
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
        _dirty |= DIRTY_ERROR;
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
