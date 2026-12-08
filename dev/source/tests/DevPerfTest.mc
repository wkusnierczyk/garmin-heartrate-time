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
            var perf = DevStats.zeros(DevPerf.LENGTH);
            DevPerf.add(perf, DevPerf.LINE, ms);
            var b = 0;
            while (perf[DevPerf.LINE * DevPerf.SIZE + b] == 0) {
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
        var perf = DevStats.zeros(DevPerf.LENGTH);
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
        Test.assertEqualMessage(f[at + DevPerf.P95], 13, "the 95th: 12-15 ms, shown as the largest of it there is");
        Test.assertEqualMessage(f[at + DevPerf.TOP], 700, "the largest");
        Test.assertEqualMessage(f[at + DevPerf.SECONDS], (270 + 117 + 700) / 1000, "the sum, in whole seconds");
        at = DevPerf.STATS * DevPerf.FIGS;
        Test.assertEqualMessage(f[at + DevPerf.N], 1, "a negative time counted");
        Test.assertEqualMessage(f[at + DevPerf.TOP], 0, "as 0");
        // A percentile in the last bucket is the largest.
        perf = DevStats.zeros(DevPerf.LENGTH);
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

    // Under the settings the update times are stored and let go, and the face's next update reads them
    // back (#79): nothing counted is lost. The simulator's stored times are put back afterwards.
    (:test)
    static function theTimesGoUnderTheSettingsAndComeBack(logger as Test.Logger) as Boolean {
        var old = Storage.getValue(DevKeys.PERF);
        // Never loaded: it stores nothing of its own (save), only what yieldPerf writes.
        var s = new DevStats();
        s.timed(true, 45, 10, 3, false, -1, 1);
        s.yieldPerf();
        var away = s.perf.size() == 0;
        s.timed(true, 46, 10, 3, false, -1, 1);
        var f = DevPerf.figures(s.perf, 0, 0);
        if (old == null) {
            Storage.deleteValue(DevKeys.PERF);
        } else {
            Storage.setValue(DevKeys.PERF, old);
        }
        Test.assertMessage(away, "let go, with the simulator's memory free");
        Test.assertEqualMessage(f[DevPerf.AWAKE * DevPerf.FIGS + DevPerf.N], 2, "both updates counted");
        Test.assertEqualMessage(s.perf.size(), DevPerf.LENGTH, "read back whole");
        Test.assertEqualMessage(s.counters[DevStats.FAULTS], 0, "no fault: " + s.error);
        return true;
    }

}
