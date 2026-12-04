using Toybox.Graphics;
using Toybox.Math;
using Toybox.Time;
using Toybox.Time.Gregorian;

import Toybox.Lang;


// Formatting shared by the page and the log.
module DevText {

    // hh:mm, local; --:-- for never.
    function clock(time as Number) as String {
        if (time <= 0) {
            return "--:--";
        }
        var info = Gregorian.info(new Time.Moment(time), Time.FORMAT_SHORT);
        return info.hour.format("%02d") + ":" + info.min.format("%02d");
    }

    // MM-DD hh:mm, local.
    function stamp(time as Number) as String {
        if (time <= 0) {
            return "never";
        }
        var info = Gregorian.info(new Time.Moment(time), Time.FORMAT_SHORT);
        return (info.month as Number).format("%02d") + "-" + info.day.format("%02d") + " " + clock(time);
    }

    function code(value as Number) as String {
        switch (value) {
            case DevCalls.OK_VALUE: return "ok val";
            case DevCalls.OK_NO_VALUE: return "ok none";
            case DevCalls.NO_SYMBOL: return "no sym";
            case DevCalls.RETURNED_NULL: return "null";
            case DevCalls.EXCEPTION: return "threw";
        }
        return "not run";
    }

    function probe(value as Number) as String {
        switch (value) {
            case DevStats.PROBE_OK: return "ok";
            case DevStats.PROBE_WRITE_THREW: return "SET!";
            case DevStats.PROBE_READ_THREW: return "GET!";
            case DevStats.PROBE_WRONG_TYPE: return "TYPE";
            case DevStats.PROBE_DIFFERENT: return "DIFF";
        }
        return "-";
    }

    // Hist.compare's code: same, none (no overlap), ? (not known), or diff with what
    // differs: n the number of samples, i the invalid ones, v the values.
    function agreement(value as Number) as String {
        if (value == Hist.SAME) {
            return "same";
        }
        if (value == Hist.NO_OVERLAP) {
            return "none";
        }
        if (value < Hist.DIFFERENT) {
            return "?";
        }
        var differs = value - Hist.DIFFERENT;
        return "diff "
            + (((differs & Hist.COUNT) != 0) ? "n" : "")
            + (((differs & Hist.INVALID_COUNT) != 0) ? "i" : "")
            + (((differs & Hist.VALUES) != 0) ? "v" : "");
    }

    function signed(value as Number) as String {
        return ((value >= 0) ? "+" : "") + value;
    }

    // A figure, or - for none.
    function figure(value as Number) as String {
        return (value == DevCalls.NONE || value < 0) ? "-" : value.toString();
    }

    // The age of a timestamp at `now`, in minutes, or - for none.
    function minutesAgo(now as Number, time as Number) as String {
        return (time <= 0) ? "-" : ((now - time) / 60) + "m";
    }

    function secondsAgo(now as Number, time as Number) as String {
        return (time <= 0) ? "-" : (now - time) + "s";
    }

    // A sum over a count, to one decimal.
    function mean(sum as Number, count as Number) as String {
        if (count <= 0) {
            return "-";
        }
        var tenths = sum * 10 / count;
        return (tenths / 10) + "." + (tenths % 10);
    }

    function head(text as String, length as Number) as String {
        return (text.length() > length) ? (text.substring(0, length) as String) : text;
    }

