using Toybox.System;
using Toybox.Time;

import Toybox.Lang;


// The face's one read point for what a store image has to fix (#21): the clock, the watch's 12
// or 24 hours, whether the watch is asleep, and where the plot and the current heart rate come
// from. Each definition here is annotated (:live) and answers from the watch, in every build
// but the capture.
//
// The capture build for make graphics (graphics.jungle) excludes (:live) and puts capture/ on
// the source path, whose Now.mc defines the same functions from the moment in capture/Frame.mc,
// with a fixed day of heart rate (capture/Day.mc) for the plot. It is fail-closed both ways:
// capture/ on any other build's path, or (:live) left in the capture build, stops the build with
// a redefinition in $.Now. The capture build is never shipped, and no edition jungle excludes
// (:live).
module Now {

    (:live)
    function clockTime() as System.ClockTime {
        return System.getClockTime();
    }

    (:live)
    function moment() as Time.Moment {
        return Time.now();
    }

    (:live)
    function is24Hour() as Boolean {
        return System.getDeviceSettings().is24Hour;
    }

    // Whether the face is to be taken as asleep, from the flag the sleep callbacks keep.
    (:live)
    function asleep(flag as Boolean) as Boolean {
        return flag;
    }

    // The plot's input: the face's own recording (#15), which the settings menu and the app's
    // callbacks reach through Recording.
    (:live)
    function plotSource() as PlotSource {
        var source = new RecorderSource(new StorageStore(), new SensorHistoryOpener());
        Recording.source = source;
        return source;
    }

    (:live)
    function heartRateSource() as HeartRateSource {
        return new HeartRateSource();
    }

}
