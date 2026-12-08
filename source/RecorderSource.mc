using Toybox.Background;
using Toybox.System;
using Toybox.Time;

import Toybox.Lang;


// The plot's source in the face (DESIGN.md §16.4, §16.7): the face's own recording. At every update
// it may
//   1. run the recorder (steps 0 to 7): at start, at onShow, after a change of the settings, and at
//      the first update of every fifth minute (every minute with the hour period), in every display
//      mode, before anything is drawn;
//   2. bring the plot data of the selected window up to date from the store: check the erasure count,
//      slide, add; or rebuild it, SCAN_MINUTES minutes an update;
//   3. run retention (step 8), unless the plot data is being rebuilt.
//
// The budget (§16.4, *What it costs*): a run that walked more than TAKES_UPDATE samples takes its
// update, and the rest follows at the next; a rebuild's step does not share its update with a run
// that walked more than SHARE.
//
// The plot data is not kept in storage between runs of the face ("m"): every start rebuilds it, and
// the design's cached start is not built. "m" is 624 bytes in Lite and up to 696 in Premium, larger
// than a page, and on the watch a Storage.setValue() larger than a page has ended the face with an
// uncatchable Out Of Memory error (2026-12-04): see the PR of #15.
class RecorderSource extends PlotSource {

    static const SCAN_MINUTES = 300;
    static const TAKES_UPDATE = 180;
    static const SHARE = 60;
    static const MOST_BEHIND = 150;
    // The free memory a rebuild starts with at least (startScan): the store's own floor for a write.
    static const REBUILD_FREE = 8192;
    // A rescan (#104) at start; when the face is shown again this many minutes or more after the
    // last: long enough for an activity, whose minutes the system fills in when it is saved, not at
    // every glance at a widget, since it walks all 360 samples; and at least once an hour on screen,
    // for minutes the system fills in after the face is back (when is not measured).
    static const RESCAN_AFTER = 10;
    static const RESCAN_EVERY = 60;

    var rec as Recorder;
    var store as RecordStore;

    // The figures the development build shows (Recorder's own are of the last run): runs and the
    // last one's milliseconds, runs that gave way, the time of the last run (epoch seconds), the
    // most samples a run walked;
    // rebuilds, the steps and the milliseconds the last one took, the slowest step; minutes slid and
    // added by the last upkeep; retention: the erasures and the sweeps.
    var runs as Number = 0;
    var runMs as Number = 0;
    var gaveWay as Number = 0;
    var lastRun as Number = 0;
    var mostWalked as Number = 0;
    var rebuilds as Number = 0;
    var rebuildSteps as Number = 0;
    var rebuildMs as Number = 0;
    var stepMsMax as Number = 0;
    var lastAdded as Number = 0;
    var erasures as Number = 0;
    var sweeps as Number = 0;
    // Rebuilds not started for want of free memory (startScan, #78).
    var waits as Number = 0;

    private var _work as PlotWork? = null;
    private var _snap as PlotData? = null;
    private var _scan as Rebuild? = null;
    private var _scanMs as Number = 0;

    // A run due whatever the minute (start, onShow, a setting, a run that gave way); the first run
    // since start reads the properties as saved; the service wrote; a run took its update, and the
    // upkeep is the next one's; retention is due.
    private var _forced as Boolean = true;
    private var _fresh as Boolean = true;
    private var _changed as Boolean = false;
    private var _pending as Boolean = false;
    private var _retainDue as Boolean = false;
    // The sweep is due at start, after a clearing (the keep floor moved), and when Pk has moved on
    // by more than a page since the last retention (§16.5).
    private var _sweepDue as Boolean = true;
    private var _lastK as Number? = null;
    private var _lastPk as Number = -1;
    private var _lastP as Number = -1;
    // A rebuild completed in this update: the slide and the add come at the next, and retention
    // after them (review of PR #74, finding 5).
    private var _built as Boolean = false;
    // A switch set on the watch whose write was not made, retried at every update until it is
    // (finding 3): the minute Clear history was confirmed in, or -1; Record history's mirror, 1
    // off, 2 on, or 0.
    private var _clearAt as Number = -1;
    private var _watchRecord as Number = 0;
    // Record history as the last run found it, and Clear history as the face last saw it.
    private var _off as Boolean = false;
    private var _clearSeen as Boolean = false;
    // A rescan is due (#104), and the minute of the last one, or -1.
    private var _rescan as Boolean = true;
    private var _rescanAt as Number = -1;

