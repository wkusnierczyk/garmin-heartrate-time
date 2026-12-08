import Toybox.Lang;


// The face's cost on the watch (#79): the time each update takes, awake and in always-on, split into
// its parts, and the face's recorder's runs, as histograms rather than lists of samples, so that a day
// of about 30,000 updates (on the epix Pro, about 230 awake and 1,000 in always-on an hour) is a fixed
// 304 bytes (DevStats.perf, a ByteArray stored as one value under
// DevKeys.PERF, under a page's 372 bytes). Screens 1 and 16 show the figures, the log has them every two
// hours (`HRT P`, DevStats). Pure.
//
// A histogram is BUCKETS counts of milliseconds, then the largest and the sum: 0, 1, 2 and 3 ms a
// bucket each, then two to an octave (4-5, 6-7, 8-11, 12-15, ... 128-191), and the last 192 ms and
// more. A percentile is shown as its bucket's top (47 for 32-47), or as the largest when that is lower
// or the bucket is the last: up to about half too high (11 for 8), never too low.
//
// In bytes, little-endian, the fewest the figures need (an Array of Numbers took about 5 bytes a
// number, 0.85 KB in all, too much for the build's steady memory, #79): a count in 2 bytes, which
// stops at 65,535, the largest in 2 (65,535 ms at most) and the sum in 4. The first count to stop is
// the recorder's 0 ms bucket, which nearly every update adds to: after about two days. So reset at the
// start of each day of measurement; screens 1 and 16 say `full` once a count has stopped (FULL).
module DevPerf {

    // The histograms, in this order in DevStats.perf.
    enum {
        AWAKE,      // an awake update, all of it (Face.drawFace)
        LINE,       // the line, the date with it (Face.drawOps)
        COPY,       // the plot's buffer copied (Plot.COPY, and READ: the buffer as it was, or the empty plot)
        REDRAW,     // the plot drawn again (Plot.REDRAW, and DIRECT), less low / avg / high
        STATS,      // low / avg / high (Face.drawStats), drawn with a redraw
        LOW,        // an always-on update, all of it (with the display off the face draws nothing: not here)
        REC,        // the recorder and the plot data (Plot.update), in every update, the display off included
        RUNS,       // the face's recorder's runs (RecorderSource.runMs), awake or not
        HISTS
    }

    // A histogram's bytes: BUCKETS counts of 2 bytes, then its largest (2) and its sum (4); HISTS * SIZE
    // bytes in all. Enums, not constants: a constant is looked up where it is used, an enum written in.
    enum { BUCKETS = 16, MAX = 32, SUM = 34, SIZE = 38 }
    enum { LENGTH = 304 }

    // What screens 1 and 16 and the log show (figures): per histogram, FIGS numbers; then the time of
    // the reset and now (epoch seconds).
    enum { N, P50, P95, TOP, SECONDS, FIGS }
    enum { RESET = 40, NOW, FULL, FIGURES }

    // The number of `bytes` bytes at `at`, little-endian.
    function get(perf as ByteArray, at as Number, bytes as Number) as Number {
        var v = 0;
        for (var i = at + bytes - 1; i >= at; i--) {
            v = (v << 8) | perf[i];
        }
        return v;
    }

    function set(perf as ByteArray, at as Number, bytes as Number, v as Number) as Void {
        for (var i = at; i < at + bytes; i++) {
            perf[i] = v & 255;
            v = v >> 8;
        }
    }

    // A bucket's count.
    function count(perf as ByteArray, h as Number, b as Number) as Number {
        return get(perf, h * SIZE + 2 * b, 2);
    }

    function add(perf as ByteArray, h as Number, ms as Number) as Void {
        if (ms < 0) {
            ms = 0;
        } else if (ms > 65535) {
            ms = 65535;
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
        var c = get(perf, at + 2 * b, 2);
        if (c < 65535) {
            set(perf, at + 2 * b, 2, c + 1);
        }
        set(perf, at + SUM, 4, get(perf, at + SUM, 4) + ms);
        if (ms > get(perf, at + MAX, 2)) {
            set(perf, at + MAX, 2, ms);
        }
    }

    // Per histogram: how many, the median and the 95th percentile as shown (see above; 0 for none), the
    // largest, and the seconds in all; then the reset's time and now's, and 1 when a count has stopped.
    function figures(perf as ByteArray, now as Number, reset as Number) as Array<Number> {
        var out = new [FIGURES] as Array<Number>;
        out[FULL] = 0;
        for (var h = 0; h < HISTS; h++) {
            var at = h * SIZE;
            var o = h * FIGS;
            var max = get(perf, at + MAX, 2);
            var n = 0;
            for (var b = 0; b < BUCKETS; b++) {
                var c = count(perf, h, b);
                n += c;
                if (c == 65535) {
                    out[FULL] = 1;
                }
            }
            out[o + N] = n;
            out[o + P50] = 0;
            out[o + P95] = 0;
            out[o + TOP] = max;
            out[o + SECONDS] = get(perf, at + SUM, 4) / 1000;
            var half = (n + 1) / 2;
            var most = (n * 95 + 99) / 100;
            var seen = 0;
            for (var b = 0; seen < most; b++) {
                seen += count(perf, h, b);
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
