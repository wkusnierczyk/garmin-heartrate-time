using Toybox.Test;

import Toybox.Lang;


(:test)
class ColoursTest {

    // The simulator's col() for Ember, at its stops, between them and beyond both ends.
    (:test)
    static function emberIsTheSimulatorsRamp(logger as Test.Logger) as Boolean {
        var bpm = [30, 45, 46, 60, 77, 78, 100, 110, 125, 142, 143, 160, 174, 175, 200] as Array<Number>;
        var want = [0x6B5A1E, 0x6B5A1E, 0x6E5C1E, 0x967B22, 0xC8A127, 0xCAA227, 0xEEA01F, 0xFF9F1C,
                    0xFF7F1D, 0xFF5B1F, 0xFF591F, 0xFF4227, 0xFF2E2D, 0xFF2D2D, 0xFF2D2D] as Array<Number>;
        for (var i = 0; i < bpm.size(); i++) {
            var got = Colours.heartRate(bpm[i], Colours.EMBER, false);
            if (got != want[i]) {
                Test.assertMessage(false, bpm[i] + " bpm is " + got.format("%06X") + ", not " + want[i].format("%06X"));
            }
        }
        return true;
    }

    // §10.3: four steps, with limits at 70, 110 and 150.
    (:test)
    static function onMipEmberIsFourPaletteSteps(logger as Test.Logger) as Boolean {
        Test.assertEqual(Colours.heartRate(40, Colours.EMBER, true), 0xAA5500);
        Test.assertEqual(Colours.heartRate(69, Colours.EMBER, true), 0xAA5500);
        Test.assertEqual(Colours.heartRate(70, Colours.EMBER, true), 0xFFAA00);
        Test.assertEqual(Colours.heartRate(109, Colours.EMBER, true), 0xFFAA00);
        Test.assertEqual(Colours.heartRate(110, Colours.EMBER, true), 0xFF5500);
        Test.assertEqual(Colours.heartRate(149, Colours.EMBER, true), 0xFF5500);
        Test.assertEqual(Colours.heartRate(150, Colours.EMBER, true), 0xFF0000);
        Test.assertEqual(Colours.heartRate(220, Colours.EMBER, true), 0xFF0000);
        return true;
    }

    // A MIP screen is asked only for colours it has: every channel 00, 55, AA or FF.
    (:test)
    static function everyMipColourIsInThePalette(logger as Test.Logger) as Boolean {
        var colours = [Colours.dim(true), Colours.noRate(true), Colours.heartRate(null, Colours.EMBER, true),
                       Colours.WHITE, Colours.BLACK, Colours.tick(true), Colours.baseline(true)] as Array<Number>;
        for (var bpm = 20; bpm <= 230; bpm++) {
            for (var set = Colours.EMBER; set <= Colours.MONO; set++) {
                colours.add(Colours.of(bpm, set, true, Colours.DEFAULT_ZONES));
            }
        }
        for (var i = 0; i < colours.size(); i++) {
            for (var shift = 0; shift <= 16; shift += 8) {
                if (((colours[i] >> shift) & 0xFF) % 0x55 != 0) {
                    Test.assertMessage(false, colours[i].format("%06X") + " is not a palette colour");
                }
            }
        }
        return true;
    }

    (:test)
    static function withoutAReadingTheHeartIsGrey(logger as Test.Logger) as Boolean {
        Test.assertEqual(Colours.heartRate(null, Colours.EMBER, false), 0x555555);
        Test.assertEqual(Colours.heartRate(null, Colours.EMBER, true), 0x555555);
        Test.assertEqual(Colours.noRate(false), 0x777777);
        Test.assertEqual(Colours.noRate(true), 0xAAAAAA);
        Test.assertEqual(Colours.dim(false), 0x8F9A94);
        Test.assertEqual(Colours.dim(true), 0xAAAAAA);
        return true;
    }

    // §10.1: Ice and Mono are ramps like Ember's, at their stops.
    (:test)
    static function iceAndMonoAreRamps(logger as Test.Logger) as Boolean {
        Test.assertEqual(Colours.of(45, Colours.ICE, false, Colours.DEFAULT_ZONES), 0x12305C);
        Test.assertEqual(Colours.of(110, Colours.ICE, false, Colours.DEFAULT_ZONES), 0x29B6F6);
        Test.assertEqual(Colours.of(200, Colours.ICE, false, Colours.DEFAULT_ZONES), 0xE8FBFF);
        Test.assertEqual(Colours.of(30, Colours.MONO, false, Colours.DEFAULT_ZONES), 0x4A4A4A);
        Test.assertEqual(Colours.of(110, Colours.MONO, false, Colours.DEFAULT_ZONES), 0x9A9A9A);
        Test.assertEqual(Colours.of(175, Colours.MONO, false, Colours.DEFAULT_ZONES), 0xFFFFFF);
        Test.assertEqualMessage(Colours.of(110, 9, false, Colours.DEFAULT_ZONES), 0xFF9F1C, "an unknown set is Ember");
        return true;
    }