    function initialize(store as RecordStore, history as History) {
        PlotSource.initialize();
        self.store = store;
        rec = new Recorder(new Retention.Plan(Retention.week()), store, history, false);
    }

    // The properties as this run finds them. A test overrides it.
    function switches() as Switches {
        return new FaceSwitches();
    }

    // The epoch second, for the leases. A test overrides it.
    function seconds(now as Number) as Number {
        return Time.now().value();
    }

    // The free memory a rebuild's start is weighed against (startScan, after the old plot data is let
    // go). A test overrides it.
    function free() as Number {
        return System.getSystemStats().freeMemory;
    }

    function force() as Void {
        _forced = true;
        _rescan = true;
    }

    // The plot data is being rebuilt, or not yet built: nothing of it is drawn (§16.7, §13).
    function rebuilding() as Boolean {
        return _work == null || _scan != null;
    }

    function step(now as Number, due as Boolean, window as Period.Window) as Number {
        walked = 0;
        built = 0;
        _built = false;
        var ran = false;
        var stopped = false;
        var nowSec = seconds(now);
        retryWatch();
        if (due || _forced) {
            _forced = false;
            var sw = switches();
            var started = System.getTimer();
            var since = now - _rescanAt;
            // Due at start, after the clock was set back, every hour, and when shown again.
            rec.rescan = _rescanAt < 0 || since < 0 || since >= RESCAN_EVERY || (_rescan && since >= RESCAN_AFTER);
            var out = rec.record(now, nowSec, _fresh, sw);
            runMs = System.getTimer() - started;
            if (sw.wrote) {
                // This process has set a property, which is saved only at onStop: no later run
                // reads the properties as saved (second review, 1).
                _fresh = false;
            }
            walked = rec.walked;
            if (walked > mostWalked) {
                mostWalked = walked;
            }
            if (out == Recorder.GAVE_WAY) {
                gaveWay++;
                _forced = true;
            } else if (out == Recorder.STOPPED) {
                // A write not made (the free memory): the lease goes, so that the service is not
                // kept off the store by a face that cannot write (finding 2). Retention is due all
                // the same: it takes the turn again first, and its erasures need no free memory
                // (a trim it cannot write deletes the page), so expired bytes do not wait for the
                // service (Codex on #74).
                rec.release();
                _retainDue = true;
                stopped = true;
                rescanned(now);
            } else {
                ran = true;
                _fresh = false;
                rescanned(now);
                _rescan = false;
                runs++;
                lastRun = nowSec;
                _retainDue = true;
                _off = !rec.recordOn;
            }
            _clearSeen = PropertyUtils.getBoolean(PropertySwitches.CLEAR, false);
            if (walked > TAKES_UPDATE) {
                _pending = true;
                return WORKING;
            }
        }
        var heavy = walked > SHARE;
        var changed = false;
        var work = _work;
        if (ran || _pending || _changed || work == null || _scan != null || !work.data.window.equals(window)) {
            _pending = false;
            _changed = false;
            changed = upkeep(now, window, ran, heavy);
        }
        if (_retainDue && _scan == null && _work != null && !_built) {
            retain(now, nowSec, ran);
            if (stopped) {
                // The turn retention took after a stopped copy goes again, so that a face that
                // cannot write does not hold the service off by renewing its lease at every run
                // (Codex on #74, second round).
                rec.release();
            }
        }
        // The pages the run had in hand are not kept between updates: 800 bytes.
        rec.pageP = null;
        rec.pageQ = null;
        return changed ? DONE : (rebuilding() ? WORKING : IDLE);
    }

    // A rescan that read something, written or not, is not due again before RESCAN_AFTER or
    // RESCAN_EVERY: a run stopped by the free memory is not a 360-sample walk at every update.
    private function rescanned(now as Number) as Void {
        if (rec.rescan && rec.walked > 0) {
            _rescanAt = now;
            _rescan = false;
        }
    }

    // Nothing left to do at the next update but what is due by the minute: no rebuild, and no upkeep
    // held over from a run that took its update. For the tests' settle().
    function settled() as Boolean {
        return !rebuilding() && !_pending && !_changed;
    }

    function plotData(window as Period.Window) as PlotData? {
        var work = _work;
        if (work == null || _scan != null || !work.data.window.equals(window)) {
            return null;
        }
        var snap = _snap;
        if (snap == null) {
            snap = work.snapshot(_off);
            _snap = snap;
        }
        return snap;
    }

