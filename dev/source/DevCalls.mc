using Toybox.Activity;

import Toybox.Lang;


// How a guarded system call ended, and the one call both processes make the same way.
// (:background): the service uses it too.
(:background)
module DevCalls {

    // "The call worked" is OK_VALUE or OK_NO_VALUE: it returned without an error. Whether a
    // value was there is a second answer, kept apart: the current heart rate is validly
    // null off the wrist (design/DESIGN.md, section 20, question 1).
    enum {
        NOT_RUN,        // 0
        OK_VALUE,       // 1 the call worked and gave a number
        OK_NO_VALUE,    // 2 the call worked; no value was available
        NO_SYMBOL,      // 3 the module, the function or the field is not on this product
        RETURNED_NULL,  // 4 the call returned null where an object was due
        EXCEPTION       // 5 the call threw
    }

    // "No figure", in an array of numbers.
    const NONE = -99999;

    // The text of the last exception caught here, with the call's tag before it.
    var lastError as String? = null;

    // Activity.getActivityInfo().currentHeartRate: the value in beats a minute, or minus
    // one of the codes above when there is none.
    function current() as Number {
        try {
            if (!((Toybox has :Activity) && (Activity has :getActivityInfo))) {
                return -NO_SYMBOL;
            }
            // Declared never null in this SDK, and null in earlier ones: the cast keeps the check.
            var info = Activity.getActivityInfo() as Activity.Info?;
            if (info == null) {
                return -RETURNED_NULL;
            }
            var rate = info.currentHeartRate;
            if (rate == null || rate < 0) {
                return -OK_NO_VALUE;
            }
            return rate;
        } catch (e) {
            lastError = "cur: " + e.getErrorMessage();
            return -EXCEPTION;
        }
    }

    function codeOf(result as Number) as Number {
        return (result >= 0) ? OK_VALUE : -result;
    }

    function worked(code as Number) as Boolean {
        return code == OK_VALUE || code == OK_NO_VALUE;
    }

}
