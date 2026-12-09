using Toybox.Application.Storage;
using Toybox.System;
using Toybox.Time;

import Toybox.Lang;


// The recorder's figures in the development build (#15): what the face's recorder and the service's
// did, and what the store holds, as arrays of numbers for the measurements page's two screens
// (DevPages.RECORDER, DevPages.STORE) and lines for the device log. Every figure the analysis of a
// day of wear needs is on a screen, not only in the log (owner, 2026-12-04).
//
// The service's part is (:background): DevService stores its recorder's figures under
// DevKeys.RECORDER_SERVICE.
(:background)
module DevRecService {

    // The service's last recorder run.
    enum {
        TIME,       // epoch seconds
        OUTCOME,    // Recorder's outcome
        ASKED,      // samples asked for
        WALKED,     // samples walked
        PLACED,     // minutes set
        WRITTEN,    // pages written (and trimmed)
        ERASED,     // pages deleted or trimmed
        SKIPPED,    // writes not made: not enough free memory, or the write threw
        FREE_MIN,   // the least free memory before a write
        WRITE_MS,   // the slowest write
        MS,         // the run, record to release
        FILLED,     // minutes filled behind the cursor (#104, #107)
        CURSOR,     // the cursor after the run, as minutes from the run's minute (-1: the next one);
                    // DevCalls.NONE when the run did not get that far (reached)
        ERASURE_COUNT,  // "t"; -1 when the run did not get that far
        SIZE
    }

    function figures(rec as Recorder, store as StorageStore, now as Number, ms as Number) as Array<Number> {
        var known = reached(rec);
        return [now, rec.outcome, rec.asked, rec.walked, rec.placed, rec.written, rec.erased,
            store.skipped + store.failed, store.freeMin, store.writeMsMax, ms, rec.filled,
            known ? now / 60 - rec.cursor : DevCalls.NONE, known ? rec.t : -1] as Array<Number>;
    }

    // Whether the run took the turn and found its cursor, so that its cursor and "t" are its own: not
    // when it gave way (take() failed), nor when a write stopped it before its read (a lease or a
    // floor not written; its asked is then 0).
    function reached(rec as Recorder) as Boolean {
        return rec.outcome != Recorder.GAVE_WAY && (rec.outcome != Recorder.STOPPED || rec.asked > 0);
    }

    // ---- The log's line per run, and the runs that filled (#107) ----

    // One run of the recorder as one short line of the device log: who ran it (F the face, B the
    // background service; S is the summaries' tag), the local time, the outcome's letter (r ran, o
    // off, g gave way, n no history, s a write not made) with * for a rescan, then the samples asked
    // for and walked, the minutes placed, those filled behind the cursor, with the oldest and newest
    // of them as minutes ago when known, the cursor after the run as minutes from now (-1: the next
    // minute) and "t", each - when the run did not get that far (reached). About 30 characters:
    //   HRT F 12:50 r a6 w6 p5 f0 c-1 t3
    //   HRT F 13:50 r* a360 w360 p6 f2@44-43 c-1 t4
    //   HRT B 14:00 g a0 w0 p0 f0 c- t-
    function line(who as String, rec as Recorder, now as Number) as String {
        var clock = System.getClockTime();
        var text = "HRT " + who + " " + clock.hour.format("%02d") + ":" + clock.min.format("%02d") + " "
            + "-rogns".substring(rec.outcome, rec.outcome + 1) + (rec.rescan ? "*" : "") + " a" + rec.asked
            + " w" + rec.walked + " p" + rec.placed + " f" + rec.filled;
        var span = fillSpan(rec.fills, rec.fillFrom);
        if (span != null) {
            text += "@" + (now - span[0]) + "-" + (now - span[1]);
        }
        return text + (reached(rec) ? " c" + (now - rec.cursor) + " t" + rec.t : " c- t-");
    }

    // The oldest and newest minute a run filled, from its bits (Recorder.fills), or null for none.
    function fillSpan(fills as ByteArray?, from as Number) as [Number, Number]? {
        if (fills == null) {
            return null;
        }
        var lo = -1;
        var hi = -1;
        for (var i = 0; i < fills.size(); i++) {
            var b = fills[i];
            for (var k = 0; b != 0 && k < 8; k++) {
                if ((b & (1 << k)) != 0) {
                    if (lo < 0) {
                        lo = i * 8 + k;
                    }
                    hi = i * 8 + k;
                }
            }
        }
        return (lo < 0) ? null : [from + lo, from + hi];
    }

    // ---- What this process finds stored (#132) ----

