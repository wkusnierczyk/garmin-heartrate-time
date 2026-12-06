using Toybox.Graphics;
using Toybox.System;
using Toybox.Time;
using Toybox.WatchUi;

import Toybox.Lang;


// The face: the date and the line "time, heart, heart rate", AM/PM and BPM under it
// (DESIGN.md §5, §6; owner, 2026-12-03, #43), and the plot, the timeline (§8) or the
// distribution (§9), with the lowest, average and highest heart rate of the period (§11, #48),
// through Plot; in always-on the time over the heart rate, large, in grey under the
// checkerboard, and nothing else (§14.2, #67). The arithmetic and the decisions are pure
// modules under source/utils; this class reads the watch and draws.
//
// The plot's input is the face's own recording (#15, RecorderSource): the recorder's step is
// taken at the top of onUpdate, before the scene is chosen, since it runs in every case, the
// display off included. The settings menu (#18, SettingsMenu) calls settingsChanged() below after
// a change made on the watch, as App.onSettingsChanged does after one made on the phone.
//
// Named Face, not View: a class that extends an application class named View overflows
// the stack in its initialiser (SDK 9.3.0), and the development build's DevView extends
// this one.
class Face extends WatchUi.WatchFace {

    // resources/drawables/checker.png, both sides even, so every tile keeps the phase.
    private const CHECKER_W = 258;
    private const CHECKER_H = 130;
    // What the always-on mask covers beyond the box of what was drawn.
    private const MASK_PAD = 2;

    // Set by settingsChanged(): the settings are read again at the next update, not at
    // every one.
    private static var _stale as Boolean = true;

    // Between onHide and onShow: under the settings menu, the development build's page, or another
    // view (#78). See waiting().
    private var _shown as Boolean = true;
    // When WatchUi.getCurrentView() first named a view of the settings over the face since it was
    // last shown (System.getTimer()), or null: waiting() trusts that signal for COVER_BOUND at most.
    private var _coveredSince as Number? = null;

    // How long, in milliseconds, a view of the settings named by WatchUi.getCurrentView() alone, with
    // no onHide, holds the face (waiting): longer, and it is taken as stale, so that it can never keep
    // the face from drawing. The rebuild's own floor (RecorderSource.REBUILD_FREE) still holds then.
    static const COVER_BOUND = 120000;
    // What decided waiting(), told to waited(): the face hidden; a settings view named on top; such a
    // view named for longer than COVER_BOUND, so not waiting.
    enum { WAIT_HIDDEN, WAIT_VIEW, WAIT_STALE }

    // Set between onEnterSleep and onExitSleep. It is one of two signals: Scene.choose
    // reads it together with the display mode, since on the epix Pro (Gen 2) the callbacks
    // lag behind the display.
    private var _asleep as Boolean = false;
    private var _checker as Graphics.BitmapType?;

    // A 64-colour MIP screen: told from AMOLED by the call it lacks (§10.3).
    private var _mip as Boolean;
    // The derived settings (Settings.derive): what is drawn.
    private var _settings as Settings;
    private var _frame as Layout.Frame?;

    // The fonts, in fontIds' order, and what was measured in them, both from the
    // first update on and again after a change of the settings.
    private var _fonts as Array<Graphics.FontType>?;
    // The plot's axis: its end labels, the scale's values and the empty-history text.
    private var _axisFont as Graphics.FontType?;
    private var _widths as LineLayout.Widths?;
    // Always-on's two fonts (alwaysOnFontIds), loaded when always-on is first drawn, and what was
    // measured in them; both kept (the two cost the face's memory 1,544 B in the simulator,
    // DESIGN.md §14.2).
    private var _aodFonts as [Graphics.FontType, Graphics.FontType]?;
    private var _aod as AlwaysOn.Measures?;

    // The plot, timeline or distribution: its input, the face's recording (Now.plotSource), the
    // buffer it is drawn into, and when each is brought up to date. Hidden, not private:
    // LowPowerTest's face gives it a source of its own.
    hidden var _plot as Plot = new Plot(Now.plotSource(), new GregorianClock());
    // The hour the wearer's heart-rate zones were last read in (§9.2): at start, after a change
    // of the settings, and once an hour.
    private var _zonesHour as Number = -1;

