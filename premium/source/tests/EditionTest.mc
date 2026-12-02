using Toybox.Application;
using Toybox.Test;

import Toybox.Lang;


// premium/source is on premium.jungle's and dev.jungle's sourcePath and on no other, so this
// file is compiled into the Premium and the development builds alone. It is here to prove
// exactly that, before any Premium feature has put code there: on Lite's path it would run
// in the Lite suite and fail on the Lite name.
(:test)
function premiumSourceStaysOutOfLite(logger as Test.Logger) as Boolean {
    Test.assertNotEqualMessage(
        Application.loadResource(Rez.Strings.AppName), "Heartrate Time",
        "premium/source is compiled only into Premium and the development build, neither named Heartrate Time");
    return true;
}