    // The newest pages looked at: six, a day and a half at most, so every page the 24 hours show.
    const VIEW_PAGES = 6;
    // In a view, in place of a page's cursor.
    const NO_PAGE = -1;     // nothing in the slot
    const OLD_PAGE = -2;    // another page's remains
    const BAD_PAGE = -3;    // not a page

    // The newest pages as this process finds them: the present page's number, then each page's
    // cursor, the newest first, then their second copies' (mirror), likewise. Read only, and no
    // minute is counted: one read a page or copy.
    function view(store as RecordStore, now as Number) as Array<Number> {
        var p = now / Page.MINUTES;
        var plan = new Retention.Plan(Retention.week());
        var out = [p] as Array<Number>;
        for (var i = 0; i < 2 * VIEW_PAGES; i++) {
            var q = p - i % VIEW_PAGES;
            var value = store.get((i < VIEW_PAGES) ? Recorder.slotKey(plan.slot(q)) : DevKeys.COPY + plan.slot(q));
            var n = Page.numberOf(value);
            if (value == null) {
                out.add(NO_PAGE);
            } else if (n == null) {
                out.add(BAD_PAGE);
            } else {
                out.add((n == q) ? Page.upto(value as ByteArray) : OLD_PAGE);
            }
        }
        return out;
    }

    // Brings the second copies up to the pages of a view, and the view with them. A copy is as large
    // as its page and has its number and cursor, but no minute: it is there to show whether a page
    // and a copy under another key go back together. A copy ahead of its page is left.
    function mirror(store as RecordStore, seen as Array<Number>) as Void {
        var plan = new Retention.Plan(Retention.week());
        for (var i = 0; i < VIEW_PAGES; i++) {
            var upto = seen[1 + i];
            if (upto < 0 || upto <= seen[1 + VIEW_PAGES + i]) {
                continue;
            }
            var q = seen[0] - i;
            var copy = Page.make(q, 0);
            Page.setUpto(copy, upto);
            if (store.put(DevKeys.COPY + plan.slot(q), copy as Storage.ValueType)) {
                seen[1 + VIEW_PAGES + i] = upto;
            }
        }
    }

    // A view as one line of the log: who looked (F the face, B the service), the local time, the
    // moment, then each page's number (its last three digits), its cursor and its copy's:
    //   HRT V F 19:29 start 412:52/52 411:360/360 410:45/360 409:360/360 408:360/360 407:-/-
    function viewLine(who as String, moment as String, seen as Array<Number>) as String {
        var clock = System.getClockTime();
        var text = "HRT V " + who + " " + clock.hour.format("%02d") + ":" + clock.min.format("%02d") + " " + moment;
        var wide = seen.size() / 2;
        for (var i = 0; i < wide; i++) {
            text += " " + ((seen[0] - i) % 1000) + ":" + cursorText(seen[1 + i]) + "/" + cursorText(seen[1 + wide + i]);
        }
        return text;
    }

    function cursorText(upto as Number) as String {
        return (upto >= 0) ? upto.toString() : (upto == NO_PAGE) ? "-" : (upto == OLD_PAGE) ? "old" : "bad";
    }

    // Whether a page, or a copy, in both views is shorter in the later one, or gone.
    function wentBack(before as Array<Number>?, after as Array<Number>) as Boolean {
        if (before == null) {
            return false;
        }
        var wide = after.size() / 2;
        var moved = after[0] - before[0];
        for (var i = 0; i < wide; i++) {
            var j = i - moved;
            if (j < 0 || j >= wide) {
                continue;
            }
            for (var row = 1; row <= 1 + wide; row += wide) {
                if (before[row + j] >= 0 && after[row + i] < before[row + j]) {
                    return true;
                }
            }
        }
        return false;
    }

    // The service's look, logged; with `copy`, the second copies brought up first. Never takes its
    // caller down.
    function look(moment as String, copy as Boolean) as Void {
        try {
            var store = new StorageStore();
            var seen = view(store, Time.now().value() / 60);
            if (copy) {
                mirror(store, seen);
            }
            System.println(viewLine("B", moment, seen));
        } catch (e) {
        }
    }

}


module DevRec {

    // The face's recorder, as RecorderSource and its store count it.
    enum {
        RUNS, GAVE_WAY, LAST_RUN, RUN_MS,
        OUTCOME, ASKED, WALKED, PLACED, MOST_WALKED,
        LAG,            // minutes from the cursor to now, at the last run
        ERASURE_COUNT,  // "t"
        WRITES, WRITE_MS, WRITE_MS_MAX, FREE, FREE_MIN, SKIPPED,
        REBUILDS, REBUILD_STEPS, REBUILD_MS, STEP_MS_MAX,
        ERASURES, SWEEPS,
        FILLED,         // minutes the last run filled behind the cursor (#107)
        SIZE
    }