    private var _heartRate as HeartRateSource;
    // The heart rate always-on draws, and the absolute minute it was read in.
    private var _lowBpm as Number? = null;
    private var _lowMinute as Number = -1;
    // The heart's outline, kept while its centre does not move.
    private var _heart as Array<Graphics.Point2D>?;
    private var _heartX as Number = -1;
    private var _heartBase as Number = -1;
    private var _heartUnit as Float = 0.0;
    // The date's text, made again when the absolute minute changes.
    private var _date as DateText.Cache = new DateText.Cache();

    function initialize() {
        WatchFace.initialize();
        _mip = !(System has :getDisplayMode);
        _settings = new Settings();
        _heartRate = Now.heartRateSource();
    }

    // The settings changed, on the phone or on the watch: read at the next update.
    static function settingsChanged() as Void {
        _stale = true;
    }

    // The frame last drawn in, for the development build's label; null before the first update.
    function frame() as Layout.Frame? {
        return _frame;
    }

    // The line's measures, for the development build's fit (#43); null before the first update.
    function lineWidths() as LineLayout.Widths? {
        return _widths;
    }

    function drawnSettings() as Settings {
        return _settings;
    }

    // The plot, for the development build's measurements (#16, #17).
    function plot() as Plot {
        return _plot;
    }

    // The fonts the face loads, in this order: the time's (Saira Semi Condensed SemiBold, 52
    // at 416), the heart rate's (Medium, 52), AM/PM and BPM's (Medium, 26) and the date's
    // (Medium, 22); and low / avg / high's values (#48), in the gauge's bottom line's font
    // (BottomLine, Medium 28; #75), the same font object as the plot's (prepare). fontFor says
    // which an operation is drawn in.
    static function fontIds() as Array<ResourceId> {
        return [Rez.Fonts.Time, Rez.Fonts.Figures, Rez.Fonts.LineLabels, Rez.Fonts.Labels, Rez.Fonts.BottomLine]
            as Array<ResourceId>;
    }

    // The plot's fonts, in this order: its small texts' (Axis: the scales, the timeline's end
    // labels, the distribution's labels, the empty-history text; Saira Semi Condensed Medium 21
    // at 416) and the gauge's bottom line's (BottomLine, 28; #75). PlotTextsTest draws the plots
    // through Plot.draw in the fonts loaded from these.
    static function plotFontIds() as [ResourceId, ResourceId] {
        return [Rez.Fonts.Axis, Rez.Fonts.BottomLine];
    }

    // Always-on's fonts (§14.2, #67), in this order: the time's and the heart rate's (Saira Semi
    // Condensed SemiBold, 90 at 416) and AM/PM and BPM's (SemiBold, 45).
    static function alwaysOnFontIds() as [ResourceId, ResourceId] {
        return [Rez.Fonts.AlwaysOnFigures, Rez.Fonts.AlwaysOnLabels];
    }

    // The index in fontIds of the font a part of the line is drawn in (LineLayout's roles);
    // the heart has none, and is given the time's.
    static function fontFor(role as Number) as Number {
        switch (role) {
            case LineLayout.RATE: return 1;
            case LineLayout.MERIDIEM: return 2;
            case LineLayout.BPM: return 2;
            case LineLayout.DATE: return 3;
            case LineLayout.VALUE: return 4;
        }
        return 0;
    }

    // What the line, and the always-on block, show in place of the clock and the heart rate,
    // [time, AM or PM, heart rate or null for none], or null for the real ones: null here. The
    // development build's Line sample answers with the widest line the watch can draw (#43), and
    // LowPowerTest's face with the cases it draws.
    function lineSample(is24Hour as Boolean) as [String, String, Number?] or Null {
        return null;
    }

