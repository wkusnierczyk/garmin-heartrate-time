using Toybox.Test;

import Toybox.Lang;


// HistorySource (#16) read from made-up samples: the cap, the cursor, the steps of STEP
// samples, a sample without a time, the stop at the cursor or at what is held, a failed read.
(:test)
class PlotSourceTest {

    static const NOW = 29936802;   // Wed 2 Dec 2026, 10:42 UTC

    // A minute's sample at 30 s past it.
    static function at(minute as Number, value as Number?) as [Number?, Number?] {
        return [minute * 60 + 30, value];
    }

    // The newest `minutes` minutes before `now`, one sample each, newest first.
    static function history(now as Number, minutes as Number) as Array<[Number?, Number?]> {
        var out = [] as Array<[Number?, Number?]>;
        for (var m = now; m > now - minutes; m--) {
            out.add(at(m, 60 + m % 50));
        }
        return out;
    }

    (:test)
    static function theFirstReadIsCappedAndWalkedInSteps(logger as Test.Logger) as Boolean {
        var s = new FakeHistory(history(NOW, 600));
        Test.assertEqualMessage(s.step(NOW, true), PlotSource.WORKING, "360 samples: a first step");
        Test.assertEqualMessage(s.opened, 360, "asked for 360, never more");
        Test.assertEqualMessage(s.walked, 180, "180 a step");
        Test.assertMessage(s.plotData(Period.window(Period.LAST_24H, NOW, 0, 0)) == null, "nothing to draw before it ends");
        Test.assertEqualMessage(s.step(NOW, false), PlotSource.DONE, "the second step ends it, due or not");
        Test.assertEqualMessage(s.walked, 180, "the rest");
        var d = s.plotData(Period.window(Period.LAST_24H, NOW, 0, 0));
        Test.assertMessage(d != null && d.minutes == 360, "the last six hours, one value a minute");
        Test.assertEqualMessage(s.step(NOW, false), PlotSource.IDLE, "nothing due");
        return true;
    }

    (:test)
    static function aLaterReadStartsAtTheCursor(logger as Test.Logger) as Boolean {
        var s = new FakeHistory(history(NOW, 360));
        s.step(NOW, true);
        s.step(NOW, false);
        s.samples = history(NOW + 5, 365);
        Test.assertEqualMessage(s.step(NOW + 5, true), PlotSource.DONE, "five minutes later, in one step");
        Test.assertEqualMessage(s.opened, 6, "now - cursor + 2: the cursor is the minute after the newest sample");
        Test.assertEqualMessage(s.walked, 6, "it walks the five new minutes and stops at the first old one");
        var d = s.plotData(Period.window(Period.HOUR, NOW + 5, 0, 0));
        Test.assertMessage(d != null && d.minutes == 60, "a full hour");
        return true;
    }

    (:test)
    static function aSampleWithoutATimeIsSkipped(logger as Test.Logger) as Boolean {
        var samples = [at(NOW, 80), [null, 90] as [Number?, Number?], at(NOW + 3, 99), at(NOW - 1, null), at(NOW - 2, 70)]
            as Array<[Number?, Number?]>;
        var s = new FakeHistory(samples);
        Test.assertEqual(s.step(NOW, true), PlotSource.DONE);
        var d = s.plotData(Period.window(Period.HOUR, NOW, 0, 0)) as PlotData;
        Test.assertEqualMessage(d.minutes, 2, "80 and 70: no time, from the future and no value are not placed");
        Test.assertEqual(d.counts[90] + d.counts[99], 0);
        return true;
    }

    (:test)
    static function aFailedReadKeepsWhatIsHeld(logger as Test.Logger) as Boolean {
        var s = new FakeHistory(history(NOW, 60));
        s.step(NOW, true);
        s.fail = true;
        Test.assertEqualMessage(s.step(NOW + 5, true), PlotSource.FAILED, "the call is not to be had");
        var d = s.plotData(Period.window(Period.HOUR, NOW + 5, 0, 0)) as PlotData;
        Test.assertEqualMessage(d.minutes, 55, "the minutes held stand, the oldest five left the hour");
        s.fail = false;
        s.samples = history(NOW + 5, 65);
        Test.assertEqual(s.step(NOW + 5, true), PlotSource.DONE);
        Test.assertEqual((s.plotData(Period.window(Period.HOUR, NOW + 5, 0, 0)) as PlotData).minutes, 60);
        return true;
    }

    // What is held ends at now: a read after a long absence asks for 360 again, and only the
    // last 360 minutes are kept.
    (:test)
    static function whatIsHeldIsTheLastSixHours(logger as Test.Logger) as Boolean {
        var s = new FakeHistory(history(NOW, 360));
        s.step(NOW, true);
        s.step(NOW, false);
        s.samples = history(NOW + 600, 360);
        s.step(NOW + 600, true);
        Test.assertEqualMessage(s.opened, 360, "ten hours later: the cap");
        s.step(NOW + 600, false);
        var d = s.plotData(Period.window(Period.LAST_24H, NOW + 600, 0, 0)) as PlotData;
        Test.assertEqualMessage(d.minutes, 360, "six hours, not sixteen");
        return true;
    }

    // The clock set back after a read (Codex on PR #47): what is held is dropped, and the next
    // read asks for the full 360 again and refills the plot from what the history still has.
    (:test)
    static function aClockSetBackReloads(logger as Test.Logger) as Boolean {
        var s = new FakeHistory(history(NOW, 360));
        s.step(NOW, true);
        s.step(NOW, false);
        var back = NOW - 60;
        s.samples = history(back, 360);
        Test.assertEqualMessage(s.step(back, true), PlotSource.WORKING, "an hour back: a full read again");
        Test.assertEqualMessage(s.opened, 360, "asked for 360, not for two");
        s.step(back, false);
        var d = s.plotData(Period.window(Period.LAST_24H, back, 0, 0)) as PlotData;
        Test.assertEqualMessage(d.minutes, 360, "the plot refilled: six hours, not a minute or two");
        return true;
    }

}


// HistorySource with made-up samples in place of SensorHistory.
(:test)
class FakeHistory extends HistorySource {

    var samples as Array<[Number?, Number?]>;
    var opened as Number = 0;
    var fail as Boolean = false;

    function initialize(samples as Array<[Number?, Number?]>) {
        HistorySource.initialize();
        self.samples = samples;
    }

    function open(count as Number) as SampleIterator? {
        opened = count;
        return fail ? null : new FakeSamples(samples, count);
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
