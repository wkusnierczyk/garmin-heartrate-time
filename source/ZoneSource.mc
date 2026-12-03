using Toybox.UserProfile;

import Toybox.Lang;


// The wearer's heart-rate zones (DESIGN.md §9.2), which the Zones colour set colours by:
// UserProfile.getHeartRateZones(HR_ZONE_SPORT_GENERIC), six thresholds. Read at start, after a
// change of the settings and once an hour, never stored; guarded by `has`, a null check and a
// catch. Colours.setZones falls back to Garmin's default for a maximum of 190 when this gives
// nothing usable.
module ZoneSource {

    function read() as Array<Number>? {
        try {
            if (!((Toybox has :UserProfile) && (UserProfile has :getHeartRateZones))) {
                return null;
            }
            var zones = UserProfile.getHeartRateZones(UserProfile.HR_ZONE_SPORT_GENERIC) as Array<Number>?;
            return zones;
        } catch (e) {
            return null;
        }
    }

}