    // §9.2 and §10.1: Zones colours by the wearer's zone, with Garmin's default for 190.
    (:test)
    static function zonesColourByTheWearersZone(logger as Test.Logger) as Boolean {
        var z = Colours.DEFAULT_ZONES;
        Test.assertEqualMessage(Colours.zoneOf(94, z), 0, "below zone 1");
        Test.assertEqualMessage(Colours.zoneOf(95, z), 1, "zone 1 from its minimum");
        Test.assertEqualMessage(Colours.zoneOf(114, z), 1, "up to its maximum");
        Test.assertEqual(Colours.zoneOf(115, z), 2);
        Test.assertEqual(Colours.zoneOf(171, z), 4);
        Test.assertEqualMessage(Colours.zoneOf(172, z), 5, "zone 5 above zone 4's maximum");
        Test.assertEqualMessage(Colours.zoneOf(230, z), 5, "however high");
        Test.assertEqual(Colours.of(60, Colours.ZONES, false, z), 0x6E6E6E);
        Test.assertEqual(Colours.of(140, Colours.ZONES, false, z), 0x4CD964);
        Test.assertEqual(Colours.of(140, Colours.ZONES, true, z), 0x00AA00);
        Test.assertEqual(Colours.of(180, Colours.ZONES, false, z), 0xFF3B30);
        var mine = [100, 120, 140, 160, 175, 195] as Array<Number>;
        Test.assertEqualMessage(Colours.of(110, Colours.ZONES, false, mine), 0xB4B4B4, "the wearer's own zones");
        return true;
    }

    (:test)
    static function unusableZonesAreTheDefault(logger as Test.Logger) as Boolean {
        Colours.setZones(null);
        Test.assertMessage(Colours.zones == Colours.DEFAULT_ZONES, "none read");
        Colours.setZones([100, 90, 140, 160, 175, 195] as Array<Number>);
        Test.assertMessage(Colours.zones == Colours.DEFAULT_ZONES, "not increasing");
        Colours.setZones([100, 120, 140] as Array<Number>);
        Test.assertMessage(Colours.zones == Colours.DEFAULT_ZONES, "too few");
        var mine = [100, 120, 140, 160, 175, 195] as Array<Number>;
        Colours.setZones(mine);
        Test.assertMessage(Colours.zones == mine, "the wearer's");
        Colours.setZones([100, 120, 140, 160, 175, 195] as Array<Number>);
        Test.assertMessage(Colours.zones == mine, "the same values read again keep the array: nothing is drawn again");
        Test.assertMessage(Colours.sameZones(mine, [100, 120, 140, 160, 175, 195] as Array<Number>)
            && !Colours.sameZones(mine, Colours.DEFAULT_ZONES) && !Colours.sameZones(null, mine), "compared by value");
        Colours.setZones(null);
        return true;
    }

    // §10.3: Ice's five steps and Mono's three on MIP.
    (:test)
    static function onMipTheRampsAreSteps(logger as Test.Logger) as Boolean {
        var z = Colours.DEFAULT_ZONES;
        Test.assertEqual(Colours.of(60, Colours.ICE, true, z), 0x0055AA);
        Test.assertEqual(Colours.of(61, Colours.ICE, true, z), 0x00AAFF);
        Test.assertEqual(Colours.of(126, Colours.ICE, true, z), 0xAAFFFF);
        Test.assertEqual(Colours.of(159, Colours.ICE, true, z), 0xFFFFFF);
        Test.assertEqual(Colours.of(77, Colours.MONO, true, z), 0x555555);
        Test.assertEqual(Colours.of(78, Colours.MONO, true, z), 0xAAAAAA);
        Test.assertEqual(Colours.of(143, Colours.MONO, true, z), 0xFFFFFF);
        return true;
    }

    // §10.4: the curve's fill is its colour at 26 % over black.
    (:test)
    static function aFillIsTheColourScaled(logger as Test.Logger) as Boolean {
        Test.assertEqual(Colours.scaled(0xFF9F1C, Colours.FILL), 0x422907);
        Test.assertEqual(Colours.scaled(0xFFFFFF, 0.5), 0x808080);
        Test.assertEqual(Colours.scaled(0x000000, Colours.FILL), 0x000000);
        return true;
    }

}
