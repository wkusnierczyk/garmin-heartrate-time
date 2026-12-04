using Toybox.Math;

import Toybox.Lang;


// The face's colours (DESIGN.md §10): the fixed ones, and the colour of a heart rate in each
// set. A 64-colour MIP screen is asked only for colours of its palette (every channel 00, 55,
// AA or FF), chosen here, since the device rounds any other colour and not as one would
// choose; so a ramp becomes steps there.
module Colours {

    // The values of the `colours` setting (§15.1). Lite has Ember only (Settings.derive).
    enum {
        EMBER,
        ZONES,
        ICE,
        MONO
    }

    const BLACK = 0x000000;
    const WHITE = 0xFFFFFF;         // the time, the heart rate
    const DIM = 0x8F9A94;           // labels, the date and the axis's texts
    const DIM_MIP = 0xAAAAAA;
    const NO_RATE = 0x777777;       // the dashes of a missing heart rate
    const NO_RATE_MIP = 0xAAAAAA;
    const NO_HEART = 0x555555;      // its heart, on both display types
    const ALWAYS_ON = 0x8A8A8A;     // the always-on time and the plot's line
    const TICK = 0x5F6763;          // ticks, disks, the ruler
    const BASELINE = 0x3A3F3C;      // the baseline and the base arc
    const BASELINE_AOD = 0x2A2A2A;  // the same, in always-on
    const LINES_MIP = 0x555555;     // all of those on MIP (§10.3)
    // The day's "now" mark (#75): a red disk, the red of the highest's symbol; on MIP the
    // palette's red.
    const NOW = 0xFF3B30;
    const NOW_MIP = 0xFF0000;
    // Low / avg / high (§10.2, §10.3, #48): the values, the unlit bars, and the lit bar coloured
    // (Premium), by item: green for the lowest, yellow for the average, red for the highest.
    // Uncoloured, the lit bar is white on both display types.
    const STAT_VALUE = 0xDFE5E1;
    const STAT_VALUE_MIP = 0xFFFFFF;
    const STAT_UNLIT = 0x4A4F4C;
    const STAT_LIT = [0x4CD964, 0xFFD60A, 0xFF3B30] as Array<Number>;
    const STAT_LIT_MIP = [0x00AA00, 0xFFFF00, 0xFF0000] as Array<Number>;

    // §10.4: the curve's fill is its segment's colour at 26 %, over black, drawn opaque.
    const FILL = 0.26;

    // §10.1: the ramps, from 45 bpm and below to 175 bpm and above, interpolated channel by
    // channel between equally spaced stops.
    const RAMP_LOW = 45;
    const RAMP_SPAN = 130;
    // Ember: dim amber, through orange, to bright red.
    const EMBER_STOPS = [0x6B5A1E, 0xC9A227, 0xFF9F1C, 0xFF5A1F, 0xFF2D2D] as Array<Number>;
    const ICE_STOPS = [0x12305C, 0x1565C0, 0x29B6F6, 0x80DEEA, 0xE8FBFF] as Array<Number>;
    const MONO_STOPS = [0x4A4A4A, 0x9A9A9A, 0xFFFFFF] as Array<Number>;
    // Zones: Garmin's colours, below zone 1 and zones 1 to 5; on MIP their palette steps.
    const ZONE_COLOURS = [0x6E6E6E, 0xB4B4B4, 0x2F8FFF, 0x4CD964, 0xFF9500, 0xFF3B30] as Array<Number>;
    const ZONE_COLOURS_MIP = [0x555555, 0xAAAAAA, 0x00AAFF, 0x00AA00, 0xFFAA00, 0xFF0000] as Array<Number>;
    // §10.3: the other ramps' steps on MIP, a step's lower limit beside its colour.
    const ICE_MIP_LIMITS = [61, 94, 126, 159] as Array<Number>;
    const ICE_MIP = [0x0055AA, 0x00AAFF, 0x55FFFF, 0xAAFFFF, 0xFFFFFF] as Array<Number>;
    const MONO_MIP_LIMITS = [78, 143] as Array<Number>;
    const MONO_MIP = [0x555555, 0xAAAAAA, 0xFFFFFF] as Array<Number>;