    // Told the fonts each time they are loaded, after they are measured: nothing to do here.
    // The development build measures its sample's glyphs (#43).
    function fontsLoaded(dc as Graphics.Dc, fonts as Array<Graphics.FontType>) as Void {
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        // Nothing while the settings are open over the face: no recorder run, no rebuild of the
        // plot data for a setting just changed, no fonts loaded again, on top of the menu's memory
        // (#78: on the watch a change of the period crashed the face with the menu open). It all
        // follows at the first update once the face is shown again.
        if (waiting()) {
            return;
        }
        drawFace(dc);
    }

    // The update proper, once waiting() has said no: the development build's update calls it after
    // its own check.
    function drawFace(dc as Graphics.Dc) as Void {
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();

        // getDisplayMode is on the AMOLED products only: guarded, whatever minApiLevel says.
        var mode = (System has :getDisplayMode) ? System.getDisplayMode() : null;
        var scene = Scene.choose(mode, Now.asleep(_asleep));

        var frame = prepare(dc);
        // Through Now, which the capture build for the store images answers from a fixed moment.
        var clock = Now.clockTime();
        // The absolute UTC minute, and the local time's offset from UTC in minutes: the time
        // zone's with daylight saving time, as ClockTime gives it [assumed].
        var now = Now.moment().value() / 60;
        var offset = clock.timeZoneOffset / 60;
        // The plot's input first, in every scene, the display off included: the recorder runs
        // whether or not anything is drawn (§16.4), and a read takes the update's budget.
        var heavy = _plot.update(_settings, now, offset);
        if (scene == Scene.OFF) {
            return;
        }

        var widths = _widths;
        var fonts = _fonts;
        if (widths == null || fonts == null) {
            return;
        }

        var is24Hour = clock24();
        var time = TimeText.hoursAndMinutes(clock.hour, clock.min, is24Hour);
        var meridiem = is24Hour ? null : TimeText.meridiem(clock.hour);
        var sample = lineSample(is24Hour);
        if (sample != null) {
            time = sample[0];
            meridiem = is24Hour ? null : sample[1];
        }
        if (_zonesHour != now / 60) {
            _zonesHour = now / 60;
            Colours.setZones(ZoneSource.read());
        }
        // The current heart rate. In always-on it is read once a minute, at the first update of
        // each absolute minute, so that the scene is the minute's alone however often updates come
        // (§14.1); the value read there is live (measured on the epix Pro (Gen 2), screen 6,
        // 2026-12-04).
        var bpm;
        if (sample != null) {
            bpm = sample[2];
        } else if (scene == Scene.LOW_POWER) {
            if (now != _lowMinute) {
                _lowMinute = now;
                _lowBpm = _heartRate.read();
            }
            bpm = _lowBpm;
        } else {
            bpm = _heartRate.read();
        }

        if (scene == Scene.LOW_POWER) {
            // The absolute minute, so that the checkerboard swaps at every minute's end, a
            // change of the clock's hour included.
            drawLowPower(dc, frame, time, meridiem, bpm, now);
            return;
        }

        var axisFont = _axisFont;
        if (axisFont != null) {
            // First, the buffer being the whole screen. On MIP with the wrist down the plot is
            // drawn straight to the screen (§16.8).
            _plot.draw(dc, frame, _settings, _mip, axisFont, now, offset, is24Hour, heavy, _mip && _asleep);
        }
        var rate = HeartRate.text(bpm);
        var ops = LineLayout.awake(frame.cx, frame.lineBase, frame.lineLabelBase, time, meridiem, rate, widths);
        if (_settings.showDate) {
            ops.add(LineLayout.date(frame.cx, frame.dateBase, _date.text(Now.moment()), time, rate, widths));
        }
        drawOps(dc, ops, widths, fonts, bpm);
    }

    // Whether the watch shows the time in 24 hours. LowPowerTest's recording face answers for
    // both clock modes.
    function clock24() as Boolean {
        return Now.is24Hour();
    }

    // The settings the face draws by: the stored ones, as the edition allows them. LowPowerTest's
    // recording face answers with settings of its own.
    function readSettings() as Settings {
        return Settings.derive(Settings.read(), Edition.isPremium());
    }

