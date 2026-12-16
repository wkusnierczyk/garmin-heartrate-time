using Toybox.Application.Storage;

import Toybox.Lang;


// The recorder's tests' stand-ins: a store in a dictionary, a made-up history and the two switches.


// Application.Storage as a dictionary. refuse makes every put of a key that begins with it fail
// (as the free-memory guard does), and the puts are counted.
(:test)
class FakeStore extends RecordStore {

    var values as Dictionary<String, Storage.ValueType> = {} as Dictionary<String, Storage.ValueType>;
    var refuse as String? = null;
    var puts as Number = 0;
    // The deletes made, as puts counts the writes.
    var removes as Number = 0;
    // The other process arriving: once a value is written under `arriveOn`, `arriveKey` is set to
    // `arriveValue`, as if written in between (once).
    var arriveOn as String? = null;
    var arriveKey as String = "";
    var arriveValue as Number = 0;
    // A history whose last iterator is watched: whether it was still held when a page was written.
    var watch as FakeHistory? = null;
    var heldAtWrite as Boolean = false;
    var refused as Number = 0;

    function initialize() {
        RecordStore.initialize();
    }

    // Another process's view of the same store: the same values, its own refusals.
    static function sharing(other as FakeStore) as FakeStore {
        var view = new FakeStore();
        view.values = other.values;
        return view;
    }

    // As Storage.getValue, a copy: changing what was read changes nothing stored.
    function get(key as String) as Storage.ValueType {
        var v = values.hasKey(key) ? values[key] : null;
        return (v instanceof Lang.ByteArray) ? (v as ByteArray).slice(0, null) : v;
    }

    function put(key as String, value as Storage.ValueType) as Boolean {
        var r = refuse;
        if (r != null && key.find(r) == 0) {
            refused++;
            return false;
        }
        puts++;
        var w = watch;
        if (w != null && key.find("p") == 0) {
            var it = w.lastSamples;
            if (it != null && it.stillAlive()) {
                heldAtWrite = true;
            }
        }
        // A stored ByteArray is a copy: what the caller changes afterwards is not stored.
        values[key] = (value instanceof Lang.ByteArray) ? (value as ByteArray).slice(0, null) : value;
        var a = arriveOn;
        if (a != null && key.equals(a)) {
            arriveOn = null;
            values[arriveKey] = arriveValue;
        }
        return true;
    }

    function remove(key as String) as Void {
        removes++;
        values.remove(key);
    }

    // A small value, for the tests' comparisons: a Number, or -1 for anything else.
    function numberAt(key as String) as Number {
        var v = get(key);
        return (v instanceof Lang.Number) ? v : -1;
    }

    // The byte stored for a minute, from whatever page is in its slot, or -1 for no page there.
    function minute(plan as Retention.Plan, m as Number) as Number {
        var p = m / Page.MINUTES;
        var v = get(Recorder.slotKey(plan.slot(p)));
        if (Page.check(v, p) != Page.GOOD) {
            return -1;
        }
        return (v as ByteArray)[Page.HEAD + m - Page.first(p)];
    }

    // The number of page slots holding anything.
    function pages(plan as Retention.Plan) as Number {
        var n = 0;
        for (var s = 0; s < plan.pages; s++) {
            if (get(Recorder.slotKey(s)) != null) {
                n++;
            }
        }
        return n;
    }

    // Whether any stored byte holds a heart rate of a minute before keep (R6).
    function anyBefore(plan as Retention.Plan, keep as Number) as Boolean {
        for (var s = 0; s < plan.pages; s++) {
            var v = get(Recorder.slotKey(s));
            var p = Page.numberOf(v);
            if (p == null) {
                continue;
            }
            var first = Page.first(p);
            if (first >= keep) {
                continue;
            }
            var b = v as ByteArray;
            for (var i = 0; i < Page.MINUTES && first + i < keep; i++) {
                if (b[Page.HEAD + i] != 0) {
                    return true;
                }
            }
        }
        return false;
    }

}


// The system's history: one sample a minute (`per` a minute when dense), for the `depth` minutes
// up to now, newest first, its value worked out from the minute; a minute in `missing` has no
// sample, one in `invalid` a sample with no value. opened is the count last asked for.
(:test)
class FakeHistory extends History {

    var now as Number = 0;
    var depth as Number = 360;
    var per as Number = 1;
    var opened as Number = 0;
    var fail as Boolean = false;
    // Minutes later than now in the history (a clock set back).
    var ahead as Number = 0;
    var offset as Number = 0;
    // Minutes the history holds no reading for, from holeFrom up to, not including, holeTo (#104:
    // the system fills an activity's minutes in later).
    var holeFrom as Number = 0;
    var holeTo as Number = 0;
    // The last iterator handed out, weakly: a test sees whether the recorder still holds it.
    var lastSamples as WeakReference? = null;

    function initialize(now as Number) {
        History.initialize();
        self.now = now;
    }

    static function value(m as Number) as Number? {
        if (m % 97 == 0) {
            return null;
        }
        return 45 + (m * 7) % 120;
    }

    function open(count as Number) as SampleIterator? {
        opened = count;
        if (fail) {
            return null;
        }
        var samples = [] as Array<[Number?, Number?]>;
        for (var m = now + ahead; m > now - depth && samples.size() < count; m--) {
            for (var j = 0; j < per && samples.size() < count; j++) {
                var v = (m >= holeFrom && m < holeTo) ? null : value(m + offset);
                samples.add([m * 60 + 5 + j * 20, v] as [Number?, Number?]);
            }
        }
        var it = new FakeSamples(samples, count);
        lastSamples = it.weak();
        return it;
    }

}


// The first `count` of a list of samples, as SensorHistory gives the newest `count`.
(:test)
class FakeSamples extends SampleIterator {

    private var _samples as Array<[Number?, Number?]>;
    private var _count as Number;
    private var _i as Number = 0;

    function initialize(samples as Array<[Number?, Number?]>, count as Number) {
        SampleIterator.initialize();
        _samples = samples;
        _count = count;
    }

    function next() as [Number?, Number?]? {
        if (_i >= _count || _i >= _samples.size()) {
            return null;
        }
        _i++;
        return _samples[_i - 1];
    }

}


// The two switches, and what the face did to them.
(:test)
class FakeSwitches extends Switches {

    var resets as Number = 0;
    var setTo as Number = -1;

    function initialize(record as Boolean, clear as Boolean) {
        Switches.initialize();
        self.record = record;
        self.clear = clear;
    }

    function resetClear() as Void {
        wrote = true;
        resets++;
        clear = false;
    }

    function setRecord(on as Boolean) as Void {
        wrote = true;
        setTo = on ? 1 : 0;
        record = on;
    }

}
