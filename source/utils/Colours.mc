using Toybox.Math;

import Toybox.Lang;


// The face's colours (DESIGN.md §10): the fixed ones, and the colour of a heart rate. A
// 64-colour MIP screen is asked only for colours of its palette (every channel 00, 55, AA
// or FF), chosen here, since the device rounds any other colour and not as one would
// choose; so a ramp becomes steps there.
module Colours {

    // The values of the `colours` setting (§15.1). Lite has Ember only, and 0.1.0 is Lite:
    // the other sets come with Premium, in heartRate() below.
    enum {
        EMBER,
        ZONES,
        ICE,
        MONO
    }

    const BLACK = 0x000000;
    const WHITE = 0xFFFFFF;         // the time, the heart rate
    const DIM = 0x8F9A94;           // labels, the date, the seconds
    const DIM_MIP = 0xAAAAAA;
    const NO_RATE = 0x777777;       // the dashes of a missing heart rate
    const NO_RATE_MIP = 0xAAAAAA;
    const NO_HEART = 0x555555;      // its heart, on both display types
    const ALWAYS_ON = 0x8A8A8A;     // the always-on time (and the plot's line, #19)

    // Ember: dim amber at 45 bpm and below, through orange, to bright red at 175 and above,
    // interpolated channel by channel between equally spaced stops.
    const RAMP_LOW = 45;
    const RAMP_SPAN = 130;
    const EMBER_STOPS = [0x6B5A1E, 0xC9A227, 0xFF9F1C, 0xFF5A1F, 0xFF2D2D] as Array<Number>;

    function dim(mip as Boolean) as Number {
        return mip ? DIM_MIP : DIM;
    }

    function noRate(mip as Boolean) as Number {
        return mip ? NO_RATE_MIP : NO_RATE;
    }

    // The colour of a heart rate in a colour set, or the grey heart's when there is none.
    // Every set is Ember until Premium brings the others.
    function heartRate(bpm as Number?, set as Number, mip as Boolean) as Number {
        if (bpm == null) {
            return NO_HEART;
        }
        return mip ? emberMip(bpm) : ramp(bpm, EMBER_STOPS);
    }

    // §10.3: Ember's four steps on MIP. Its low end is AA5500 and not the nearer 555500,
    // which a reflective screen would lose in daylight.
    function emberMip(bpm as Number) as Number {
        if (bpm < 70) {
            return 0xAA5500;
        }
        if (bpm < 110) {
            return 0xFFAA00;
        }
        if (bpm < 150) {
            return 0xFF5500;
        }
        return 0xFF0000;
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

}
