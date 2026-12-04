using Toybox.Background;
using Toybox.System;
using Toybox.Time;

import Toybox.Lang;


// The background service (DESIGN.md R11, §16.4, *When it runs*): every 2 hours, while this face is
// the selected one, it runs the recorder, with the full sweep of §16.5, and ends. It gives way to the
// face when the face's lease is younger than 10 minutes. On the owner's watch (2026-12-04) the face
// gets no onUpdate() at all in sleep mode and stops on a USB cable, while the service ran every 2
// hours on the dot and read 360 samples each time: so this is what records the night.
//
// The store builds' service. The development build's own (DevService) measures besides, and runs
// the recorder through run() below.
(:background)
class RecorderService extends System.ServiceDelegate {

    function initialize() {
        ServiceDelegate.initialize();
    }

    function onTemporalEvent() as Void {
        RecorderService.run(new StorageStore());
        Background.exit(null);
    }

    // One run of the recorder in the service: record, then retain with the sweep, then release
    // the lease. Returns the recorder, whose figures the development build stores.
    static function run(store as RecordStore) as Recorder {
        var rec = new Recorder(new Retention.Plan(Retention.week()), store, new SensorHistoryOpener(), true);
        var moment = Time.now().value();
        var now = moment / 60;
        var outcome = rec.record(now, moment, true, new PropertySwitches());
        if (outcome != Recorder.GAVE_WAY) {
            // Retention whether or not the copy could be written: its deletions need no free
            // memory, and R6 must hold (review of PR #74, finding 2).
            rec.retain(now, true, now + 1);
            rec.release();
        }
        return rec;
    }

}
