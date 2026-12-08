using Toybox.Application.Properties;
using Toybox.Application.Storage;
using Toybox.Graphics;
using Toybox.System;
using Toybox.Test;
using Toybox.Time;
using Toybox.WatchUi;

import Toybox.Lang;


// The collectors against the simulator's system, the menu, the page and the service. What
// the calls return here says nothing about the watch; that they cannot take the face down,
// whatever comes back, is what is tested.
(:test)
class DevStatsTest {

    // A set of collectors with every figure as large as a day of wear makes it, and every
    // text at its longest, for the page's widest lines.
    static function full() as DevStats {
        var s = new DevStats();
        var now = Time.now().value();
        for (var i = 0; i < s.counters.size(); i++) {
            s.counters[i] = 1234;
        }
        var busy = [DevStats.UPDATES, DevStats.UPDATES_ASLEEP, DevStats.MODE_HIGH, DevStats.MODE_LOW] as Array<Number>;
        for (var i = 0; i < busy.size(); i++) {
            s.counters[busy[i]] = 123456;
        }
        var memory = [DevStats.MEM_USED, DevStats.MEM_FREE, DevStats.MEM_TOTAL, DevStats.MEM_USED_MAX,
            DevStats.MEM_FREE_MIN] as Array<Number>;
        for (var i = 0; i < memory.size(); i++) {
            s.counters[memory[i]] = 131072;
        }
        var times = [DevStats.RESET_TIME, DevStats.STOP_TIME, DevStats.SHOW_TIME, DevStats.HIDE_TIME,
            DevStats.SLEEP_TIME, DevStats.WAKE_TIME, DevStats.SAVE_TIME, DevStats.SAVE_FAIL_TIME, DevStats.MEM_TIME,
            DevStats.STORAGE_CHANGED_TIME, DevStats.BACKGROUND_DATA_TIME, DevStats.REGISTER_TIME,
            DevStats.FAULT_TIME] as Array<Number>;
        for (var i = 0; i < times.size(); i++) {
            s.counters[times[i]] = now;
        }
        s.counters[DevStats.MODE_OFF] = 28800;
        s.counters[DevStats.MODE_OTHER] = 0;
        s.counters[DevStats.MODE_NONE] = 0;
        s.counters[DevStats.DEPTH_CODE] = DevCalls.OK_NO_VALUE;
        s.counters[DevStats.DEPTH_OLDEST] = now - 2880 * 60;
        s.counters[DevStats.DEPTH_NEWEST] = now - 3599;
        s.counters[DevStats.DEPTH_MEMORY] = 12345;
        s.counters[DevStats.DEPTH_TIME] = now;
        s.counters[DevStats.REGISTER_CODE] = 5;
        for (var hour = 0; hour < 24; hour++) {
            s.minutes.all[hour] = 60;
            s.minutes.asleep[hour] = 60;
        }
        for (var slot = 0; slot < Hist.SLOTS; slot++) {
            var at = slot * Hist.SIZE;
            var n = 360;
            s.history[at + Hist.TIME] = now;
            s.history[at + Hist.CODE] = DevCalls.OK_NO_VALUE;
            s.history[at + Hist.N] = n;
            s.history[at + Hist.NO_WHEN] = n;
            s.history[at + Hist.INVALID] = n;
            s.history[at + Hist.OLDEST] = now - 2880 * 60;
            s.history[at + Hist.NEWEST] = now - 3599;
            s.history[at + Hist.MEDIAN] = 300;
            s.history[at + Hist.MAX_GAP] = 86400;
            s.history[at + Hist.MAX_GAP_AT] = now;
            s.history[at + Hist.MIN_GAP] = 300;
            s.history[at + Hist.GAPS] = 360;
            s.history[at + Hist.SHORT] = 360;
            s.history[at + Hist.LOW] = 100;
            s.history[at + Hist.HIGH] = 255;
            s.history[at + Hist.SUM] = 99999;
            s.history[at + Hist.MS] = 1234;
        }
        for (var i = 0; i < LowReads.TOTALS; i++) {
            s.match[i] = 1440;
        }
        for (var g = 0; g < 4; g++) {
            s.match[g * 3 + 1] = 1440 * 12;
        }
        for (var i = s.matchPairs(); i < s.matchWake(); i++) {
            s.match[i] = 199;
        }
        s.match[s.matchWake() + DevStats.WAKE_N] = 144;
        s.match[s.matchWake() + DevStats.WAKE_SUM] = 144 * 12;
        s.match[s.matchWake() + DevStats.WAKE_LOW] = 199;
        s.match[s.matchWake() + DevStats.WAKE_HIGH] = 199;
        s.match[s.matchWake() + DevStats.WAKE_SECONDS] = 10;
        s.match[s.match.size() - 1] = now;
        s.starts = [now, now, now, now] as Array<Number>;
        s.probes[DevStats.WATCHDOG_TRYING] = 64;
        s.probes[DevStats.WATCHDOG_PASSED] = 32;
        s.probes[DevStats.WATCHDOG_SAMPLES] = 360;
        s.probes[DevStats.WATCHDOG_TIME] = now;
        s.error = "set xc: Out Of Memory Error, and then some more text";
        // Screens 1 and 16 (#79): a week without a reset, the widest each figure gets: a week's counts
        // (always-on's six digits, each bucket stopped at 65,535); the median in the bucket below the
        // last (191), the 95th percentile and the longest in the last, four digits each; the sums in
        // thousands of seconds. (A median of 192 ms or more, four digits too, would mean the face takes
        // four times its measured 47 ms at most updates; its line would need one character more than a
        // Venu Sq 2 has.)
        var week = [40000, 40000, 38000, 2016, 2016, 170000, 210000, 2016] as Array<Number>;
        for (var h = 0; h < DevPerf.HISTS; h++) {
            var at = h * DevPerf.SIZE;
            var top = week[h] * 2 / 5;
            DevPerf.set(s.perf, at + 2 * (DevPerf.BUCKETS - 2), 2, (week[h] - top > 65535) ? 65535 : week[h] - top);
            DevPerf.set(s.perf, at + 2 * (DevPerf.BUCKETS - 1), 2, (top > 65535) ? 65535 : top);
            DevPerf.set(s.perf, at + DevPerf.MAX, 2, 1999);
            DevPerf.set(s.perf, at + DevPerf.SUM, 4, 9999000);
        }
        return s;
    }

    // What a screen reads for itself (DevScreen), at its widest: eight runs of the service, the
    // recorder's screens (#15) with a week of minutes and the most memory, the longest error.
    static function fullScreen(page as Number, s as DevStats) as DevScreen {
        var screen = new DevScreen(page, s);
        var now = Time.now().value();
        if (page == DevPages.SERVICE || page == DevPages.RUNS) {
            var runs = [] as Array<Number>;
            for (var run = 0; run < DevKeys.RUNS_KEPT; run++) {
                runs.addAll([run + 100, now, 9, -7199, 7200, DevCalls.OK_NO_VALUE, DevCalls.OK_NO_VALUE, 360,
                    DevCalls.OK_NO_VALUE, 360, 65536, 65536, 65536, 1, 86400, 3, 1234] as Array<Number>);
            }
            screen.numbers = runs;
            screen.text = "S: Permission Required, and then some more";
        } else if (page == DevPages.SHAPE) {
            screen.words = ["23:59 n3599s+", "120v199 -99~140 1v99", "120v199 -99~140 1v99", "120v199 -99~140 1v99"]
                as Array<String>;
            screen.numbers = [now, 360, 359, 359, now, 360, 359, 359, now, 360, 359, 359] as Array<Number>;
            screen.more = [now, Recorder.NO_HISTORY, 360, 360, 360, 99, 99, 99, 65536, 999, 999, 360, 360, 999]
                as Array<Number>;
        } else if (page == DevPages.RECORDER) {
            screen.numbers = [9999, 99, now, 999, Recorder.NO_HISTORY, 360, 360, 360, 360, 360, 9999, 9999, 99, 999,
                131072, 131072, 99, 99, 34, 9999, 999, 999, 99, 360] as Array<Number>;
        } else if (page == DevPages.STORE) {
            screen.numbers = [29, 29, 10080, 10080, 360, -10080, 10080, 10080, 2, 2, 1, 1, now] as Array<Number>;
            screen.more = [now, Recorder.NO_HISTORY, 360, 360, 360, 99, 99, 99, 65536, 999, 999, 360, -1, 9999]
                as Array<Number>;
        }
        return screen;
    }

