using Toybox.Test;
using Toybox.Time;
using Toybox.Time.Gregorian;

import Toybox.Lang;


(:test)
class DateTextTest {

    // Gregorian.info's numbers: Sunday is 1, January is 1.
    (:test)
    static function theDateIsWeekdayDayMonthInCapitals(logger as Test.Logger) as Boolean {
        Test.assertEqual(DateText.format(4, 2, 12), "WED 2 DEC");
        Test.assertEqual(DateText.format(1, 31, 1), "SUN 31 JAN");
        Test.assertEqual(DateText.format(7, 9, 5), "SAT 9 MAY");
        return true;
    }

    // Every name is three letters of the labels' font, so the date is never wider than
    // "WED 30 SEP" and never draws a glyph the font lacks.
    (:test)
    static function everyNameIsThreeCapitals(logger as Test.Logger) as Boolean {
        Test.assertEqual(DateText.WEEKDAYS.size(), 7);
        Test.assertEqual(DateText.MONTHS.size(), 12);
        var names = [] as Array<String>;
        names.addAll(DateText.WEEKDAYS);
        names.addAll(DateText.MONTHS);
        for (var i = 0; i < names.size(); i++) {
            var chars = names[i].toCharArray();
            var ok = chars.size() == 3;
            for (var j = 0; j < chars.size(); j++) {
                ok = ok && chars[j] >= 'A' && chars[j] <= 'Z';
            }
            if (!ok) {
                Test.assertMessage(false, names[i] + " is not three capitals");
            }
        }
        return true;
    }

    (:test)
    static function aNumberOutOfRangeIsWrappedNotIndexed(logger as Test.Logger) as Boolean {
        Test.assertEqual(DateText.format(8, 1, 13), "SUN 1 JAN");
        Test.assertEqual(DateText.format(0, 1, 0), "SAT 1 DEC");
        return true;
    }

    // The cache is keyed on the absolute minute: the same clock minute a day later, with no
    // draw in between, is a new date. Gregorian.moment is UTC and the text is local, so the
    // expected texts are formatted afresh rather than written out.
    (:test)
    static function theSameMinuteTheNextDayIsANewDate(logger as Test.Logger) as Boolean {
        var monday = Gregorian.moment({ :year => 2026, :month => 12, :day => 7, :hour => 12, :minute => 15 });
        var tuesday = monday.add(new Time.Duration(Gregorian.SECONDS_PER_DAY));
        var cache = new DateText.Cache();
        var first = cache.text(monday);
        var second = cache.text(tuesday);
        Test.assertEqualMessage(first, fresh(monday), "the first draw");
        Test.assertEqualMessage(second, fresh(tuesday), "a day later, at the same minute, the new day");
        Test.assertMessage(!first.equals(second), "and the two differ: " + first + ", " + second);
        Test.assertEqualMessage(cache.text(tuesday.add(new Time.Duration(30))), second, "within the minute, the same text");
        return true;
    }

    static function fresh(m as Time.Moment) as String {
        var i = Gregorian.info(m, Time.FORMAT_SHORT);
        return DateText.format(i.day_of_week as Number, i.day, i.month as Number);
    }

}
