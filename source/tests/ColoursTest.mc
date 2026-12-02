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
                       Colours.WHITE, Colours.BLACK] as Array<Number>;
        for (var bpm = 20; bpm <= 230; bpm++) {
            colours.add(Colours.heartRate(bpm, Colours.EMBER, true));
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

}
