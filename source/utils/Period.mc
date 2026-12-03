import Toybox.Lang;


// The plot's periods and their buckets (DESIGN.md §7.1): which minutes a period covers, how
// they fall into buckets, and when the plot's input is read again. Minutes are UTC epoch
// minutes, Time.now().value() / 60; the local times the day period needs are worked out by
// the caller (Plot) and handed in, so that everything here is arithmetic.
module Period {

    // The values of the `period` setting (§15.1).
    enum {
        HOUR,
        DAY,
        LAST_24H,
        WEEK
    }

    const DAY_MINUTES = 1440;

    // One period's window: the first minute, the bucket's length in minutes, the count of
    // buckets, and the current minute it was made for.
    class Window {
        var period as Number = LAST_24H;
        var start as Number = 0;
        var len as Number = 15;
        var n as Number = 96;
        var now as Number = 0;

        function initialize() {
        }

        // The minutes the window spans, start to the end of its last bucket.
        function span() as Number {
            return n * len;
        }

        // The bucket that holds a minute, or -1 for a minute outside the window.
        function bucketOf(minute as Number) as Number {
            if (minute < start) {
                return -1;
            }
            var k = (minute - start) / len;
            return (k < n) ? k : -1;
        }

        // The current, still open, bucket.
        function openBucket() as Number {
            return bucketOf(now);
        }

        function equals(other as Object?) as Boolean {
            if (!(other instanceof Window)) {
                return false;
            }
            var w = other as Window;
            return w.period == period && w.start == start && w.len == len && w.n == n;
        }
    }

    // §7.1, with `now` the current minute: the hour is the last 60 minutes ending with the
    // current one; the day the quarter hours since the last local midnight, dayStart, to the
    // next, dayEnd (§7.4: 92 or 100 of them on the days the clocks change); the last 24
    // hours the 96 quarter hours ending with the open one; the week the 168 hours ending with
    // the open one. The last two are aligned to UTC quarter hours and hours. Any other value
    // of period is the last 24 hours, the default.
    function window(period as Number, now as Number, dayStart as Number, dayEnd as Number) as Window {
        var w = new Window();
        w.now = now;
        if (period == HOUR) {
            w.period = HOUR;
            w.start = now - 59;
            w.len = 1;
            w.n = 60;
        } else if (period == DAY) {
            w.period = DAY;
            w.start = dayStart;
            w.len = 15;
            w.n = (dayEnd - dayStart) / 15;
            if (w.n < 1) {
                w.n = 96;
            }
        } else if (period == WEEK) {
            w.period = WEEK;
            w.start = (now / 60 - 167) * 60;
            w.len = 60;
            w.n = 168;
        } else {
            w.period = LAST_24H;
            w.start = (now / 15 - 95) * 15;
            w.len = 15;
            w.n = 96;
        }
        return w;
    }

    // A minute moved so that its local time of day is `want` (minutes after local midnight),
    // given that it reads `got`: by the shorter way round the clock, so that a guess made
    // with one day's offset is put right across a change of the clocks (§7.4). The caller
    // makes the guess, reads its local time with Gregorian.info and asks here.
    function adjust(minute as Number, want as Number, got as Number) as Number {
        var delta = (want - got) % DAY_MINUTES;
        if (delta < 0) {
            delta += DAY_MINUTES;
        }
        if (delta >= DAY_MINUTES / 2) {
            delta -= DAY_MINUTES;
        }
        return minute + delta;
    }

    // The local time of day of a UTC minute, in minutes after local midnight. Plot's answers
    // with Gregorian.info, a test's with a made-up zone; what is worked out from it here is then
    // arithmetic. That the watch's Gregorian.info applies the rules of the moment it is given,
    // not today's offset, is what the day across a change of the clocks rests on (§7.4, §20).
    class Clock {
        function initialize() {
        }

        function minuteOfDay(minute as Number) as Number {
            return ((minute % DAY_MINUTES) + DAY_MINUTES) % DAY_MINUTES;
        }
    }

    // The local day that holds `now` (§7.4): [its first minute, the next local midnight, and the
    // local 06:00, 12:00 and 18:00 between them]. Each is a guess one day's length or a quarter
    // of it on, put right by the local time it reads, so that on the day the clocks change the
    // day is 23 or 25 hours long and the marks stand at the local times, wherever they fall.
    function day(now as Number, clock as Clock) as Array<Number> {
        var guess = now - clock.minuteOfDay(now);
        var start = adjust(guess, 0, clock.minuteOfDay(guess));
        var end = start + DAY_MINUTES;
        end = adjust(end, 0, clock.minuteOfDay(end));
        var out = [start, end, 0, 0, 0] as Array<Number>;
        for (var i = 1; i <= 3; i++) {
            var m = start + 360 * i;
            out[1 + i] = adjust(m, 360 * i, clock.minuteOfDay(m));
        }
        return out;
    }

    // The local midnights strictly inside a span (the week's marks, §8.1): each a day after the
    // last, put right by the local time it reads, so that a change of the clocks inside the
    // week moves the marks after it.
    function midnights(start as Number, end as Number, clock as Clock) as Array<Number> {
        var out = [] as Array<Number>;
        var m = start + DAY_MINUTES - clock.minuteOfDay(start);
        m = adjust(m, 0, clock.minuteOfDay(m));
        while (m < end) {
            if (m > start) {
                out.add(m);
            }
            var next = m + DAY_MINUTES;
            m = adjust(next, 0, clock.minuteOfDay(next));
        }
        return out;
    }

    // Whether the plot's input is read again at this minute (§16.4, *When it runs*, which the
    // system-history source of #16 follows until the recorder, #15, replaces it): at every
    // fifth minute of the hour, and at every minute with the hour period, whose window moves
    // every minute. lastRead is the minute of the last read, or null for none yet.
    function readDue(lastRead as Number?, now as Number, period as Number) as Boolean {
        if (lastRead == null || now < lastRead) {
            return true;
        }
        var step = (period == HOUR) ? 1 : 5;
        return now / step != lastRead / step;
    }

}