    // The settings, the frame and the fonts, each made when it is first needed and again
    // only when what it follows has changed.
    private function prepare(dc as Graphics.Dc) as Layout.Frame {
        var frame = _frame;
        if (_stale || frame == null || frame.width != dc.getWidth() || frame.height != dc.getHeight()) {
            _stale = false;
            _settings = readSettings();
            frame = Layout.frame(dc.getWidth(), dc.getHeight(), _settings.layout, _settings.showStats);
            _frame = frame;
            _heart = null;
            _widths = null;
            _zonesHour = -1;
        }
        if (_axisFont == null) {
            var ids = plotFontIds();
            _axisFont = WatchUi.loadResource(ids[0]) as Graphics.FontType;
            // The gauge's bottom line (#75), drawn through this face's drawTextAt and
            // fillPolygonAt; low / avg / high's values are drawn in it too.
            _plot.bottomFont = WatchUi.loadResource(ids[1]) as Graphics.FontType;
            _plot.setSink(self);
        }
        if (_widths == null) {
            var ids = fontIds();
            // Dropped first, so that the old fonts and the new are never loaded together.
            _fonts = null;
            var fonts = [] as Array<Graphics.FontType>;
            // Low / avg / high's font is the plot's bottom line's, loaded above and kept: the
            // same object, not a second copy of it.
            var values = _plot.bottomFont;
            for (var i = 0; i < ids.size(); i++) {
                fonts.add((i == fontFor(LineLayout.VALUE) && values != null) ? values
                    : WatchUi.loadResource(ids[i]) as Graphics.FontType);
            }
            _fonts = fonts;
            _widths = measure(dc, fonts[0], fonts[1], fonts[2], fonts[4]);
            fontsLoaded(dc, fonts);
        }
        return frame;
    }

    // What the line's layout needs of its fonts: the time's em and cap height from its
    // ascent (Layout.em, Layout.cap), which the gaps and the heart follow, and the widths of
    // the cells, the colon, the dash, AM/PM and BPM; and the cell of low / avg / high's values.
    static function measure(
        dc as Graphics.Dc, timeFont as Graphics.FontType, figureFont as Graphics.FontType, labelFont as Graphics.FontType,
        valueFont as Graphics.FontType
    ) as LineLayout.Widths {
        var em = Layout.em(Graphics.getFontAscent(timeFont));
        var w = LineLayout.widths(em, Layout.cap(em));
        w.timeCell = widestDigit(dc, timeFont);
        w.timeColon = dc.getTextWidthInPixels(":", timeFont);
        w.figureCell = widestDigit(dc, figureFont);
        w.figureDash = dc.getTextWidthInPixels("-", figureFont);
        var am = dc.getTextWidthInPixels("AM", labelFont);
        var pm = dc.getTextWidthInPixels("PM", labelFont);
        w.meridiem = (am > pm) ? am : pm;
        w.bpm = dc.getTextWidthInPixels("BPM", labelFont);
        w.valueCell = widestDigit(dc, valueFont);
        return w;
    }

    // A digit's cell: the widest of the ten digits in the font (§6.3).
    static function widestDigit(dc as Graphics.Dc, font as Graphics.FontType) as Number {
        var widest = 0;
        for (var d = 0; d < 10; d++) {
            var w = dc.getTextWidthInPixels(d.format("%d"), font);
            if (w > widest) {
                widest = w;
            }
        }
        return widest;
    }

    // Where and how an operation is drawn, the one step drawOps takes for every operation:
    // the font object (null for the heart), the x, the top of the text's box (its baseline less
    // the font's ascent), the justification, and for a text in cells the cell and the width of
    // anything that is not a digit. Pure: LineDrawnTest measures what it returns.
    static function place(
        op as LineLayout.Op, fonts as Array<Graphics.FontType>, widths as LineLayout.Widths
    ) as LinePlacement {
        var p = new LinePlacement();
        p.x = op.x;
        p.justify = op.justify;
        if (op.kind == LineLayout.HEART) {
            p.top = op.base;
            return p;
        }
        var font = fonts[fontFor(op.role)];
        p.font = font;
        p.top = Layout.top(op.base, Graphics.getFontAscent(font));
        if (op.kind == LineLayout.CELLS) {
            if (op.role == LineLayout.VALUE) {
                // Digits only (Stats).
                p.cell = widths.valueCell;
                p.other = widths.valueCell;
            } else {
                var time = op.role == LineLayout.TIME;
                p.cell = time ? widths.timeCell : widths.figureCell;
                p.other = time ? widths.timeColon : widths.figureDash;
            }
        }
        return p;
    }

