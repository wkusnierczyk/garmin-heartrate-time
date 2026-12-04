// The always-on geometry dump for tools/aod-burnin-sim.py (#19). NOT COMPILED HERE: the
// jungles take sources from source/ only. To refresh tools/aod-geometry-416.txt:
//
//   cp tools/aod-geometry-dump.mc source/tests/AodGeometryDump.mc
//   make test EDITION=lite SIM_PORT=<the simulator's port> | grep '^AOD' > tools/aod-geometry-416.txt
//   rm source/tests/AodGeometryDump.mc
//
// on epix2pro47mm (416 x 416), the only product the simulator runs. It prints what the face
// itself computes, through its own code: the strokes, the fonts' ascents and heights, the frame
// of each layout with low/avg/high off (0, Premium's default) and on (1, Lite's), the texts the
// always-on line draws (Face.drawOps, recorded by LineDrawnTest's RecordingFace) for a 12-hour
// time of each length and a 24-hour time, and the mask's boxes (LineLayout.lowPowerBox and
// Timeline.lowPowerBox, padded by Face's MASK_PAD, 2).
using Toybox.Graphics;
using Toybox.System;
using Toybox.Test;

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
        var fonts = LineDrawnTest.loadFonts();
        var w = Face.measure(dc, fonts[0], fonts[1], fonts[2], fonts[4]);
        var face = new RecordingFace();
        var settings = System.getDeviceSettings();
        var s = Geometry.side(settings.screenWidth, settings.screenHeight);
        System.println("AOD stroke " + Geometry.stroke(Timeline.AOD_W, s) + " " + Geometry.stroke(Timeline.CURVE_W, s)
            + " " + Geometry.stroke(Timeline.INSET, s));
        var timeFont = [Graphics.getFontAscent(fonts[0]), dc.getFontHeight(fonts[0])] as [Number, Number];
        var labelFont = [Graphics.getFontAscent(fonts[2]), dc.getFontHeight(fonts[2])] as [Number, Number];
        System.println("AOD fonts " + timeFont[0] + " " + timeFont[1] + " " + labelFont[0] + " " + labelFont[1]);
        for (var stats = 0; stats <= 1; stats++) {
            for (var layout = Layout.CENTRE; layout <= Layout.GAUGE; layout++) {
                var f = Layout.frame(settings.screenWidth, settings.screenHeight, layout, stats == 1);
                var pb = Timeline.lowPowerBox(f, pad);
                System.println("AOD frame " + stats + " " + layout + " " + f.width + " " + f.height + " " + f.cx + " " + f.cy
                    + " " + f.lineBase + " " + f.lineLabelBase + " " + f.plotX + " " + f.plotY + " " + f.plotW + " " + f.plotH
                    + " " + f.gaugeR + " " + f.gaugeD + " " + pb[0] + " " + pb[1] + " " + pb[2] + " " + pb[3]);
                var times = ["9:52", "10:08", "20:08"] as Array<String>;
                var meridiems = ["AM", "PM", null] as Array<String?>;
                for (var i = 0; i < times.size(); i++) {
                    var ops = LineLayout.lowPower(f.cx, f.lineBase, f.lineLabelBase, times[i], meridiems[i], w);
                    var box = LineLayout.lowPowerBox(ops, w, timeFont, labelFont, pad);
                    System.println("AOD case " + stats + " " + layout + " " + times[i].length() + " " + (meridiems[i] != null ? 12 : 24)
                        + " " + box[0] + " " + box[1] + " " + box[2] + " " + box[3]);
                    face.reset();
                    face.drawOps(dc, ops, w, fonts, null, true);
                    for (var k = 0; k < face.texts.size(); k++) {
                        var t = face.texts[k];
                        var role = (t.font == fonts[0]) ? "time" : "label";
                        System.println("AOD text " + role + " " + t.x + " " + t.top + " " + t.justify + " " + t.text);
                    }
                }
            }
        }
        return true;
    }
}