    // §16.7, steps 0 to 3, or a rebuild's step. Returns whether the plot data changed (or went).
    private function upkeep(now as Number, window as Period.Window, ran as Boolean, heavy as Boolean) as Boolean {
        var reader = new PageCache(rec);
        var t = ran ? rec.t : rec.erasures();
        var scan = _scan;
        if (scan != null && scan.t == t
                && (scan.window.equals(window) || PlotWork.slideable(scan.window, window, MOST_BEHIND))) {
            // A rebuild under way, nothing erased since it started: its next step, which needs no
            // cursor (it has its own).
            if (!heavy) {
                scanStep(scan, reader);
            }
            return _scan == null;
        }
        var cursor = ran ? rec.cursor : rec.cursorAt(now);
        reader.seed(rec.at, rec.pageP);
        reader.seed(rec.at - 1, rec.pageQ);
        if (scan != null) {
            return startScan(now, window, cursor, t, reader, heavy);
        }
        var work = _work;
        // The minutes this face's rescan filled behind the plot data: added in place, and the data
        // takes the "t" raised for them (#104), unless anything else moved "t".
        var filledIn = false;
        var fills = rec.fills;
        rec.fills = null;
        if (work != null && fills != null && rec.filled > 0 && !rec.unsafe && rec.raisedFrom == work.t
                && rec.t == t) {
            filledIn = work.fill(fills, rec.fillFrom, reader);
            work.t = t;
        }
        if (work == null || work.t != t) {
            return startScan(now, window, cursor, t, reader, heavy);
        }
        var moved = false;
        if (!work.data.window.equals(window)) {
            if (!PlotWork.slideable(work.data.window, window, MOST_BEHIND)) {
                return startScan(now, window, cursor, t, reader, heavy);
            }
            work.slide(window, reader);
            moved = true;
        }
        if (cursor - work.upto > MOST_BEHIND) {
            return startScan(now, window, cursor, t, reader, heavy);
        }
        lastAdded = work.add(cursor, reader);
        built = lastAdded;
        var snap = _snap;
        if (moved || filledIn || lastAdded > 0 || (snap != null && snap.off != _off)) {
            _snap = null;
            return true;
        }
        return false;
    }

    // A rebuild from now: the window, the cursor and the erasure count fixed (W0, C0, T0), counting
    // from the window's start or the keep floor. Its first step in the same update unless the update
    // is spent.
    //
    // Not with less than REBUILD_FREE bytes free once this source's own plot data, the work and its
    // snapshot, is let go (#78); the plot keeps what it last drew until the new data is there. A
    // rebuild holds its sums and counts between updates (with them, the least free memory fell by 3 to
    // 4 KB for a day or a week, in the simulator, before #95; since, by arithmetic, it holds about
    // 0.7 KB for the week), and running out of memory ends the face. It waits instead, an update at a time, the
    // plot empty meanwhile (§16.7, §13), so that a face started with a period it cannot afford, or
    // short of memory for a moment, never stops and starts again.
    private function startScan(now as Number, window as Period.Window, cursor as Number, t as Number,
                               reader as PageReader, heavy as Boolean) as Boolean {
        _scan = null;
        _work = null;
        _snap = null;
        if (free() < REBUILD_FREE) {
            waits++;
            return true;
        }
        var scan = new Rebuild(window, cursor, t, rec.plan.keepFrom(now, rec.numberAt(Recorder.KEEP_FLOOR)));
        _scan = scan;
        _scanMs = 0;
        rebuilds++;
        if (!heavy) {
            scanStep(scan, reader);
        }
        return true;
    }

    private function scanStep(scan as Rebuild, reader as PageReader) as Void {
        var started = System.getTimer();
        built = scan.step(reader, SCAN_MINUTES);
        var ms = System.getTimer() - started;
        _scanMs += ms;
        if (ms > stepMsMax) {
            stepMsMax = ms;
        }
        if (scan.done()) {
            // Exact for W0 to C0 under T0; the next update slides and adds it to the present, and
            // then the retention held back meanwhile follows.
            _work = scan.result();
            _scan = null;
            _snap = null;
            _changed = true;
            _retainDue = true;
            _built = true;
            rebuildSteps = scan.steps;
            rebuildMs = _scanMs;
        }
    }

