using Toybox.Test;

import Toybox.Lang;


(:test)
class HeartRateTest {

    (:test)
    static function nothingBelowOneIsAReading(logger as Test.Logger) as Boolean {
        Test.assertMessage(HeartRate.valid(null) == null, "null is no reading");
        Test.assertMessage(HeartRate.valid(0) == null, "nor is 0");
        Test.assertMessage(HeartRate.valid(-1) == null, "nor a negative number");
        Test.assertMessage(HeartRate.valid(1) == 1, "1 is");
        Test.assertMessage(HeartRate.valid(72) == 72, "and 72");
        Test.assertMessage(HeartRate.valid(254) == 254, "and 254");
        Test.assertMessage(HeartRate.valid(255) == null, "255 is the history's invalid marker");
        Test.assertMessage(HeartRate.valid(300) == null, "and nothing above it is a heart rate");
        Test.assertMessage(HeartRate.fresh(255, 1000, 1000) == null, "an invalid sample of the history does not stand in");
        return true;
    }

    (:test)
    static function theHistoryIsReadAtMostOnceAMinute(logger as Test.Logger) as Boolean {
        Test.assertMessage(HeartRate.readDue(null, 1000), "never read: read now");
        Test.assertMessage(!HeartRate.readDue(1000, 1000), "just read");
        Test.assertMessage(!HeartRate.readDue(1000, 1059), "59 s on: not yet");
        Test.assertMessage(HeartRate.readDue(1000, 1060), "a minute on: again");
        Test.assertMessage(HeartRate.readDue(1000, 900), "the clock was set back: the last read does not hold it off");
        return true;
    }

    (:test)
    static function aSampleStandsInForThreeMinutes(logger as Test.Logger) as Boolean {
        Test.assertMessage(HeartRate.fresh(64, 1000, 1000) == 64, "a sample of this second");
        Test.assertMessage(HeartRate.fresh(64, 1000, 1180) == 64, "3 minutes old");
        Test.assertMessage(HeartRate.fresh(64, 1000, 1181) == null, "older than 3 minutes");
        Test.assertMessage(HeartRate.fresh(64, 1000, 999) == null, "dated after now");
        Test.assertMessage(HeartRate.fresh(null, 1000, 1000) == null, "an invalid sample");
        Test.assertMessage(HeartRate.fresh(0, 1000, 1000) == null, "a zero is not a reading");
        Test.assertMessage(HeartRate.fresh(64, null, 1000) == null, "no sample was read");
        return true;
    }

    (:test)
    static function noReadingIsTwoDashes(logger as Test.Logger) as Boolean {
        Test.assertEqual(HeartRate.text(null), "--");
        Test.assertEqual(HeartRate.text(58), "58");
        Test.assertEqual(HeartRate.text(142), "142");
        Test.assertEqualMessage(HeartRate.text(1200), "999", "never more than the three cells");
        return true;
    }

    // The source itself: whatever the simulator's sensor gives, the call returns and what it
    // returns is a reading or nothing.
    (:test)
    static function theSourceGivesAReadingOrNothing(logger as Test.Logger) as Boolean {
        var source = new HeartRateSource();
        var bpm = source.read();
        Test.assertMessage(bpm == null || bpm > 0, "a reading or null");
        var again = source.read();
        Test.assertMessage(again == null || again > 0, "and again, within the minute");
        logger.debug("the source read " + bpm + ", then " + again);
        return true;
    }

}
