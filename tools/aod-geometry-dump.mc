// The always-on geometry dump for tools/aod-burnin-sim.py (#19, #67). NOT COMPILED HERE: the
// jungles take sources from source/ only. To refresh tools/aod-geometry-416.txt:
//
//   cp tools/aod-geometry-dump.mc source/tests/AodGeometryDump.mc
//   make test EDITION=lite SIM_PORT=<the simulator's port> | grep '^AOD' > tools/aod-geometry-416.txt
//   rm source/tests/AodGeometryDump.mc
//
// on epix2pro47mm (416 x 416), the only product the simulator runs. It prints what the face
// itself computes, through its own code: always-on's fonts' ascents and heights and the block's
// measures (Face.measureAlwaysOn in the real fonts), and for a few cases the operations
// AlwaysOn.ops gives on the screen's centre, the texts and the heart's polygon Face.drawAlwaysOn
// draws (recorded by LineDrawnTest's RecordingFace), and the mask's box (AlwaysOn.box, padded by
// Face's MASK_PAD, 2). The block is the same in every layout (LowPowerTest), so no layout is
// named. The simulation works the block out for every minute from the measures, and checks that
// it gives these cases exactly. Last, the memory the two fonts take when loaded.
using Toybox.Graphics;
using Toybox.System;
using Toybox.Test;
using Toybox.WatchUi;

import Toybox.Lang;

(:test)
class AodGeometryDump {

    (:test)
    static function dumpAlwaysOnGeometry(logger as Test.Logger) as Boolean {
        var dc = LineDrawnTest.measuringDc();
        if (dc == null) {
            return false;
        }
        var pad = 2;
        var before = System.getSystemStats().usedMemory;
        var ids = Face.alwaysOnFontIds();
        var fonts = [WatchUi.loadResource(ids[0]) as Graphics.FontType, WatchUi.loadResource(ids[1]) as Graphics.FontType]
            as [Graphics.FontType, Graphics.FontType];
        var after = System.getSystemStats().usedMemory;
        var m = Face.measureAlwaysOn(dc, fonts[0], fonts[1]);
        var figures = [Graphics.getFontAscent(fonts[0]), dc.getFontHeight(fonts[0])] as [Number, Number];
        var labels = [Graphics.getFontAscent(fonts[1]), dc.getFontHeight(fonts[1])] as [Number, Number];
        var settings = System.getDeviceSettings();
        var cx = settings.screenWidth / 2;
        var cy = settings.screenHeight / 2;
        System.println("AOD screen " + settings.screenWidth + " " + settings.screenHeight);
        System.println("AOD fonts " + figures[0] + " " + figures[1] + " " + labels[0] + " " + labels[1]);
        var digits = "";
        for (var d = 0; d < 10; d++) {
            digits += " " + m.digits[d];
        }
        System.println("AOD measures " + m.em + " " + m.cap + " " + m.cell + " " + m.colon + " " + m.dash + " " + m.am
            + " " + m.pm + " " + m.bpm + " " + m.gapLines + " " + m.gapLabels + " " + m.heartGap + " " + m.heartH + " "
            + m.heartW + " " + m.digitRight + " " + m.leftA + " " + m.leftBP + " " + m.heartUnit.format("%.6f") + digits);
        var times = ["10:08", "9:52", "9:52", "12:59", "22:08", "09:52"] as Array<String>;
        var meridiems = ["AM", "AM", "PM", "PM", null, null] as Array<String?>;
        var rates = ["172", "172", "72", "--", "108", "--"] as Array<String>;
        var face = new RecordingFace();
        for (var i = 0; i < times.size(); i++) {
            var ops = AlwaysOn.ops(cx, cy, times[i], meridiems[i], rates[i], m);
            var box = AlwaysOn.box(ops, m, figures, labels, pad);
            System.println("AOD case " + times[i] + " " + (meridiems[i] != null ? meridiems[i] : "-") + " " + rates[i]
                + " " + box[0] + " " + box[1] + " " + box[2] + " " + box[3]);
            face.reset();
            face.drawAlwaysOn(dc, ops, m, fonts);
            for (var k = 0; k < face.texts.size(); k++) {
                var t = face.texts[k];
                var role = (t.font == fonts[0]) ? "figure" : "label";
                System.println("AOD text " + role + " " + t.x + " " + t.top + " " + t.justify + " " + t.text);
            }
            for (var k = 0; k < face.hearts.size(); k++) {
                var pts = face.hearts[k];
                var line = "AOD heart";
                for (var p = 0; p < pts.size(); p++) {
                    line += " " + (pts[p][0] as Float).format("%.3f") + " " + (pts[p][1] as Float).format("%.3f");
                }
                System.println(line);
            }
        }
        System.println("AOD memory " + (after - before));
        return true;
    }
}