    // Draws LineLayout's operations, each where place puts it (§6): the time white, the heart in
    // the colour of the heart rate, the heart rate white or "--" grey, AM/PM, BPM and the date
    // dim. Every text goes through drawTextAt and the heart through fillPolygonAt, which
    // LineDrawnTest's recording face overrides to see exactly what is drawn.
    function drawOps(
        dc as Graphics.Dc, ops as Array<LineLayout.Op>, widths as LineLayout.Widths,
        fonts as Array<Graphics.FontType>, bpm as Number?
    ) as Void {
        var dim = Colours.dim(_mip);
        for (var i = 0; i < ops.size(); i++) {
            var op = ops[i];
            var colour = (op.role == LineLayout.TIME) ? Colours.WHITE
                : (op.role == LineLayout.RATE) ? ((bpm != null) ? Colours.WHITE : Colours.noRate(_mip))
                : (op.role == LineLayout.HEART_RATE) ? Colours.heartRate(bpm, _settings.colours, _mip)
                : dim;
            dc.setColor(colour, Graphics.COLOR_TRANSPARENT);
            var p = place(op, fonts, widths);
            var font = p.font;
            if (op.kind == LineLayout.HEART || font == null) {
                drawHeart(dc, p.x, p.top, widths.heartUnit);
            } else if (op.kind == LineLayout.CELLS) {
                drawCells(dc, op.text, p.x, p.top, font, p.cell, p.other);
            } else {
                drawTextAt(dc, p.x, p.top, font, op.text, p.justify);
            }
        }
    }

    // The fonts the face has loaded, in fontIds' order, or null before the first update: what
    // drawStats draws in. A test's face, never updated, answers with fonts it loaded itself
    // (StatsDrawnTest), so that drawStats itself runs under test.
    function loadedFonts() as Array<Graphics.FontType>? {
        return _fonts;
    }

    // The lowest, average and highest heart rate of the plot data (§11, #48), into the plot's
    // buffer (or straight to the screen where the plot is drawn so), as Plot asks after the
    // timeline or the distribution: awake only, and only with a valid minute in the period. In
    // the fonts this face loaded and their measures (loadedFonts, lineWidths); nothing before
    // they are.
    function drawStats(dc as Graphics.Dc, frame as Layout.Frame, data as PlotData, coloured as Boolean,
                       mip as Boolean) as Void {
        var fonts = loadedFonts();
        var widths = lineWidths();
        if (fonts == null || widths == null) {
            return;
        }
        drawStatsWith(dc, frame, [data.lowest, data.average(), data.highest] as Array<Number>, coloured, mip, fonts, widths);
    }

    // The three items where Stats.group puts them, on the frame's statsBase (in the gauge layout
    // Stats.gaugeBase, #75): each symbol's three
    // bars, the lit one white or (coloured) its item's colour, the others unlit, then its value in
    // cells, in the values' font, through place and drawCells as the line's digits are. Every
    // rectangle goes through fillRectangleAt and every digit through drawTextAt, each after its
    // colourAt, which StatsDrawnTest's recording face sees.
    function drawStatsWith(
        dc as Graphics.Dc, frame as Layout.Frame, values as Array<Number>, coloured as Boolean, mip as Boolean,
        fonts as Array<Graphics.FontType>, widths as LineLayout.Widths
    ) as Void {
        var s = frame.s;
        var base = frame.gauge ? Stats.gaugeBase(frame, widths.valueCell) : frame.statsBase;
        var g = Stats.group(frame.cx, s, values, widths.valueCell);
        var rises = Stats.rises(s);
        var barH = Stats.barHeight(s);
        var symbolW = Stats.symbolWidth(s);
        var unlit = Colours.statUnlit(mip);
        var valueColour = Colours.statValue(mip);
        for (var i = 0; i < 3; i++) {
            var lit = Stats.lit(i);
            for (var b = 0; b < 3; b++) {
                colourAt(dc, (b == lit) ? Colours.statLit(i, coloured, mip) : unlit);
                fillRectangleAt(dc, g.symbolX[i], base - rises[b], symbolW, barH);
            }
            var op = new LineLayout.Op(LineLayout.CELLS, LineLayout.VALUE, g.texts[i], g.valueX[i], base,
                Graphics.TEXT_JUSTIFY_LEFT);
            var p = place(op, fonts, widths);
            var font = p.font;
            if (font != null) {
                colourAt(dc, valueColour);
                drawCells(dc, op.text, p.x, p.top, font, p.cell, p.other);
            }
        }
    }

