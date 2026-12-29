using Toybox.Application.Storage;

import Toybox.Lang;


// What the recorder reads and writes: Application.Storage in the face and the service
// (StorageStore, source/RecorderIO.mc), a dictionary in the tests. put returns whether the value
// was stored: a write that throws, or that the free memory does not allow, is not made.
(:background)
class RecordStore {

    function initialize() {
    }

    function get(key as String) as Storage.ValueType {
        return null;
    }

    function put(key as String, value as Storage.ValueType) as Boolean {
        return false;
    }

    function remove(key as String) as Void {
    }

}


// A history's samples, newest first, as (epoch seconds or null, value or null). Apart from
// SensorHistory so that a test can give any samples.
(:background)
class SampleIterator {

    function initialize() {
    }

    // The next sample, or null at the end.
    function next() as [Number?, Number?]? {
        return null;
    }

}


// Where the samples come from: SensorHistory in the face and the service (SensorHistoryOpener),
// made-up samples in the tests. open returns the newest `count` samples, or null where the call
// is not to be had.
(:background)
class History {

    function initialize() {
    }

    function open(count as Number) as SampleIterator? {
        return null;
    }

}


// The two settings the recorder acts on (DESIGN.md §17.2 to §17.4), as the run found them, and
// what the face may do to them: set Clear history back, and set Record history to what the watch
// last set. The service cannot write a property (measured on the watch, 2026-12-04), so its
// switches do nothing there.
(:background)
class Switches {

    var record as Boolean = true;
    var clear as Boolean = false;
    // Whether a property was set through these switches: it is then unsaved until onStop.
    var wrote as Boolean = false;

    function initialize() {
    }

    function resetClear() as Void {
    }

    function setRecord(on as Boolean) as Void {
    }

}


// The recorder (DESIGN.md §16.4): one routine, the same in the face and in the background service,
// that copies the system's heart-rate history into the face's pages before the system forgets it,
// and keeps the pages under the retention policy (§16.5). It reads and writes through a
// RecordStore and reads the history through a History, so that every step is tested on made-up
// stores and samples (source/tests/RecorderTest.mc).
//
// A run is record (steps 0 to 7), then retain (step 8). The service does both at once; the face
// brings its plot data up to date between the two, and holds retention back while its plot data
// is being rebuilt (§16.7). Every write that fails stops the run where it is: what is stored is
// then what an interrupted run leaves, which §16.4's table shows to be safe.
(:background)
class Recorder {

    // The keys (§16.2).
    static const VERSION_KEY = "v";
    static const KEEP_FLOOR = "k";
    static const COPY_FLOOR = "c";
    static const ERASURES = "t";
    static const OFF_SINCE = "o";
    static const CLEARED = "q";
    static const DENSE = "d";
    static const WATCH_RECORD = "w";
    static const FACE_LEASE = "f";
    static const SERVICE_LEASE = "b";
    static const PLOT_DATA = "m";
    static const RANGES = "r";
    // The layout version; 1 in 0.1.0.
    static const VERSION = 1;

    // The leases (§16.4, step 0), in seconds: the service gives way to a face lease younger than
    // FACE_HOLD, the face to a service lease younger than SERVICE_HOLD, the longest a service may
    // run.
    static const FACE_HOLD = 600;
    static const SERVICE_HOLD = 30;
    // The most samples a read asks for (R10).
    static const MOST = 360;

    // What a run did.
    enum {
        NONE,
        RAN,            // recorded
        OFF,            // Record history is off: nothing read, retention goes on
        GAVE_WAY,       // the other process holds the store
        NO_HISTORY,     // the history call is not to be had
        STOPPED         // a write was not made
    }

    var plan as Retention.Plan;
    var service as Boolean;
    private var _store as RecordStore;
    private var _history as History;