    // One summary as one line, for the device log and DevKeys.SUMMARY_LINES. It opens with
    // what the page's last screen shows of it: the call, the time, the number of samples,
    // the oldest one's age and the number of invalid ones.
    function summaryLine(h as Array<Number>, slot as Number, tag as String) as String {
        var at = slot * Hist.SIZE;
        var now = h[at + Hist.TIME];
        var before = h[at + Hist.MEM_BEFORE];
        return tag + " " + clock(now)
            + " " + h[at + Hist.N]
            + " " + minutesAgo(now, h[at + Hist.OLDEST])
            + " i" + h[at + Hist.INVALID]
            + " nw=" + h[at + Hist.NO_WHEN]
            + " c=" + h[at + Hist.CODE]
            + " new=" + secondsAgo(now, h[at + Hist.NEWEST])
            + " d=" + h[at + Hist.MIN_GAP] + "/" + h[at + Hist.MEDIAN] + "/" + h[at + Hist.MAX_GAP]
            + " gaps=" + h[at + Hist.GAPS] + " short=" + h[at + Hist.SHORT] + " back=" + h[at + Hist.BACKWARDS]
            + " at=" + clock(h[at + Hist.MAX_GAP_AT])
            + " lo=" + h[at + Hist.LOW] + " hi=" + h[at + Hist.HIGH] + " sum=" + h[at + Hist.SUM]
            + " it=" + figure(h[at + Hist.IT_MIN]) + "/" + figure(h[at + Hist.IT_MAX])
            + "/" + minutesAgo(now, h[at + Hist.IT_OLDEST])
            + " mem=" + before + signed(h[at + Hist.MEM_ITERATOR] - before)
            + signed(h[at + Hist.MEM_PEAK] - before) + signed(h[at + Hist.MEM_AFTER] - before)
            + " ms=" + h[at + Hist.MS];
    }

}


// The measurements page: what each of its screens says, as lines of text, and where the
// lines go. The first line of a screen is its title. Pure but for the clock conversions,
// so that a test can read every screen and check that it fits.
module DevPages {

    enum {
        CALLS, SENSOR, MONITOR, MINUTES, DISPLAY, LOW_POWER, STARTS, SAVES, SERVICE, RUNS, PROBES, DEPTH,
        SUMMARIES, RECORDER, STORE,
        COUNT
    }

    // A screen has its title and at most this many lines.
    const MAX_LINES = 8;
    const FONT = Graphics.FONT_XTINY;