    // §9.2: the wearer's zones, as UserProfile.getHeartRateZones gives them: the minimum of
    // zone 1, then the maximum of each of zones 1 to 5. Until the face reads them (setZones),
    // and whenever the call gives nothing usable, a maximum of 190 with the zones from 50, 60,
    // 70, 80 and 90 % of it, as Garmin's default.
    const DEFAULT_ZONES = [95, 114, 133, 152, 171, 190] as Array<Number>;
    var zones as Array<Number> = DEFAULT_ZONES;

    function dim(mip as Boolean) as Number {
        return mip ? DIM_MIP : DIM;
    }

    function noRate(mip as Boolean) as Number {
        return mip ? NO_RATE_MIP : NO_RATE;
    }

    function tick(mip as Boolean) as Number {
        return mip ? LINES_MIP : TICK;
    }

    function baseline(mip as Boolean) as Number {
        return mip ? LINES_MIP : BASELINE;
    }

    function now(mip as Boolean) as Number {
        return mip ? NOW_MIP : NOW;
    }

    function statValue(mip as Boolean) as Number {
        return mip ? STAT_VALUE_MIP : STAT_VALUE;
    }

    function statUnlit(mip as Boolean) as Number {
        return mip ? LINES_MIP : STAT_UNLIT;
    }

    // The lit bar of an item (Stats.LOWEST, AVERAGE, HIGHEST): white, or its colour when the
    // symbols are coloured (the colours are on the symbols only, never on the values).
    function statLit(item as Number, coloured as Boolean, mip as Boolean) as Number {
        if (!coloured) {
            return WHITE;
        }
        return mip ? STAT_LIT_MIP[item] : STAT_LIT[item];
    }

    // The zones to colour by: the wearer's, if they are six increasing heart rates; the
    // default otherwise.
    // The array is kept while the values are the same, so that what was drawn with it is not
    // drawn again for nothing.
    function setZones(z as Array<Number>?) as Void {
        var next = usable(z) ? z as Array<Number> : DEFAULT_ZONES;
        if (!sameZones(next, zones)) {
            zones = next;
        }
    }

    // Whether two sets of zones hold the same values.
    function sameZones(a as Array<Number>?, b as Array<Number>?) as Boolean {
        if (a == null || b == null) {
            return a == b;
        }
        if (a.size() != b.size()) {
            return false;
        }
        for (var i = 0; i < a.size(); i++) {
            if (a[i] != b[i]) {
                return false;
            }
        }
        return true;
    }

    function usable(z as Array<Number>?) as Boolean {
        if (z == null || z.size() != 6) {
            return false;
        }
        for (var i = 0; i < 6; i++) {
            if (!(z[i] instanceof Lang.Number) || z[i] <= 0 || z[i] >= 255 || (i > 0 && z[i] <= z[i - 1])) {
                return false;
            }
        }
        return true;
    }

    // §9.2: the zone of a heart rate, 0 below zone 1 to 5, given the six thresholds: zone 1
    // from z[0] up to z[1], zone k above z[k - 1] up to z[k], zone 5 above z[4], however high.
    function zoneOf(bpm as Number, z as Array<Number>) as Number {
        if (bpm < z[0]) {
            return 0;
        }
        for (var k = 1; k < 5; k++) {
            if (bpm <= z[k]) {
                return k;
            }
        }
        return 5;
    }

    // The colour of a heart rate in a colour set, or the grey heart's when there is none,
    // with the zones setZones was given.
    function heartRate(bpm as Number?, set as Number, mip as Boolean) as Number {
        if (bpm == null) {
            return NO_HEART;
        }
        return of(bpm, set, mip, zones);
    }

