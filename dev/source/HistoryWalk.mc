import Toybox.Lang;


// One summary of a heart-rate history, as numbers: what DevStats keeps for each call and
// the measurements page shows (design/system-heart-rate.md, check B).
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
        SUM,        // of the valid values: compared between the two calls
        MEM_BEFORE, // used memory before the call
        MEM_ITERATOR,   // just after the iterator was returned
        MEM_PEAK,   // the highest seen, read after every sixteenth sample
        MEM_AFTER,  // after the walk, the iterator released
        MS,         // wall time of the call and the walk
        IT_OLDEST,  // the iterator's own getOldestSampleTime(); 0 for none
        IT_MIN,     // its getMin() and getMax(); NONE for null
        IT_MAX,
        SIZE
    }

    // The slots of DevStats.history.
    enum {
        SENSOR,     // SensorHistory.getHeartRateHistory, 360 samples at most
        MONITOR,    // ActivityMonitor.getHeartRateHistory, 360 at most
        FULL,       // SensorHistory with no period: the explicit step
        SLOTS
    }

    enum {
        UNKNOWN,    // one of the calls did not work, or was not made
        AGREE,
        DIFFER,
        SHIFTED     // a sample arrived between the two walks: not comparable
    }

    // Do the two calls return the same samples? h holds the slots, SIZE numbers each.
    function agree(h as Array<Number>, a as Number, b as Number) as Number {
        var x = a * SIZE;
        var y = b * SIZE;
        if (!DevCalls.worked(h[x + CODE]) || !DevCalls.worked(h[y + CODE])) {
            return UNKNOWN;
        }
        var timedX = h[x + NO_WHEN] < h[x + N];
        var timedY = h[y + NO_WHEN] < h[y + N];
        if (timedX && timedY && h[x + NEWEST] != h[y + NEWEST]) {
            return SHIFTED;
        }
        if (h[x + N] != h[y + N] || h[x + INVALID] != h[y + INVALID] || h[x + SUM] != h[y + SUM]) {
            return DIFFER;
        }
        if (timedX && timedY && h[x + OLDEST] != h[y + OLDEST]) {
            return DIFFER;
        }
        return AGREE;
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

    private var _histogram as Array<Number>;
    private var _window as Array<Number>?;
    private var _windowBase as Number;

    // histogram is IntervalStats', cleared here. window, if given, receives the value of
    // each minute from windowBase on (epoch minutes): window[k] is minute windowBase + k,
    // and stays 0 where the history has no valid sample. Check E reads it.
    function initialize(histogram as Array<Number>, window as Array<Number>?, windowBase as Number) {
        IntervalStats.clear(histogram);
        _histogram = histogram;
        _window = window;
        _windowBase = windowBase;
    }

    // when is epoch seconds or null; value is beats a minute, or null for an invalid sample.
    function add(when as Number?, value as Number?) as Void {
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
        var window = _window;
        if (window != null && value != null) {
            var k = when / 60 - _windowBase;
            if (k >= 0 && k < window.size()) {
                window[k] = value;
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