    // What the last run did: its outcome, the samples it asked for and walked, the minutes it set,
    // the values it wrote, the cursor as stored after it, keepFrom, the effective Record history,
    // the erasures (pages deleted or trimmed), whether one touched a minute at or after the guard
    // given to retain, the erasure count before this turn raised it (-1 when it did not) and after,
    // whether it swept.
    var outcome as Number = NONE;
    var asked as Number = 0;
    var walked as Number = 0;
    var placed as Number = 0;
    var written as Number = 0;
    var cursor as Number = 0;
    var keep as Number = 0;
    var recordOn as Boolean = true;
    var erased as Number = 0;
    var unsafe as Boolean = false;
    var raisedFrom as Number = -1;
    var t as Number = 0;
    var swept as Boolean = false;
    // Set by the caller before record(): read the whole six hours again, not only from the cursor,
    // and fill every minute still 0 (#104). The system can fill its history in after the fact
    // (entries written without a value got it one to two hours later, after the charging cable:
    // design/activity-history.md), behind a cursor that has passed them. `filled`: the minutes the
    // last run placed before the cursor it started from.
    var rescan as Boolean = false;
    var filled as Number = 0;
    // Which minutes the last run filled behind its cursor, a bit each from fillFrom, so that the
    // face can add them to its plot data rather than build it again (45 bytes, a rescan only).
    var fills as ByteArray? = null;
    var fillFrom as Number = 0;
    // The run's two newest pages as stored after it, P (at) and P - 1, for the face's plot data;
    // null when absent, when a write was not made, or once retention has touched them.
    var at as Number = 0;
    var pageP as ByteArray? = null;
    var pageQ as ByteArray? = null;

    private var _raised as Boolean = false;
    private var _stopped as Boolean = false;
    // Whether the slots of P and P - 1 held another page's remains when the run loaded them: writing
    // over them erases those minutes (review of PR #74, finding 1).
    // Whether the last take() won the turn: only then may retention erase (second review, 2).
    var turn as Boolean = false;
    // The minute of a clearing whose "t" is raised but whose floor is not yet stored, so that a
    // retry does not raise "t" again (second review, 4).
    private var _floorRaised as Number = -1;
    private var _staleP as Boolean = false;
    private var _staleQ as Boolean = false;
    private var _stale as Boolean = false;
    // keepFrom at the last trim of this process: the trim has nothing new to do until it moves.
    private var _trimmed as Number = -1;

    function initialize(plan as Retention.Plan, store as RecordStore, history as History, service as Boolean) {
        self.plan = plan;
        _store = store;
        _history = history;
        self.service = service;
    }

    // ---- Step 0: the turn ----

    // Announce, then look: this process's lease with the present time, then the other's. A lease
    // younger than its hold keeps this process off the store; one dated in the future counts as
    // expired (the clock was set back). The service looks first as well: finding the face at work,
    // it leaves without writing or deleting anything (#132, defensive: on 2026-12-09 pages went back
    // at starts of the face and at its first runs after service runs that had given way, and still
    // written; DESIGN.md §16.4). One that finds the face away still announces, then looks again, and
    // gives way, clearing its lease, if the face came in between. nowSec is the epoch second.
    function take(nowSec as Number) as Boolean {
        _raised = false;
        _stopped = false;
        raisedFrom = -1;
        unsafe = false;
        swept = false;
        erased = 0;
        written = 0;
        turn = false;
        var theirs = service ? FACE_LEASE : SERVICE_LEASE;
        var hold = service ? FACE_HOLD : SERVICE_HOLD;
        if (service && holds(numberAt(theirs), nowSec, hold)) {
            return false;
        }
        var mine = service ? SERVICE_LEASE : FACE_LEASE;
        if (!_store.put(mine, nowSec)) {
            _stopped = true;
            return false;
        }
        if (holds(numberAt(theirs), nowSec, hold)) {
            if (service) {
                _store.remove(mine);
            }
            return false;
        }
        turn = true;
        var n = numberAt(ERASURES);
        t = (n != null) ? n : 0;
        return true;
    }

    // Whether a lease of the given second keeps the other process off: set, not in the future, and
    // younger than the hold.
    private function holds(lease as Number?, nowSec as Number, hold as Number) as Boolean {
        return lease != null && lease != 0 && lease <= nowSec && nowSec - lease < hold;
    }

    // The lease released: the service at its end, the face when it is left (onHide, onStop) or
    // after a run that could not write. Deleted, not written as 0: a delete needs no free memory,
    // so the free-memory guard cannot leave a lease behind (second review, 5).
    function release() as Void {
        turn = false;
        _store.remove(service ? SERVICE_LEASE : FACE_LEASE);
    }

    // ---- Steps 0 to 7 ----

