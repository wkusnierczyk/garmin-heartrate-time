using Toybox.Application.Properties;
using Toybox.WatchUi;

import Toybox.Lang;


// The development build's on-watch menu, what getSettingsView() returns: the edition
// switch, the measurements page and, until the face's settings menu exists (#18), the
// setting the face has so far (the date), so that it can be flipped on the watch, and the
// line trial (#43): its size, its labels and its sample. A plain Menu2 for
// now; the real settings menu, with its dimmed rows, takes the first two entries in as its
// last and replaces the others.
module DevMenu {

    const TITLE = "Heartrate Time Dev";
    const EDITION = "Edition";
    const MEASUREMENTS = "Measurements";
    const SHOW_DATE = "Show date";
    const LINE_SIZE = "Line size";
    const LINE_ONLY = ", 416 px only";
    const LINE_LABELS = "Line labels";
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
    // empty-history text and the gauge's start and end labels. LABEL_GAP is the space kept
    // above it, LABEL_MAX the tallest label the band is made for (FONT_XTINY is 0.08 of the
    // screen at most among the device definitions); DevStatsTest checks both.
    const LABEL_GAP = 0.015;
    const LABEL_MAX = 0.09;

    function build() as WatchUi.Menu2 {
        var menu = new WatchUi.Menu2({ :title => TITLE });
        var premium = Edition.isPremium();
        var stored = Settings.read();
        menu.addItem(new WatchUi.MenuItem(EDITION, editionLabel(premium), EDITION, null));
        menu.addItem(new WatchUi.MenuItem(MEASUREMENTS, "What the watch measured", MEASUREMENTS, null));
        menu.addItem(new WatchUi.MenuItem(SHOW_DATE, switchLabel(stored.showDate, premium), SHOW_DATE, null));
        menu.addItem(new WatchUi.MenuItem(LINE_SIZE, lineLabel(DevLine.current()), LINE_SIZE, null));
        menu.addItem(new WatchUi.MenuItem(LINE_LABELS, DevLine.labelsLabel(DevLine.labels()), LINE_LABELS, null));
        menu.addItem(new WatchUi.MenuItem(LINE_SAMPLE, DevLine.sampleLabel(DevLine.sample()), LINE_SAMPLE, null));
        // The timeline's settings (#16), until the settings menu (#18).
        for (var i = 0; i < DevPlot.ROWS.size(); i++) {
            var id = DevPlot.ROWS[i];
            menu.addItem(new WatchUi.MenuItem(id, DevPlot.label(id, premium), id, null));
        }
        return menu;
    }

    // What a Premium on/off setting reads: its stored value as Premium, and as Lite the
    // value Lite fixes it at, both of which are off, marked as Premium's.
    function switchLabel(stored as Boolean, premium as Boolean) as String {
        if (!premium) {
            return "Off: Premium only";
        }
        return stored ? "Switched on" : "Switched off";
    }

    // The property behind a row, or null for a row that is not an on/off setting.
    function switchKey(id as Object?) as String? {
        if (SHOW_DATE.equals(id)) {
            return Settings.SHOW_DATE;
        }
        return null;
    }

    // Flips an on/off setting and tells the face. As Lite the setting is locked: nothing
    // is written. Returns the stored settings as they now are.
    function toggleSwitch(key as String) as Settings {
        if (Edition.isPremium()) {
            try {
                Properties.setValue(key, !PropertyUtils.getBoolean(key, false));
            } catch (e) {
            }
            Face.settingsChanged();
        }
        return Settings.read();
    }

    // The band the label may take, [top, bottom], from the boxes of the texts round it.
    function faceLabelBand(frame as Layout.Frame) as [Number, Number] {
        if (frame.gauge) {
            return [frame.emptyBase + Layout.descent(frame.axisSize), frame.labelBase - frame.axisSize];
        }
        var top = frame.statsBase + Layout.descent(frame.valueSize) + Geometry.len(LABEL_GAP, frame.s);
        return [top, top + Geometry.len(LABEL_MAX, frame.s)];
    }

    // The top of the face's label, of the given height, for a frame.
    function faceLabelTop(frame as Layout.Frame, height as Number) as Number {
        var band = faceLabelBand(frame);
        if (frame.gauge) {
            return (band[0] + band[1] - height) / 2;
        }
        return band[0];
    }

    // The line-size entry's sub-label: the entry, and that the trial's fonts are made for
    // 416 px screens (the epix Pro (Gen 2) 47 mm) alone, so that on another screen the sizes
    // are not what they say (#43).
    function lineLabel(n as Number) as String {
        return DevLine.label(n) + LINE_ONLY;
    }

    function editionLabel(premium as Boolean) as String {
        return premium ? "Premium" : "Lite";
    }

    // What the face shows of the switch while awake, and of the line trial (#43): "wide" when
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


class DevMenuDelegate extends WatchUi.Menu2InputDelegate {

    // The menu, so that flipping the edition can bring the settings' rows up to it.
    private var _menu as WatchUi.Menu2;

    function initialize(menu as WatchUi.Menu2) {
        Menu2InputDelegate.initialize();
        _menu = menu;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId();
        var page = DevMenu.pageFor(id);
        var key = DevMenu.switchKey(id);
        if (page != null) {
            WatchUi.pushView(page[0], page[1], WatchUi.SLIDE_LEFT);
            return;
        }
        if (DevMenu.EDITION.equals(id)) {
            item.setSubLabel(DevMenu.editionLabel(DevMenu.toggleEdition()));
        } else if (DevMenu.LINE_SIZE.equals(id)) {
            item.setSubLabel(DevMenu.lineLabel(DevLine.next()));
        } else if (DevMenu.LINE_LABELS.equals(id)) {
            item.setSubLabel(DevLine.labelsLabel(DevLine.nextLabels()));
        } else if (DevMenu.LINE_SAMPLE.equals(id)) {
            item.setSubLabel(DevLine.sampleLabel(DevLine.nextSample()));
        } else if (key != null) {
            DevMenu.toggleSwitch(key);
        } else if (DevPlot.key(id) != null) {
            DevPlot.step(id as String);
        }
        relabel();
        WatchUi.requestUpdate();
    }

    // The settings' rows, as the edition and the stored values now have them.
    private function relabel() as Void {
        var premium = Edition.isPremium();
        var stored = Settings.read();
        var date = _menu.getItem(_menu.findItemById(DevMenu.SHOW_DATE));
        if (date != null) {
            date.setSubLabel(DevMenu.switchLabel(stored.showDate, premium));
        }
        for (var i = 0; i < DevPlot.ROWS.size(); i++) {
            var row = _menu.getItem(_menu.findItemById(DevPlot.ROWS[i]));
            if (row != null) {
                row.setSubLabel(DevPlot.label(DevPlot.ROWS[i], premium));
            }
        }
    }

}
