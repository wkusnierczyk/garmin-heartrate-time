import Toybox.Lang;


// The plot's input (DESIGN.md §16.7, the plot data): for the selected period's window, the mean
// of each bucket, 0 for an empty one, and a count of minutes per heart rate, 0 to 255. Every
// thing the plot draws follows from it: the timeline from the means; the lowest and the
// highest as the first and the last heart rate with a count, the average as the weighted mean,
// the scale of §7.3; the distribution's bands (#17) by summing counts.
//
// Where it comes from is a PlotSource's business (source/PlotSource.mc): the face's own recording
// (#15), kept up to date by PlotWork (source/utils/PlotWork.mc). Pure, so that a test can make one
// from any minutes.
class PlotData {

    // The bytes of the counts: two for each heart rate, 0 to 255.
    static const COUNTS = 512;

    var window as Period.Window;
    // One byte a bucket: the bucket's mean, rounded, or 0 when it has no minute (§7.2).
    var means as ByteArray;
    // Minutes per heart rate, two bytes each, low byte first: count(v) is how many minutes of the
    // window read v (a week is 10,080 minutes, well inside two bytes). Bytes rather than an Array
    // of 256 Numbers (#95): 512 bytes against about 1.3 KB, in every copy of the plot data.
    var counts as ByteArray;
    // Worked out from counts by finish(): the valid minutes, their sum, the lowest and the
    // highest heart rate (0 while there is none).
    var minutes as Number = 0;
    var sum as Number = 0;
    var lowest as Number = 0;
    var highest as Number = 0;
    // Record history is off (§17.3): an empty plot reads `recording is off` (§13).
    var off as Boolean = false;

    function initialize(window as Period.Window) {
        self.window = window;
        means = new [window.n]b;
        counts = new [COUNTS]b;
    }

    // The count of v in counts as PlotData keeps them.
    static function countOf(counts as ByteArray, v as Number) as Number {
        return counts[2 * v] + (counts[2 * v + 1] << 8);
    }

    // One minute more of v.
    static function up(counts as ByteArray, v as Number) as Void {
        var i = 2 * v;
        var c = counts[i] + 1;
        if (c > 255) {
            counts[i] = 0;
            counts[i + 1] = counts[i + 1] + 1;
        } else {
            counts[i] = c;
        }
    }

    // One minute less of v, which has one: a count of 0 stays 0 (it cannot happen while the plot
    // data's invariant holds), rather than wrap to 65,535.
    static function down(counts as ByteArray, v as Number) as Void {
        var i = 2 * v;
        var c = counts[i];
        if (c == 0) {
            if (counts[i + 1] == 0) {
                return;
            }
            counts[i] = 255;
            counts[i + 1] = counts[i + 1] - 1;
        } else {
            counts[i] = c - 1;
        }
    }

    // §13: no valid minute in the period.
    function isEmpty() as Boolean {
        return minutes == 0;
    }

    // The mean over the valid minutes, rounded to a whole number; 0 when there is none.
    function average() as Number {
        return (minutes == 0) ? 0 : PlotData.rounded(sum, minutes);
    }

    // The totals, from the counts.
    function finish() as Void {
        minutes = 0;
        sum = 0;
        lowest = 0;
        highest = 0;
        for (var v = 1; v < 256; v++) {
            var c = countOf(counts, v);
            if (c > 0) {
                if (lowest == 0) {
                    lowest = v;
                }
                highest = v;
                minutes += c;
                sum += c * v;
            }
        }
    }

    // Whether another plot data would draw the same: the same window, the same means, the same
    // totals and the same counts per heart rate. What the plot buffer is redrawn for when it is
    // not (§16.8). The counts too, for the distribution (#17): a window can swap minutes whose
    // means, totals and extremes all agree (85 and 95 out, 75 and 105 in) and still move
    // minutes between bands.
    function sameAs(other as PlotData?) as Boolean {
        if (other == null || !window.equals(other.window) || minutes != other.minutes || sum != other.sum
                || lowest != other.lowest || highest != other.highest || off != other.off) {
            return false;
        }
        var theirs = other.means;
        for (var k = 0; k < means.size(); k++) {
            if (means[k] != theirs[k]) {
                return false;
            }
        }
        var counted = other.counts;
        for (var v = lowest; v <= highest; v++) {
            if (countOf(counts, v) != countOf(counted, v)) {
                return false;
            }
        }
        return true;
    }

    // a / b rounded to the nearest whole number, halves up; b > 0, a >= 0.
    static function rounded(a as Number, b as Number) as Number {
        return (2 * a + b) / (2 * b);
    }

}


// Builds the plot data from samples, one value a minute (§7.2, §16.4): each sample's minute and
// value, newest first or oldest first, as a history gives them. A minute outside the window or
// after its current minute, and an invalid value (null, 0 or 255 and over), are skipped; so is a
// second sample of the minute whose value was just placed, so that a history with more than one
// entry a minute counts each minute once, its first valid sample as given, as the recorder
// keeps the first (§16.4, step 5). The tests' made-up sources build their plot data with it, and
// it is the tests' reference for what the face's own upkeep of the plot data (PlotWork) must give.
(:test)
class PlotBuilder {

    private var _data as PlotData;
    private var _sums as Array<Number>;
    private var _ns as Array<Number>;
    private var _last as Number = -1;

    function initialize(window as Period.Window) {
        _data = new PlotData(window);
        _sums = new [window.n] as Array<Number>;
        _ns = new [window.n] as Array<Number>;
        for (var k = 0; k < window.n; k++) {
            _sums[k] = 0;
            _ns[k] = 0;
        }
    }

    // A sample: its epoch minute and its value in beats a minute, or null for none.
    function add(minute as Number, value as Number?) as Void {
        if (minute == _last) {
            return;
        }
        var w = _data.window;
        if (minute > w.now) {
            return;
        }
        var k = w.bucketOf(minute);
        if (k < 0) {
            return;
        }
        if (value == null || value <= 0 || value >= 255) {
            return;
        }
        _last = minute;
        _sums[k] += value;
        _ns[k] += 1;
        PlotData.up(_data.counts, value);
    }

    // Minutes held as bytes, one a minute, values[i] the minute first + i, 0 for none: those
    // inside the window and not after its current minute are added. One pass, the bucket
    // carried along rather than worked out per minute, since it runs over up to 360 minutes in
    // one update. Returns how many minutes it went over.
    function addBytes(values as ByteArray, first as Number) as Number {
        var w = _data.window;
        var from = (first > w.start) ? first : w.start;
        var to = first + values.size() - 1;
        if (to > w.now) {
            to = w.now;
        }
        if (to > w.start + w.span() - 1) {
            to = w.start + w.span() - 1;
        }
        if (from > to) {
            return 0;
        }
        var len = w.len;
        var k = (from - w.start) / len;
        var next = w.start + (k + 1) * len;
        var counts = _data.counts;
        for (var m = from; m <= to; m++) {
            if (m == next) {
                k++;
                next += len;
            }
            var v = values[m - first];
            if (v > 0 && v < 255) {
                _sums[k] += v;
                _ns[k] += 1;
                PlotData.up(counts, v);
            }
        }
        return to - from + 1;
    }

    // The plot data, each bucket's mean worked out and the totals taken.
    function finish() as PlotData {
        var data = _data;
        for (var k = 0; k < data.window.n; k++) {
            var n = _ns[k];
            data.means[k] = (n == 0) ? 0 : PlotData.rounded(_sums[k], n);
        }
        data.finish();
        return data;
    }

}