    // A run up to the write: the turn, the version, the switches, the cursor, the read, the
    // placing, the advance and the write. now is the UTC minute, nowSec the epoch second; fresh
    // says the properties are read as last saved (every service run, the face's first after it
    // starts).
    function record(now as Number, nowSec as Number, fresh as Boolean, sw as Switches) as Number {
        asked = 0;
        walked = 0;
        placed = 0;
        filled = 0;
        fills = null;
        pageP = null;
        pageQ = null;
        at = now / Page.MINUTES;
        if (!take(nowSec)) {
            outcome = _stopped ? STOPPED : GAVE_WAY;
            return outcome;
        }
        outcome = STOPPED;
        if (!version() || !switches(now, fresh, sw)) {
            return outcome;
        }
        var copy = plan.copyFrom(keep, numberAt(COPY_FLOOR));
        if (!findCursor(now, copy)) {
            return outcome;
        }
        if (!recordOn) {
            outcome = OFF;
            return outcome;
        }
        return read(now, copy);
    }

    // Step 1. A layout this build does not know: raise "t", delete the plot data, the ranges and
    // every page, and last set the version. The floors, "o" and "q" are kept.
    private function version() as Boolean {
        var v = numberAt(VERSION_KEY);
        if (v != null && v == VERSION) {
            return true;
        }
        if (!raise()) {
            return false;
        }
        _store.remove(PLOT_DATA);
        _store.remove(RANGES);
        for (var s = 0; s < plan.pages; s++) {
            _store.remove(slotKey(s));
        }
        return put(VERSION_KEY, VERSION);
    }

    // Step 2: Clear history and Record history (§16.4, §17.2 to §17.4). Leaves the effective Record
    // history in `recordOn` and keepFrom in `keep`.
    private function switches(now as Number, fresh as Boolean, sw as Switches) as Boolean {
        var clear = sw.clear;
        if (fresh && !clear && present(CLEARED)) {
            _store.remove(CLEARED);
        }
        var w = numberAt(WATCH_RECORD);
        if (w != null && fresh) {
            if ((w == 2) == sw.record) {
                _store.remove(WATCH_RECORD);
                w = null;
            } else if (!service) {
                // The watch's setting was never saved: the property is set to it again (§17.4).
                sw.setRecord(w == 2);
            }
        }
        recordOn = (w != null) ? (w == 2) : sw.record;
        if (clear) {
            if (!present(CLEARED)) {
                if (!clearFloor(now)) {
                    return false;
                }
                retain(now, true, now + 1);
                if (_stopped || !put(CLEARED, 1)) {
                    return false;
                }
            }
            if (!service) {
                sw.resetClear();
            }
        }
        keep = plan.keepFrom(now, numberAt(KEEP_FLOOR));
        if (!recordOn) {
            return present(OFF_SINCE) || put(OFF_SINCE, now);
        }
        if (present(OFF_SINCE)) {
            if (!put(COPY_FLOOR, now + 1)) {
                return false;
            }
            _store.remove(OFF_SINCE);
        }
        return true;
    }

    // §17.2, steps 1 and 2: "t" raised, then the keep floor set to the minute after now. This one
    // write is the clearing: no reader sees, and no run copies, anything before it. The rest (the
    // pages deleted) needs the turn and is the next retention's.
    // Tried again with the same minute, after a floor that could not be stored, it does not raise
    // "t" a second time.
    function clearFloor(now as Number) as Boolean {
        if (_floorRaised != now) {
            _raised = false;
            if (!raise()) {
                return false;
            }
            _floorRaised = now;
        }
        _store.remove(PLOT_DATA);
        _store.remove(RANGES);
        unsafe = true;
        if (!put(KEEP_FLOOR, now + 1)) {
            return false;
        }
        _floorRaised = -1;
        return true;
    }

    // Step 3: the two newest pages, checked, and the cursor, the first minute not yet taken in. A
    // page that puts it after now + 1 (the clock was set back) loses its bytes after now, and the
    // cursor is now.
    private function findCursor(now as Number, copy as Number) as Boolean {
        var p = at;
        pageP = load(p);
        _staleP = _stale;
        pageQ = load(p - 1);
        _staleQ = _stale;
        if (_stopped) {
            return false;
        }
        var c = pagesCursor();
        if (c != null && c > now + 1) {
            var b = pageP;
            if (b != null) {
                if (!raise()) {
                    return false;
                }
                var off = now - Page.first(p);
                for (var i = off + 1; i < Page.MINUTES; i++) {
                    b[Page.HEAD + i] = 0;
                }
                Page.setUpto(b, off);
                if (!put(slotKey(plan.slot(p)), b)) {
                    pageP = null;
                    return false;
                }
                written++;
                erased++;
                unsafe = true;
            }
            c = now;
        }
        cursor = bound(c, now, copy);
        return true;
    }