    // Every screen, empty and with a day's largest figures, has a title, at most eight lines,
    // and no line wider than the screen is where it is drawn. Run per screen family:
    // make test DEVICE=epix2pro47mm, fenix7, venusq2, venu3.
    (:test)
    static function everyScreenFitsTheWatch(logger as Test.Logger) as Boolean {
        var settings = System.getDeviceSettings();
        var width = settings.screenWidth;
        var height = settings.screenHeight;
        var round = settings.screenShape == System.SCREEN_SHAPE_ROUND;
        var dc = (Graphics.createBufferedBitmap({ :width => 8, :height => 8 }).get() as Graphics.BufferedBitmap).getDc();
        var fontHeight = dc.getFontHeight(DevPages.FONT);
        var sets = [new DevStats(), full()] as Array<DevStats>;
        for (var which = 0; which < sets.size(); which++) {
            for (var page = 0; page < DevPages.COUNT; page++) {
                // Empty: what the screen reads from the simulator's storage; full: the widest.
                var screen = (which == 0) ? new DevScreen(page, sets[which]) : fullScreen(page, sets[which]);
                var text = DevPages.lines(page, sets[which], screen);
                var count = text.size();
                if (count < 2 || count > DevPages.MAX_LINES + 1) {
                    Test.assertMessage(false, "screen " + page + " has " + count + " lines");
                }
                var pitch = DevPages.pitch(fontHeight, count, height);
                for (var i = 0; i < count; i++) {
                    var y = DevPages.top(i, count, pitch, height);
                    var room = DevPages.room(y, fontHeight, width, height, round);
                    var needed = dc.getTextWidthInPixels(text[i], DevPages.FONT);
                    if (y < 0 || y + fontHeight > height || needed > room) {
                        Test.assertMessage(false, "screen " + page + " line " + i + " '" + text[i] + "' needs "
                            + needed + " px at y " + y + ", has " + room);
                    }
                }
            }
        }
        logger.debug(width + "x" + height + (round ? " round" : " rectangle") + ", font height " + fontHeight);
        return true;
    }

