import Toybox.Lang;


// The shape of the heart-rate history, for one short line of the device log and screen 13 (#107):
// what the history holds when the face starts, and when it is shown again after an activity. It
// follows the diagnostic HistoryDump of 2026-12-07 (#104), which logged every sample, a line each:
// 360 lines filled the log on their own. This keeps runs of minutes instead, and is fed by the
// SensorHistory summary's own walk (HistoryWalk.shape), so it walks nothing itself.
//
// Fed the samples oldest first. A minute with a value starts or extends a run of values; a stretch
// without one, HOLE minutes or longer, is a gap; a shorter one is counted into the values around it,
// except at either end, where it shows (at the newest, the minute in progress). A gap is entries with
// no value (`-`), minutes with no entry at all (`~`), or both. The runs are oldest first: `40v163` is
// 40 minutes with values, the highest 163; `-10` ten entries with no value; `~146` 146 minutes with
// no entry. They are laid out as they come in lines of at most WIDTH characters, the screen's, and
// the newest LINES lines are kept; `+3` in front says three older lines were left out. The counts
// (entries, values, their ages, the odd ones) are the summary's, logged on the line before.
// Pure: a test feeds it anything.
class HistoryShape {

    static const HOLE = 3;
    static const WIDTH = 20;
    static const LINES = 6;

    // The runs, oldest first, in lines; and the older lines left out.
    var lines as Array<String> = [] as Array<String>;
    var more as Number = 0;

    // The minute of the last timed entry, 0 for none. The run of values being built: its minutes and
    // its highest value; the stretch without a value since its last value: entries with none,
    // minutes with no entry.
    private var _prev as Number = 0;
    private var _len as Number = 0;
    private var _max as Number = 0;
    private var _null as Number = 0;
    private var _missing as Number = 0;

    function initialize() {
    }

    // when is epoch seconds or null; value is beats a minute, or null. An entry without a time, in a
    // minute already seen or older than the one before it is left out (the summary counts those).
    function add(when as Number?, value as Number?) as Void {
        if (when == null) {
            return;
        }
        var m = when / 60;
        if (_prev != 0) {
            if (m <= _prev) {
                return;
            }
            _missing += m - _prev - 1;
        }
        _prev = m;
        if (value == null) {
            _null++;
            return;
        }
        if (_null + _missing >= HOLE || _len == 0) {
            close();
        } else {
            _len += _null + _missing;
            _null = 0;
            _missing = 0;
        }
        _len++;
        if (value > _max) {
            _max = value;
        }
    }

    // The run of values, then the stretch without a value after it, laid out; once more at the end,
    // for the newest.
    function close() as Void {
        if (_len > 0) {
            push(_len + "v" + _max);
        }
        if (_null + _missing > 0) {
            push(((_null > 0) ? "-" + _null : "") + ((_missing > 0) ? "~" + _missing : ""));
        }
        _len = 0;
        _max = 0;
        _null = 0;
        _missing = 0;
    }

    private function push(run as String) as Void {
        var n = lines.size();
        if (n > 0 && lines[n - 1].length() + 1 + run.length() <= WIDTH) {
            lines[n - 1] += " " + run;
            return;
        }
        if (n >= LINES) {
            lines = lines.slice(1, null);
            more++;
        }
        lines.add(run);
    }

}
