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
            DevStats.SLEEP_TIME, DevStats.WAKE_TIME, DevStats.SAVE_TIME, DevStats.MEM_TIME,
            DevStats.STORAGE_CHANGED_TIME, DevStats.BACKGROUND_DATA_TIME, DevStats.REGISTER_TIME,
            DevStats.AGREE_TIME, DevStats.FAULT_TIME] as Array<Number>;
        for (var i = 0; i < times.size(); i++) {
            s.counters[times[i]] = now;
        }
        s.counters[DevStats.MODE_OFF] = 28800;
        s.counters[DevStats.MODE_OTHER] = 0;
        s.counters[DevStats.MODE_NONE] = 0;
        s.counters[DevStats.AGREE] = Hist.SHIFTED;
        s.counters[DevStats.REGISTER_CODE] = 5;
        for (var call = 0; call < DevStats.CALLS; call++) {
            var at = call * DevStats.CALL_SIZE;
            s.calls[at + DevStats.CALL_CODE] = DevCalls.OK_NO_VALUE;
            s.calls[at + DevStats.CALL_VALUE] = 1440;
            s.calls[at + DevStats.CALL_NO_VALUE] = 1440;
            s.calls[at + DevStats.CALL_FAILED] = 1440;
            s.calls[at + DevStats.CALL_TIME] = now;
        }
        for (var hour = 0; hour < 24; hour++) {
            s.minutes.all[hour] = 60;
            s.minutes.asleep[hour] = 60;
        }
        for (var slot = 0; slot < Hist.SLOTS; slot++) {
            var at = slot * Hist.SIZE;
            var n = (slot == Hist.FULL) ? 2880 : 360;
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
            s.history[at + Hist.MEM_BEFORE] = 60000;
            s.history[at + Hist.MEM_ITERATOR] = 61234;
            s.history[at + Hist.MEM_PEAK] = 65678;
            s.history[at + Hist.MEM_AFTER] = 61234;
            s.history[at + Hist.MS] = 1234;
            s.history[at + Hist.IT_OLDEST] = now - 2880 * 60;
            s.history[at + Hist.IT_MIN] = 100;
            s.history[at + Hist.IT_MAX] = 255;
        }
        for (var i = 0; i < 8; i++) {
            s.lines.add(DevText.summaryLine(s.history, Hist.MONITOR, "A"));
        }
        for (var i = 0; i < LowReads.TOTALS; i++) {
            s.match[i] = 1440;
        }
        s.match[LowReads.BEFORE_SUM] = 1440 * 12;
        s.match[LowReads.OWN_SUM] = 1440 * 12;
        s.match[LowReads.AFTER_SUM] = 1440 * 12;
        for (var i = LowReads.TOTALS; i < s.match.size() - 1; i++) {
            s.match[i] = 199;
        }
        for (var p = 0; p < 4; p++) {
            s.match[LowReads.TOTALS + p * 5] = now / 60;
        }
        s.match[s.match.size() - 1] = now;
        s.starts = [now, now, now, now] as Array<Number>;
        for (var i = 0; i < s.probes.size(); i++) {
            s.probes[i] = 1234;
        }
        s.probes[DevStats.PAGE_CODE] = DevStats.PROBE_WRITE_THREW;
        s.probes[DevStats.BIG_CODE] = DevStats.PROBE_READ_THREW;
        s.probes[DevStats.LEASE_CODE] = DevStats.PROBE_DIFFERENT;
        s.probes[DevStats.BIG_WRITE_MEM] = 12345;
        s.probes[DevStats.BIG_READ_MEM] = 12345;
        s.probes[DevStats.WATCHDOG_TRYING] = 64;
        s.probes[DevStats.WATCHDOG_PASSED] = 32;
        s.probes[DevStats.WATCHDOG_SAMPLES] = 360;
        for (var run = 0; run < DevKeys.RUNS_KEPT; run++) {
            var r = [run + 100, now, 9, -7199, 7200, DevCalls.OK_NO_VALUE, DevCalls.OK_NO_VALUE, 360,
                DevCalls.OK_NO_VALUE, 360, 65536, 65536, 65536, 1, 86400, 3, 1234] as Array<Number>;
            s.service.addAll(r);
        }
        s.error = "set xc: Out Of Memory Error, and then some more text";
        s.serviceError = "S: Permission Required, and then some more";
        return s;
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
                var text = DevPages.lines(page, sets[which]);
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
        s.onUpdate(false, null);
        Test.assertEqualMessage(s.counters[DevStats.UPDATES], 1, "an update counted");
        Test.assertEqualMessage(s.counters[DevStats.MODE_NONE], 1, "a product without getDisplayMode");
        Test.assertEqualMessage(s.counters[DevStats.FAULTS], 0, "no fault: " + s.error);
        if (System has :getDisplayMode) {
            s.onUpdate(false, System.DISPLAY_MODE_HIGH_POWER);
            s.onUpdate(false, System.DISPLAY_MODE_LOW_POWER);
            s.onEnterSleep();
            s.onUpdate(true, System.DISPLAY_MODE_LOW_POWER);
            s.onUpdate(true, System.DISPLAY_MODE_OFF);
            s.onExitSleep();
            Test.assertEqualMessage(s.counters[DevStats.MODE_HIGH], 1, "high power");
            Test.assertEqualMessage(s.counters[DevStats.MODE_LOW], 2, "low power");
            Test.assertEqualMessage(s.counters[DevStats.MODE_OFF], 1, "off");
            Test.assertEqualMessage(s.counters[DevStats.LAG], 1, "low power before onEnterSleep, once");
            Test.assertEqualMessage(s.counters[DevStats.UPDATES_ASLEEP], 2, "two updates between the sleep callbacks");
        }
        // The first update ran the SensorHistory summary, the second ActivityMonitor's.
        for (var i = 0; i < 4 && s.pending(); i++) {
            s.pump();
        }
        Test.assertMessage(!s.pending(), "the summaries were taken, one call each");
        Test.assertMessage(s.history[Hist.SENSOR * Hist.SIZE + Hist.CODE] != DevCalls.NOT_RUN, "SensorHistory was tried");
        Test.assertMessage(s.history[Hist.MONITOR * Hist.SIZE + Hist.CODE] != DevCalls.NOT_RUN, "ActivityMonitor was tried");
        Test.assertMessage(s.history[Hist.SENSOR * Hist.SIZE + Hist.N] <= s.MAX_WALK, "no more than 360 samples walked");
        Test.assertMessage(s.history[Hist.MONITOR * Hist.SIZE + Hist.N] <= s.MAX_WALK, "nor by the other call");
        Test.assertMessage(s.calls[DevStats.CALL_CURRENT * DevStats.CALL_SIZE + DevStats.CALL_CODE] != DevCalls.NOT_RUN,
            "the current value was tried");
        Test.assertEqualMessage(s.lines.size(), 2, "one line per summary");
        s.requestFullWalk();
        s.pump();
        Test.assertMessage(s.history[Hist.FULL * Hist.SIZE + Hist.CODE] != DevCalls.NOT_RUN, "the full walk ran when asked");
        Test.assertEqualMessage(s.counters[DevStats.FAULTS], 0, "no fault: " + s.error);
        logger.debug("S: " + s.lines[0]);
        logger.debug("A: " + s.lines[1]);
        return true;
    }

    // Check E end to end, against the simulator's history: low-power reads of minutes the
    // history covers are paired with it at the next SensorHistory summary, and a read of a
    // minute the history has not reached waits.
    (:test)
    static function lowPowerReadsArePairedAtTheNextSummary(logger as Test.Logger) as Boolean {
        var s = new DevStats();
        s.requestSummary();
        s.pump();
        var at = Hist.SENSOR * Hist.SIZE;
        var newest = s.history[at + Hist.NEWEST] / 60;
        if (!DevCalls.worked(s.history[at + Hist.CODE]) || s.history[at + Hist.N] < 20 || newest == 0) {
            logger.debug("no history in this simulator: nothing to pair with");
            return true;
        }
        for (var i = 12; i >= 2; i--) {
            s.lowRead(newest - i, 80);
        }
        s.lowRead(newest + 5, 80);
        s.lowRead(newest + 6, -DevCalls.OK_NO_VALUE);
        Test.assertEqualMessage(s.counters[DevStats.LOW_VALUE], 12, "twelve reads gave a value");
        Test.assertEqualMessage(s.counters[DevStats.LOW_NULL], 1, "one gave none");
        s.requestSummary();
        s.pump();
        var pairs = s.match[LowReads.BEFORE_N] + s.match[LowReads.OWN_N] + s.match[LowReads.AFTER_N];
        Test.assertMessage(pairs > 0, "the reads were paired with the history");
        Test.assertMessage(s.match[LowReads.OWN_N] <= 11, "the read ahead of the history was not");
        Test.assertMessage(s.match[s.match.size() - 1] > 0, "with the time of the pairing");
        Test.assertEqualMessage(s.counters[DevStats.FAULTS], 0, "no fault: " + s.error);
        logger.debug("own minute: " + s.match[LowReads.OWN_N] + " pairs, sum " + s.match[LowReads.OWN_SUM]);
        for (var k = 0; k < 4 && s.pending(); k++) {
            s.pump();
        }
        return true;
    }

    // What onEnterSleep stores, the next start finds; what is not the collectors' is read
    // as nothing. The keys are the development build's own, and are cleared afterwards.
    (:test)
    static function whatIsStoredComesBack(logger as Test.Logger) as Boolean {
        var s = new DevStats();
        s.reset();
        s.onUpdate(false, null);
        s.onUpdate(false, null);
        s.onEnterSleep();
        Test.assertEqualMessage(s.counters[DevStats.SAVE_FAILS], 0, "every write worked: " + s.error);

        var again = new DevStats();
        again.start();
        Test.assertEqualMessage(again.counters[DevStats.UPDATES], 2, "the updates counted before");
        Test.assertEqualMessage(again.counters[DevStats.SLEEPS], 1, "and the sleep");
        Test.assertEqualMessage(again.counters[DevStats.STARTS], 1, "this start is the first");
        Test.assertEqualMessage(again.starts.size(), 1, "with its time");
        Test.assertEqualMessage(again.minutes.all[again.minutes.lastHour % 24], 1, "the minute is not counted twice");
        again.onUpdate(false, null);
        Test.assertEqualMessage(again.minutes.all[again.minutes.lastHour % 24] <= 2, true, "the minute goes on");
        again.onStop();
        var third = new DevStats();
        third.start();
        Test.assertEqualMessage(third.counters[DevStats.STARTS], 2, "a second start");
        Test.assertEqualMessage(third.counters[DevStats.STOPS], 1, "after one stop");

        Storage.setValue(DevKeys.COUNTERS, "not the counters");
        Storage.setValue(DevKeys.CHECK_A, [1, 2, 3] as Array<Storage.ValueType>);
        Storage.setValue(DevKeys.MINUTES_ALL, [1.5, "x"] as Array<Storage.ValueType>);
        var odd = new DevStats();
        odd.load();
        Test.assertEqualMessage(odd.counters.size(), DevStats.COUNTERS, "a value of another type is read as zeros");
        Test.assertEqualMessage(odd.counters[DevStats.UPDATES], 0, "all of them");
        Test.assertEqualMessage(odd.calls.size(), DevStats.CALLS * DevStats.CALL_SIZE, "an array of another size too");
        Test.assertEqualMessage(odd.minutes.all.size(), 24, "and one of other things");
        odd.onUpdate(false, null);
        Test.assertEqualMessage(odd.counters[DevStats.FAULTS], 0, "and the collectors run on: " + odd.error);

        odd.onUpdate(false, null);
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

    // In the simulator a ByteArray stores and reads back; on the watch this is the question
    // (design/recording.md, M2), asked from the page.
    (:test)
    static function theStorageProbesRunAndCleanUp(logger as Test.Logger) as Boolean {
        var s = new DevStats();
        s.probeStorage(DevStats.PAGE_CODE, s.PAGE_BYTES);
        s.probeStorage(DevStats.BIG_CODE, s.BIG_BYTES);
        s.probeStorage(DevStats.LEASE_CODE, 0);
        Test.assertEqualMessage(s.probes[DevStats.PAGE_CODE], DevStats.PROBE_OK, "372 bytes: " + s.error);
        Test.assertEqualMessage(s.probes[DevStats.BIG_CODE], DevStats.PROBE_OK, "5000 bytes: " + s.error);
        Test.assertEqualMessage(s.probes[DevStats.LEASE_CODE], DevStats.PROBE_OK, "a lease: " + s.error);
        Test.assertMessage(s.probes[DevStats.PAGE_TIME] > 0, "with the time it ran");
        Test.assertMessage(Storage.getValue(DevKeys.SCRATCH) == null, "the probe leaves nothing behind");
        logger.debug("372 B: write x4 " + s.probes[DevStats.PAGE_WRITE_MS] + " ms, read x4 " + s.probes[DevStats.PAGE_READ_MS]
            + " ms; 5000 B: " + s.probes[DevStats.BIG_WRITE_MS] + " / " + s.probes[DevStats.BIG_READ_MS] + " ms");

        s.watchdogStep();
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
        s.onUpdate(false, null);
        Test.assertEqualMessage(s.counters[DevStats.SERVICE_SEQ], 2, "the face saw the last run");
        Test.assertEqualMessage(s.counters[DevStats.SERVICE_SEEN], 1, "once");
        Test.assertEqualMessage(s.service.size(), 2 * DevKeys.RUN_SIZE, "and read both runs");
        var r = DevKeys.RUN_SIZE;
        Test.assertEqualMessage(s.service[r + DevKeys.RUN_STAGE], 9, "the run finished");
        Test.assertEqualMessage(s.service[r + DevKeys.RUN_STORE], 1, "it could read storage");
        Test.assertEqualMessage(s.service[r + DevKeys.RUN_PROPERTIES], 3, "and read and write a property");
        Test.assertEqualMessage(s.service[DevKeys.RUN_LATE], DevCalls.NONE, "the first run has nothing to be late against");
        Test.assertMessage(s.service[r + DevKeys.RUN_LATE] < 0, "the second came before its two hours");
        Test.assertMessage(s.service[r + DevKeys.RUN_SENSOR] != DevCalls.NOT_RUN, "SensorHistory was tried");
        Test.assertMessage(s.service[r + DevKeys.RUN_SENSOR_N] <= 360, "360 samples at most");
        Test.assertMessage(s.service[r + DevKeys.RUN_FREE] > 0, "it read its memory");

        // More runs than are kept: the oldest go.
        for (var i = 0; i < DevKeys.RUNS_KEPT; i++) {
            service.run();
        }
        s.refreshService();
        Test.assertEqualMessage(s.service.size(), DevKeys.RUNS_KEPT * DevKeys.RUN_SIZE, "eight runs are kept");
        Test.assertEqualMessage(s.service[DevKeys.RUN_SEQ], 3, "the oldest kept is the third");
        clearKeys();
        return true;
    }

    // The menu: its two entries, the switch, and the page the second entry opens.
    (:test)
    static function theMenuSwitchesTheEdition(logger as Test.Logger) as Boolean {
        var menu = DevMenu.build();
        var edition = menu.getItem(0);
        var measurements = menu.getItem(1);
        Test.assertMessage(edition != null && measurements != null && menu.getItem(2) == null, "two entries");
        if (edition != null && measurements != null) {
            Test.assertMessage("Edition".equals(edition.getLabel()), "the first is the switch");
            Test.assertMessage(DevMenu.editionLabel(Edition.isPremium()).equals(edition.getSubLabel()), "showing the edition");
            Test.assertMessage("Measurements".equals(measurements.getLabel()), "the second is the page");
            Test.assertMessage(DevMenu.pageFor(edition.getId()) == null, "the switch opens nothing");
            Test.assertMessage(DevMenu.pageFor(measurements.getId()) != null, "the page opens");
        }
        var before = Edition.isPremium();
        Test.assertEqualMessage(DevMenu.toggleEdition(), !before, "select flips the switch");
        Test.assertEqualMessage(Edition.isPremium(), !before, "and the build follows");
        Test.assertEqualMessage(DevMenu.toggleEdition(), before, "and back");
        Test.assertEqualMessage(DevMenu.faceLabel(false), "DEV Lite", "what the face shows as Lite");
        Test.assertEqualMessage(DevMenu.faceLabel(true), "DEV Premium", "and as Premium");
        Properties.setValue(Edition.DEV_PREMIUM, before);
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
            for (var k = 0; k < 4 && s.pending(); k++) {
                s.pump();
            }
        }
        Test.assertEqualMessage(count, 7, "seven steps");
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
    }

}