    // No line is longer than about 20 characters with a day's figures: the smallest font is
    // wide on some products (a Venu Sq 2 has room for 22).
    function lines(page as Number, s as DevStats) as Array<String> {
        var out = [] as Array<String>;
        var title = (page + 1) + "/" + COUNT + " ";
        var c = s.counters;
        switch (page) {
            case CALLS:
                out.add(title + "Calls");
                callLines(out, s, "cur", DevStats.CALL_CURRENT);
                callLines(out, s, "SH", DevStats.CALL_SENSOR);
                callLines(out, s, "AM", DevStats.CALL_MONITOR);
                out.add("faults " + c[DevStats.FAULTS] + " @" + DevText.clock(c[DevStats.FAULT_TIME]));
                out.add(DevText.head((s.error.length() > 0) ? s.error : "no error", 20));
                break;
            case SENSOR:
                out.add(title + "History SH");
                historyLines(out, s.history, Hist.SENSOR, "");
                break;
            case MONITOR:
                out.add(title + "History AM");
                historyLines(out, s.history, Hist.MONITOR, " S=A " + DevText.agreement(c[DevStats.AGREE]));
                break;
            case MINUTES:
                out.add(title + "Minutes/hour");
                for (var row = 0; row < 8; row++) {
                    var line = (row * 3).format("%02d");
                    for (var k = 0; k < 3; k++) {
                        var hour = row * 3 + k;
                        line += " " + s.minutes.all[hour] + "/" + s.minutes.asleep[hour];
                    }
                    out.add(line);
                }
                break;
            case DISPLAY:
                out.add(title + "Display");
                out.add("upd " + c[DevStats.UPDATES] + " a " + c[DevStats.UPDATES_ASLEEP]);
                out.add("hi " + c[DevStats.MODE_HIGH] + " lo " + c[DevStats.MODE_LOW]);
                out.add("off " + c[DevStats.MODE_OFF] + " oth " + c[DevStats.MODE_OTHER] + " no " + c[DevStats.MODE_NONE]);
                out.add("awake not hi " + c[DevStats.LAG]);
                out.add("sleep " + c[DevStats.SLEEPS] + " @" + DevText.clock(c[DevStats.SLEEP_TIME]));
                out.add("wake " + c[DevStats.WAKES] + " @" + DevText.clock(c[DevStats.WAKE_TIME]));
                out.add("show " + c[DevStats.SHOWS] + " @" + DevText.clock(c[DevStats.SHOW_TIME]));
                out.add("hide " + c[DevStats.HIDES] + " @" + DevText.clock(c[DevStats.HIDE_TIME]));
                break;
            case LOW_POWER:
                out.add(title + "Low-power HR");
                var m = s.match;
                out.add("v" + c[DevStats.LOW_VALUE] + " n" + c[DevStats.LOW_NULL]
                    + " @" + DevText.clock(m[m.size() - 1]));
                out.add("-2 " + matchLine(m, LowReads.MINUS_2));
                out.add("-1 " + matchLine(m, LowReads.MINUS_1));
                out.add(" 0 " + matchLine(m, LowReads.ZERO));
                out.add("+1 " + matchLine(m, LowReads.PLUS_1));
                var w = s.matchWake();
                out.add("wk " + m[w + DevStats.WAKE_N] + " d" + DevText.mean(m[w + DevStats.WAKE_SUM], m[w + DevStats.WAKE_N])
                    + " " + m[w + DevStats.WAKE_LOW] + "/" + m[w + DevStats.WAKE_HIGH]);
                for (var p = 0; p < 2; p++) {
                    var at = s.matchPairs() + p * LowReads.PAIR_SIZE;
                    if (m[at] > 0) {
                        out.add(m[at + LowReads.PAIR_VALUE] + " " + m[at + LowReads.PAIR_MINUS_2]
                            + "/" + m[at + LowReads.PAIR_MINUS_1] + "/" + m[at + LowReads.PAIR_ZERO]
                            + "/" + m[at + LowReads.PAIR_PLUS_1]);
                    }
                }
                break;
            case STARTS:
                out.add(title + "Starts, mem");
                out.add("start " + c[DevStats.STARTS] + " stop " + c[DevStats.STOPS]);
                out.add("stop " + DevText.stamp(c[DevStats.STOP_TIME]));
                var n = s.starts.size();
                for (var i = (n > 2) ? n - 2 : 0; i < n; i++) {
                    out.add("start " + DevText.stamp(s.starts[i]));
                }
                out.add("u " + c[DevStats.MEM_USED] + " mx " + c[DevStats.MEM_USED_MAX]);
                out.add("f " + c[DevStats.MEM_FREE] + " mn " + c[DevStats.MEM_FREE_MIN]);
                out.add("total " + c[DevStats.MEM_TOTAL] + " @" + DevText.clock(c[DevStats.MEM_TIME]));
                break;
            case SAVES:
                out.add(title + "Saves");
                out.add("saves " + c[DevStats.SAVES] + " fail " + c[DevStats.SAVE_FAILS]);
                out.add("took " + c[DevStats.SAVE_MS] + "ms max " + c[DevStats.SAVE_MS_MAX]);
                out.add("last " + DevText.stamp(c[DevStats.SAVE_TIME]));
                out.add("bad " + c[DevStats.SAVES_FAILED] + " skip " + c[DevStats.SAVE_SKIPS]);
                out.add("bad @" + DevText.stamp(c[DevStats.SAVE_FAIL_TIME]));
                out.add("changed " + c[DevStats.STORAGE_CHANGED] + " @" + DevText.clock(c[DevStats.STORAGE_CHANGED_TIME]));
                out.add("bg data " + c[DevStats.BACKGROUND_DATA] + " @" + DevText.clock(c[DevStats.BACKGROUND_DATA_TIME]));
                out.add("reset " + DevText.stamp(c[DevStats.RESET_TIME]));
                break;
            case SERVICE:
                out.add(title + "Service, last");
                var runs = s.service;
                var r = runs.size() - DevKeys.RUN_SIZE;
                if (r < 0) {
                    out.add("no run yet");
                    out.add("reg " + c[DevStats.REGISTER_CODE] + " @" + DevText.clock(c[DevStats.REGISTER_TIME]));
                    break;
                }
                out.add("#" + runs[r + DevKeys.RUN_SEQ] + " @" + DevText.clock(runs[r + DevKeys.RUN_TIME])
                    + " stage " + runs[r + DevKeys.RUN_STAGE]);
                out.add("late " + late(runs[r + DevKeys.RUN_LATE]) + " ev " + late(runs[r + DevKeys.RUN_EVENT_AGE]));
                out.add("cur " + DevText.code(runs[r + DevKeys.RUN_CURRENT]));
                out.add("SH " + DevText.code(runs[r + DevKeys.RUN_SENSOR]) + " n" + runs[r + DevKeys.RUN_SENSOR_N]);
                out.add("AM " + DevText.code(runs[r + DevKeys.RUN_MONITOR]) + " n" + runs[r + DevKeys.RUN_MONITOR_N]);
                out.add("u " + runs[r + DevKeys.RUN_USED] + " f " + runs[r + DevKeys.RUN_FREE]);
                out.add("st " + runs[r + DevKeys.RUN_STORE] + " pr " + runs[r + DevKeys.RUN_PROPERTIES]
                    + " " + runs[r + DevKeys.RUN_MS] + "ms");
                out.add("face key " + late(runs[r + DevKeys.RUN_FACE_AGE]) + " old");
                break;
            case RUNS:
                out.add(title + "Service runs");
                out.add("reg " + c[DevStats.REGISTER_CODE] + " @" + DevText.clock(c[DevStats.REGISTER_TIME])
                    + " n " + c[DevStats.SERVICE_SEEN]);
                out.add("seen " + late(c[DevStats.SERVICE_DELAY]) + " max " + c[DevStats.SERVICE_DELAY_MAX]);
                var all = s.service;
                var count = all.size() / DevKeys.RUN_SIZE;
                for (var j = (count > 5) ? count - 5 : 0; j < count; j++) {
                    var q = j * DevKeys.RUN_SIZE;
                    out.add(DevText.clock(all[q + DevKeys.RUN_TIME]) + " " + late(all[q + DevKeys.RUN_LATE])
                        + " " + all[q + DevKeys.RUN_SENSOR_N] + "/" + all[q + DevKeys.RUN_MONITOR_N]);
                }
                if (s.serviceError.length() > 0) {
                    out.add(DevText.head(s.serviceError, 20));
                }
                break;
            case PROBES:
                out.add(title + "Probes");
                var pr = s.probes;
                out.add("372 " + probeLine(pr, DevStats.PAGE_CODE));
                out.add("m " + DevText.signed(pr[DevStats.PAGE_WRITE_MEM]) + " " + DevText.signed(pr[DevStats.PAGE_READ_MEM]));
                out.add("5000 " + probeLine(pr, DevStats.BIG_CODE));
                out.add("m " + DevText.signed(pr[DevStats.BIG_WRITE_MEM]) + " " + DevText.signed(pr[DevStats.BIG_READ_MEM]));
                out.add("lease " + probeLine(pr, DevStats.LEASE_CODE));
                out.add("wd try " + pr[DevStats.WATCHDOG_TRYING] + " ok " + pr[DevStats.WATCHDOG_PASSED]
                    + " n" + pr[DevStats.WATCHDOG_SAMPLES]);
                out.add("wd @" + DevText.stamp(pr[DevStats.WATCHDOG_TIME]));
                break;
            case DEPTH:
                out.add(title + "Depth, walk");
                out.add("dep " + DevText.code(c[DevStats.DEPTH_CODE]) + " @" + DevText.clock(c[DevStats.DEPTH_TIME]));
                out.add("old " + DevText.minutesAgo(c[DevStats.DEPTH_TIME], c[DevStats.DEPTH_OLDEST])
                    + " new " + DevText.secondsAgo(c[DevStats.DEPTH_TIME], c[DevStats.DEPTH_NEWEST]));
                out.add("m " + DevText.signed(c[DevStats.DEPTH_MEMORY]));
                var f = Hist.FULL * Hist.SIZE;
                var h = s.history;
                var walked = s.probes[DevStats.FULL_STATE];
                if (walked == DevStats.FULL_STARTED) {
                    // Under way, or found so after a restart: the walk ended the face.
                    out.add(s.walking() ? "walk running" : "walk DID NOT END");
                    out.add("calls " + s.probes[DevStats.FULL_CALLS]);
                    out.add("@" + DevText.stamp(s.probes[DevStats.FULL_STARTED_AT]));
                    break;
                }
                out.add("walk " + ((walked == DevStats.FULL_DONE) ? "done"
                    : ((walked == DevStats.FULL_THREW) ? "threw" : "not run")) + " n" + h[f + Hist.N]);
                out.add("old " + DevText.minutesAgo(h[f + Hist.TIME], h[f + Hist.OLDEST]) + " med " + h[f + Hist.MEDIAN]);
                out.add("max " + h[f + Hist.MAX_GAP] + " inv " + h[f + Hist.INVALID]);
                out.add(s.probes[DevStats.FULL_CALLS] + " calls " + h[f + Hist.MS] + "ms");
                out.add("@" + DevText.stamp(h[f + Hist.TIME]));
                break;
            case RECORDER:
                // The face's recorder (#15): its runs, the last one's read, its writes and the
                // memory around them, retention, and the rebuilds of the plot data.
                out.add(title + "Recorder");
                var rf = s.recorder;
                out.add("run " + rf[DevRec.RUNS] + " @" + DevText.clock(rf[DevRec.LAST_RUN]) + " g" + rf[DevRec.GAVE_WAY]);
                out.add(DevRec.outcome(rf[DevRec.OUTCOME]) + " " + rf[DevRec.RUN_MS] + "ms lag " + rf[DevRec.LAG]);
                out.add("rd " + rf[DevRec.ASKED] + "/" + rf[DevRec.WALKED] + " pl " + rf[DevRec.PLACED]);
                out.add("mx " + rf[DevRec.MOST_WALKED] + " t " + rf[DevRec.ERASURE_COUNT]);
                out.add("wr " + rf[DevRec.WRITES] + " " + rf[DevRec.WRITE_MS] + "ms mx " + rf[DevRec.WRITE_MS_MAX]);
                out.add("fr " + rf[DevRec.FREE] + " mn " + rf[DevRec.FREE_MIN]);
                out.add("sk " + rf[DevRec.SKIPPED] + " er " + rf[DevRec.ERASURES] + " sw " + rf[DevRec.SWEEPS]);
                out.add("rb " + rf[DevRec.REBUILDS] + " u" + rf[DevRec.REBUILD_STEPS] + " " + rf[DevRec.REBUILD_MS] + "/"
                    + rf[DevRec.STEP_MS_MAX] + "ms");
                break;
            case STORE:
                // What the store holds, read when the page was shown, and the service's recorder.
                out.add(title + "Store");
                var st = s.stored;
                out.add("pg " + st[DevRec.PAGES] + " " + (st[DevRec.PAGES] * Page.SIZE) + "B bad " + st[DevRec.OTHER]);
                out.add("min " + st[DevRec.MINUTES] + " " + DevRec.flag(st[DevRec.OLDEST]) + "-"
                    + DevRec.flag(st[DevRec.NEWEST]) + "m");
                out.add("k " + DevRec.floor(st[DevRec.KEEP]) + " c " + DevRec.floor(st[DevRec.COPY]));
                out.add("o " + DevRec.floor(st[DevRec.OFF_SINCE]) + " q" + DevRec.flag(st[DevRec.CLEARED]) + " w"
                    + DevRec.flag(st[DevRec.WATCH]) + " d" + DevRec.flag(st[DevRec.DENSE]) + " v"
                    + DevRec.flag(st[DevRec.VERSION]));
                var sr = s.serviceRecorder;
                out.add("bg " + DevText.clock(sr[DevRecService.TIME]) + " " + DevRec.outcome(sr[DevRecService.OUTCOME])
                    + " " + sr[DevRecService.MS]);
                out.add("bg rd " + sr[DevRecService.ASKED] + "/" + sr[DevRecService.WALKED] + " pl " + sr[DevRecService.PLACED]);
                out.add("bg wr " + sr[DevRecService.WRITTEN] + " er " + sr[DevRecService.ERASED] + " sk "
                    + sr[DevRecService.SKIPPED]);
                out.add("bg fr " + sr[DevRecService.FREE_MIN] + " " + sr[DevRecService.WRITE_MS] + "ms");
                break;
            case SUMMARIES:
                out.add(title + "Summaries");
                for (var k = 0; k < s.lines.size() && k < MAX_LINES; k++) {
                    out.add(DevText.head(s.lines[k], 19));
                }
                if (s.lines.size() == 0) {
                    out.add("none yet");
                }
                break;
        }
        return out;
    }

