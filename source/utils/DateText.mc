using Toybox.Time;
using Toybox.Time.Gregorian;

import Toybox.Lang;


// The date as the face shows it (DESIGN.md §6.5): "WED 2 DEC", the weekday's three letters,
// the day without a leading zero and the month's three letters, upper case, in English on
// every watch. The labels' font holds exactly these letters (resources/fonts/charsets.json).
module DateText {

    const WEEKDAYS = ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"] as Array<String>;
    const MONTHS = ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"] as Array<String>;

    // dayOfWeek is 1 for Sunday to 7 for Saturday and month 1 to 12, as Gregorian.info gives
    // them with FORMAT_SHORT. A number outside its range is wrapped into it, not indexed.
    function format(dayOfWeek as Number, day as Number, month as Number) as String {
        return WEEKDAYS[wrap(dayOfWeek - 1, 7)] + " " + day.format("%d") + " " + MONTHS[wrap(month - 1, 12)];
    }

    // The date of a moment, made again only when the absolute minute changes. Keyed on the
    // absolute minute and not on the minute of the day: the date is drawn awake only, so a
    // last draw at 22:15 one day and the next at 22:15 the day after must not share a text.
    class Cache {
        private var _minute as Number = -1;
        private var _text as String = "";

        function initialize() {
        }

        function text(now as Time.Moment) as String {
            var minute = now.value() / 60;
            if (minute != _minute) {
                _minute = minute;
                var info = Gregorian.info(now, Time.FORMAT_SHORT);
                _text = format(info.day_of_week as Number, info.day, info.month as Number);
            }
            return _text;
        }
    }

    function wrap(i as Number, n as Number) as Number {
        var r = i % n;
        return (r < 0) ? r + n : r;
    }

}
