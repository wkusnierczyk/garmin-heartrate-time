import Toybox.Lang;


// Check E (design/system-heart-rate.md): is the current heart rate read in low power
// live? Counting how often it changes cannot tell, so each low-power read is compared with
// the history around it.
//
// The model. The history holds about one sample a minute, each with its own timestamp. A
// read is made at a second of its own, kept with it. Take the history sample NEAREST in
// time to the read, sample 0, the one before it, -1, the one before that, -2, and the one
// after, +1. While the heart rate rises or falls:
//
//   - a live read fits sample 0 best, being at most half a minute from it;
//   - a read about one minute old fits sample -1 best, and about two minutes old, -2;
//   - sample +1 is the control: if it fits best, it is the history that lags the read.
//
// With a steady heart rate all four fit alike and the check says nothing. Pure.
class LowReads {

    // Reads waiting for the history to pass the minute after their nearest sample.
    const CAPACITY = 40;
    // The history minutes one scoring looks at: the reads' span, and three minutes before.
    const WINDOW = 64;
    // The last pairs kept for the page.
    const PAIRS = 3;
    enum {
        PAIR_TIME,      // of the read, epoch seconds
        PAIR_VALUE,     // the read
        PAIR_MINUS_2,   // the history's samples -2, -1, 0 and +1; 0 for none
        PAIR_MINUS_1,
        PAIR_ZERO,
        PAIR_PLUS_1,
        PAIR_OFFSET,    // seconds from sample 0 to the read; negative: the read came first
        PAIR_SIZE
    }

    // For each of the four samples: pairs, the sum of the absolute differences in beats,
    // and the pairs that were equal. Then two more figures.
    enum {
        MINUS_2, MINUS_1 = 3, ZERO = 6, PLUS_1 = 9,
        OFFSET_SUM = 12,    // sum of the absolute seconds between a read and its sample 0
        UNPAIRED = 13,      // reads dropped: the history had no sample within a minute
        TOTALS = 14
    }

    var times as Array<Number> = [] as Array<Number>;
    var values as Array<Number> = [] as Array<Number>;

    function initialize() {
    }

    // One read a minute: a second read of the same minute is ignored.
    function add(time as Number, value as Number) as Void {
        var size = times.size();
        if (size > 0 && times[size - 1] / 60 == time / 60) {
            return;
        }
        if (size >= CAPACITY) {
            times = times.slice(1, null);
            values = values.slice(1, null);
        }
        times.add(time);
        values.add(value);
    }

    // The first minute the history window must cover: three before the oldest read's.
    // 0 with no read waiting.
    function windowBase() as Number {
        return (times.size() > 0) ? times[0] / 60 - 3 : 0;
    }

    // Scores every read whose sample +1 the history has had time to hold: its newest
    // sample, at newestTime, is past the minute after sample 0's. Adds to totals and pairs
    // and drops those reads. window[k] and windowTimes[k] are the value and the timestamp
    // of the history's sample in minute base + k, 0 for none. Returns how many reads were
    // scored; a read with no sample within a minute is dropped once the history is three
    // minutes past it.
    function score(
        window as Array<Number>, windowTimes as Array<Number>, base as Number, newestTime as Number,
        totals as Array<Number>, pairs as Array<Number>
    ) as Number {
        var keptTimes = [] as Array<Number>;
        var keptValues = [] as Array<Number>;
        var scored = 0;
        var size = times.size();
        for (var i = 0; i < size; i++) {
            var time = times[i];
            var value = values[i];
            var k = time / 60 - base;
            if (k < 3) {
                continue;
            }
            if (k + 2 >= window.size()) {
                keptTimes.add(time);
                keptValues.add(value);
                continue;
            }
            // Sample 0: the nearest in time of the minute before, the read's and the next.
            var nearest = -1;
            var distance = 0;
            for (var j = k - 1; j <= k + 1; j++) {
                if (windowTimes[j] != 0) {
                    var d = time - windowTimes[j];
                    if (d < 0) {
                        d = -d;
                    }
                    if (nearest < 0 || d < distance) {
                        nearest = j;
                        distance = d;
                    }
                }
            }
            if (nearest < 0) {
                if (newestTime > time + 180) {
                    totals[UNPAIRED] += 1;
                } else {
                    keptTimes.add(time);
                    keptValues.add(value);
                }
                continue;
            }
            if (newestTime < (base + nearest + 2) * 60) {
                keptTimes.add(time);
                keptValues.add(value);
                continue;
            }
            for (var j = (PAIRS - 1) * PAIR_SIZE - 1; j >= 0; j--) {
                pairs[j + PAIR_SIZE] = pairs[j];
            }
            pairs[PAIR_TIME] = time;
            pairs[PAIR_VALUE] = value;
            for (var g = 0; g < 4; g++) {
                var history = window[nearest - 2 + g];
                pairs[PAIR_MINUS_2 + g] = history;
                tally(totals, g * 3, value, history);
            }
            pairs[PAIR_OFFSET] = time - windowTimes[nearest];
            totals[OFFSET_SUM] += distance;
            scored += 1;
        }
        times = keptTimes;
        values = keptValues;
        return scored;
    }

    private function tally(totals as Array<Number>, at as Number, value as Number, history as Number) as Void {
        if (history <= 0) {
            return;
        }
        var difference = value - history;
        if (difference < 0) {
            difference = -difference;
        }
        totals[at] += 1;
        totals[at + 1] += difference;
        if (difference == 0) {
            totals[at + 2] += 1;
        }
    }

}