    // The face's one call that draws a text of the line, of the gauge's bottom line
    // (TimelineDraw, #75), of the distribution (DistributionDraw, #17) and of low / avg / high
    // (#48); the one that fills the distribution's and low / avg / high's rectangles; and the
    // one that sets the colour of what the plot draws through them. LineDrawnTest's and the plot
    // tests' recording face overrides all three.
    function colourAt(dc as Graphics.Dc, colour as Number) as Void {
        dc.setColor(colour, Graphics.COLOR_TRANSPARENT);
    }

    function drawTextAt(dc as Graphics.Dc, x as Number, top as Number, font as Graphics.FontType, text as String,
        justify as Number) as Void {
        dc.drawText(x, top, font, text, justify);
    }

    function fillRectangleAt(dc as Graphics.Dc, x as Number, y as Number, w as Number, h as Number) as Void {
        dc.fillRectangle(x, y, w, h);
    }

    // And the one that fills the heart, the line's and the gauge's bottom line's.
    function fillPolygonAt(dc as Graphics.Dc, points as Array<Graphics.Point2D>) as Void {
        dc.fillPolygon(points);
    }

    // And the one that fills the day's "now" disk (TimelineDraw, #75).
    function fillCircleAt(dc as Graphics.Dc, x as Float, y as Float, r as Float) as Void {
        dc.fillCircle(x, y, r);
    }

    // The heart with its tip on base, centred on x, hs its unit: on the line, as tall as the
    // digits (#43); in always-on, the block's (AlwaysOn).
    private function drawHeart(dc as Graphics.Dc, x as Number, base as Number, hs as Float) as Void {
        var heart = _heart;
        if (heart == null || x != _heartX || base != _heartBase || hs != _heartUnit) {
            heart = Heart.outline(x.toFloat(), base - Heart.rise(hs), hs);
            _heart = heart;
            _heartX = x;
            _heartBase = base;
            _heartUnit = hs;
        }
        if (dc has :setAntiAlias) {
            dc.setAntiAlias(true);
        }
        fillPolygonAt(dc, heart);
        if (dc has :setAntiAlias) {
            dc.setAntiAlias(false);
        }
    }

    // A text in cells, one character at a time, each centred where LineLayout puts it: never
    // as one string, so that a digit keeps its place whatever the others are (§6.3).
    private function drawCells(
        dc as Graphics.Dc, text as String, x as Number, top as Number, font as Graphics.FontType,
        cell as Number, other as Number
    ) as Void {
        var chars = text.toCharArray();
        var centres = LineLayout.centres(text, x, cell, other);
        for (var i = 0; i < chars.size(); i++) {
            drawTextAt(dc, centres[i], top, font, chars[i].toString(), Graphics.TEXT_JUSTIFY_CENTER);
        }
    }