    // Two lines a call: how it last ended and when, then how often it gave a value (v),
    // worked and gave none (n), and failed (f).
    function callLines(out as Array<String>, s as DevStats, name as String, call as Number) as Void {
        var at = call * DevStats.CALL_SIZE;
        out.add(name + " " + DevText.code(s.calls[at + DevStats.CALL_CODE])
            + " @" + DevText.clock(s.calls[at + DevStats.CALL_TIME]));
        out.add("v" + s.calls[at + DevStats.CALL_VALUE] + " n" + s.calls[at + DevStats.CALL_NO_VALUE]
            + " f" + s.calls[at + DevStats.CALL_FAILED]);
    }

    function historyLines(out as Array<String>, h as Array<Number>, slot as Number, extra as String) as Void {
        var at = slot * Hist.SIZE;
        var now = h[at + Hist.TIME];
        var before = h[at + Hist.MEM_BEFORE];
        out.add(DevText.code(h[at + Hist.CODE]) + extra);
        out.add("n" + h[at + Hist.N] + " nw" + h[at + Hist.NO_WHEN] + " inv" + h[at + Hist.INVALID]);
        out.add("old " + DevText.minutesAgo(now, h[at + Hist.OLDEST]) + " new " + DevText.secondsAgo(now, h[at + Hist.NEWEST]));
        out.add("med " + h[at + Hist.MEDIAN] + " max " + h[at + Hist.MAX_GAP]);
        out.add("min " + h[at + Hist.MIN_GAP] + " g" + h[at + Hist.GAPS] + " s" + h[at + Hist.SHORT]);
        out.add(h[at + Hist.LOW] + "-" + h[at + Hist.HIGH]
            + " it " + DevText.figure(h[at + Hist.IT_MIN]) + "-" + DevText.figure(h[at + Hist.IT_MAX]));
        out.add("m " + DevText.signed(h[at + Hist.MEM_ITERATOR] - before)
            + " " + DevText.signed(h[at + Hist.MEM_PEAK] - before)
            + " " + DevText.signed(h[at + Hist.MEM_AFTER] - before));
        out.add(h[at + Hist.MS] + "ms @" + DevText.clock(now));
    }

