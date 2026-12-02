using Toybox.Test;

import Toybox.Lang;


(:test)
class TimeTextTest {

    (:test)
    static function aTwentyFourHourWatchPadsTheHour(logger as Test.Logger) as Boolean {
        Test.assertEqual(TimeText.hoursAndMinutes(0, 0, true), "00:00");
        Test.assertEqual(TimeText.hoursAndMinutes(9, 5, true), "09:05");
        Test.assertEqual(TimeText.hoursAndMinutes(23, 59, true), "23:59");
        return true;
    }

    (:test)
    static function aTwelveHourWatchReadsTwelveAtMidnightAndNoon(logger as Test.Logger) as Boolean {
        Test.assertEqual(TimeText.hoursAndMinutes(0, 0, false), "12:00");
        Test.assertEqual(TimeText.hoursAndMinutes(12, 30, false), "12:30");
        Test.assertEqual(TimeText.hoursAndMinutes(9, 5, false), "9:05");
        Test.assertEqual(TimeText.hoursAndMinutes(13, 7, false), "1:07");
        Test.assertEqual(TimeText.hoursAndMinutes(23, 59, false), "11:59");
        return true;
    }

    (:test)
    static function theSecondsFollowTheTimeWithTwoDigits(logger as Test.Logger) as Boolean {
        Test.assertEqual(TimeText.seconds(0), ":00");
        Test.assertEqual(TimeText.seconds(7), ":07");
        Test.assertEqual(TimeText.seconds(59), ":59");
        return true;
    }

    (:test)
    static function noonAndAfterIsPm(logger as Test.Logger) as Boolean {
        Test.assertEqual(TimeText.meridiem(0), "AM");
        Test.assertEqual(TimeText.meridiem(11), "AM");
        Test.assertEqual(TimeText.meridiem(12), "PM");
        Test.assertEqual(TimeText.meridiem(23), "PM");
        return true;
    }

}