    // The always-on scene (§14.2; the owner's pick, 2026-12-04, #67), safe for an AMOLED
    // screen, the same in every layout: the time over the heart rate, large, AM or PM and BPM
    // after them, a heart before the heart rate, all filled in the always-on grey and centred on
    // the screen (AlwaysOn), and over them the checkerboard that swaps its black and clear pixels
    // every minute, through maskAt, over exactly the block's box padded by MASK_PAD. Half the
    // drawn pixels are lit, and none two minutes running, where the protector allows three. No
    // plot, no date, nothing else. bpm is the current heart rate, or null for "--".
    private function drawLowPower(
        dc as Graphics.Dc, frame as Layout.Frame, time as String, meridiem as String?, bpm as Number?, minute as Number
    ) as Void {
        var fonts = _aodFonts;
        if (fonts == null) {
            var ids = alwaysOnFontIds();
            fonts = [WatchUi.loadResource(ids[0]) as Graphics.FontType, WatchUi.loadResource(ids[1]) as Graphics.FontType]
                as [Graphics.FontType, Graphics.FontType];
            _aodFonts = fonts;
        }
        var m = _aod;
        if (m == null) {
            m = measureAlwaysOn(dc, fonts[0], fonts[1]);
            _aod = m;
        }
        var ops = AlwaysOn.ops(frame.cx, frame.cy, time, meridiem, HeartRate.text(bpm), m);
        drawAlwaysOn(dc, ops, m, fonts);
        var box = AlwaysOn.box(ops, m,
            [Graphics.getFontAscent(fonts[0]), dc.getFontHeight(fonts[0])] as [Number, Number],
            [Graphics.getFontAscent(fonts[1]), dc.getFontHeight(fonts[1])] as [Number, Number], MASK_PAD);
        maskAt(dc, box[0], box[1], box[2], box[3], minute);
    }

    // What the always-on block needs of its fonts (AlwaysOn.Measures): the figures' em and the
    // labels' (Layout.em), every digit's width and the widest, the colon's and the dash's, and
    // AM's, PM's and BPM's.
    static function measureAlwaysOn(dc as Graphics.Dc, aodFigures as Graphics.FontType, aodLabels as Graphics.FontType)
        as AlwaysOn.Measures {
        var m = AlwaysOn.measures(Layout.em(Graphics.getFontAscent(aodFigures)), Layout.em(Graphics.getFontAscent(aodLabels)));
        var digits = new [10] as Array<Number>;
        for (var d = 0; d < 10; d++) {
            digits[d] = dc.getTextWidthInPixels(d.format("%d"), aodFigures);
            if (digits[d] > m.cell) {
                m.cell = digits[d];
            }
        }
        m.digits = digits;
        m.colon = dc.getTextWidthInPixels(":", aodFigures);
        m.dash = dc.getTextWidthInPixels("-", aodFigures);
        m.am = dc.getTextWidthInPixels("AM", aodLabels);
        m.pm = dc.getTextWidthInPixels("PM", aodLabels);
        m.bpm = dc.getTextWidthInPixels("BPM", aodLabels);
        return m;
    }

    // Draws AlwaysOn's operations, all in the always-on grey: the figures in cells, as the line's
    // are (drawCells), AM/PM and BPM through drawTextAt, the heart through fillPolygonAt, which
    // LowPowerTest's recording face overrides to see exactly what is drawn. fonts are always-on's,
    // in alwaysOnFontIds' order.
    function drawAlwaysOn(dc as Graphics.Dc, ops as Array<LineLayout.Op>, m as AlwaysOn.Measures,
                          fonts as [Graphics.FontType, Graphics.FontType]) as Void {
        colourAt(dc, Colours.ALWAYS_ON);
        for (var i = 0; i < ops.size(); i++) {
            var op = ops[i];
            if (op.kind == LineLayout.HEART) {
                drawHeart(dc, op.x, op.base, m.heartUnit);
            } else if (op.kind == LineLayout.CELLS) {
                drawCells(dc, op.text, op.x, Layout.top(op.base, Graphics.getFontAscent(fonts[0])), fonts[0], m.cell,
                    (op.role == LineLayout.TIME) ? m.colon : m.dash);
            } else {
                drawTextAt(dc, op.x, Layout.top(op.base, Graphics.getFontAscent(fonts[1])), fonts[1], op.text, op.justify);
            }
        }
    }