    function matchLine(m as Array<Number>, at as Number) as String {
        return m[at] + " d" + DevText.mean(m[at + 1], m[at]) + " =" + m[at + 2];
    }

    function probeLine(probes as Array<Number>, at as Number) as String {
        return DevText.probe(probes[at]) + " w" + probes[at + 1] + " r" + probes[at + 2];
    }

    function late(seconds as Number) as String {
        return (seconds == DevCalls.NONE) ? "-" : DevText.signed(seconds);
    }

    // ---- Where the lines go ----

    // The distance between lines: the font's height, or less when count lines would not
    // fit in four fifths of the screen's height.
    function pitch(fontHeight as Number, count as Number, height as Number) as Number {
        var room = height * 4 / 5;
        return (count * fontHeight > room) ? room / count : fontHeight;
    }

    // The top of line i of count, the block centred on the screen.
    function top(i as Number, count as Number, linePitch as Number, height as Number) as Number {
        return (height - count * linePitch) / 2 + i * linePitch;
    }

    // The width a line has from y to y + lineHeight: the screen's, or on a round screen the
    // shorter of the chords at its two edges, less a margin.
    function room(y as Number, lineHeight as Number, width as Number, height as Number, round as Boolean) as Number {
        if (!round) {
            return width - 8;
        }
        var radius = width / 2;
        var a = y - height / 2;
        var b = y + lineHeight - height / 2;
        if (a < 0) {
            a = -a;
        }
        if (b < 0) {
            b = -b;
        }
        var d = (a > b) ? a : b;
        if (d >= radius) {
            return 0;
        }
        return (2 * Math.sqrt(radius * radius - d * d)).toNumber() - 8;
    }

    function draw(dc as Graphics.Dc, text as Array<String>) as Void {
        var width = dc.getWidth();
        var height = dc.getHeight();
        var count = text.size();
        var linePitch = pitch(dc.getFontHeight(FONT), count, height);
        for (var i = 0; i < count; i++) {
            dc.setColor((i == 0) ? Graphics.COLOR_YELLOW : Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.drawText(width / 2, top(i, count, linePitch, height), FONT, text[i], Graphics.TEXT_JUSTIFY_CENTER);
        }
    }

}
