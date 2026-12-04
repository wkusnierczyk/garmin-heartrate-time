using Toybox.Application.Properties;
using Toybox.Graphics;
using Toybox.Math;
using Toybox.WatchUi;

import Toybox.Lang;


// The development build's on-watch menu, what getSettingsView() returns: the face's settings
// menu (SettingsMenu, #18, #57), whose Premium rows are locked and starred while the switch says
// Lite, and after its Clear history the build's own rows: the edition switch, the measurements
// page and the line's sample (#43), the widest line in place of the time and heart rate.
module DevMenu {

    const EDITION = "Edition";
    const MEASUREMENTS = "Measurements";
    const LINE_SAMPLE = "Line sample";
    // Short, so that "DEV Premium" and it fit the band at the bottom of a round screen; the
    // log says "too wide for a layout".
    const TOO_WIDE = " · wide";
    // What stands for "DEV" while the line shows its sample, with Premium shortened: "DEV
    // Premium · wide · sample" would not fit that band (DevStatsTest).
    const SAMPLE = "SAMPLE ";
    const SAMPLE_PREMIUM = "Prem";

    // The face's label stands in a band clear of everything the face draws: in the centre
    // layout from just under low / avg / high, in the gauge layout centred between the
    // gauge's inside at the top and the date (the gauge's bottom line leaves no room under
    // the empty-history text). LABEL_GAP is the space kept
    // above it, LABEL_MAX the tallest label the band is made for (FONT_XTINY is 0.08 of the
    // screen at most among the device definitions); DevStatsTest checks both.
    const LABEL_GAP = 0.015;
    const LABEL_MAX = 0.09;

    // The build's rows, in the order they follow the face's.
    function rows() as Array<String> {
        return [EDITION, MEASUREMENTS, LINE_SAMPLE] as Array<String>;
    }

    function build() as DevMenuView {
        var menu = new DevMenuView();
        SettingsMenu.menu = menu;
        return menu;
    }

    // What a row of the build's own reads under its label.
    function valueOf(id as String) as String {
        if (EDITION.equals(id)) {
            return editionLabel(Edition.isPremium());
        }
        if (MEASUREMENTS.equals(id)) {
            return "What the watch measured";
        }
        return DevLine.sampleLabel(DevLine.sample());
    }

    // The band the label may take, [top, bottom], from the boxes of the texts round it.
    function faceLabelBand(frame as Layout.Frame) as [Number, Number] {
        if (frame.gauge) {
            return [frame.cy - (frame.gaugeR - frame.gaugeD) + Geometry.len(LABEL_GAP, frame.s),
                    frame.dateBase - frame.dateSize];
        }
        // The values' digits reach nothing below their baseline: the band starts where it did
        // with the values at the axis's size, before #75 made them larger, so that the label
        // stays where the owner has seen it.
        var top = frame.statsBase + Layout.descent(frame.axisSize) + Geometry.len(LABEL_GAP, frame.s);
        return [top, top + Geometry.len(LABEL_MAX, frame.s)];
    }

    // The top of the face's label, of the given height, for a frame: in the gauge layout at the
    // foot of its band, just above the date, where the gauge's inside is widest.
    function faceLabelTop(frame as Layout.Frame, height as Number) as Number {
        var band = faceLabelBand(frame);
        if (frame.gauge) {
            return band[1] - height;
        }
        return band[0];
    }

    // How wide the label may be, centred on cx, standing from top, height high: in the gauge
    // layout the chord of the gauge's inside (GR - GD, less LABEL_GAP) at the label's top and at
    // its bottom, whichever is shorter, so that its corners stay clear of the bars; elsewhere the
    // screen's width.
    function faceLabelRoom(frame as Layout.Frame, top as Number, height as Number) as Number {
        if (!frame.gauge) {
            return frame.width;
        }
        var r = frame.gaugeR - frame.gaugeD - Geometry.len(LABEL_GAP, frame.s);
        var dy = (top - frame.cy).abs();
        var dy2 = (top + height - frame.cy).abs();
        if (dy2 > dy) {
            dy = dy2;
        }
        if (dy >= r) {
            return 0;
        }
        return 2 * Math.floor(Math.sqrt(r * r - dy * dy)).toNumber();
    }

