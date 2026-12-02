using Toybox.Application.Properties;
using Toybox.Test;

import Toybox.Lang;


// Copied from Matrix Time, where the helper's documented contract is exactly what
// wkusnierczyk/garmin-matrix-time#91 found it could not honour: with no property table
// compiled in, Properties.getValue does not raise the InvalidKeyException the try/catch is
// written for. It fails a level lower down, with a system error no catch clause sees, and
// the app goes down with it.
//
// So these tests do not really test PropertyUtils.mc: they test that the resource
// resources/properties/properties.xml is there and declares a property. Delete it, or empty
// it out, and both tests below report ERROR rather than FAIL, because what they run into is
// not an assertion but the uncatchable failure itself (wkusnierczyk/garmin-matrix-time#93).
(:test)
class PropertyUtilsTest {

    // The schema marker declared in resources/properties/properties.xml, which exists only
    // so that a property table exists at all.
    static const MARKER = "settingsSchema";


    (:test)
    static function anUnknownPropertyFallsBackToTheDefault(logger as Test.Logger) as Boolean {
        Test.assertEqualMessage(
            PropertyUtils.getPropertyElseDefault("noSuchProperty", 42), 42,
            "an unknown key gives back the default");
        return true;
    }


    (:test)
    static function aDeclaredPropertyComesBackRatherThanTheDefault(logger as Test.Logger) as Boolean {
        // The marker's own value is not asserted: the simulator keeps the property table in
        // GARMIN/APPS/SETTINGS/<APPNAME>.SET across rebuilds and restarts, so a value written
        // there would outlive the declaration in the resource. What is asserted is that the
        // key resolves to the declared number rather than to the String handed in as the
        // default, which is what proves the table is there at all.
        var value = PropertyUtils.getPropertyElseDefault(MARKER, "the default, so the key did not resolve");
        Test.assertMessage(
            value instanceof Lang.Number,
            "the schema marker '" + MARKER + "' is declared and readable, but got: " + value);
        logger.debug("the property table is present: " + MARKER + " = " + value);
        return true;
    }


    // A missing key and a value of another type both read as the default: the marker is a
    // number, not a boolean.
    (:test)
    static function anOnOffSettingIsABooleanOrItsDefault(logger as Test.Logger) as Boolean {
        Test.assertEqual(PropertyUtils.getBoolean("noSuchProperty", true), true);
        Test.assertEqual(PropertyUtils.getBoolean("noSuchProperty", false), false);
        Test.assertEqualMessage(PropertyUtils.getBoolean(MARKER, true), true, "a number is not a boolean: the default");
        Test.assertEqualMessage(PropertyUtils.getBoolean(MARKER, false), false, "whichever the default is");
        return true;
    }

}