    // What the store holds, read on demand (every slot: up to 29 reads).
    enum {
        PAGES,      // slots holding a good page
        OTHER,      // slots holding anything else
        MINUTES,    // minutes with a heart rate
        OLDEST,     // the oldest minute with one, as minutes ago; -1 for none
        NEWEST,     // the newest, minutes ago
        KEEP,       // "k", minutes ago (negative: ahead); NONE for absent
        COPY,       // "c"
        OFF_SINCE,  // "o"
        CLEARED,    // "q"
        WATCH,      // "w"
        DENSE,      // "d"
        VERSION,    // "v"
        AT,         // when it was read, epoch seconds
        STORE_SIZE
    }

    const NONE = -99999;

    // The face's runs that filled, stored for screen 13 (DevKeys.FACE_FILLS): FILL numbers each, newest
    // last, at most `kept`.
    enum { FILL_TIME, FILL_N, FILL_OLD, FILL_NEW, FILL }

    // `ring` with a run that filled added: when (epoch seconds), how many minutes, and the oldest and
    // newest as minutes ago (-1 when not known: the face's plot data took the bits first).
    function pushFill(ring as Array<Number>, rec as Recorder, nowSec as Number, kept as Number) as Array<Number> {
        var now = nowSec / 60;
        var span = DevRecService.fillSpan(rec.fills, rec.fillFrom);
        if (ring.size() >= kept * FILL) {
            ring = ring.slice(ring.size() - (kept - 1) * FILL, null);
        }
        ring.addAll([nowSec, rec.filled, (span != null) ? now - span[0] : -1, (span != null) ? now - span[1] : -1]
            as Array<Number>);
        return ring;
    }

    function face() as Array<Number> {
        var out = DevStats.zeros(SIZE);
        var s = Recording.source;
        if (s == null) {
            return out;
        }
        var rec = s.rec;
        out[RUNS] = s.runs;
        out[GAVE_WAY] = s.gaveWay;
        out[LAST_RUN] = s.lastRun;
        out[RUN_MS] = s.runMs;
        out[OUTCOME] = rec.outcome;
        out[ASKED] = rec.asked;
        out[WALKED] = rec.walked;
        out[PLACED] = rec.placed;
        out[MOST_WALKED] = s.mostWalked;
        out[LAG] = (s.lastRun > 0) ? s.lastRun / 60 - rec.cursor : 0;
        out[ERASURE_COUNT] = rec.t;
        out[FILLED] = rec.filled;
        var store = s.store;
        if (store instanceof StorageStore) {
            out[WRITES] = store.writes;
            out[WRITE_MS] = store.writeMs;
            out[WRITE_MS_MAX] = store.writeMsMax;
            out[FREE] = store.free;
            out[FREE_MIN] = store.freeMin;
            out[SKIPPED] = store.skipped + store.failed;
        }
        out[REBUILDS] = s.rebuilds;
        out[REBUILD_STEPS] = s.rebuildSteps;
        out[REBUILD_MS] = s.rebuildMs;
        out[STEP_MS_MAX] = s.stepMsMax;
        out[ERASURES] = s.erasures;
        out[SWEEPS] = s.sweeps;
        return out;
    }

    // The store's figures begun: the small values now, the pages one slot an update (scanSlot),
    // since reading every byte of 29 pages in one call is 10,440 iterations, too near the
    // watchdog (review of PR #74, finding 8). OLDEST and NEWEST are minutes ago, -1 for none.
    function store() as Array<Number> {
        var out = DevStats.zeros(STORE_SIZE);
        var nowSec = Time.now().value();
        var now = nowSec / 60;
        out[AT] = nowSec;
        out[OLDEST] = -1;
        out[NEWEST] = -1;
        var keys = [Recorder.KEEP_FLOOR, Recorder.COPY_FLOOR, Recorder.OFF_SINCE] as Array<String>;
        for (var i = 0; i < keys.size(); i++) {
            var n = number(keys[i]);
            out[KEEP + i] = (n == null) ? NONE : now - n;
        }
        keys = [Recorder.CLEARED, Recorder.WATCH_RECORD, Recorder.DENSE, Recorder.VERSION_KEY] as Array<String>;
        for (var i = 0; i < keys.size(); i++) {
            var n = number(keys[i]);
            out[CLEARED + i] = (n == null) ? -1 : n;
        }
        return out;
    }

    // The slots a store's figures go over.
    function slots() as Number {
        return new Retention.Plan(Retention.week()).pages;
    }

