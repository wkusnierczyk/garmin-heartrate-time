using Toybox.System;
using Toybox.Time;
using Toybox.Time.Gregorian;

import Toybox.Lang;


// The capture build's read point (#21): source/Now.mc's functions, answered from the moment in
// Frame.mc and the day in Day.mc rather than from the watch. Compiled only through
// graphics.jungle, which also excludes source/Now.mc's (:live) definitions, and never shipped.
//
// Only the inputs are fixed. What is drawn comes from the face's own code in the real
// simulator, reading these exactly as it reads the watch: the line, the plot built by the face's
// PlotBuilder from minutes of heart rate, low / avg / high, and in always-on the face's own
// low-power scene and checkerboard.
module Now {

    // The moment, a real UTC instant. The capture runs the simulator at UTC (make-graphics.py
    // asks the container for it), so the local time, the plot's ends and the date are the
    // moment's wall-clock time.
    function moment() as Time.Moment {
        return new Time.Moment(Frame.MOMENT);
    }

    // The moment's hour, minute and second on the simulator's own ClockTime, which keeps its
    // time zone offset: the same zone Gregorian.info reads, so the clock and the plot agree.
    function clockTime() as System.ClockTime {
        var ct = System.getClockTime();
        var info = Gregorian.info(moment(), Time.FORMAT_SHORT);
        ct.hour = info.hour;
        ct.min = info.min;
        ct.sec = info.sec;
        return ct;
    }

    function is24Hour() as Boolean {
        return Frame.IS_24_HOUR;
    }

    // Always-on is the simulator's Display Mode, which cannot be set without its window: forced
    // here instead, through the same flag the sleep callbacks keep. Scene.choose reads it as on
    // the watch, and the low-power scene reads nothing else of the display mode.
    function asleep(flag as Boolean) as Boolean {
        return flag || Frame.ALWAYS_ON;
    }

    function plotSource() as PlotSource {
        return new CaptureSource();
    }

    function heartRateSource() as HeartRateSource {
        return new CaptureHeartRate();
    }

}


// The plot's input in the capture build: the fixed day of Day.mc, the same every day, as minutes
// of heart rate, given to the face's own PlotBuilder as HistorySource gives what it holds. The
// minute of the day is UTC's, which is the local one in the capture (Now.moment). One read,
// done at the first update; a minute of 0 is a gap (the watch off the wrist), as in the system's
// history.
class CaptureSource extends PlotSource {

    private var _read as Boolean = false;

    function initialize() {
        PlotSource.initialize();
    }

    function step(now as Number, due as Boolean) as Number {
        walked = 0;
        if (_read) {
            return IDLE;
        }
        _read = true;
        return DONE;
    }

    // The day before and the day of the window's current minute: every period up to the last 24
    // hours. PlotBuilder takes nothing after the current minute.
    function plotData(window as Period.Window) as PlotData? {
        if (!_read) {
            return null;
        }
        var b = new PlotBuilder(window);
        var today = (window.now / Day.MINUTES) * Day.MINUTES;
        built = 0;
        for (var midnight = today - Day.MINUTES; midnight <= today; midnight += Day.MINUTES) {
            for (var h = 0; h < Day.HOURS.size(); h++) {
                built += b.addBytes(Day.HOURS[h], midnight + h * 60);
            }
        }
        return b.finish();
    }

}


// The current heart rate in the capture build: the one Frame.mc names.
class CaptureHeartRate extends HeartRateSource {

    function initialize() {
        HeartRateSource.initialize();
    }

    function read() as Number? {
        return Frame.HEART_RATE;
    }

}