    // The label as faceLabel has it, shortened until it fits its room: without "wide", then the
    // word alone.
    function fittedLabel(
        dc as Graphics.Dc, frame as Layout.Frame, font as Graphics.FontType,
        premium as Boolean, tooWide as Boolean, sampled as Boolean
    ) as String {
        var height = dc.getFontHeight(font);
        var room = faceLabelRoom(frame, faceLabelTop(frame, height), height);
        var candidates = [faceLabel(premium, tooWide, sampled), faceLabel(premium, false, sampled),
                          sampled ? "SAMPLE" : "DEV"] as Array<String>;
        for (var i = 0; i < candidates.size() - 1; i++) {
            if (dc.getTextWidthInPixels(candidates[i], font) <= room) {
                return candidates[i];
            }
        }
        return candidates[candidates.size() - 1];
    }

    function editionLabel(premium as Boolean) as String {
        return premium ? "Premium" : "Lite";
    }

    // What the face shows of the switch while awake, and of the line's fit (#43): "wide" when
    // the widest line the settings can draw is wider than its room in either layout, and
    // SAMPLE in place of DEV when the line shows the widest line rather than the time and the
    // heart rate.
    function faceLabel(premium as Boolean, tooWide as Boolean, sampled as Boolean) as String {
        var edition = (sampled && premium) ? SAMPLE_PREMIUM : editionLabel(premium);
        return (sampled ? SAMPLE : "DEV ") + edition + (tooWide ? TOO_WIDE : "");
    }

    // Flips the master switch and returns what the build now is.
    function toggleEdition() as Boolean {
        try {
            Properties.setValue(Edition.DEV_PREMIUM, !Edition.isPremium());
        } catch (e) {
        }
        // The edition decides what the face draws and where: it derives its settings again.
        Face.settingsChanged();
        return Edition.isPremium();
    }

    // The page an entry opens, or null for the switch, which select flips. Apart from
    // onSelect so that a test can check the routing: a watch face's tests may not push a view.
    function pageFor(id as Object?) as [WatchUi.Views, WatchUi.InputDelegates] or Null {
        if (MEASUREMENTS.equals(id)) {
            var view = new DevPageView(Dev.get());
            return [view, new DevPageDelegate(view)];
        }
        return null;
    }

}


// The face's menu with the build's own rows after it, each a MenuItem with its value under it.
class DevMenuView extends SettingsMenuView {

    function initialize() {
        SettingsMenuView.initialize();
        var ids = DevMenu.rows();
        for (var i = 0; i < ids.size(); i++) {
            addItem(new WatchUi.MenuItem(ids[i], DevMenu.valueOf(ids[i]), ids[i], null));
        }
    }

    function refresh() as Void {
        SettingsMenuView.refresh();
        var ids = DevMenu.rows();
        for (var i = 0; i < ids.size(); i++) {
            var item = getItem(findItemById(ids[i]));
            if (item != null) {
                item.setSubLabel(DevMenu.valueOf(ids[i]));
            }
        }
    }

}


// The face's rows as SettingsMenuDelegate has them; the build's own here.
class DevMenuDelegate extends SettingsMenuDelegate {

    function initialize() {
        SettingsMenuDelegate.initialize();
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId();
        var page = DevMenu.pageFor(id);
        if (page != null) {
            WatchUi.pushView(page[0], page[1], WatchUi.SLIDE_LEFT);
            return;
        }
        if (DevMenu.EDITION.equals(id)) {
            // The edition locks and opens the face's rows: all of them are shown again.
            DevMenu.toggleEdition();
        } else if (DevMenu.LINE_SAMPLE.equals(id)) {
            DevLine.nextSample();
        } else {
            SettingsMenuDelegate.onSelect(item);
            return;
        }
        SettingsMenu.refresh();
        WatchUi.requestUpdate();
    }

}