    // The cursor the pages in hand give, or null for neither.
    private function pagesCursor() as Number? {
        var c = null;
        var q = pageQ;
        if (q != null) {
            c = Page.first(at - 1) + Page.upto(q);
        }
        var b = pageP;
        if (b != null) {
            var cp = Page.first(at) + Page.upto(b);
            if (c == null || cp > c) {
                c = cp;
            }
        }
        return c;
    }

    // Not earlier than now - 360 nor than the copy floor (§16.4, step 3).
    private function bound(c as Number?, now as Number, copy as Number) as Number {
        var x = (c == null) ? now - Page.MINUTES : c;
        if (x < now - Page.MINUTES) {
            x = now - Page.MINUTES;
        }
        return (x < copy) ? copy : x;
    }

    // Steps 4 to 7: the read, newest first, from the cursor; the placing, a minute only if its byte
    // is 0 (R7) and never before the cursor; the advance; the write, the older page first. A rescan
    // reads from six hours back (or the copy floor) instead, and places behind the cursor too: only
    // into bytes still 0, so nothing stored changes (#104).
    private function read(now as Number, copy as Number) as Number {
        var lo = rescan ? bound(null, now, copy) : cursor;
        if (rescan) {
            fills = new [MOST / 8 + 1]b;
            fillFrom = lo;
        }
        var count = now - lo + 2;
        if (count > MOST) {
            count = MOST;
        }
        if (count < 1) {
            count = 1;
        }
        if (present(DENSE)) {
            count = MOST;
        }
        asked = count;
        var samples = null;
        try {
            samples = _history.open(count);
        } catch (e) {
            samples = null;
        }
        if (samples == null) {
            outcome = NO_HISTORY;
            return outcome;
        }
        var p = at;
        var firstP = Page.first(p);
        var reached = false;
        var newest = null;
        // Two entries of one minute: the history holds more than one entry a minute.
        var dense = false;
        var last = null;
        var dirtyP = false;
        var dirtyQ = false;
        var c = cursor;
        try {
            while (walked < count) {
                var s = samples.next();
                if (s == null) {
                    reached = true;
                    break;
                }
                walked++;
                var when = s[0];
                if (when == null) {
                    continue;
                }
                var m = when / 60;
                if (m > now) {
                    // From after a clock correction: not placed, not counted as reaching anything.
                    continue;
                }
                if (m < lo) {
                    reached = true;
                    break;
                }
                if (last != null && m == last) {
                    dense = true;
                }
                last = m;
                if (newest == null || m + 1 > newest) {
                    newest = m + 1;
                }
                var v = Page.encode(s[1]);
                if (v == 0 || m < copy) {
                    continue;
                }
                var b;
                var off;
                if (m >= firstP) {
                    b = pageP;
                    if (b == null) {
                        b = Page.make(p, fromFor(p));
                        pageP = b;
                    }
                    off = Page.HEAD + m - firstP;
                    if (b[off] == 0) {
                        b[off] = v;
                        placed++;
                        if (m < c) {
                            markFill(m);
                        }
                        dirtyP = true;
                    }
                } else {
                    b = pageQ;
                    if (b == null) {
                        b = Page.make(p - 1, fromFor(p - 1));
                        pageQ = b;
                    }
                    off = Page.HEAD + m - Page.first(p - 1);
                    if (b[off] == 0) {
                        b[off] = v;
                        placed++;
                        if (m < c) {
                            markFill(m);
                        }
                        dirtyQ = true;
                    }
                }
            }
        } catch (e) {
            // A history that fails part-way: what was placed stands, the cursor does not move.
            reached = false;
            newest = null;
        }
        if (count >= MOST) {
            reached = true;
            if (!dense && present(DENSE)) {
                // One entry a minute again: every read asks for what it needs (§16.11).
                _store.remove(DENSE);
            }
        }
        if (!reached) {
            // The newest `count` entries did not go back to the cursor. If two of them shared a
            // minute, the history holds more than one entry a minute, and every later read asks for
            // 360 until one finds it is no longer so (§16.4, step 4). Otherwise they were stamped
            // in the future (the clock set back) or untimed: the cursor stays, and a later run,
            // asking for more, reaches it.
            if (dense) {
                put(DENSE, 1);
            }
        } else if (newest != null && newest > c) {
            // Step 6: on the page the newest sample lies in.
            if (newest - 1 >= firstP) {
                var b = pageP;
                if (b == null) {
                    b = Page.make(p, fromFor(p));
                    pageP = b;
                }
                Page.setUpto(b, newest - firstP);
                dirtyP = true;
                var q = pageQ;
                if (q != null && Page.upto(q) != Page.MINUTES) {
                    Page.setUpto(q, Page.MINUTES);
                    dirtyQ = true;
                }
            } else {
                var q = pageQ;
                if (q == null) {
                    q = Page.make(p - 1, fromFor(p - 1));
                    pageQ = q;
                }
                Page.setUpto(q, newest - Page.first(p - 1));
                dirtyQ = true;
            }
        }
        // The history's iterator is let go before the writes, which need the free memory (second
        // review, 6).
        samples = null;
        // Step 7: the older page first, so that a run stopped between the two leaves the cursor
        // where page P - 1 put it, and the next run reads the same minutes again.
        if (filled > 0) {
            // Minutes written behind the cursor: what lies before it is no longer final. Mark first,
            // as for an erasure (#104): a plot data counted from them either takes them in (the
            // face's own, from `fills`) or is built again. Not `unsafe`: nothing was erased.
            if (!raise()) {
                pageQ = null;
                pageP = null;
                return outcome;
            }
        }
        if ((dirtyQ && _staleQ) || (dirtyP && _staleP)) {
            // The slot held another page: writing over it erases that page's minutes. Mark first.
            if (!raise()) {
                pageQ = null;
                pageP = null;
                return outcome;
            }
            unsafe = true;
            erased++;
        }
        if (dirtyQ) {
            if (!put(slotKey(plan.slot(p - 1)), pageQ as ByteArray)) {
                pageQ = null;
                pageP = null;
                return outcome;
            }
            written++;
        }
        if (dirtyP) {
            if (!put(slotKey(plan.slot(p)), pageP as ByteArray)) {
                pageP = null;
                var q = pageQ;
                if (q != null && Page.first(p - 1) + Page.upto(q) > cursor) {
                    cursor = Page.first(p - 1) + Page.upto(q);
                }
                return outcome;
            }
            written++;
        }
        cursor = bound(pagesCursor(), now, copy);
        if (cursor > now + 1) {
            cursor = now + 1;
        }
        outcome = RAN;
        return outcome;
    }