    // One slot's page into the store's figures.
    function scanSlot(out as Array<Number>, slot as Number) as Void {
        var v = null;
        try {
            v = Storage.getValue(Recorder.slotKey(slot));
        } catch (e) {
            v = null;
        }
        if (v == null) {
            return;
        }
        var p = Page.numberOf(v);
        if (p == null) {
            out[OTHER] += 1;
            return;
        }
        out[PAGES] += 1;
        var now = out[AT] / 60;
        var b = v as ByteArray;
        var first = Page.first(p);
        for (var i = 0; i < Page.MINUTES; i++) {
            if (b[Page.HEAD + i] != 0) {
                out[MINUTES] += 1;
                var ago = now - (first + i);
                if (out[OLDEST] < 0 || ago > out[OLDEST]) {
                    out[OLDEST] = ago;
                }
                if (out[NEWEST] < 0 || ago < out[NEWEST]) {
                    out[NEWEST] = ago;
                }
            }
        }
    }

    function number(key as String) as Number? {
        try {
            var v = Storage.getValue(key);
            return (v instanceof Lang.Number) ? v : null;
        } catch (e) {
            return null;
        }
    }

    // The outcome as a word.
    function outcome(code as Number) as String {
        switch (code) {
            case Recorder.RAN: return "ran";
            case Recorder.OFF: return "off";
            case Recorder.GAVE_WAY: return "gave";
            case Recorder.NO_HISTORY: return "nohist";
            case Recorder.STOPPED: return "STOP";
        }
        return "-";
    }

    // A floor's age as the screen shows it: minutes ago, or - for none.
    function floor(age as Number) as String {
        return (age == NONE) ? "-" : age + "m";
    }

    // A small value, or - for none.
    function flag(value as Number) as String {
        return (value < 0) ? "-" : value.toString();
    }

    // The log's line after a run of the face's recorder (DevRecService.line) with its milliseconds
    // (#79), and after a rebuild's end: once each. A run is one that counted (ran, off, no history);
    // a write not made (the store's skips: a run stopped, or retention) is logged with the last run's
    // line and the skips so far (` k3`) at most once a minute, since under 8,192 bytes free
    // retention tries again at every update. Runs that gave way are counted on screen 14 only, since
    // the face tries again at every update while the service holds the store. A run that filled
    // minutes is kept for screen 13 too (#107).
    var loggedRuns as Number = 0;
    var loggedSkips as Number = 0;
    var skipMinute as Number = 0;
    var loggedRebuilds as Number = 0;

    // What the face last found stored (#132).
    var seen as Array<Number>? = null;

    // Looks at the newest pages and logs them when `moment` is given (the face's start and stop, a
    // service run seen), and always when one went back since the face's last look. Without a moment
    // it is the look after a run, which then brings the second copies up.
    function look(moment as String?) as Void {
        try {
            var store = new StorageStore();
            var found = DevRecService.view(store, Time.now().value() / 60);
            var back = DevRecService.wentBack(seen, found);
            if (back || moment != null) {
                System.println(DevRecService.viewLine("F", ((moment != null) ? moment : "run") + (back ? "!" : ""),
                    found));
            }
            if (moment == null) {
                DevRecService.mirror(store, found);
            }
            seen = found;
        } catch (e) {
        }
    }

    function log() as Void {
        var s = Recording.source;
        if (s == null) {
            return;
        }
        var store = s.store;
        var skips = (store instanceof StorageStore) ? store.skipped + store.failed : 0;
        var nowSec = Time.now().value();
        var ran = s.runs != loggedRuns;
        if (ran || (skips != loggedSkips && nowSec / 60 != skipMinute)) {
            var rec = s.rec;
            var line = DevRecService.line("F", rec, nowSec / 60) + " " + s.runMs + "ms";
            if (skips != loggedSkips) {
                line += " k" + skips;
                loggedSkips = skips;
                skipMinute = nowSec / 60;
            }
            System.println(line);
            if (ran) {
                // The run's time into screen 16's histogram (#79).
                DevPerf.add(Dev.get().perf, DevPerf.RUNS, s.runMs);
                look(null);
            }
            loggedRuns = s.runs;
            if (ran && rec.filled > 0 && rec.outcome == Recorder.RAN) {
                var stats = Dev.get();
                stats.keep(DevKeys.FACE_FILLS,
                    pushFill(stats.loadNumbers(DevKeys.FACE_FILLS, -FILL), rec, nowSec, 3));
            }
        }
        if (s.rebuilds != loggedRebuilds && !s.rebuilding()) {
            loggedRebuilds = s.rebuilds;
            System.println("HRT rec rebuild #" + s.rebuilds + ": " + s.rebuildSteps + " steps, " + s.rebuildMs
                + " ms, slowest step " + s.stepMsMax + " ms, waited " + s.waits + " for memory; used "
                + System.getSystemStats().usedMemory);
        }
    }

}
