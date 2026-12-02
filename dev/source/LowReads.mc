import Toybox.Lang;


// Check E (design/system-heart-rate.md): is the current heart rate read in low power
// live? Counting how often it changes cannot tell, so each low-power read is compared with
// the history's sample of the minute before, of its own minute and of the minute after.
// While the heart rate rises or falls, a live value fits its own minute best, and a value
// one minute stale fits the minute before; the minute after is the control. Pure.
class LowReads {

    // Reads waiting for the history to reach the minute after them.
    const CAPACITY = 40;
    // The history minutes one scoring looks at: the reads' span, a minute each side.
    const WINDOW = 64;
    // The last pairs kept for the page: minute, the read, then the history's three values.
    const PAIRS = 4;
    const PAIR_SIZE = 5;

    enum {
        BEFORE_N, BEFORE_SUM, BEFORE_EXACT,
        OWN_N, OWN_SUM, OWN_EXACT,
        AFTER_N, AFTER_SUM, AFTER_EXACT,
        TOTALS
    }

    var minutes as Array<Number> = [] as Array<Number>;
    var values as Array<Number> = [] as Array<Number>;

    function initialize() {
    }

    // One read a minute: a second read of the same minute is ignored.
    function add(minute as Number, value as Number) as Void {
        var size = minutes.size();
        if (size > 0 && minutes[size - 1] == minute) {
            return;
        }
        if (size >= CAPACITY) {
            minutes = minutes.slice(1, null);
            values = values.slice(1, null);
        }
        minutes.add(minute);
        values.add(value);
    }

    // The first minute the history window must cover: the one before the oldest read.
    // 0 with no read waiting.
    function windowBase() as Number {
        return (minutes.size() > 0) ? minutes[0] - 1 : 0;
    }

    // Scores every read whose following minute the history has reached (newestMinute is
    // the history's newest sample's), adds to totals and pairs, and drops those reads.
    // window[k] is the history's value in minute base + k, 0 for none. Returns how many
    // reads were scored. A read older than the window is dropped unscored.
    function score(
        window as Array<Number>, base as Number, newestMinute as Number,
        totals as Array<Number>, pairs as Array<Number>
    ) as Number {
        var keptMinutes = [] as Array<Number>;
        var keptValues = [] as Array<Number>;
        var scored = 0;
        var size = minutes.size();
        for (var i = 0; i < size; i++) {
            var minute = minutes[i];
            var k = minute - base;
            if (k < 1) {
                continue;
            }
            if (minute + 1 > newestMinute || k + 1 >= window.size()) {
                keptMinutes.add(minute);
                keptValues.add(values[i]);
                continue;
            }
            var value = values[i];
            tally(totals, BEFORE_N, value, window[k - 1]);
            tally(totals, OWN_N, value, window[k]);
            tally(totals, AFTER_N, value, window[k + 1]);
            for (var j = 0; j < (PAIRS - 1) * PAIR_SIZE; j++) {
                pairs[j] = pairs[j + PAIR_SIZE];
            }
            var at = (PAIRS - 1) * PAIR_SIZE;
            pairs[at] = minute;
            pairs[at + 1] = value;
            pairs[at + 2] = window[k - 1];
            pairs[at + 3] = window[k];
            pairs[at + 4] = window[k + 1];
            scored += 1;
        }
        minutes = keptMinutes;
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