    // Blacks out every other pixel of a box, as a checkerboard fixed to the screen: a pixel
    // stays lit only where x + y + minute is even, and the other half the next minute. The
    // always-on scene's one call that masks, as drawTextAt is the one that draws a text:
    // LowPowerTest's recording face overrides it to see which boxes are masked.
    function maskAt(dc as Graphics.Dc, x as Number, y as Number, w as Number, h as Number, minute as Number) as Void {
        var checker = _checker;
        if (checker == null) {
            checker = WatchUi.loadResource(Rez.Drawables.Checker) as Graphics.BitmapType;
            _checker = checker;
        }
        var ox = Scene.checkerOrigin(x, y, minute);
        dc.setClip(x, y, w, h);
        for (var ty = y; ty < y + h; ty += CHECKER_H) {
            for (var tx = ox; tx < x + w; tx += CHECKER_W) {
                dc.drawBitmap(tx, ty, checker);
            }
        }
        dc.clearClip();
    }

    // Shown again: the recorder runs at the next update, whatever the minute (§16.4).
    function onShow() as Void {
        WatchFace.onShow();
        _shown = true;
        _coveredSince = null;
        _plot.force();
    }

    // Left: the recorder's lease is released, so that a service run right after is not turned
    // away (§16.4, step 0).
    function onHide() as Void {
        WatchFace.onHide();
        _shown = false;
        Recording.hide();
    }

    // Whether the face waits rather than updates: while a settings view of this app is over it
    // (#78). Either of two signals says so: onHide without onShow since; or WatchUi.getCurrentView()
    // naming a view of the settings (settingsView) on top, in case the watch hides nothing, which the
    // face trusts for COVER_BOUND after it first says so, and no longer: a stale answer must never
    // keep the face from drawing. Each wait, and a stale answer, is told to waited().
    function waiting() as Boolean {
        if (!_shown) {
            waited(WAIT_HIDDEN);
            return true;
        }
        var top = topView();
        if (top == null || top == self || !settingsView(top)) {
            _coveredSince = null;
            return false;
        }
        var now = timer();
        var since = _coveredSince;
        if (since == null) {
            since = now;
            _coveredSince = since;
        }
        if (now - since > COVER_BOUND) {
            waited(WAIT_STALE);
            return false;
        }
        waited(WAIT_VIEW);
        return true;
    }

    // The view on top, as WatchUi.getCurrentView() names it, or null where it cannot. A test answers
    // for the watch.
    function topView() as WatchUi.View? {
        if (WatchUi has :getCurrentView) {
            try {
                return WatchUi.getCurrentView()[0];
            } catch (e) {
            }
        }
        return null;
    }

    // The millisecond clock waiting() bounds its trust by. A test answers for it.
    function timer() as Number {
        return System.getTimer();
    }

    // What decided a wait (WAIT_HIDDEN, WAIT_VIEW) or an answer taken as stale (WAIT_STALE): nothing
    // here; the development build counts them.
    function waited(reason as Number) as Void {
    }

    // A view the settings open: the menu (WatchUi.Menu2) and the About page, which is the licence
    // page too (#66); the development build adds its measurements page. Clear history's
    // confirmation is no View to the type checker: under it the face goes by onHide.
    function settingsView(view as WatchUi.View) as Boolean {
        return view instanceof WatchUi.Menu2 || view instanceof AboutView;
    }

    // The callbacks only keep the flag and ask for a redraw: onUpdate decides the scene.
    function onEnterSleep() as Void {
        _asleep = true;
        WatchUi.requestUpdate();
    }

    function onExitSleep() as Void {
        _asleep = false;
        WatchUi.requestUpdate();
    }

}


// Where and how Face.drawOps draws one of the line's operations (Face.place).
class LinePlacement {
    var font as Graphics.FontType?;     // null for the heart
    var x as Number = 0;
    var top as Number = 0;              // the text's box; the heart's baseline
    var justify as Number = Graphics.TEXT_JUSTIFY_LEFT;
    var cell as Number = 0;             // a text in cells: a digit's cell
    var other as Number = 0;            // and anything else's width

    function initialize() {
    }
}