    // A minute filled behind the cursor: counted, and its bit set.
    private function markFill(m as Number) as Void {
        filled++;
        var f = fills;
        var i = m - fillFrom;
        if (f != null && i >= 0 && i < f.size() * 8) {
            f[i >> 3] = f[i >> 3] | (1 << (i & 7));
        }
    }

    // The offset in page p of the first minute that may be kept.
    private function fromFor(p as Number) as Number {
        var off = keep - Page.first(p);
        return (off < 0) ? 0 : ((off > Page.MINUTES) ? Page.MINUTES : off);
    }

    // ---- Step 8: retention ----

    // §16.5. When it returns, no stored byte holds a heart rate of a minute before keepFrom:
    //   - the sweep (sweep true) deletes every slot that is damaged, wholly before keepFrom or after
    //     the present page;
    //   - the trim sets the bytes of page Pk before keepFrom to 0, and deletes page Pk - 1.
    // "t" is raised, once, before the first erasure. guard is the first minute the caller's plot
    // data counts: an erasure at or after it sets `unsafe`, and the plot data must be rebuilt.
    function retain(now as Number, sweep as Boolean, guard as Number) as Void {
        keep = plan.keepFrom(now, numberAt(KEEP_FLOOR));
        var p = now / Page.MINUTES;
        if (sweep) {
            swept = true;
            for (var s = 0; s < plan.pages; s++) {
                var key = slotKey(s);
                var v = _store.get(key);
                if (v == null) {
                    continue;
                }
                var n = Page.numberOf(v);
                var dead = n == null || plan.slot(n) != s || Page.first(n + 1) <= keep || n > p;
                if (!dead) {
                    continue;
                }
                if (!raise()) {
                    return;
                }
                _store.remove(key);
                erased++;
                dropInHand(n);
                if (n == null || (n <= p && Page.first(n + 1) > guard)) {
                    unsafe = true;
                }
            }
        }
        if (!sweep && keep == _trimmed) {
            return;
        }
        var pk = keep / Page.MINUTES;
        var off = keep - Page.first(pk);
        if (off > 0) {
            var key = slotKey(plan.slot(pk));
            var v = _store.get(key);
            if (Page.check(v, pk) == Page.GOOD) {
                var b = v as ByteArray;
                var from = Page.from(b);
                if (from < off) {
                    if (!raise()) {
                        return;
                    }
                    for (var i = from; i < off; i++) {
                        b[Page.HEAD + i] = 0;
                    }
                    Page.setFrom(b, off);
                    dropInHand(pk);
                    if (_store.put(key, b)) {
                        written++;
                    } else {
                        // The trimmed page cannot be written (the free memory): it is deleted, so
                        // that R6 holds, at the price of its minutes after keepFrom (§16.11).
                        _store.remove(key);
                        unsafe = true;
                    }
                    erased++;
                    if (keep > guard) {
                        unsafe = true;
                    }
                }
            }
        }
        var key = slotKey(plan.slot(pk - 1));
        if (Page.check(_store.get(key), pk - 1) == Page.GOOD) {
            if (!raise()) {
                return;
            }
            _store.remove(key);
            erased++;
            dropInHand(pk - 1);
            if (Page.first(pk) > guard) {
                unsafe = true;
            }
        }
        _trimmed = keep;
    }

