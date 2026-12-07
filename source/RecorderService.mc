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
        RecorderService.run(new Retention.Plan(Retention.week()), new StorageStore(), new SensorHistoryOpener(),
            new PropertySwitches(), Time.now().value());
        Background.exit(null);
    }

    // One run of the recorder in the service: record, then, with the turn, retain with the sweep,
    // and release the lease. Everything it reads comes in, so that the tests run this very code
    // (second review, 3): the plan, the store, the history, the switches and the epoch second.
    // Returns the recorder, whose figures the development build stores.
    static function run(plan as Retention.Plan, store as RecordStore, history as History, switches as Switches,
                        moment as Number) as Recorder {
        var rec = new Recorder(plan, store, history, true);
        var now = moment / 60;
        // Every two hours, the whole six hours again (#104): minutes the system filled in since,
        // behind the cursor, are copied too.
        rec.rescan = true;
        rec.record(now, moment, true, switches);
        if (rec.turn) {
            // Retention whether or not the copy could be written: its deletions need no free
            // memory, and R6 must hold (first review, 2). Only with the turn: without it, the
            // sweep could delete a page the face has just written (second review, 2).
            rec.retain(now, true, now + 1);
            rec.release();
        }
        return rec;
    }

}
