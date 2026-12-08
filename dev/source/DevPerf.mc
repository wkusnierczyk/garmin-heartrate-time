import Toybox.Lang;


// The face's cost on the watch (#79): the time each update takes, awake and in always-on, split into
// its parts, and the face's recorder's runs, as histograms rather than lists of samples, so that a day
// of 80,000 updates is a fixed 162 numbers (DevStats.perf, stored in three values of PART numbers,
// DevKeys.PERF, PERF_2 and PERF_3). Screens 1 and 16 show the figures, the log has them every two hours
// (`HRT P`, DevStats). Pure.
//
// A histogram is BUCKETS counts of milliseconds, then the largest and the sum: 0, 1, 2 and 3 ms a
// bucket each, then two to an octave (4-5, 6-7, 8-11, 12-15, ... 128-191), and the last 192 ms and
// more. A percentile is shown as its bucket's top (47 for 32-47), or as the largest when that is lower
// or the bucket is the last: up to about half too high (11 for 8), never too low.
module DevPerf {

    // The histograms, in this order in DevStats.perf.
    enum {
        AWAKE,      // an awake update, all of it (Face.drawFace)
        LINE,       // the line, the date with it (Face.drawOps)
        COPY,       // the plot's buffer copied (Plot.COPY, and READ: the buffer as it was, or the empty plot)
        REDRAW,     // the plot drawn again (Plot.REDRAW, and DIRECT), less low / avg / high
        STATS,      // low / avg / high (Face.drawStats), drawn with a redraw
        LOW,        // an update not awake (always-on, or the display off), all of it
        SCENE,      // an always-on update less the recorder: the time and heart rate, masked (not display off)
        REC,        // the recorder and the plot data (Plot.update), in every update
        RUNS,       // the face's recorder's runs (RecorderSource.runMs), awake or not
        HISTS
    }

    // A histogram's BUCKETS counts, then its largest and its sum; HISTS * SIZE numbers in all (enums, not
    // constants: a constant is looked up where it is used, an enum is written in, the fewer bytes).
    enum { BUCKETS = 16, MAX = 16, SUM, SIZE }
    enum { LENGTH = 162, PART = 54 }

    // What screens 1 and 16 and the log show (figures): per histogram, FIGS numbers; then the time of
    // the reset and now (epoch seconds).
    enum { N, P50, P95, TOP, SECONDS, FIGS }
    enum { RESET = 45, NOW, FIGURES }

    function add(perf as Array<Number>, h as Number, ms as Number) as Void {
        if (ms < 0) {
            ms = 0;
        }
        var b = ms;
        if (ms >= 4) {
            // ms in [2^k, 2^(k+1)): bucket 2k, or 2k + 1 for its upper half.
            var k = 2;
            while ((ms >> (k + 1)) > 0 && k < 8) {
                k++;
            }
            b = 2 * k + ((ms >> (k - 1)) & 1);
            if (b >= BUCKETS) {
                b = BUCKETS - 1;
            }
        }
        var at = h * SIZE;
        perf[at + b] += 1;
        perf[at + SUM] += ms;
        if (ms > perf[at + MAX]) {
            perf[at + MAX] = ms;
        }
    }

    // Per histogram: how many, the median and the 95th percentile as shown (see above; 0 for none), the
    // largest, and the seconds in all; then the reset's time and now's.
    function figures(perf as Array<Number>, now as Number, reset as Number) as Array<Number> {
        var out = new [FIGURES] as Array<Number>;
        for (var h = 0; h < HISTS; h++) {
            var at = h * SIZE;
            var o = h * FIGS;
            var max = perf[at + MAX];
            var n = 0;
            for (var b = 0; b < BUCKETS; b++) {
                n += perf[at + b];
            }
            out[o + N] = n;
            out[o + P50] = 0;
            out[o + P95] = 0;
            out[o + TOP] = max;
            out[o + SECONDS] = perf[at + SUM] / 1000;
            var half = (n + 1) / 2;
            var most = (n * 95 + 99) / 100;
            var seen = 0;
            for (var b = 0; seen < most; b++) {
                seen += perf[at + b];
                // The bucket's top: b itself below 4, then 5, 7, 11, 15, ... 191.
                var top = (b < 4) ? b : ((2 + ((b + 1) & 1)) << ((b + 1) / 2 - 1)) - 1;
                if (b == BUCKETS - 1 || top > max) {
                    top = max;
                }
                if (seen >= half) {
                    out[o + P50] = top;
                    // Taken: never again.
                    half = n + 1;
                }
                if (seen >= most) {
                    out[o + P95] = top;
                }
            }
        }
        out[RESET] = reset;
        out[NOW] = now;
        return out;
    }

}
