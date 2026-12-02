using Toybox.Test;

import Toybox.Lang;


// Premium's settings join Lite's property table from premium/resources-base/properties,
// which is on the Premium and the development builds' resource paths: there each key
// resolves to a boolean. Their values are not asserted: the simulator keeps the table
// across runs.
(:test)
function premiumDeclaresTheDateAndTheSeconds(logger as Test.Logger) as Boolean {
    Test.assertMessage(
        PropertyUtils.getPropertyElseDefault(Settings.SHOW_DATE, "missing") instanceof Lang.Boolean,
        "showDate is declared as a boolean");
    Test.assertMessage(
        PropertyUtils.getPropertyElseDefault(Settings.SHOW_SECONDS, "missing") instanceof Lang.Boolean,
        "showSeconds is declared as a boolean");
    return true;
}