    // Step 8, with the turn: the sweep when due, the trim always. Erasures before the plot data's
    // first counted minute leave it good, and it takes the new erasure count as its own; any other
    // erasure, or a count moved by someone else, makes the next upkeep rebuild.
    private function retain(now as Number, nowSec as Number, ran as Boolean) as Void {
        if (!ran && !rec.take(nowSec)) {
            return;
        }
        var k = rec.numberAt(Recorder.KEEP_FLOOR);
        var pk = rec.plan.keepFrom(now, k) / Page.MINUTES;
        var p = now / Page.MINUTES;
        var lastK = _lastK;
        // At start, after the keep floor moved, when Pk moved on by more than a page, and when the
        // clock went back (Pk or P earlier than before: pages after the present one may be left,
        // finding 6).
        var sweep = _sweepDue || (k != null && (lastK == null || k != lastK)) || (_lastPk >= 0 && pk - _lastPk > 1)
            || pk < _lastPk || p < _lastP;
        var work = _work;
        rec.retain(now, sweep, (work != null) ? work.from : now + 1);
        if (rec.stopped()) {
            // A write not made: the lease goes, as after a stopped run (second review, 5).
            rec.release();
            return;
        }
        _retainDue = false;
        _sweepDue = false;
        _lastK = k;
        _lastPk = pk;
        _lastP = p;
        erasures += rec.erased;
        if (rec.swept) {
            sweeps++;
        }
        if (rec.raisedFrom >= 0) {
            if (work != null && !rec.unsafe && rec.raisedFrom == work.t) {
                work.t = rec.t;
            } else {
                _changed = true;
            }
        }
    }

    // ---- The face's callbacks, through Recording ----

    // The service wrote (onStorageChanged): the next update brings the plot data up to date.
    function storageChanged() as Void {
        _changed = true;
    }

    // Left (onHide, onStop): the lease released, so that a service run right after is not turned
    // away.
    function hide() as Void {
        rec.release();
    }

    // The settings view is about to be made (App.getSettingsView, #78), on top of the face's memory
    // and before the face is hidden: a rebuild under way is let go, to start again once the face is
    // shown (it scans the store again, a few updates), and the pages a run kept for the next update
    // go (the next reads them again). Not at every onHide: a week's rebuild would start over at
    // every glance at a widget.
    function yieldMemory() as Void {
        rec.release();
        _scan = null;
        rec.pageP = null;
        rec.pageQ = null;
    }

    // Stopped: the lease released; and an acknowledgement of a clearing this process carried out
    // goes, since the property's reset is being saved now (§17.4).
    function stop() as Void {
        // A switch set on the watch and not yet stored has a last try (second review, 4).
        retryWatch();
        rec.release();
        if (FaceSwitches.reset) {
            store.remove(Recorder.CLEARED);
        }
    }

    // A change from the phone (onSettingsChanged, §17.4): its Record history is the later one, so
    // the watch's "w" goes; Clear history arriving set where the face had it unset is a new request,
    // so a "q" left behind goes. Then a run, at the next update.
    function settingsChanged() as Void {
        _watchRecord = 0;
        store.remove(Recorder.WATCH_RECORD);
        var clear = PropertyUtils.getBoolean(PropertySwitches.CLEAR, false);
        if (clear && !_clearSeen) {
            store.remove(Recorder.CLEARED);
        }
        _clearSeen = clear;
        _forced = true;
    }

    // Clear history, confirmed on the watch (§17.2): "t" raised and the keep floor set at once,
    // turn or no turn; the pages go at the next run, which sweeps because the floor moved. The plot
    // data, no longer good for "t", is rebuilt, empty.
    function clearNow(now as Number) as Void {
        _clearAt = now;
        retryWatch();
        _changed = true;
        _forced = true;
    }

    // Record history set on the watch (§17.4): mirrored in "w" before the property; a mirror not
    // stored is tried again at every update.
    function recordOnWatch(on as Boolean) as Void {
        _watchRecord = on ? 2 : 1;
        // The settings menu sets the property next, unsaved until onStop: from now on no run of
        // this process reads the properties as saved (second review, 1).
        _fresh = false;
        retryWatch();
        _forced = true;
    }

    // The watch's switches whose write is still to be made. A clearing that lands drops the plot
    // data, which is rebuilt from the floor on: nothing cleared stays drawn (second review, 4).
    private function retryWatch() as Void {
        if (_clearAt >= 0 && rec.clearFloor(_clearAt)) {
            _clearAt = -1;
            _work = null;
            _snap = null;
            _scan = null;
            _changed = true;
            _sweepDue = true;
        }
        if (_watchRecord != 0 && store.put(Recorder.WATCH_RECORD, _watchRecord)) {
            _watchRecord = 0;
        }
    }

}


