import Toybox.Lang;


// The current heart rate's decisions (DESIGN.md §6.6), apart from the calls that read it
// (source/HeartRateSource.mc): what counts as a reading, when the system's history may
// stand in for a missing one, and what is drawn.
module HeartRate {

    // The history is read at most once in this many seconds, and its newest sample stands
    // in for a missing current value while it is no older than MAX_AGE.
    const READ_INTERVAL = 60;
    const MAX_AGE = 180;

    // What is drawn when there is no reading.
    const NONE = "--";

    // A reading, or null: the calls give null off the wrist, nothing below 1 is a heart rate,
    // and 255 is the invalid-sample marker of the history calls (ActivityMonitor's
    // INVALID_HR_SAMPLE), so nothing from 255 up is one either.
    const INVALID = 255;

    function valid(bpm as Number?) as Number? {
        return (bpm != null && bpm > 0 && bpm < INVALID) ? bpm : null;
    }

    // Whether the history may be read again. lastRead and now are epoch seconds; a last read
    // in the future (the clock was set back) does not hold the next one off.
    function readDue(lastRead as Number?, now as Number) as Boolean {
        return lastRead == null || now - lastRead >= READ_INTERVAL || now < lastRead;
    }

    // The history's newest sample as a reading: only while it is valid and no more than
    // MAX_AGE seconds old. A sample dated after now is not trusted either.
    function fresh(bpm as Number?, takenAt as Number?, now as Number) as Number? {
        if (takenAt == null) {
            return null;
        }
        var age = now - takenAt;
        if (age < 0 || age > MAX_AGE) {
            return null;
        }
        return valid(bpm);
    }

    // The digits drawn, never more than three: the line is centred on them as drawn (#43).
    function text(bpm as Number?) as String {
        if (bpm == null) {
            return NONE;
        }
        return ((bpm > 999) ? 999 : bpm).format("%d");
    }

}