    // The screens as tools/dev-screens.py writes them say what the page said in code before #78:
    // the figures in their formats, a line left out when its figure is missing (no start, fewer
    // runs than five, no summary) and the guarded lines (no run yet, no error, none yet, a pair
    // shown only once there is one).
    (:test)
    static function theScreensSayWhatTheyShould(logger as Test.Logger) as Boolean {
        var s = new DevStats();
        var c = s.counters;
        c[DevStats.UPDATES] = 12345;
        c[DevStats.UPDATES_ASLEEP] = 678;
        var modes = [DevStats.MODE_HIGH, DevStats.MODE_LOW, DevStats.MODE_OFF, DevStats.MODE_OTHER, DevStats.MODE_NONE,
            DevStats.LAG, DevStats.SLEEPS, DevStats.WAKES, DevStats.SHOWS, DevStats.HIDES] as Array<Number>;
        for (var i = 0; i < modes.size(); i++) {
            c[modes[i]] = i + 1;
        }
        expect(DevPages.DISPLAY, s, ["5/16 Display", "upd 12345 a 678", "hi 1 lo 2", "off 3 oth 4 no 5", "awake not hi 6",
            "sleep 7 @--:--", "wake 8 @--:--", "show 9 @--:--", "hide 10 @--:--"] as Array<String>);
        expect(DevPages.SENSOR, s, ["2/16 History SH", "not run", "n0 nw0 inv0", "old - new -", "med 0 max 0", "min 0 g0 s0",
            "0-0", "0ms @--:--"] as Array<String>);
        s.history[Hist.MONITOR * Hist.SIZE + Hist.TIME] = 100000;
        s.history[Hist.MONITOR * Hist.SIZE + Hist.OLDEST] = 100000 - 359 * 60;
        s.history[Hist.MONITOR * Hist.SIZE + Hist.NEWEST] = 100000 - 52;
        Test.assertEqualMessage(lines(DevPages.MONITOR, s)[3], "old 359m new 52s", "the ages from the summary's time");
        expect(DevPages.LOW_POWER, s, ["6/16 Low-power HR", "v0 n0 @--:--", "-2 0 d- =0", "-1 0 d- =0", " 0 0 d- =0",
            "+1 0 d- =0", "wk 0 d- 0/0"] as Array<String>);
        s.match[LowReads.ZERO] = 4;
        s.match[LowReads.ZERO + 1] = 19;
        s.match[LowReads.TOTALS] = 1;
        s.match[LowReads.TOTALS + LowReads.PAIR_VALUE] = 61;
        s.match[LowReads.TOTALS + LowReads.PAIR_ZERO] = 62;
        var low = lines(DevPages.LOW_POWER, s);
        Test.assertEqualMessage(low[4], " 0 4 d4.7 =0", "a mean to one decimal");
        Test.assertEqualMessage(low.size(), 8, "and the pair there is, not the one there is not");
        Test.assertEqualMessage(low[7], "61 0/0/62/0", "the pair's values");
        var starts = lines(DevPages.STARTS, s);
        Test.assertEqualMessage(starts.size(), 7, "no start, no start's line");
        Test.assertMessage(starts[6].find("pg f ") == 0, "the free memory now, last: " + starts[6]);
        var none = new DevScreen(DevPages.SERVICE, s);
        none.numbers = [] as Array<Number>;
        same(DevPages.lines(DevPages.SERVICE, s, none), ["9/16 Service, last", "no run yet", "reg 0 @--:--"] as Array<String>);
        expect(DevPages.DEPTH, s, ["12/16 Depth, waits", "dep not run @--:--", "old - new -", "m +0", "wait h0 v0",
            "wait stale 0"]
            as Array<String>);
        expect(DevPages.PROBES, s, ["11/16 Watchdog", "wd try 0 ok 0 n0", "wd @never", "faults 0 @--:--", "no error"]
            as Array<String>);
        // The faults and the last error, on screen 1 until #95: the error in its first 20 characters.
        s.error = "set xc: Out Of Memory Error";
        Test.assertEqualMessage(lines(DevPages.PROBES, s)[4], "set xc: Out Of Memor", "an error in its first 20 characters");
        Test.assertEqualMessage(lines(DevPages.PROBES, s).size(), 5, "and no 'no error'");
        s.error = "";

        // Two runs of the service: their two lines of the last five, and the last one's screen.
        var screen = new DevScreen(DevPages.RUNS, s);
        screen.numbers = DevStats.zeros(2 * DevKeys.RUN_SIZE);
        screen.numbers[DevKeys.RUN_LATE] = DevCalls.NONE;
        screen.numbers[DevKeys.RUN_SIZE + DevKeys.RUN_LATE] = -12;
        screen.numbers[DevKeys.RUN_SIZE + DevKeys.RUN_SENSOR_N] = 360;
        screen.numbers[DevKeys.RUN_SIZE + DevKeys.RUN_MONITOR_N] = 359;
        screen.text = "";
        same(DevPages.lines(DevPages.RUNS, s, screen), ["10/16 Service runs", "reg 0 @--:-- n 0", "seen +0 max 0",
            "--:-- - 0/0", "--:-- -12 360/359"] as Array<String>);
        screen.text = "prop set: Background";
        Test.assertEqualMessage(DevPages.lines(DevPages.RUNS, s, screen)[5], "prop set: Background", "the service's error");
        screen = new DevScreen(DevPages.SERVICE, s);
        screen.numbers = DevStats.zeros(DevKeys.RUN_SIZE);
        screen.numbers[DevKeys.RUN_SEQ] = 18;
        screen.numbers[DevKeys.RUN_STAGE] = 9;
        screen.numbers[DevKeys.RUN_SENSOR] = DevCalls.OK_VALUE;
        screen.numbers[DevKeys.RUN_SENSOR_N] = 360;
        screen.numbers[DevKeys.RUN_FACE_AGE] = 132;
        screen.numbers[DevKeys.RUN_MS] = 310;
        same(DevPages.lines(DevPages.SERVICE, s, screen), ["9/16 Service, last", "#18 @--:-- stage 9", "late +0 ev +0",
            "cur not run", "SH ok val n360", "AM not run n0", "u 0 f 0", "st 0 pr 0 310ms", "face key +132 old"]
            as Array<String>);

        // The recorder's two screens.
        screen = new DevScreen(DevPages.STORE, s);
        screen.numbers = [2, 0, 350, 359, 1, DevRec.NONE, 5, DevRec.NONE, -1, 2, 0, 1, 0] as Array<Number>;
        screen.more = [0, Recorder.RAN, 122, 122, 120, 1, 0, 0, 40000, 18, 300] as Array<Number>;
        same(DevPages.lines(DevPages.STORE, s, screen), ["15/16 Store", "pg 2 " + (2 * Page.SIZE) + "B bad 0",
            "min 350 359-1m", "k - c 5m", "o - q- w2 d0 v1", "bg --:-- ran 300", "bg rd 122/122 pl 120",
            "bg wr 1 er 0 sk 0", "bg fr 40000 18ms"] as Array<String>);

        // Screen 13 (#107): nothing yet; then a shape, two runs that filled and the service's last run.
        screen = new DevScreen(DevPages.SHAPE, s);
        screen.words = [] as Array<String>;
        screen.numbers = [] as Array<Number>;
        screen.more = DevStats.zeros(DevRecService.SIZE);
        same(DevPages.lines(DevPages.SHAPE, s, screen), ["13/16 Shape, fills", "no shape yet"] as Array<String>);
        screen.words = ["12:00 n30s-", "128v90 ~140", "40v163 -3 31v137", "128v90 -1"] as Array<String>;
        screen.numbers = [0, 12, 75, 36, 0, 1, -1, -1] as Array<Number>;
        screen.more[DevRecService.TIME] = 1;
        screen.more[DevRecService.FILLED] = 3;
        screen.more[DevRecService.CURSOR] = -1;
        screen.more[DevRecService.ERASURE_COUNT] = 5;
        same(DevPages.lines(DevPages.SHAPE, s, screen), ["13/16 Shape, fills", "12:00 n30s-", "128v90 ~140",
            "40v163 -3 31v137", "128v90 -1", "F --:-- f1 ---m", "F --:-- f12 75-36m", "B " + DevText.clock(1) + " f3 c-1 t5"]
            as Array<String>);

        // Screens 1 and 16 (#79): nothing timed yet; then a few updates of each kind.
        s.perf = new [DevPerf.LENGTH]b;
        expect(DevPages.AWAKE_TIMES, s, ["1/16 Awake ms", "n 0 c0 r0", "up 0/0/0 0", "ln 0/0/0 0", "cp 0/0/0 0",
            "rd 0/0/0 0", "st 0/0/0 0"] as Array<String>);
        Test.assertEqualMessage(lines(DevPages.LOW_TIMES, s)[0], "16/16 Always-on ms", "the last screen");
        for (var i = 0; i < 19; i++) {
            s.timed(Scene.WOKEN, 40 + i, 10, 3, false, -1, 1);
        }
        s.timed(Scene.WOKEN, 400, 11, 130, true, 6, 250);
        s.timed(Scene.LOW_POWER, 9, -1, -1, false, -1, 2);
        // The display off: the recorder's time alone.
        s.timed(Scene.OFF, 3, -1, -1, false, -1, 2);
        DevPerf.add(s.perf, DevPerf.RUNS, 78);
        s.counters[DevStats.RESET_TIME] = Time.now().value() - 90 * 60;
        expect(DevPages.AWAKE_TIMES, s, ["1/16 Awake ms", "n 20 c19 r1", "up 63/63/400 1", "ln 11/11/11 0",
            "cp 3/3/3 0", "rd 124/124/124 0", "st 6/6/6 0"] as Array<String>);
        expect(DevPages.LOW_TIMES, s, ["16/16 Always-on ms", "n 1 in 90m", "up 9/9/9 0", "rc 1/2/250 0", "runs 1",
            "rn 78/78/78 0"] as Array<String>);
        return true;
    }

