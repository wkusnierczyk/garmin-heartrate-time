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
        SUM,        // of the valid values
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
        SENSOR,     // SensorHistory.getHeartRateHistory, 360 samples at most, in one call
        MONITOR,    // ActivityMonitor.getHeartRateHistory, 360 at most, in one call
        FULL,       // SensorHistory with no period, walked over several updates: the explicit step
        SLOTS
    }

    // What compare() says of the two calls. DIFFERENT comes with what differs, added:
    // DIFFERENT + COUNT + SUM is 13.
    enum {
        UNKNOWN = 0,    // one of the calls did not work, or was not made
        SAME = 1,
        NO_OVERLAP = 2, // the two walks share no stretch that can be compared
        DIFFERENT = 4,
        COUNT = 1,      // ... in the number of samples
        INVALID_COUNT = 2,  // ... in the number of invalid ones
        VALUES = 8      // ... in the sum of the values
    }

    // How many samples the first walk may have that the second, taken later, no longer
    // has: its head is kept to that depth.
    const HEAD = 4;

    // Do the two calls return the same samples? The walks are a moment apart, a minute in
    // low power, so the later one may hold newer samples and have lost the oldest: they
    // are compared over what both cover. `first` was walked first; `second` was bounded
    // (HistoryWalk.bound) to first's oldest and newest timestamps, so its in-bound figures
    // leave out what arrived since, and first's head gives back what second no longer
    // reaches. Returns [code, samples compared].
    function compare(first as HistoryWalk, second as HistoryWalk) as Array<Number> {
        var n = first.n;
        var invalid = first.invalid;
        var sum = first.sum;
        var otherN = second.inN;
        if (first.noWhen > 0 || second.noWhen > 0) {
            // Samples without a time cannot be placed: the whole walks are compared.
            otherN = second.n;
            return [verdict(n, invalid, sum, otherN, second.invalid, second.sum), otherN];
        }
        if (n == 0 || otherN == 0) {
            return [NO_OVERLAP, 0];
        }
        var dropped = 0;
        for (var i = 0; i < first.headCount; i++) {
            if (first.headTimes[i] < second.oldest) {
                dropped += 1;
                n -= 1;
                if (first.headValues[i] < 0) {
                    invalid -= 1;
                } else {
                    sum -= first.headValues[i];
                }
            }
        }
        if (dropped == HEAD && first.n > HEAD) {
            // More of the first walk is out of the second's reach than was kept.
            return [NO_OVERLAP, 0];
        }
        return [verdict(n, invalid, sum, otherN, second.inInvalid, second.inSum), otherN];
    }

    function verdict(
        n as Number, invalid as Number, sum as Number, otherN as Number, otherInvalid as Number, otherSum as Number
    ) as Number {
        var differs = 0;
        if (n != otherN) {
            differs += COUNT;
        }
        if (invalid != otherInvalid) {
            differs += INVALID_COUNT;
        }
        if (sum != otherSum) {
            differs += VALUES;
        }
        return (differs == 0) ? SAME : DIFFERENT + differs;
    }

}


// Walks a history once, oldest first, keeping no sample but the first few: only running
// figures. Pure: the caller feeds it each sample's time and value, so a test can feed it
// anything.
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

    // The first Hist.HEAD timed samples: time, and value or -1 for an invalid one.
    var headTimes as Array<Number> = [0, 0, 0, 0] as Array<Number>;
    var headValues as Array<Number> = [0, 0, 0, 0] as Array<Number>;
    var headCount as Number = 0;
    // The same figures over the timed samples within the bounds, when bound() set any.
    var inN as Number = 0;
    var inInvalid as Number = 0;
    var inSum as Number = 0;

    private var _histogram as Array<Number>;
    private var _lower as Number = 0;
    private var _upper as Number = 0;
    private var _window as Array<Number>?;
    private var _windowTimes as Array<Number>?;
    private var _windowBase as Number = 0;

    // histogram is IntervalStats', cleared here.
    function initialize(histogram as Array<Number>) {
        IntervalStats.clear(histogram);
        _histogram = histogram;
    }

    // Counts apart the samples timed from lower to upper, both included (epoch seconds).
    function bound(lower as Number, upper as Number) as Void {
        _lower = lower;
        _upper = upper;
    }

    // Has the walk note each minute's sample from epoch minute `base` on, for check E:
    // values[k] is the valid value of minute base + k and times[k] the sample's timestamp,
    // each 0 where the history has none. The caller clears both.
    function watch(values as Array<Number>, times as Array<Number>, base as Number) as Void {
        _window = values;
        _windowTimes = times;
        _windowBase = base;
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
        if (headCount < Hist.HEAD) {
            headTimes[headCount] = when;
            headValues[headCount] = (value == null) ? -1 : value;
            headCount += 1;
        }
        if (when >= _lower && when <= _upper) {
            inN += 1;
            if (value == null) {
                inInvalid += 1;
            } else {
                inSum += value;
            }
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
        var times = _windowTimes;
        if (window != null && times != null) {
            var k = when / 60 - _windowBase;
            if (k >= 0 && k < window.size()) {
                times[k] = when;
                window[k] = (value == null) ? 0 : value;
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