    // The colour of a heart rate in a set (§10.1, and on MIP §10.3). A set outside the list is
    // Ember.
    function of(bpm as Number, set as Number, mip as Boolean, z as Array<Number>) as Number {
        if (set == ZONES) {
            return (mip ? ZONE_COLOURS_MIP : ZONE_COLOURS)[zoneOf(bpm, z)];
        }
        if (set == ICE) {
            return mip ? step(bpm, ICE_MIP_LIMITS, ICE_MIP) : ramp(bpm, ICE_STOPS);
        }
        if (set == MONO) {
            return mip ? step(bpm, MONO_MIP_LIMITS, MONO_MIP) : ramp(bpm, MONO_STOPS);
        }
        return mip ? emberMip(bpm) : ramp(bpm, EMBER_STOPS);
    }

    // §10.3: Ember's four steps on MIP. Its low end is AA5500 and not the nearer 555500,
    // which a reflective screen would lose in daylight.
    function emberMip(bpm as Number) as Number {
        return step(bpm, [70, 110, 150] as Array<Number>, [0xAA5500, 0xFFAA00, 0xFF5500, 0xFF0000] as Array<Number>);
    }

    // The colour of the step a heart rate falls in: colours[i] from limits[i - 1] up to, not
    // including, limits[i].
    function step(bpm as Number, limits as Array<Number>, colours as Array<Number>) as Number {
        var i = 0;
        while (i < limits.size() && bpm >= limits[i]) {
            i++;
        }
        return colours[i];
    }

    // §10.1, as the simulator's col(): t = (bpm - 45) / 130 clamped to 0 ... 1, and the
    // colour linear between the two stops around it, each channel on its own.
    function ramp(bpm as Number, stops as Array<Number>) as Number {
        var t = (bpm - RAMP_LOW).toFloat() / RAMP_SPAN;
        if (t < 0.0) {
            t = 0.0;
        } else if (t > 0.9999) {
            t = 0.9999;
        }
        t *= stops.size() - 1;
        var i = t.toNumber();
        var f = t - i;
        var a = stops[i];
        var b = stops[i + 1];
        var out = 0;
        for (var shift = 16; shift >= 0; shift -= 8) {
            var ca = (a >> shift) & 0xFF;
            var cb = (b >> shift) & 0xFF;
            out = (out << 8) | Math.round(ca + (cb - ca) * f).toNumber();
        }
        return out;
    }

    // The colours of the heart rates 0 to 255 in one set, and their fills, worked out once each
    // and kept while the set, the display type and the zones stay: a redraw of 168 buckets asks
    // for each colour twice, and a ramp is some 60 instructions.
    var _table as Array<Number?>? = null;
    var _fills as Array<Number?>? = null;
    var _tableSet as Number = -1;
    var _tableMip as Boolean = false;
    var _tableZones as Array<Number>? = null;

    // The table of colours (fill false) or of fills (true) for a set, emptied when the set, the
    // display type or the zones change. A drawing takes it once and fills it as it goes: an
    // entry that is null is worked out with of() or fill().
    function table(set as Number, mip as Boolean, fill as Boolean) as Array<Number?> {
        var table = _table;
        var fills = _fills;
        if (table == null || fills == null || set != _tableSet || mip != _tableMip || zones != _tableZones) {
            table = new [256] as Array<Number?>;
            fills = new [256] as Array<Number?>;
            _table = table;
            _fills = fills;
            _tableSet = set;
            _tableMip = mip;
            _tableZones = zones;
        }
        return fill ? fills : table;
    }

    function cached(bpm as Number, set as Number, mip as Boolean, fill as Boolean) as Number {
        var table = table(set, mip, false);
        var fills = table(set, mip, true);
        var c = table[bpm];
        if (c == null) {
            c = of(bpm, set, mip, zones);
            table[bpm] = c;
        }
        if (!fill) {
            return c;
        }
        var f = fills[bpm];
        if (f == null) {
            f = scaled(c, FILL);
            fills[bpm] = f;
        }
        return f;
    }

    // §10.4: a colour at a share of its light over black, each channel on its own.
    function scaled(colour as Number, share as Float) as Number {
        var out = 0;
        for (var shift = 16; shift >= 0; shift -= 8) {
            out = (out << 8) | Math.round(((colour >> shift) & 0xFF) * share).toNumber();
        }
        return out;
    }

}
