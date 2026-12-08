import Toybox.Lang;


// One summary of a heart-rate history, as numbers: what DevStats keeps for each call and
// the measurements page shows (design/system-heart-rate.md, check B).
//
// Gone with check B answered (#78, the memory the page needed): the comparison of the two calls
// (S=A: they agree), the iterator's own getMin(), getMax() and oldest sample, and the memory a
// walk takes (+1.8 KB for the iterator); and the slot of the full walk, gone before (#15).
module Hist {

    enum {
        TIME,       // when the summary was taken, epoch seconds; 0 for never
        CODE,       // DevCalls code: did the call work, was the newest sample a value
        N,          // samples walked
        NO_WHEN,    // samples without a timestamp (ActivityMonitor's may have none)
        INVALID,    // samples with no value: null, or ActivityMonitor's 255
        OLDEST,     // the first timestamp, epoch seconds; 0 for none
        NEWEST,     // the last timestamp
        MEDIAN,     // median interval, seconds to the nearest 5; -1 for none
        MAX_GAP,    // the largest interval, seconds
        MAX_GAP_AT, // the timestamp that ended it
        MIN_GAP,    // the smallest interval, seconds; -1 for none
        GAPS,       // intervals over 150 s
        SHORT,      // intervals under 45 s: more than one entry a minute
        BACKWARDS,  // samples older than the one before
        LOW,        // lowest and highest valid value; 0 for none
        HIGH,
        SUM,        // of the valid values
        MS,         // wall time of the call and the walk
        SIZE
    }

    // The slots of DevStats.history.
    enum {
        SENSOR,     // SensorHistory.getHeartRateHistory, 360 samples at most, in one call
        MONITOR,    // ActivityMonitor.getHeartRateHistory, 360 at most, in one call
        SLOTS
    }

}


// Walks a history once, oldest first, keeping no sample: only running figures. Pure: the
// caller feeds it each sample's time and value, so a test can feed it anything.
class HistoryWalk {

    var n as Number = 0;
    var noWhen as Number = 0;
    var invalid as Number = 0;
    var oldest as Number = 0;
    var newest as Number = 0;
    var maxGap as Number = 0;
    var maxGapAt as Number = 0;
    var minGap as Number = -1;
    var gaps as Number = 0;
    var short as Number = 0;
    var backwards as Number = 0;
    var low as Number = 0;
    var high as Number = 0;
    var sum as Number = 0;
    // Whether the last sample fed had a value: with the oldest first, that is the newest.
    var lastHadValue as Boolean = false;

    // Check E's minutes (watch), or null: the walk holds them only while it lasts.
    var window as Array<Number>? = null;
    var windowTimes as Array<Number>? = null;
    var windowBase as Number = 0;
    // The history's shape (#107), fed the same samples, or null.
    var shape as HistoryShape? = null;

    private var _histogram as Array<Number>;

    // histogram is IntervalStats', cleared here.
    function initialize(histogram as Array<Number>) {
        IntervalStats.clear(histogram);
        _histogram = histogram;
    }

    // Has the walk note each minute's sample from epoch minute `base` on, for check E:
    // values[k] is the valid value of minute base + k and times[k] the sample's timestamp,
    // each 0 where the history has none. The caller clears both.
    function watch(values as Array<Number>, times as Array<Number>, base as Number) as Void {
        window = values;
        windowTimes = times;
        windowBase = base;
    }

    // when is epoch seconds or null; value is beats a minute, or null for an invalid sample.
    function add(when as Number?, value as Number?) as Void {
        var sh = shape;
        if (sh != null) {
            sh.add(when, value);
        }
        n += 1;
        if (value == null) {
            invalid += 1;
            lastHadValue = false;
        } else {
            lastHadValue = true;
            sum += value;
            if (low == 0 || value < low) {
                low = value;
            }
            if (value > high) {
                high = value;
            }
        }
        if (when == null) {
            noWhen += 1;
            return;
        }
        if (oldest == 0) {
            oldest = when;
        } else {
            var gap = when - newest;
            if (gap < 0) {
                backwards += 1;
            } else {
                IntervalStats.add(_histogram, gap);
                if (gap > maxGap) {
                    maxGap = gap;
                    maxGapAt = when;
                }
                if (minGap < 0 || gap < minGap) {
                    minGap = gap;
                }
                if (gap > 150) {
                    gaps += 1;
                } else if (gap < 45) {
                    short += 1;
                }
            }
        }
        newest = when;
        var values = window;
        var times = windowTimes;
        if (values != null && times != null) {
            var k = when / 60 - windowBase;
            if (k >= 0 && k < values.size()) {
                times[k] = when;
                values[k] = (value == null) ? 0 : value;
            }
        }
    }

    function median() as Number {
        return IntervalStats.median(_histogram);
    }

    // Writes the walk's figures into slot `slot` of h; the caller adds the rest.
    function into(h as Array<Number>, slot as Number) as Void {
        var at = slot * Hist.SIZE;
        h[at + Hist.N] = n;
        h[at + Hist.NO_WHEN] = noWhen;
        h[at + Hist.INVALID] = invalid;
        h[at + Hist.OLDEST] = oldest;
        h[at + Hist.NEWEST] = newest;
        h[at + Hist.MEDIAN] = median();
        h[at + Hist.MAX_GAP] = maxGap;
        h[at + Hist.MAX_GAP_AT] = maxGapAt;
        h[at + Hist.MIN_GAP] = minGap;
        h[at + Hist.GAPS] = gaps;
        h[at + Hist.SHORT] = short;
        h[at + Hist.BACKWARDS] = backwards;
        h[at + Hist.LOW] = low;
        h[at + Hist.HIGH] = high;
        h[at + Hist.SUM] = sum;
    }

}
