using Toybox.Application;
using Toybox.Application.Properties;
using Toybox.Test;

import Toybox.Lang;


// The edition each build is, guarded twice: by Edition.isPremium(), which every feature
// asks, and by the one resource the builds are known to disagree on, the application name.
//
// Each build excludes the other builds' annotations by appending them to the exclusion
// list (lite.jungle, premium.jungle, dev.jungle). Each test below is annotated with one
// build and asserts that build's answers: compiled into another build's suite, it fails
// there, so no exclusion can be dropped quietly.
//
// Unit tests are stripped from a release build.
(:test :lite)
function liteIsNotPremium(logger as Test.Logger) as Boolean {
    Test.assertMessage(!Edition.isPremium(), "the Lite build is never Premium");
    Test.assertEqualMessage(
        Application.loadResource(Rez.Strings.AppName), "Heartrate Time",
        "a (:lite) declaration is compiled only into Lite, which is named Heartrate Time");
    return true;
}


(:test :premium)
function premiumIsPremium(logger as Test.Logger) as Boolean {
    Test.assertMessage(Edition.isPremium(), "the Premium build is always Premium");
    Test.assertEqualMessage(
        Application.loadResource(Rez.Strings.AppName), "Heartrate Time Premium",
        "a (:premium) declaration is compiled only into Premium, which is named Heartrate Time Premium");
    return true;
}


// The development build follows its switch, in both directions. The simulator keeps the
// property table across runs, so the value found is put back.
(:test :dev)
function theDevelopmentBuildFollowsItsSwitch(logger as Test.Logger) as Boolean {
    Test.assertEqualMessage(
        Application.loadResource(Rez.Strings.AppName), "Heartrate Time Dev",
        "a (:dev) declaration is compiled only into the development build, which is named Heartrate Time Dev");

    var before = PropertyUtils.getPropertyElseDefault(Edition.DEV_PREMIUM, "missing");
    Test.assertMessage(
        before instanceof Lang.Boolean,
        "devPremium is declared as a boolean in the development build, but got: " + before);

    Properties.setValue(Edition.DEV_PREMIUM, true);
    var on = Edition.isPremium();
    Properties.setValue(Edition.DEV_PREMIUM, false);
    var off = Edition.isPremium();
    Properties.setValue(Edition.DEV_PREMIUM, before as Lang.Boolean);

    Test.assertMessage(on, "with devPremium set, the development build is Premium");
    Test.assertMessage(!off, "with devPremium cleared, the development build is Lite");
    return true;
}