    // Screen 1 (check A until #95) is the awake update times and 16 those not awake since #79, 13 is the
    // history's shape since #107 (the summaries until #95): every screen keeps its number, out of 16
    // since #79, in order, as the procedure names them.
    (:test)
    static function theScreensKeepTheirNumbers(logger as Test.Logger) as Boolean {
        var s = new DevStats();
        var want = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16] as Array<Number>;
        Test.assertEqualMessage(DevPages.COUNT, want.size(), "sixteen screens");
        for (var page = 0; page < DevPages.COUNT; page++) {
            var title = lines(page, s)[0];
            Test.assertMessage(title.find(want[page] + "/16 ") == 0, "screen " + page + " is numbered " + want[page]
                + ": " + title);
        }
        return true;
    }

    static function lines(page as Number, s as DevStats) as Array<String> {
        return DevPages.lines(page, s, new DevScreen(page, s));
    }

    static function expect(page as Number, s as DevStats, want as Array<String>) as Void {
        same(lines(page, s), want);
    }

    static function same(got as Array<String>, want as Array<String>) as Void {
        if (got.size() != want.size()) {
            Test.assertMessage(false, got[0] + ": " + got.size() + " lines, not " + want.size() + ": " + got.toString());
            return;
        }
        for (var i = 0; i < want.size(); i++) {
            if (!got[i].equals(want[i])) {
                Test.assertMessage(false, got[0] + " line " + i + ": '" + got[i] + "', not '" + want[i] + "'");
            }
        }
    }

    (:test)
    static function linesAreLaidOutInsideTheScreen(logger as Test.Logger) as Boolean {
        Test.assertEqualMessage(DevPages.pitch(20, 9, 416), 20, "nine lines of 20 px fit in four fifths of 416");
        Test.assertEqualMessage(DevPages.pitch(40, 9, 416), 36, "nine lines of 40 px are drawn 36 px apart");
        Test.assertEqualMessage(DevPages.top(0, 9, 20, 416), 118, "the block is centred");
        Test.assertEqualMessage(DevPages.room(100, 20, 320, 360, false), 312, "a rectangle has its width, less the margin");
        Test.assertEqualMessage(DevPages.room(198, 20, 416, 416, true), 407, "the middle of a round screen has nearly its diameter");
        Test.assertEqualMessage(DevPages.room(0, 20, 416, 416, true), 0, "its very top has nothing");
        Test.assertMessage(DevPages.room(58, 20, 416, 416, true) < DevPages.room(78, 20, 416, 416, true),
            "the chord grows towards the middle");
        Test.assertEqualMessage(DevPages.room(58, 20, 416, 416, true), DevPages.room(338, 20, 416, 416, true),
            "and is the same above and below it");
        return true;
    }

    // The face's callbacks, as the watch makes them, with and without a display mode: none
    // throws, whatever the simulator's history and current value are, and the counters move.
    (:test)
    static function theCollectorsRunWhateverTheSystemReturns(logger as Test.Logger) as Boolean {
        var s = new DevStats();
        s.onShow();
        s.onUpdate(false, null, false);
        Test.assertEqualMessage(s.counters[DevStats.UPDATES], 1, "an update counted");
        Test.assertEqualMessage(s.counters[DevStats.MODE_NONE], 1, "a product without getDisplayMode");
        Test.assertEqualMessage(s.counters[DevStats.FAULTS], 0, "no fault: " + s.error);
        if (System has :getDisplayMode) {
            s.onUpdate(false, System.DISPLAY_MODE_HIGH_POWER, false);
            s.onUpdate(false, System.DISPLAY_MODE_LOW_POWER, false);
            s.onEnterSleep();
            s.onUpdate(true, System.DISPLAY_MODE_LOW_POWER, false);
            s.onUpdate(true, System.DISPLAY_MODE_OFF, false);
            s.onExitSleep();
            Test.assertEqualMessage(s.counters[DevStats.MODE_HIGH], 1, "high power");
            Test.assertEqualMessage(s.counters[DevStats.MODE_LOW], 2, "low power");
            Test.assertEqualMessage(s.counters[DevStats.MODE_OFF], 1, "off");
            Test.assertEqualMessage(s.counters[DevStats.LAG], 1, "low power before onEnterSleep, once");
            Test.assertEqualMessage(s.counters[DevStats.UPDATES_ASLEEP], 2, "two updates between the sleep callbacks");
        }
        // The first update ran the SensorHistory summary, the second ActivityMonitor's, and
        // the next reads the depth.
        for (var i = 0; i < 4 && s.pending(); i++) {
            s.pump();
        }
        Test.assertMessage(!s.pending(), "the summaries were taken, one call each");
        Test.assertMessage(s.counters[DevStats.DEPTH_CODE] != DevCalls.NOT_RUN, "the depth was read");
        Test.assertMessage(!s.loaded(), "this set never loaded");
        Test.assertEqualMessage(s.counters[DevStats.SAVES], 0, "so it stored nothing, at the sleep or after the summaries");
        Test.assertMessage(s.history[Hist.SENSOR * Hist.SIZE + Hist.CODE] != DevCalls.NOT_RUN, "SensorHistory was tried");
        Test.assertMessage(s.history[Hist.MONITOR * Hist.SIZE + Hist.CODE] != DevCalls.NOT_RUN, "ActivityMonitor was tried");
        Test.assertMessage(s.history[Hist.SENSOR * Hist.SIZE + Hist.N] <= s.MAX_WALK, "no more than 360 samples walked");
        Test.assertMessage(s.history[Hist.MONITOR * Hist.SIZE + Hist.N] <= s.MAX_WALK, "nor by the other call");
        Test.assertEqualMessage(s.counters[DevStats.FAULTS], 0, "no fault: " + s.error);
        return true;
    }

    // Check E through the collectors, with a history fed by hand: low-power reads wait,
    // are paired at the next SensorHistory summary, and the one the history has not
    // reached goes on waiting.
    (:test)
    static function lowPowerReadsArePairedAtTheNextSummary(logger as Test.Logger) as Boolean {
        var s = new DevStats();
        var first = 200000;
        for (var i = 0; i < 6; i++) {
            s.lowRead((first + i) * 60 + 2, 80 + i);
        }
        s.lowRead((first + 6) * 60, -DevCalls.OK_NO_VALUE);
        Test.assertEqualMessage(s.counters[DevStats.LOW_VALUE], 6, "six reads gave a value");
        Test.assertEqualMessage(s.counters[DevStats.LOW_NULL], 1, "one gave none");
        Test.assertEqualMessage(s.waiting(), 6, "the six wait");

        // The history: a sample at second 55 of every minute, up to minute first + 4.
        var walk = s.sensorWalk();
        for (var m = first - 10; m <= first + 4; m++) {
            walk.add(m * 60 + 55, 80 + (m - first) + 1);
        }
        var now = (first + 5) * 60;
        Test.assertEqualMessage(s.pairReads(walk, now), 4, "the reads whose next sample is there are paired");
        Test.assertEqualMessage(s.waiting(), 2, "the last two wait");
        Test.assertEqualMessage(s.match[LowReads.ZERO], 4, "four pairs with the nearest sample");
        Test.assertEqualMessage(s.match[LowReads.ZERO + 1], 0, "each read equals the sample 7 s before it");
        Test.assertEqualMessage(s.match[LowReads.OFFSET_SUM], 4 * 7, "7 s each");
        Test.assertEqualMessage(s.match[LowReads.MINUS_1 + 1], 4, "and is one beat from the sample before");
        Test.assertEqualMessage(s.match[s.matchPairs() + LowReads.PAIR_VALUE], 83, "the last pair is the newest read scored");
        Test.assertEqualMessage(s.match[s.match.size() - 1], now, "with the time of the pairing");
        Test.assertEqualMessage(s.pairReads(s.sensorWalk(), now), 0, "an empty history pairs nothing");
        Test.assertEqualMessage(s.waiting(), 2, "and the reads go on waiting");
        return true;
    }

    // #78: an update the face waits through under the settings is counted (screens 4 and 5), but
    // walks no history; the summary asked for runs at the next update the face makes. What decided
    // each wait is counted by reason (screen 12).
    (:test)
    static function anUpdateUnderTheSettingsIsCountedButWalksNothing(logger as Test.Logger) as Boolean {
        var s = new DevStats();
        s.requestSummary();
        s.onCoveredUpdate(false, null);
        s.onCoveredUpdate(false, null);
        Test.assertEqualMessage(s.counters[DevStats.UPDATES], 2, "both updates counted");
        Test.assertMessage(s.pending(), "the summary still waits");
        Test.assertEqualMessage(s.history[Hist.SENSOR * Hist.SIZE + Hist.CODE], DevCalls.NOT_RUN, "no history walked");
        s.onUpdate(false, null, false);
        Test.assertMessage(s.history[Hist.SENSOR * Hist.SIZE + Hist.CODE] != DevCalls.NOT_RUN, "the face's next update walks it");
        s.waited(Face.WAIT_HIDDEN);
        s.waited(Face.WAIT_VIEW);
        s.waited(Face.WAIT_VIEW);
        s.waited(Face.WAIT_STALE);
        Test.assertEqualMessage(s.counters[DevStats.WAIT_HIDDEN], 1, "hidden");
        Test.assertEqualMessage(s.counters[DevStats.WAIT_VIEW], 2, "a view on top");
        Test.assertEqualMessage(s.counters[DevStats.WAIT_STALE], 1, "a view taken as stale");
        return true;
    }

    // The watch may start the app for the settings view alone: no getInitialView(), so no
    // start(). The page's collectors then come from Dev.get(), which loads them, and
    // leaving the page stores them again. A set that never loaded stores nothing.
    (:test)
    static function aSetMadeForTheSettingsViewKeepsTheStoredCounters(logger as Test.Logger) as Boolean {
        var day = new DevStats();
        day.reset();
        day.onUpdate(false, null, false);
        day.onUpdate(false, null, false);
        day.onUpdate(false, null, false);
        day.onEnterSleep();
        var updates = day.counters[DevStats.UPDATES];
        Test.assertEqualMessage(updates, 3, "three updates counted and stored");

        var running = Dev.stats;
        Dev.stats = null;
        var page = Dev.get();
        Test.assertMessage(page.loaded(), "Dev.get() loads the set it makes");
        Test.assertEqualMessage(page.counters[DevStats.UPDATES], updates, "so the page shows the stored counters");
        Test.assertEqualMessage(page.counters[DevStats.STARTS], 0, "though this run of the app never started a face");
        page.save(page.counters[DevStats.SAVE_TIME] + 1);
        var after = new DevStats();
        after.load();
        Test.assertEqualMessage(after.counters[DevStats.UPDATES], updates, "and leaving the page stores them, not zeros");

        var blank = new DevStats();
        blank.onUpdate(false, null, false);
        blank.onHide();
        blank.onEnterSleep();
        blank.onStop();
        after = new DevStats();
        after.load();
        Test.assertEqualMessage(after.counters[DevStats.UPDATES], updates, "a set that never loaded stores nothing");
        Test.assertEqualMessage(after.counters[DevStats.SLEEPS], 1, "over what is there");
        Dev.stats = running;
        clearKeys();
        return true;
    }

    // A write that fails leaves its data to be stored by the next save, with the text of
    // the failure; and a store that takes nothing costs a save three failing writes, not one
    // per key.
    (:test)
    static function aFailedWriteIsTriedAgain(logger as Test.Logger) as Boolean {
        var s = new RefusingStats();
        s.reset();
        for (var i = 0; i < 6 && s.pending(); i++) {
            s.pump();
        }
        s.onEnterSleep();
        Test.assertEqualMessage(s.counters[DevStats.SAVE_FAILS], 0, "nothing fails yet: " + s.error);

        var minute = s.counters[DevStats.RESET_TIME] / 60 * 60;
        s.lowRead(minute + 60, 72);
        Test.assertEqualMessage(s.waiting(), 1, "a low-power read to store");
        s.refused = [DevKeys.READS] as Array<String>;
        s.onEnterSleep();
        Test.assertEqualMessage(s.counters[DevStats.SAVE_FAILS], 1, "the write of the reads failed");
        Test.assertEqualMessage(s.counters[DevStats.SAVES_FAILED], 1, "in one save");
        Test.assertEqualMessage(s.counters[DevStats.SAVE_SKIPS], 0, "which went on with the other keys");
        Test.assertMessage(s.error.find("set xo") != null, "the failure is recorded: " + s.error);
        var back = new DevStats();
        back.load();
        Test.assertEqualMessage(back.waiting(), 0, "the read is not in storage");
        Test.assertEqualMessage(back.counters[DevStats.SAVE_FAILS], 1, "the counters are, with the failure");

        s.onEnterSleep();
        Test.assertEqualMessage(s.counters[DevStats.SAVE_FAILS], 2, "the next save tries the same write again");
        back = new DevStats();
        back.load();
        Test.assertMessage(back.error.find("set xo") != null, "and stores the text of the failure: " + back.error);

        s.refused = [] as Array<String>;
        s.onEnterSleep();
        Test.assertEqualMessage(s.counters[DevStats.SAVE_FAILS], 2, "once the store takes it");
        back = new DevStats();
        back.load();
        Test.assertEqualMessage(back.waiting(), 1, "the read is stored");
        var writes = s.writes;
        s.onEnterSleep();
        Test.assertEqualMessage(s.writes - writes, 4, "and then no longer written: the minutes, the beat and the counters only");

        // A store that takes nothing: two failing writes, the rest left, the counters tried.
        s.lowRead(minute + 120, 73);
        s.everyMinute(s.counters[DevStats.RESET_TIME] + 60, false);
        s.refuseAll = true;
        writes = s.writes;
        s.onEnterSleep();
        Test.assertEqualMessage(s.writes - writes, s.MAX_FAILED_WRITES + 1, "three writes tried, however many keys had changed");
        Test.assertEqualMessage(s.counters[DevStats.SAVE_FAILS], 2 + s.MAX_FAILED_WRITES + 1, "all three failed");
        // Left: the beat and the waiting reads (check A's two keys, which also changed every minute,
        // are gone since #95).
        Test.assertMessage(s.counters[DevStats.SAVE_SKIPS] >= 2, "and the others were left: " + s.counters[DevStats.SAVE_SKIPS]);
        Test.assertEqualMessage(s.counters[DevStats.SAVES_FAILED], 3, "a third save with a failure");
        writes = s.writes;
        s.onEnterSleep();
        Test.assertEqualMessage(s.writes - writes, s.MAX_FAILED_WRITES + 1, "the same at the next save, not more");

        s.refuseAll = false;
        s.onEnterSleep();
        back = new DevStats();
        back.load();
        Test.assertEqualMessage(back.waiting(), 2, "what was left is stored once the store takes it");
        Test.assertMessage(back.counters[DevStats.SAVE_SKIPS] >= 4, "with the count of what had to wait");
        clearKeys();
        return true;
    }

    // What onEnterSleep stores, the next start finds; what is not the collectors' is read
    // as nothing. The keys are the development build's own, and are cleared afterwards.
    (:test)
    static function whatIsStoredComesBack(logger as Test.Logger) as Boolean {
        var s = new DevStats();
        s.reset();
        s.onUpdate(false, null, false);
        s.onUpdate(false, null, false);
        s.lowRead(s.counters[DevStats.RESET_TIME], 72);
        s.onEnterSleep();
        Test.assertEqualMessage(s.counters[DevStats.SAVE_FAILS], 0, "every write worked: " + s.error);

        var again = new DevStats();
        again.start();
        Test.assertEqualMessage(again.counters[DevStats.UPDATES], 2, "the updates counted before");
        Test.assertEqualMessage(again.counters[DevStats.SLEEPS], 1, "and the sleep");
        Test.assertEqualMessage(again.counters[DevStats.STARTS], 1, "this start is the first");
        Test.assertEqualMessage(again.starts.size(), 1, "with its time");
        Test.assertEqualMessage(again.waiting(), 1, "the low-power read still waits for the history");
        // Compared with what was stored, not with a number: the clock may have passed a minute.
        var slot = s.minutes.lastHour % 24;
        Test.assertEqualMessage(again.minutes.lastMinute, s.minutes.lastMinute, "the minute counted last comes back");
        Test.assertEqualMessage(again.minutes.all[slot], s.minutes.all[slot], "with its hour's count, so it is not counted twice");
        again.onStop();
        var third = new DevStats();
        third.start();
        Test.assertEqualMessage(third.counters[DevStats.STARTS], 2, "a second start");
        Test.assertEqualMessage(third.counters[DevStats.STOPS], 1, "after one stop");

        Storage.setValue(DevKeys.COUNTERS, "not the counters");
        Storage.setValue(DevKeys.HISTORY, [1, 2, 3] as Array<Storage.ValueType>);
        Storage.setValue(DevKeys.MINUTES_ALL, [1.5, "x"] as Array<Storage.ValueType>);
        var odd = new DevStats();
        odd.load();
        Test.assertEqualMessage(odd.counters.size(), DevStats.COUNTERS, "a value of another type is read as zeros");
        Test.assertEqualMessage(odd.counters[DevStats.UPDATES], 0, "all of them");
        Test.assertEqualMessage(odd.history.size(), Hist.SLOTS * Hist.SIZE, "an array of another size too");
        Test.assertEqualMessage(odd.minutes.all.size(), 24, "and one of other things");
        odd.onUpdate(false, null, false);
        Test.assertEqualMessage(odd.counters[DevStats.FAULTS], 0, "and the collectors run on: " + odd.error);

        // Reset: everything goes but what is true of this run, and a summary is queued.
        third.onUpdate(false, null, false);
        var registered = third.counters[DevStats.REGISTER_CODE];
        var started = third.starts[third.starts.size() - 1];
        third.reset();
        Test.assertEqualMessage(third.counters[DevStats.STARTS], 1, "after a reset the face has started once: this run");
        Test.assertEqualMessage(third.starts.size(), 1, "with its time");
        Test.assertEqualMessage(third.starts[0], started, "the same one");
        Test.assertEqualMessage(third.counters[DevStats.STOPS], 0, "and never stopped");
        Test.assertEqualMessage(third.counters[DevStats.REGISTER_CODE], registered, "the registration is still what it was");
        Test.assertMessage(registered != 0, "and was made");
        Test.assertMessage(third.pending(), "a summary is queued");

        odd.onUpdate(false, null, false);
        odd.reset();
        Test.assertEqualMessage(odd.counters[DevStats.UPDATES], 0, "reset clears the counters");
        Test.assertMessage(odd.counters[DevStats.RESET_TIME] > 0, "and notes when");
        Test.assertMessage(Storage.getValue(DevKeys.SERVICE_RUNS) == null, "and the service's runs");
        var after = new DevStats();
        after.load();
        Test.assertEqualMessage(after.counters[DevStats.UPDATES], 0, "in storage too");
        Test.assertEqualMessage(after.counters[DevStats.RESET_TIME], odd.counters[DevStats.RESET_TIME], "with the time of the reset");
        clearKeys();
        return true;
    }

    // The watchdog step doubles its walks at each run and keeps its bracket in storage, where a
    // trip on the watch leaves it (check F).
    (:test)
    static function theWatchdogStepDoublesAndIsStored(logger as Test.Logger) as Boolean {
        clearKeys();
        var s = new DevStats();
        s.watchdogStep();
        Test.assertMessage(s.probes[DevStats.WATCHDOG_TIME] > 0, "with the time it ran");
        Test.assertEqualMessage(s.probes[DevStats.WATCHDOG_PASSED], 1, "the first watchdog step is one walk");
        s.watchdogStep();
        Test.assertEqualMessage(s.probes[DevStats.WATCHDOG_PASSED], 2, "the second is two");
        Test.assertEqualMessage(s.probes[DevStats.WATCHDOG_TRYING], 2, "tried and passed");
        var fresh = new DevStats();
        fresh.load();
        Test.assertEqualMessage(fresh.probes[DevStats.WATCHDOG_PASSED], 2, "the bracket is read back from storage");
        clearKeys();
        return true;
    }

    // One run of the service, twice: it stores its runs and its beat, and the face sees
    // them at its next minute. Background.exit, which ends the process, is not called.
    (:test)
    static function theServiceWritesWhatTheFaceReads(logger as Test.Logger) as Boolean {
        clearKeys();
        var before = PropertyUtils.getPropertyElseDefault(Edition.DEV_PREMIUM, false);
        var service = new DevService();
        Test.assertEqualMessage(service.run(), 1, "the first run");
        Test.assertEqualMessage(service.run(), 2, "the second");
        Test.assertEqualMessage(PropertyUtils.getPropertyElseDefault(Edition.DEV_PREMIUM, false), before,
            "the service wrote the switch back as it found it");

        var s = new DevStats();
        s.onUpdate(false, null, false);
        Test.assertEqualMessage(s.counters[DevStats.SERVICE_SEQ], 2, "the face saw the last run");
        Test.assertEqualMessage(s.counters[DevStats.SERVICE_SEEN], 1, "once");
        var runs = new DevScreen(DevPages.RUNS, s).numbers;
        Test.assertEqualMessage(runs.size(), 2 * DevKeys.RUN_SIZE, "and the page's screen reads both runs");
        Test.assertEqualMessage(new DevScreen(DevPages.SENSOR, s).numbers.size(), 0, "which another screen does not");
        var r = DevKeys.RUN_SIZE;
        Test.assertEqualMessage(runs[r + DevKeys.RUN_STAGE], 9, "the run finished");
        var beat = Storage.getValue(DevKeys.SERVICE_BEAT);
        Test.assertMessage(beat instanceof Lang.Array && (beat as Array<Number>)[0] == 2, "its beat is its number");
        Test.assertEqualMessage(runs[r + DevKeys.RUN_STORE], 1, "it could read storage");
        Test.assertEqualMessage(runs[r + DevKeys.RUN_PROPERTIES], 3, "and read and write a property");
        Test.assertEqualMessage(runs[DevKeys.RUN_LATE], DevCalls.NONE, "the first run has nothing to be late against");
        Test.assertMessage(runs[r + DevKeys.RUN_LATE] < 0, "the second came before its two hours");
        Test.assertMessage(runs[r + DevKeys.RUN_SENSOR] != DevCalls.NOT_RUN, "SensorHistory was tried");
        Test.assertMessage(runs[r + DevKeys.RUN_SENSOR_N] <= 360, "360 samples at most");
        Test.assertMessage(runs[r + DevKeys.RUN_FREE] > 0, "it read its memory");

        // More runs than are kept: the oldest go.
        for (var i = 0; i < DevKeys.RUNS_KEPT; i++) {
            service.run();
        }
        runs = new DevScreen(DevPages.SERVICE, s).numbers;
        Test.assertEqualMessage(runs.size(), DevKeys.RUNS_KEPT * DevKeys.RUN_SIZE, "eight runs are kept");
        Test.assertEqualMessage(runs[DevKeys.RUN_SEQ], 3, "the oldest kept is the third");
        clearKeys();
        return true;
    }

    // The menu: the face's settings menu (#18) with About last (#66), then the switch and the page.
    (:test)
    static function theMenuSwitchesTheEdition(logger as Test.Logger) as Boolean {
        var menu = DevMenu.build();
        var keys = MenuRows.keys();
        var ids = DevMenu.rows();
        for (var i = 0; i < keys.size(); i++) {
            var row = menu.getItem(i);
            Test.assertMessage(row != null && keys[i].equals(row.getId()), "first the face's rows, in their order");
        }
        var about = menu.getItem(keys.size());
        Test.assertMessage(about != null && About.ID.equals(about.getId()), "then About, after Clear history");
        for (var i = 0; i < ids.size(); i++) {
            var row = menu.getItem(keys.size() + 1 + i);
            Test.assertMessage(row != null && ids[i].equals(row.getId()) && ids[i].equals(row.getLabel())
                && DevMenu.valueOf(ids[i]).equals(row.getSubLabel()) && !(row instanceof WatchUi.IconMenuItem),
                "then the build's own, never locked, each with its value");
        }
        Test.assertMessage(menu.getItem(keys.size() + 1 + ids.size()) == null, "the last");
        Test.assertEqualMessage(DevMenu.valueOf(DevMenu.EDITION), DevMenu.editionLabel(Edition.isPremium()),
            "the switch shows the edition");
        Test.assertMessage(DevMenu.pageFor(DevMenu.EDITION) == null, "the switch opens nothing");
        Test.assertMessage(DevMenu.pageFor(DevMenu.MEASUREMENTS) != null, "the page opens");
        Test.assertMessage(DevMenu.pageFor(Settings.SHOW_DATE) == null, "a setting of the face's opens nothing here");
        var before = Edition.isPremium();
        Test.assertEqualMessage(DevMenu.toggleEdition(), !before, "select flips the switch");
        Test.assertEqualMessage(Edition.isPremium(), !before, "and the build follows");
        Test.assertEqualMessage(DevMenu.toggleEdition(), before, "and back");
        Test.assertEqualMessage(DevMenu.faceLabel(false), "DEV Lite", "what the face shows as Lite");
        Test.assertEqualMessage(DevMenu.faceLabel(true), "DEV Premium", "and as Premium");
        Properties.setValue(Edition.DEV_PREMIUM, before);
        SettingsMenu.close();
        return true;
    }

    // A Premium setting in the menu follows the switch, both ways and whatever the edition at the
    // start: as Lite the row is plain and shows Lite's value marked Premium (#82), and select
    // writes nothing; switched to Premium the same plain row is unmarked at once, showing the
    // stored value, and select flips it; back as Lite it is marked again. What was stored is put
    // back, and the row then reads as the edition put back has it.
    (:test)
    static function aPremiumSettingIsLockedAsLite(logger as Test.Logger) as Boolean {
        var edition = Edition.isPremium();
        var date = PropertyUtils.getBoolean(Settings.SHOW_DATE, true);
        var menu = DevMenu.build();
        var at = menu.findItemById(Settings.SHOW_DATE);
        Test.assertMessage(at >= 0, "the date's row");
        var stored = date ? "On" : "Off";

        Properties.setValue(Edition.DEV_PREMIUM, false);
        SettingsMenu.refresh();
        var row = menu.getItem(at);
        Test.assertMessage(row != null && !(row instanceof WatchUi.IconMenuItem) && "Off · Premium".equals(row.getSubLabel()),
            "as Lite, the row is locked, plain, reading Lite's off marked Premium");
        Test.assertMessage(!SettingsMenu.step(Settings.SHOW_DATE), "and select writes nothing");
        Test.assertEqual(Settings.read().showDate, date);
        var edRow = menu.getItem(menu.findItemById(DevMenu.EDITION));
        Test.assertMessage(edRow != null && "Lite".equals(edRow.getSubLabel()), "the switch's row follows");

        Properties.setValue(Edition.DEV_PREMIUM, true);
        SettingsMenu.refresh();
        row = menu.getItem(at);
        Test.assertMessage(row != null && !(row instanceof WatchUi.IconMenuItem) && stored.equals(row.getSubLabel()),
            "switched to Premium, the row is unmarked at once, showing the stored value");
        Test.assertMessage(SettingsMenu.step(Settings.SHOW_DATE), "as Premium, select writes");
        Test.assertEqualMessage(Settings.read().showDate, !date, "and flips the date");
        row = menu.getItem(at);
        Test.assertMessage(row != null && !(row instanceof WatchUi.IconMenuItem)
            && (date ? "Off" : "On").equals(row.getSubLabel()), "the row is plain, unmarked, and shows it at once");
        Test.assertMessage(SettingsMenu.step(Settings.SHOW_DATE), "and back");
        Test.assertEqual(Settings.read().showDate, date);

        Properties.setValue(Edition.DEV_PREMIUM, false);
        SettingsMenu.refresh();
        row = menu.getItem(at);
        Test.assertMessage(row != null && "Off · Premium".equals(row.getSubLabel()), "back as Lite, marked again");

        Properties.setValue(Edition.DEV_PREMIUM, edition);
        Properties.setValue(Settings.SHOW_DATE, date);
        SettingsMenu.refresh();
        row = menu.getItem(at);
        Test.assertMessage(row != null && (edition ? stored : "Off · Premium").equals(row.getSubLabel()),
            "and with the edition put back, as that edition has it");
        SettingsMenu.close();
        return true;
    }

    // The face's label stands clear of what the face draws, on every screen family, box
    // against box as Layout.frame places them: the line and its labels (which reach nothing
    // below the labels' baseline), the date and low / avg / high; in the gauge layout, where
    // it stands above the date inside the gauge, the gauge's inside and the date. A face text's
    // box runs from its baseline less its size to its baseline plus its descent; the
    // label's is LABEL_MAX of the screen high, the tallest it is made for.
    (:test)
    static function theFacesLabelIsClearOfTheFace(logger as Test.Logger) as Boolean {
        var screens = [[260, 260], [280, 280], [360, 360], [390, 390], [416, 416], [454, 454], [466, 466],
                       [320, 360], [448, 486]] as Array<Array<Number> >;
        for (var i = 0; i < screens.size(); i++) {
            var w = screens[i][0];
            var h = screens[i][1];
            for (var layout = Layout.CENTRE; layout <= Layout.GAUGE; layout++) {
                var f = Layout.frame(w, h, layout, true);
                var height = Geometry.len(DevMenu.LABEL_MAX, f.s);
                var top = DevMenu.faceLabelTop(f, height);
                var bottom = top + height;
                var band = DevMenu.faceLabelBand(f);
                var above = f.gauge ? [f.cy - (f.gaugeR - f.gaugeD)] as Array<Number>
                    : [f.dateBase + Layout.descent(f.dateSize), f.lineLabelBase,
                       f.statsBase + Layout.descent(f.valueSize)] as Array<Number>;
                var below = f.gauge ? f.dateBase - f.dateSize : (h + f.s) / 2;
                var ok = top >= band[0] && bottom <= band[1] && bottom <= below;
                // In the gauge, room across inside the gauge's inner circle at the label's top and
                // bottom for at least a quarter of the screen (DevMenu.fittedLabel shortens it to
                // what there is; theFacesLabelFitsThisScreen checks the corners of every label).
                ok = ok && (!f.gauge || DevMenu.faceLabelRoom(f, top, height) >= f.s / 4);
                for (var k = 0; k < above.size(); k++) {
                    ok = ok && top > above[k];
                }
                if (!ok) {
                    Test.assertMessage(false, "the label (" + top + " to " + bottom + ") collides at " + w + " x " + h
                        + (f.gauge ? " in the gauge layout" : " in the centre layout"));
                }
            }
        }
        return true;
    }

    // On the screen the suite runs on: the system font's label is no taller than the band is
    // made for, and the widest of its variants fits inside the round screen at its lowest line.
    (:test)
    static function theFacesLabelFitsThisScreen(logger as Test.Logger) as Boolean {
        var buffer = Graphics.createBufferedBitmap({ :width => 16, :height => 16 }).get();
        if (buffer == null) {
            Test.assertMessage(false, "no buffered bitmap for the font's measures");
            return false;
        }
        var dc = (buffer as Graphics.BufferedBitmap).getDc();
        var settings = System.getDeviceSettings();
        var w = settings.screenWidth;
        var h = settings.screenHeight;
        var height = dc.getFontHeight(Graphics.FONT_XTINY);
        // The widest of every label the face can show: both editions.
        var width = 0;
        var widest = "";
        var flags = [false, true] as Array<Boolean>;
        for (var i = 0; i < 2; i++) {
            var label = DevMenu.faceLabel(flags[i]);
            var lw = dc.getTextWidthInPixels(label, Graphics.FONT_XTINY);
            if (lw > width) {
                width = lw;
                widest = label;
            }
        }
        for (var layout = Layout.CENTRE; layout <= Layout.GAUGE; layout++) {
            var f = Layout.frame(w, h, layout, true);
            Test.assertMessage(height <= Geometry.len(DevMenu.LABEL_MAX, f.s),
                "FONT_XTINY is " + height + " px high, more than the band is made for");
            var band = DevMenu.faceLabelBand(f);
            Test.assertMessage(height <= band[1] - band[0], "the label fits its band at " + w + " x " + h);
            if (settings.screenShape == System.SCREEN_SHAPE_ROUND) {
                var dy = DevMenu.faceLabelTop(f, height) + height - f.cy;
                var r = f.s / 2;
                Test.assertMessage(4 * (dy * dy) + width * width <= 4 * r * r,
                    "the widest label, " + widest + ", " + width + " px wide, fits the round screen at its lowest line");
            }
            // Every label as the face draws it (fitted to its room): in the gauge layout its four
            // corners stand inside the gauge's inner circle, clear of the bars.
            if (f.gauge) {
                var top = DevMenu.faceLabelTop(f, height);
                var ri = f.gaugeR - f.gaugeD;
                for (var i = 0; i < 2; i++) {
                    var label = DevMenu.fittedLabel(dc, f, Graphics.FONT_XTINY, flags[i]);
                    var half = (dc.getTextWidthInPixels(label, Graphics.FONT_XTINY) + 1) / 2;
                    for (var y = top; y <= top + height; y += height) {
                        var dy = y - f.cy;
                        if (half * half + dy * dy > ri * ri) {
                            Test.assertMessage(false, "'" + label + "' reaches into the gauge at " + w + " x " + h);
                        }
                    }
                }
            }
        }
        logger.debug("FONT_XTINY " + height + " px high, the widest label " + widest + " " + width + " px wide, on " + w + " x " + h);
        return true;
    }

    // The history's shape (#107): taken with the SensorHistory summary at a reset (as at a start), and
    // stored for screen 13 with the face's runs that filled.
    (:test)
    static function theShapeIsTakenAndStored(logger as Test.Logger) as Boolean {
        clearKeys();
        var s = new DevStats();
        s.reset();
        for (var i = 0; i < 6 && s.pending(); i++) {
            s.pump();
        }
        Test.assertMessage(!s.pending(), "the steps ended");
        var screen = new DevScreen(DevPages.SHAPE, s);
        Test.assertMessage(screen.words.size() >= 1, "a shape stored, its heading at least");
        Test.assertMessage(screen.words[0].find(" n") != null, "the newest entry's age: " + screen.words[0]);
        Test.assertEqualMessage(screen.numbers.size(), 0, "no run filled yet");
        var rec = new Recorder(new Retention.Plan(Retention.week()), new RecordStore(), new History(), false);
        rec.filled = 2;
        for (var i = 0; i < 4; i++) {
            s.keep(DevKeys.FACE_FILLS, DevRec.pushFill(s.loadNumbers(DevKeys.FACE_FILLS, -DevRec.FILL), rec,
                Time.now().value(), 3));
        }
        screen = new DevScreen(DevPages.SHAPE, s);
        Test.assertEqualMessage(screen.numbers.size(), 3 * DevRec.FILL, "the last three runs that filled");
        Test.assertEqualMessage(DevPages.lines(DevPages.SHAPE, s, screen).size(), 1 + screen.words.size() + 3,
            "on the screen, with the shape (and no service run yet)");
        Test.assertEqualMessage(s.counters[DevStats.FAULTS], 0, "no fault: " + s.error);
        s.reset();
        Test.assertEqualMessage(new DevScreen(DevPages.SHAPE, s).numbers.size(), 0, "a reset clears them");
        clearKeys();
        return true;
    }

    // An update in which the face's recorder walked a rescan holds the summary (and its shape) for the
    // next, so that the two walks never share one update's watchdog budget (#107).
    (:test)
    static function aSummaryWaitsOutTheRecordersWalk(logger as Test.Logger) as Boolean {
        clearKeys();
        var s = new DevStats();
        s.reset();
        var at = Hist.SENSOR * Hist.SIZE + Hist.TIME;
        s.onUpdate(false, null, true);
        Test.assertEqualMessage(s.history[at], 0, "no summary in the recorder's update");
        Test.assertMessage(s.pending(), "it waits");
        s.onUpdate(false, null, false);
        Test.assertMessage(s.history[at] > 0, "and is taken at the next");
        s.requestSummary();
        for (var i = 0; i < 6 && s.pending(); i++) {
            s.pump();
        }
        var shape = new DevScreen(DevPages.SHAPE, s).words;
        Test.assertMessage(shape.size() >= 1, "Summary now takes a shape too");
        clearKeys();
        return true;
    }

    // Each step of the page's menu runs and names the screen with its result.
    (:test)
    static function everyStepRunsFromThePage(logger as Test.Logger) as Boolean {
        clearKeys();
        var s = new DevStats();
        var steps = DevActions.build();
        var count = 0;
        for (var i = 0; i < 16; i++) {
            var item = steps.getItem(i);
            if (item == null) {
                break;
            }
            count++;
            var screen = DevActions.run(item.getId(), s);
            Test.assertMessage(screen >= 0 && screen < DevPages.COUNT, "a screen of the page");
            for (var k = 0; k < 40 && s.pending(); k++) {
                s.pump();
            }
            Test.assertMessage(!s.pending(), "the step ended");
        }
        Test.assertEqualMessage(count, 3, "three steps");
        Test.assertMessage(s.counters[DevStats.RESET_TIME] > 0, "the last of them is the reset");
        Test.assertEqualMessage(s.counters[DevStats.FAULTS], 0, "no fault: " + s.error);
        clearKeys();
        return true;
    }

    static function clearKeys() as Void {
        new DevStats().reset();
        Storage.deleteValue(DevKeys.COUNTERS);
        Storage.deleteValue(DevKeys.MINUTES_ALL);
        Storage.deleteValue(DevKeys.MINUTES_ASLEEP);
        Storage.deleteValue(DevKeys.FACE_BEAT);
        Storage.deleteValue(DevKeys.SHAPE);
        Storage.deleteValue(DevKeys.FACE_FILLS);
    }

}


// Collectors whose store refuses the keys named, or every key, as a full store would.
(:test)
class RefusingStats extends DevStats {

    var refused as Array<String> = [] as Array<String>;
    var refuseAll as Boolean = false;
    var writes as Number = 0;

    function initialize() {
        DevStats.initialize();
    }

    function store(key as String, value as Storage.ValueType) as Void {
        writes += 1;
        if (refuseAll || refused.indexOf(key) >= 0) {
            throw new Lang.OperationNotAllowedException("refused " + key);
        }
        DevStats.store(key, value);
    }

}
