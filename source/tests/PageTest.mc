using Toybox.Test;

import Toybox.Lang;


// A page's encoding and its check (DESIGN.md §16.2), and the retention's arithmetic: the windows,
// the floors and the slots, for Lite and for Premium whatever the build.
(:test)
class PageTest {

    static const NOW = 29936802;   // Wed 2 Dec 2026, 10:42 UTC
    static const P = 83157;        // NOW's page: minutes 29936520 to 29936879

    (:test)
    static function aPageReadsBackWhatWasWritten(logger as Test.Logger) as Boolean {
        var b = Page.make(P, 15);
        Test.assertEqualMessage(b.size(), 372, "372 bytes");
        Test.assertEqualMessage(Page.number(b), P, "its number, four bytes big-endian");
        Test.assertEqualMessage([b[0], b[1], b[2], b[3]].toString(), [0, 1, 68, 213].toString(), "83157 = 0x000144D5");
        Test.assertEqualMessage(Page.from(b), 15, "from");
        Test.assertEqualMessage(Page.upto(b), 0, "upto starts at 0");
        Page.setUpto(b, 283);
        Page.setFrom(b, 300);
        Test.assertEqualMessage(Page.upto(b), 283, "upto over a byte");
        Test.assertEqualMessage(Page.from(b), 300, "from over a byte");
        Test.assertEqualMessage([b[368], b[369], b[370], b[371]].toString(), [b[4], b[5], b[6], b[7]].toString(),
            "the second copy follows");
        Test.assertEqualMessage(Page.first(P), 29936520, "page P starts at P * 360");
        Test.assertEqualMessage(Page.HEAD + NOW - Page.first(P), 290, "NOW's byte is at 8 + 282");
        return true;
    }

    (:test)
    static function everySlotIsChecked(logger as Test.Logger) as Boolean {
        var b = Page.make(P, 0);
        Page.setUpto(b, 360);
        Test.assertEqualMessage(Page.check(b, P), Page.GOOD, "the page asked for");
        Test.assertEqualMessage(Page.check(b, P + 5), Page.STALE, "another page's remains");
        Test.assertEqualMessage(Page.check(null, P), Page.ABSENT, "nothing");
        Test.assertEqualMessage(Page.check("p2", P), Page.DAMAGED, "not a ByteArray");
        Test.assertEqualMessage(Page.check(b.slice(0, 371), P), Page.DAMAGED, "cut short");
        var torn = b.slice(0, null);
        torn[369] = 7;
        Test.assertEqualMessage(Page.check(torn, P), Page.DAMAGED, "the two copies differ");
        var over = b.slice(0, null);
        Page.setUpto(over, 361);
        Test.assertEqualMessage(Page.check(over, P), Page.DAMAGED, "an offset over 360, both copies alike");
        Test.assertMessage(Page.numberOf(b) == P && Page.numberOf(torn) == null, "numberOf: the page, or null");
        return true;
    }

    (:test)
    static function aSampleIsStoredAsOneByte(logger as Test.Logger) as Boolean {
        var cases = [[null, 0], [0, 0], [-3, 0], [1, 1], [60, 60], [254, 254], [255, 0], [256, 254], [300, 254]]
            as Array<[Number?, Number]>;
        for (var i = 0; i < cases.size(); i++) {
            Test.assertEqualMessage(Page.encode(cases[i][0]), cases[i][1], "encode " + cases[i][0]);
        }
        return true;
    }

    // §16.2's constants and windows: Lite's last 24 hours in quarter hours, Premium's week in hours.
    (:test)
    static function theWindowsAndTheFloors(logger as Test.Logger) as Boolean {
        var lite = new Retention.Plan(false);
        var week = new Retention.Plan(true);
        Test.assertMessage(lite.retain == 1440 && lite.step == 15 && lite.pages == 5, "Lite: 1,440 minutes, 15, 5 pages");
        Test.assertMessage(week.retain == 10080 && week.step == 60 && week.pages == 29, "Premium: 10,080, 60, 29 pages");
        Test.assertEqualMessage(lite.windowStart(NOW), (NOW / 15 - 95) * 15, "(floor(now / 15) - 95) * 15");
        Test.assertEqualMessage(NOW - lite.windowStart(NOW), 1437, "under 24 hours back, to the quarter hour");
        Test.assertEqualMessage(week.windowStart(NOW), (NOW / 60 - 167) * 60, "(floor(now / 60) - 167) * 60");
        Test.assertEqualMessage(lite.keepFrom(NOW, null), lite.windowStart(NOW), "no floor: the window");
        Test.assertEqualMessage(lite.keepFrom(NOW, NOW + 1), NOW + 1, "a later keep floor wins");
        Test.assertEqualMessage(lite.keepFrom(NOW, 5), lite.windowStart(NOW), "an older one does not");
        Test.assertEqualMessage(lite.copyFrom(NOW - 100, NOW - 50), NOW - 50, "the copy floor, when later");
        Test.assertEqualMessage(lite.copyFrom(NOW - 100, null), NOW - 100, "or keepFrom");
        Test.assertEqualMessage(lite.slot(P), 2, "83157 mod 5");
        Test.assertEqualMessage(week.slot(P), 14, "83157 mod 29");
        return true;
    }

    // Over two days, minute by minute: the window never touches more pages than there are slots,
    // no two of its pages share a slot, and the minutes a step takes out of the window lie in one
    // page (STEP divides 360 and the windows are aligned in UTC).
    (:test)
    static function aWindowFitsItsSlots(logger as Test.Logger) as Boolean {
        for (var w = 0; w < 2; w++) {
            var plan = new Retention.Plan(w == 1);
            var last = plan.windowStart(NOW);
            for (var now = NOW; now < NOW + 2 * 1440; now++) {
                var start = plan.windowStart(now);
                var pages = now / 360 - start / 360 + 1;
                if (pages > plan.pages) {
                    Test.assertMessage(false, "minute " + now + ": " + pages + " pages");
                    return false;
                }
                if (start != last) {
                    if (start - last != plan.step || last / 360 != (start - 1) / 360) {
                        Test.assertMessage(false, "minute " + now + ": the step from " + last + " to " + start);
                        return false;
                    }
                    last = start;
                }
            }
        }
        return true;
    }

}
