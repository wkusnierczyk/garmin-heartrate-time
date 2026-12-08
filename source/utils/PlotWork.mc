import Toybox.Lang;


// Where the plot data reads the stored minutes from: the recorder's pages, checked (Recorder.page),
// and in the tests made-up ones. A page is read at most once per update (PageCache).
class PageReader {

    function initialize() {
    }

    // Page p as stored, or null for none.
    function page(p as Number) as ByteArray? {
        return null;
    }

    // The byte of one minute: its heart rate, or 0.
    function minute(m as Number) as Number {
        var p = m / Page.MINUTES;
        var b = page(p);
        return (b == null) ? 0 : b[Page.HEAD + m - Page.first(p)];
    }

}


// The face's plot data kept up to date from the store (DESIGN.md §16.7): for the selected period's
// window, the mean of each bucket and a count of minutes per heart rate, and what they reflect.
//
// Invariant: the counts and the means reflect exactly the stored bytes of the minutes from `from`
// up to, not including, `upto`, as long as `t` equals the store's erasure count. A minute before the
// cursor is written only by a rescan, which raises "t" first (§16.4, #104): the face's own rescan
// hands its fills to fill() and the data takes the new "t"; any other is rebuilt. Nothing is erased
// without "t" raised first (§16.5), which the face checks before every step. `from` is the window's
// start, or later: the keep floor at the time the data was built, below which nothing is counted.
//
// Pure: the bytes come through a PageReader.
class PlotWork {

    // The plot data being kept: its window, means and counts (its totals are worked out when a copy
    // is handed to the plot, snapshot).
    var data as PlotData;
    var from as Number;
    var upto as Number;
    var t as Number;
    // The plot holds `data` (snapshot): it is copied before it next changes, so that the plot's
    // stays as it was drawn, and only one copy is kept while nothing changes (about 0.7 KB for the week).
    private var _shared as Boolean = false;

    function initialize(data as PlotData, from as Number, upto as Number, t as Number) {
        self.data = data;
        self.from = from;
        self.upto = upto;
        self.t = t;
    }

    // Whether the plot data of window a can be moved on to window b by sliding: the same period
    // and buckets, b later by whole buckets and by at most `most` minutes. The day moves at local
    // midnight, where its data starts again (a rebuild over the minutes since midnight).
    static function slideable(a as Period.Window, b as Period.Window, most as Number) as Boolean {
        var d = b.start - a.start;
        return a.period == b.period && a.len == b.len && a.n == b.n && a.period != Period.DAY
            && d > 0 && d <= most && d % a.len == 0;
    }

    // §16.7, step 1: the window moved on. The bytes of the minutes that left it are taken off the
    // counts (read before retention erases them), and the means move along.
    function slide(window as Period.Window, reader as PageReader) as Void {
        own();
        var old = data.window;
        var lo = (from > old.start) ? from : old.start;
        var hi = (window.start < upto) ? window.start : upto;
        var counts = data.counts;
        for (var m = lo; m < hi; m++) {
            var v = reader.minute(m);
            if (v > 0 && v < 255) {
                PlotData.down(counts, v);
            }
        }
        var shift = (window.start - old.start) / old.len;
        var means = data.means;
        var n = means.size();
        for (var k = 0; k < n; k++) {
            means[k] = (k + shift < n) ? means[k + shift] : 0;
        }
        data.window = window;
        if (from < window.start) {
            from = window.start;
        }
        if (upto < from) {
            upto = from;
        }
    }

    // §16.7, steps 2 and 3: the minutes from `upto` to the cursor are added to the counts, the
    // buckets they touch are worked out again from the pages, and `upto` becomes the cursor. Returns
    // how many minutes it went over.
    function add(cursor as Number, reader as PageReader) as Number {
        var w = data.window;
        var end = w.start + w.span();
        var lo = (upto > from) ? upto : from;
        var hi = (cursor < end) ? cursor : end;
        if (hi <= lo) {
            if (cursor > upto) {
                upto = cursor;
            }
            return 0;
        }
        own();
        var counts = data.counts;
        for (var m = lo; m < hi; m++) {
            var v = reader.minute(m);
            if (v > 0 && v < 255) {
                PlotData.up(counts, v);
            }
        }
        upto = cursor;
        var first = w.bucketOf(lo);
        var last = w.bucketOf(hi - 1);
        for (var k = first; k >= 0 && k <= last; k++) {
            data.means[k] = bucketMean(k, reader);
        }
        return hi - lo;
    }

    // #104: the minutes a rescan filled behind the cursor (a bit each from `lo`), each from 0 to a
    // heart rate: those before `upto` are counted and their buckets' means worked out again; add()
    // counts the others when it reaches them. Returns whether anything changed.
    function fill(fills as ByteArray, lo as Number, reader as PageReader) as Boolean {
        var w = data.window;
        var end = w.start + w.span();
        var hi = (upto < end) ? upto : end;
        var first = -1;
        var last = -1;
        var n = fills.size() * 8;
        for (var i = 0; i < n; i++) {
            if ((fills[i >> 3] & (1 << (i & 7))) == 0) {
                continue;
            }
            var m = lo + i;
            if (m < from || m >= hi) {
                continue;
            }
            if (first < 0) {
                own();
            }
            var v = reader.minute(m);
            if (v > 0 && v < 255) {
                PlotData.up(data.counts, v);
            }
            var k = w.bucketOf(m);
            if (first < 0 || k < first) {
                first = k;
            }
            if (k > last) {
                last = k;
            }
        }
        for (var k = first; first >= 0 && k <= last; k++) {
            data.means[k] = bucketMean(k, reader);
        }
        return first >= 0;
    }

