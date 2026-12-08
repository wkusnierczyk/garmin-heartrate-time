using Toybox.Application.Storage;
using Toybox.Test;

import Toybox.Lang;


// The update times' histograms (#79, DevPerf): which bucket a time goes in, and the figures screens 1
// and 16 and the log show from them.
(:test)
class DevPerfTest {

    // Every time from 0 to 2,000 ms lands in the bucket whose range holds it, as the figures show the
    // bucket's top: 0, 1, 2, 3 alone, then two buckets an octave, the last from 192 ms on.
    (:test)
    static function aTimeLandsInItsBucket(logger as Test.Logger) as Boolean {
        var tops = [0, 1, 2, 3, 5, 7, 11, 15, 23, 31, 47, 63, 95, 127, 191] as Array<Number>;
        for (var ms = 0; ms <= 2000; ms++) {
            var perf = new [DevPerf.LENGTH]b;
            DevPerf.add(perf, DevPerf.LINE, ms);
            var b = 0;
            while (DevPerf.count(perf, DevPerf.LINE, b) == 0) {
                b++;
            }
            var low = (b == 0) ? 0 : tops[b - 1] + 1;
            var high = (b < tops.size()) ? tops[b] : 2000;
            if (b >= DevPerf.BUCKETS || ms < low || ms > high) {
                Test.assertMessage(false, ms + " ms in bucket " + b);
                return false;
            }
        }
        return true;
    }

    // The figures: the count, the median and the 95th percentile as their bucket's top but never above
    // the largest, the largest and the sum in seconds; a negative time counts as 0; nothing, all zeros.
    (:test)
    static function theFiguresComeFromTheBuckets(logger as Test.Logger) as Boolean {
        var perf = new [DevPerf.LENGTH]b;
        var f = DevPerf.figures(perf, 7200, 3600);
        Test.assertEqualMessage(f[DevPerf.AWAKE * DevPerf.FIGS + DevPerf.N], 0, "nothing yet");
        Test.assertEqualMessage(f[DevPerf.AWAKE * DevPerf.FIGS + DevPerf.P95], 0, "no percentile");
        Test.assertEqualMessage(f[DevPerf.RESET], 3600, "the reset's time");
        Test.assertEqualMessage(f[DevPerf.NOW], 7200, "and now");
        // 100 copies: 90 of 3 ms, 9 of 13 ms, one of 700 ms.
        for (var i = 0; i < 90; i++) {
            DevPerf.add(perf, DevPerf.COPY, 3);
        }
        for (var i = 0; i < 9; i++) {
            DevPerf.add(perf, DevPerf.COPY, 13);
        }
        DevPerf.add(perf, DevPerf.COPY, 700);
        DevPerf.add(perf, DevPerf.STATS, -5);
        f = DevPerf.figures(perf, 0, 0);
        var at = DevPerf.COPY * DevPerf.FIGS;
        Test.assertEqualMessage(f[at + DevPerf.N], 100, "a hundred");
        Test.assertEqualMessage(f[at + DevPerf.P50], 3, "the median, in a bucket of its own");
        Test.assertEqualMessage(f[at + DevPerf.P95], 15, "the 95th: 12-15 ms, shown as its bucket's top");
        Test.assertEqualMessage(f[at + DevPerf.TOP], 700, "the largest");
        Test.assertEqualMessage(f[at + DevPerf.SECONDS], (270 + 117 + 700) / 1000, "the sum, in whole seconds");
        at = DevPerf.STATS * DevPerf.FIGS;
        Test.assertEqualMessage(f[at + DevPerf.N], 1, "a negative time counted");
        Test.assertEqualMessage(f[at + DevPerf.TOP], 0, "as 0");
        // A percentile in the last bucket is the largest.
        perf = new [DevPerf.LENGTH]b;
        DevPerf.add(perf, DevPerf.RUNS, 340);
        DevPerf.add(perf, DevPerf.RUNS, 412);
        f = DevPerf.figures(perf, 0, 0);
        at = DevPerf.RUNS * DevPerf.FIGS;
        Test.assertEqualMessage(f[at + DevPerf.P50], 412, "192 ms and over: the largest");
        Test.assertEqualMessage(f[at + DevPerf.P95], 412, "both");
        Test.assertEqualMessage(DevPerf.LENGTH, DevPerf.HISTS * DevPerf.SIZE, "the layout's length");
        Test.assertEqualMessage(DevPerf.RESET, DevPerf.HISTS * DevPerf.FIGS, "and the figures'");
        return true;
    }

    // A count stops at 65,535 rather than wrapping; the largest at 65,535 ms; the sum takes four bytes.
    (:test)
    static function aCountStopsAtItsTop(logger as Test.Logger) as Boolean {
        var perf = new [DevPerf.LENGTH]b;
        DevPerf.set(perf, DevPerf.LOW * DevPerf.SIZE + 2 * 3, 2, 65534);
        DevPerf.add(perf, DevPerf.LOW, 3);
        DevPerf.add(perf, DevPerf.LOW, 3);
        DevPerf.add(perf, DevPerf.LOW, 100000);
        Test.assertEqualMessage(DevPerf.count(perf, DevPerf.LOW, 3), 65535, "stopped");
        var f = DevPerf.figures(perf, 0, 0);
        var at = DevPerf.LOW * DevPerf.FIGS;
        Test.assertEqualMessage(f[at + DevPerf.N], 65536, "the counts, with the one over 192 ms");
        Test.assertEqualMessage(f[at + DevPerf.TOP], 65535, "the largest, stopped too");
        Test.assertEqualMessage(f[at + DevPerf.SECONDS], 65, "3 + 3 + 65,535 ms");
        DevPerf.set(perf, DevPerf.REC * DevPerf.SIZE + DevPerf.SUM, 4, 2000000000);
        Test.assertEqualMessage(DevPerf.get(perf, DevPerf.REC * DevPerf.SIZE + DevPerf.SUM, 4), 2000000000, "four bytes");
        return true;
    }

    // Stored as one value of a page at most, and read back as it was (#79); none stored, zeros.
    // The simulator's stored times are put back afterwards.
    (:test)
    static function theTimesAreStoredInOneValue(logger as Test.Logger) as Boolean {
        var old = Storage.getValue(DevKeys.PERF);
        // Never loaded: it stores nothing of its own (save), only what putPerf writes.
        var s = new DevStats();
        s.timed(Scene.WOKEN, 45, 10, 3, false, -1, 1);
        var stored = s.putPerf();
        var value = Storage.getValue(DevKeys.PERF);
        var back = s.loadPerf();
        Storage.deleteValue(DevKeys.PERF);
        var none = s.loadPerf();
        if (old != null) {
            Storage.setValue(DevKeys.PERF, old as Storage.ValueType);
        }
        Test.assertMessage(stored, "stored, with the simulator's memory free");
        Test.assertMessage(value instanceof Lang.ByteArray && (value as ByteArray).size() == DevPerf.LENGTH,
            "one ByteArray");
        Test.assertMessage(DevPerf.LENGTH <= 372, "of a page at most");
        Test.assertEqualMessage(DevPerf.figures(back, 0, 0)[DevPerf.AWAKE * DevPerf.FIGS + DevPerf.TOP], 45, "read back");
        Test.assertEqualMessage(DevPerf.figures(none, 0, 0)[DevPerf.AWAKE * DevPerf.FIGS + DevPerf.N], 0, "none: zeros");
        Test.assertEqualMessage(s.counters[DevStats.FAULTS], 0, "no fault: " + s.error);
        return true;
    }

}
