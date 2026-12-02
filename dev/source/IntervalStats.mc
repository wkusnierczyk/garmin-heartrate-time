import Toybox.Lang;


// The intervals between history samples, as a histogram of 5-second buckets, so that a
// median needs no array of samples: 61 numbers, whatever the history's length. Pure.
module IntervalStats {

    const WIDTH = 5;
    // Bucket b holds the intervals nearest b * WIDTH seconds; the last one, 300 s and more.
    const BUCKETS = 61;

    function create() as Array<Number> {
        var histogram = new [BUCKETS] as Array<Number>;
        clear(histogram);
        return histogram;
    }

    function clear(histogram as Array<Number>) as Void {
        for (var i = 0; i < BUCKETS; i++) {
            histogram[i] = 0;
        }
    }

    function add(histogram as Array<Number>, seconds as Number) as Void {
        var bucket = (seconds + WIDTH / 2) / WIDTH;
        if (bucket < 0) {
            bucket = 0;
        } else if (bucket >= BUCKETS) {
            bucket = BUCKETS - 1;
        }
        histogram[bucket] += 1;
    }

    function count(histogram as Array<Number>) as Number {
        var total = 0;
        for (var i = 0; i < BUCKETS; i++) {
            total += histogram[i];
        }
        return total;
    }

    // The median interval in seconds, to the nearest 5 (the lower one of an even count), or
    // -1 with no interval. 300 means 300 s or more.
    function median(histogram as Array<Number>) as Number {
        var total = count(histogram);
        if (total == 0) {
            return -1;
        }
        var target = (total + 1) / 2;
        var seen = 0;
        for (var i = 0; i < BUCKETS; i++) {
            seen += histogram[i];
            if (seen >= target) {
                return i * WIDTH;
            }
        }
        return (BUCKETS - 1) * WIDTH;
    }

}
