import Toybox.Lang;


// Where the development build keeps its measurements (design/DESIGN.md, section 19): in
// Application.Storage under keys that begin with "x", which nothing of the recorder reads,
// sweeps or clears. The first seven are the design's; the rest hold what its table has no
// key for. (:background), because the service writes two of them and reads a third.
//
// tools/check-dev-leak.py looks for these in a store build, where none may be.
(:background)
module DevKeys {

    // Gone (#95): xa, check A's calls; xh, screen 13's summaries.
    // A watch that ran an earlier build keeps them in storage, unread.
    const MINUTES_ALL = "xu";   // distinct minutes with an onUpdate, per clock hour
    const MINUTES_ASLEEP = "xl";  // the same between onEnterSleep and onExitSleep
    const SERVICE_RUNS = "xb";  // the service's last eight runs, RUN_SIZE numbers each
    const COUNTERS = "xc";      // everything counted, as numbers
    const WATCHDOG = "xw";      // check F's bracket: the count being attempted, the last passed

    const HISTORY = "xn";       // the latest summary of each call, as numbers
    const MATCH = "xe";         // check E: totals and the last pairs
    const STARTS = "xr";        // when the face last started, newest last
    const PROBES = "xp";        // the watchdog step's figures
    const ERROR = "xm";         // the face's last error text, on screen 11 (screen 1 until #95)
    const FACE_BEAT = "xf";     // when the face last stored, for the service to read
    const SERVICE_BEAT = "xg";  // [run number, time] of the service's last run, for the face
    const SERVICE_ERROR = "xk"; // the service's last error text
    const READS = "xo";         // check E's low-power reads still waiting for the history
    const RECORDER_SERVICE = "xq";  // the service's last recorder run (#15), DevRecService.SIZE numbers
    // #107: the face's last three runs that filled minutes behind the cursor (written by its saves),
    // and the shape of the history at the face's last start or return (HistoryShape), for screen 13.
    const FACE_FILLS = "xy";
    const SHAPE = "xv";
    // #79: the update times and the recorder's runs (DevPerf), for screens 1 and 16, in three values
    // of DevPerf.PART numbers each, every one under the 372 bytes of a page (the largest value written
    // since the out-of-memory crash of 2026-12-04).
    const PERF = "xt";
    const PERF_2 = "xs";
    const PERF_3 = "xz";

    // The service's temporal event: every 2 hours (design/DESIGN.md, R11).
    const SERVICE_PERIOD = 7200;

    // One run of the service, as numbers. RUN_STAGE is how far the run got: it is stored
    // after every step, so a run that an error ended still says where.
    enum {
        RUN_SEQ,        // 1, 2, 3...
        RUN_TIME,       // epoch seconds
        RUN_STAGE,      // 1 started, 2 current value read, 3 SensorHistory, 4 ActivityMonitor,
                        // 5 memory read and the beat written, 9 finished (the property step too)
        RUN_LATE,       // seconds after the previous run's time plus the period; NONE on the first
        RUN_EVENT_AGE,  // seconds since Background.getLastTemporalEventTime(); NONE without one
        RUN_CURRENT,    // DevCalls code
        RUN_SENSOR,     // DevCalls code
        RUN_SENSOR_N,   // samples counted, 360 at most
        RUN_MONITOR,    // DevCalls code
        RUN_MONITOR_N,
        RUN_USED,       // System.getSystemStats(), read last
        RUN_FREE,
        RUN_TOTAL,
        RUN_STORE,      // 1 when Application.Storage could be read, 0 when the read threw
        RUN_FACE_AGE,   // seconds since the face's FACE_BEAT; NONE when the key was not there
        RUN_PROPERTIES, // 1 a property was read, plus 2 it was written back; 0 neither
        RUN_MS,         // wall time of the run so far
        RUN_SIZE
    }

    const RUNS_KEPT = 8;

}