// The pages an update's upkeep reads, each loaded at most once (four kept: the two newest, and the
// one or two a slide or a rebuild's step needs).
class PageCache extends PageReader {

    private var _rec as Recorder;
    private var _ps as Array<Number> = [-1, -1, -1, -1] as Array<Number>;
    private var _bs as Array<ByteArray?> = [null, null, null, null] as Array<ByteArray?>;
    private var _next as Number = 0;

    function initialize(rec as Recorder) {
        PageReader.initialize();
        _rec = rec;
    }

    // A page already in hand, as the run left it in storage.
    function seed(p as Number, b as ByteArray?) as Void {
        if (b != null) {
            keep(p, b);
        }
    }

    function page(p as Number) as ByteArray? {
        for (var i = 0; i < 4; i++) {
            if (_ps[i] == p) {
                return _bs[i];
            }
        }
        var b = _rec.page(p);
        keep(p, b);
        return b;
    }

    private function keep(p as Number, b as ByteArray?) as Void {
        _ps[_next] = p;
        _bs[_next] = b;
        _next = (_next + 1) % 4;
    }

}


// The recorder as the face's callbacks, the settings menu and the app reach it: the face's source
// while the face runs, and the store directly where the settings view runs alone.
module Recording {

    var source as RecorderSource? = null;

    function storageChanged() as Void {
        var s = source;
        if (s != null) {
            s.storageChanged();
        }
    }

    function hide() as Void {
        var s = source;
        if (s != null) {
            s.hide();
        }
    }

    // Before the settings view is made (RecorderSource.yieldMemory).
    function yieldMemory() as Void {
        var s = source;
        if (s != null) {
            s.yieldMemory();
        }
    }

    function stop() as Void {
        var s = source;
        if (s != null) {
            s.stop();
        } else if (pendingClear >= 0 || pendingRecord != 0) {
            retryPending(new StorageStore());
        }
    }

    function settingsChanged() as Void {
        var s = source;
        if (s != null) {
            s.settingsChanged();
        }
    }

    function force() as Void {
        var s = source;
        if (s != null) {
            s.force();
        }
    }

    // Where the settings view runs without the face: a switch whose write was not made, kept for
    // a last try at onStop (second review, 4): the minute of a clearing, or -1; Record history's
    // mirror, 1 off, 2 on, or 0.
    var pendingClear as Number = -1;
    var pendingRecord as Number = 0;

    // Clear history confirmed on the watch.
    function clearOnWatch() as Void {
        var now = Time.now().value() / 60;
        var s = source;
        if (s != null) {
            s.clearNow(now);
        } else {
            clearWith(new StorageStore(), now);
        }
    }

    // Record history set on the watch (§17.4): mirrored in storage before the property, since a
    // property set by the app is saved only at onStop, and the service must not read the old one.
    function recordOnWatch(on as Boolean) as Void {
        var s = source;
        if (s != null) {
            s.recordOnWatch(on);
        } else {
            recordWith(new StorageStore(), on ? 2 : 1);
        }
    }

    // The settings view's own writes, on a given store (a test's, or Application.Storage).
    function clearWith(store as RecordStore, now as Number) as Void {
        pendingClear = new Recorder(new Retention.Plan(Retention.week()), store, new History(), false).clearFloor(now)
            ? -1 : now;
    }

    function recordWith(store as RecordStore, value as Number) as Void {
        pendingRecord = store.put(Recorder.WATCH_RECORD, value) ? 0 : value;
    }

    // At onStop of a process with no face: what is still pending, tried once more.
    function retryPending(store as RecordStore) as Void {
        if (pendingClear >= 0) {
            clearWith(store, pendingClear);
        }
        if (pendingRecord != 0) {
            recordWith(store, pendingRecord);
        }
    }

    // The service's temporal event, every 2 hours (R11): registered once, since registering again
    // would start the two hours over. Returns 1 registered now, 2 found registered, 0 not possible.
    function schedule() as Number {
        try {
            if ((Toybox has :Background) && (Background has :registerForTemporalEvent)) {
                var registered = Background.getTemporalEventRegisteredTime();
                if (registered instanceof Time.Duration && registered.value() == PERIOD) {
                    return 2;
                }
                Background.registerForTemporalEvent(new Time.Duration(PERIOD));
                return 1;
            }
        } catch (e) {
        }
        return 0;
    }

    const PERIOD = 7200;

}
