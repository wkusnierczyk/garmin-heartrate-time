import Toybox.Lang;


// Distinct minutes with an onUpdate() per clock hour, in all and between onEnterSleep()
// and onExitSleep() (design/recording.md, M6; design/system-heart-rate.md, check D).
// Minutes, not calls: after a wrist raise onUpdate runs every second, so six glances would
// also give 60 calls. A slot never passes 60, and holds the most recent hour of that name:
// entering an hour clears its slot, so the table is the last 24 hours. Pure.
class MinuteCounts {

    var all as Array<Number>;
    var asleep as Array<Number>;
    // Local time in whole hours and minutes since the epoch; 0 before the first update.
    var lastHour as Number = 0;
    var lastMinute as Number = 0;
    var lastAsleepMinute as Number = 0;

    function initialize() {
        all = new [24] as Array<Number>;
        asleep = new [24] as Array<Number>;
        clear();
    }

    function clear() as Void {
        for (var i = 0; i < 24; i++) {
            all[i] = 0;
            asleep[i] = 0;
        }
        lastHour = 0;
        lastMinute = 0;
        lastAsleepMinute = 0;
    }

    // Called from every onUpdate with the local time in minutes since the epoch. True when
    // this is the first update of its minute.
    function tick(localMinute as Number, isAsleep as Boolean) as Boolean {
        var hour = localMinute / 60;
        var slot = hour % 24;
        var fresh = localMinute != lastMinute;
        if (fresh) {
            if (hour != lastHour) {
                // Clear this hour's slot and those of the hours nothing ran in.
                var skipped = hour - lastHour;
                if (skipped > 24 || skipped < 0) {
                    skipped = 24;
                }
                for (var i = 0; i < skipped; i++) {
                    var s = (slot - i + 24) % 24;
                    all[s] = 0;
                    asleep[s] = 0;
                }
                lastHour = hour;
            }
            lastMinute = localMinute;
            if (all[slot] < 60) {
                all[slot] += 1;
            }
        }
        if (isAsleep && localMinute != lastAsleepMinute) {
            lastAsleepMinute = localMinute;
            if (asleep[slot] < 60) {
                asleep[slot] += 1;
            }
        }
        return fresh;
    }

}
