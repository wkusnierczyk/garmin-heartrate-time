import Toybox.Lang;


// Which edition this build behaves as. Every feature that differs between Lite and
// Premium asks Edition.isPremium(), and nothing else decides it.
//
// There are three declarations of it and each build compiles exactly one, picked by the
// annotation its jungle does not exclude:
//
//   lite.jungle      (:lite)      false, a compile-time fact
//   premium.jungle   (:premium)   true, a compile-time fact
//   dev.jungle       (:dev)       the devPremium property, the development build's
//                                 master switch (#29)
//
// A jungle that dropped an exclusion fails the build with a redefinition, and
// source/tests/EditionTest.mc checks the value in each build.
module Edition {

    (:lite)
    function isPremium() as Boolean {
        return false;
    }

    (:premium)
    function isPremium() as Boolean {
        return true;
    }

    // The property is declared in dev/resources-base/properties, on the development
    // build's resource path alone. Anything but true, a missing key included, is Lite.
    (:dev)
    function isPremium() as Boolean {
        var value = PropertyUtils.getPropertyElseDefault(DEV_PREMIUM, false);
        return (value instanceof Lang.Boolean) && value;
    }

    (:dev)
    const DEV_PREMIUM = "devPremium";

}