    // A page this run had in hand is no longer as it was handed out.
    private function dropInHand(n as Number?) as Void {
        if (n == null || n == at) {
            pageP = null;
        }
        if (n == null || n == at - 1) {
            pageQ = null;
        }
    }

    // ---- Reading, for the face's plot data ----

    // The erasure count as stored.
    function erasures() as Number {
        var n = numberAt(ERASURES);
        return (n != null) ? n : 0;
    }

    // Page p as stored and checked, or null: for the plot data, which only reads. A damaged page
    // reads as absent; the next run deletes it.
    function page(p as Number) as ByteArray? {
        var v = _store.get(slotKey(plan.slot(p)));
        return (Page.check(v, p) == Page.GOOD) ? v as ByteArray : null;
    }

    // The cursor as the store gives it at now, read only: what a run would start from.
    function cursorAt(now as Number) as Number {
        at = now / Page.MINUTES;
        pageP = page(at);
        pageQ = page(at - 1);
        var k = plan.keepFrom(now, numberAt(KEEP_FLOOR));
        var c = bound(pagesCursor(), now, plan.copyFrom(k, numberAt(COPY_FLOOR)));
        return (c > now + 1) ? now + 1 : c;
    }

    // ---- The store ----

    static function slotKey(s as Number) as String {
        return "p" + s;
    }

    // "t" raised by one, once a turn, before anything is erased (§16.5, mark first).
    private function raise() as Boolean {
        if (_raised) {
            return true;
        }
        var n = numberAt(ERASURES);
        var before = (n != null) ? n : 0;
        if (!put(ERASURES, before + 1)) {
            return false;
        }
        _raised = true;
        raisedFrom = before;
        t = before + 1;
        return true;
    }

    // Page p from its slot, checked (§16.2): a damaged value raises "t", is deleted and is absent;
    // another page's remains are absent.
    private function load(p as Number) as ByteArray? {
        var key = slotKey(plan.slot(p));
        var v = _store.get(key);
        var state = Page.check(v, p);
        _stale = state == Page.STALE;
        if (state == Page.GOOD) {
            return v as ByteArray;
        }
        if (state == Page.DAMAGED && raise()) {
            _store.remove(key);
            erased++;
            unsafe = true;
        }
        return null;
    }

    private function put(key as String, value as Storage.ValueType) as Boolean {
        if (_store.put(key, value)) {
            return true;
        }
        _stopped = true;
        return false;
    }

    private function present(key as String) as Boolean {
        return _store.get(key) != null;
    }

    function numberAt(key as String) as Number? {
        var v = _store.get(key);
        return (v instanceof Lang.Number) ? v : null;
    }

    function stopped() as Boolean {
        return _stopped;
    }

}
