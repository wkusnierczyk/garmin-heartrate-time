using Toybox.Test;

import Toybox.Lang;


// Premium's setting joins Lite's property table from premium/resources-base/properties,
// which is on the Premium and the development builds' resource paths: there each key
// resolves to a boolean. Their values are not asserted: the simulator keeps the table
// across runs.
(:test)
function premiumDeclaresTheDate(logger as Test.Logger) as Boolean {
    Test.assertMessage(
        PropertyUtils.getPropertyElseDefault(Settings.SHOW_DATE, "missing") instanceof Lang.Boolean,
        "showDate is declared as a boolean");
    Test.assertEqualMessage(PropertyUtils.getPropertyElseDefault("showSeconds", "missing"), "missing",
        "the seconds are gone (#43): no showSeconds property");
    return true;
}
