using Toybox.System;
using Toybox.Time;
using Toybox.Time.Gregorian;

import Toybox.Lang;


// The capture build's read point (#21): source/Now.mc's functions, answered from the moment in
// Frame.mc and the day in Day.mc rather than from the watch. Compiled only through
// graphics.jungle, which also excludes source/Now.mc's (:live) definitions, and never shipped.
//
// Only the inputs are fixed. What is drawn comes from the face's own code in the real
// simulator, reading these exactly as it reads the watch: the line, the plot worked out by the
// face's own Rebuild from minutes of heart rate held as pages (CapturePages), low / avg / high, and
// in always-on the face's own low-power scene and checkerboard.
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


// The plot's input in the capture build: the fixed day of Day.mc, the same every day, for the day
// before and the day of the window's current minute, as the pages the recorder (#15) would hold;
// the face's own rebuild (Rebuild, PlotWork) works the plot data out from them. The minute of the
// day is UTC's, which is the local one in the capture (Now.moment). One read, done at the first
// update; a minute of 0 is a gap (the watch off the wrist).
class CaptureSource extends PlotSource {

    private var _read as Boolean = false;

    function initialize() {
        PlotSource.initialize();
    }

    function step(now as Number, due as Boolean, window as Period.Window) as Number {
        walked = 0;
        built = 0;
        if (_read) {
            return IDLE;
        }
        _read = true;
        return DONE;
    }

    // Every period up to the last 24 hours. Nothing after the current minute.
    function plotData(window as Period.Window) as PlotData? {
        if (!_read) {
            return null;
        }
        var scan = new Rebuild(window, window.now + 1, 0, window.start);
        var pages = new CapturePages(window.now);
        built = 0;
        while (!scan.done()) {
            built += scan.step(pages, Day.MINUTES);
        }
        return scan.result().snapshot(false);
    }

}


// Day.mc's day as pages: the day before and the day of `now`; nothing on any other day.
class CapturePages extends PageReader {

    private var _today as Number;

    function initialize(now as Number) {
        PageReader.initialize();
        _today = (now / Day.MINUTES) * Day.MINUTES;
    }

    function page(p as Number) as ByteArray? {
        var b = Page.make(p, 0);
        var first = Page.first(p);
        for (var i = 0; i < Page.MINUTES; i++) {
            var m = first + i;
            if (m >= _today - Day.MINUTES && m < _today + Day.MINUTES) {
                var dayMinute = m % Day.MINUTES;
                b[Page.HEAD + i] = Day.HOURS[dayMinute / 60][dayMinute % 60];
            }
        }
        return b;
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