    // The mean of bucket k over the minutes it counts, from the pages; 0 for none.
    function bucketMean(k as Number, reader as PageReader) as Number {
        var w = data.window;
        var lo = w.start + k * w.len;
        var hi = lo + w.len;
        if (lo < from) {
            lo = from;
        }
        if (hi > upto) {
            hi = upto;
        }
        var sum = 0;
        var n = 0;
        for (var m = lo; m < hi; m++) {
            var v = reader.minute(m);
            if (v > 0 && v < 255) {
                sum += v;
                n++;
            }
        }
        return (n == 0) ? 0 : PlotData.rounded(sum, n);
    }

    // The plot data for the plot, its totals worked out; off says Record history is off, for the
    // empty plot's text (§13). It is this object's own data, which it copies before it next
    // changes it (own).
    function snapshot(off as Boolean) as PlotData {
        if (_shared && data.off != off) {
            own();
        }
        data.off = off;
        data.finish();
        _shared = true;
        return data;
    }

    // A copy of the data to change, if the plot holds the one there is.
    private function own() as Void {
        if (!_shared) {
            return;
        }
        var copy = new PlotData(data.window);
        var means = data.means;
        for (var k = 0; k < means.size(); k++) {
            copy.means[k] = means[k];
        }
        var counts = data.counts;
        var into = copy.counts;
        for (var i = 0; i < PlotData.COUNTS; i++) {
            into[i] = counts[i];
        }
        data = copy;
        _shared = false;
    }

}


// A rebuild of the plot data from the pages (DESIGN.md §16.7, *Rebuild*): the minutes of the window,
// oldest first, at most `budget` an update. It fixes what it builds when it starts: the window W0,
// the cursor C0 and the erasure count T0, and counts only the minutes from the window's start (or
// the keep floor, if later) up to, not including, C0. While it runs the face holds its own
// retention back; if "t" moves (the service erased), the face starts it again.
//
// Pure: the bytes come through a PageReader.
//
// Light while it runs (#95): it builds into the plot data it will hand over, the means and the
// counts in bytes (PlotData), and keeps only the sum and the minutes of the bucket it is in, since
// it goes over the minutes in order and each bucket's minutes come together: a bucket's mean is
// written once its last minute is behind. For the week that is about 0.7 KB, where an Array of
// sums, one of minutes and one of 256 counts took about 3 KB.
class Rebuild {

    var window as Period.Window;
    var cursor as Number;
    var t as Number;
    var from as Number;
    // The next minute to scan, and where the scan ends.
    var next as Number;
    var end as Number;
    // How many steps it has taken, for the development build's figures.
    var steps as Number = 0;
    private var _data as PlotData;
    // The bucket being summed, -1 before the first minute, its sum and its minutes so far.
    private var _k as Number = -1;
    private var _sum as Number = 0;
    private var _n as Number = 0;

    function initialize(window as Period.Window, cursor as Number, t as Number, keep as Number) {
        self.window = window;
        self.cursor = cursor;
        self.t = t;
        from = (keep > window.start) ? keep : window.start;
        next = from;
        var windowEnd = window.start + window.span();
        end = (cursor < windowEnd) ? cursor : windowEnd;
        _data = new PlotData(window);
    }

    function done() as Boolean {
        return next >= end;
    }

    // One update's scan: up to `budget` minutes, a page at a time. Returns how many it went over.
    function step(reader as PageReader, budget as Number) as Number {
        steps++;
        var scanned = 0;
        var w = window;
        var len = w.len;
        var start = w.start;
        var counts = _data.counts;
        while (next < end && scanned < budget) {
            var p = next / Page.MINUTES;
            var first = Page.first(p);
            var stop = first + Page.MINUTES;
            if (stop > end) {
                stop = end;
            }
            if (stop > next + budget - scanned) {
                stop = next + budget - scanned;
            }
            var b = reader.page(p);
            if (b != null) {
                var k = (next - start) / len;
                var bucketEnd = start + (k + 1) * len;
                for (var m = next; m < stop; m++) {
                    if (m == bucketEnd) {
                        k++;
                        bucketEnd += len;
                    }
                    var v = b[Page.HEAD + m - first];
                    if (v > 0 && v < 255) {
                        if (k != _k) {
                            close();
                            _k = k;
                        }
                        _sum += v;
                        _n += 1;
                        // PlotData.up, written out: this loop is the rebuild's whole cost.
                        var i = 2 * v;
                        var c = counts[i] + 1;
                        if (c > 255) {
                            counts[i] = 0;
                            counts[i + 1] = counts[i + 1] + 1;
                        } else {
                            counts[i] = c;
                        }
                    }
                }
            }
            scanned += stop - next;
            next = stop;
        }
        return scanned;
    }

    // The bucket being summed is done: its mean, rounded, into the plot data.
    private function close() as Void {
        if (_n > 0) {
            _data.means[_k] = PlotData.rounded(_sum, _n);
        }
        _sum = 0;
        _n = 0;
    }

    // A heart rate's count so far.
    function count(v as Number) as Number {
        return _data.count(v);
    }

    // The plot data once done: exact for W0 to C0 under T0.
    function result() as PlotWork {
        close();
        return new PlotWork(_data, from, end, t);
    }
}
