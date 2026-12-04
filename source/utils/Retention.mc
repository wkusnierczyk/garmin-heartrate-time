import Toybox.Lang;


// How much of the recording an edition keeps (DESIGN.md §16.2, R4, R6): Lite the last 24 hours,
// Premium a week, each exactly the longest period it can show. The development build keeps
// Premium's week whatever its edition switch says (§19), so that flipping the switch changes what
// is drawn, not what is kept; Lite's retention is exercised by the unit tests, which make a Plan
// of either kind in any build.
//
// Pure, and (:background): the service applies the same retention.
(:background)
module Retention {

    // Whether this build keeps a week. A compile-time fact in each build, like Edition.isPremium
    // in the store builds, but not the development build's switch: see above.
    (:lite)
    function week() as Boolean {
        return false;
    }

    (:premium)
    function week() as Boolean {
        return true;
    }

    (:dev)
    function week() as Boolean {
        return true;
    }

    // §16.2's constants, and the floors worked out from them. All times are UTC minutes since the
    // epoch.
    class Plan {
        // RETAIN, the minutes kept; STEP, the bucket of the longest period; PAGES, the slots.
        var retain as Number;
        var step as Number;
        var pages as Number;

        function initialize(week as Boolean) {
            retain = week ? 10080 : 1440;
            step = week ? 60 : 15;
            pages = week ? 29 : 5;
        }

        // The first minute of the longest period's window at now: (floor(now / 15) - 95) * 15 in
        // Lite, (floor(now / 60) - 167) * 60 in Premium.
        function windowStart(now as Number) as Number {
            return (now / step - (retain / step - 1)) * step;
        }

        // keepFrom: nothing before it is kept. k is the keep floor ("k"), or null.
        function keepFrom(now as Number, k as Number?) as Number {
            var w = windowStart(now);
            return (k != null && k > w) ? k : w;
        }

        // copyFrom: nothing before it is copied from the system's history. c is the copy floor
        // ("c"), or null.
        function copyFrom(keep as Number, c as Number?) as Number {
            return (c != null && c > keep) ? c : keep;
        }

        // The slot that holds page p.
        function slot(p as Number) as Number {
            return p % pages;
        }
    }

}
