using Toybox.Graphics;
using Toybox.System;
using Toybox.Time;
using Toybox.Time.Gregorian;

import Toybox.Lang;


// The plot as the face keeps it, the timeline (DESIGN.md §8) or the distribution (§9), both
// drawn from the same plot data: its input from a PlotSource, when that is read again, and the
// plot buffer (§16.8). Awake on AMOLED, the plot is drawn into a
// BufferedBitmap of the screen's size only when what it is drawn from changes, a bucket
// closing, the data, a setting, the watch's 12 or 24 hours, the time zone, the zones, and the
// buffer is copied to the screen at every update. In always-on and on MIP with the wrist down
// it is drawn straight to the screen, once a minute; so it is where no buffer can be had.
//
// The budget (§16.4, *What it costs*): an update has 60,000 instructions. A step of the source
// that walked more than SHARE samples takes the update: nothing of the plot is worked out or
// drawn again in it, and the buffer as it was is copied (or, drawn directly, only the baseline
// or the base arc). The plot data and the drawing follow at the next update. A step that
// walked SHARE or fewer, as every read after the first does (a few samples every five
// minutes), shares its update with them, so a plot drawn once a minute is never starved.
//
// What one update did is kept in lastAction, lastMs and the counts beside them, and what the
// buffer cost the face's memory in bufferBytes, for the development build's measurements.
class Plot {

    // What an update did with the plot.
    enum {
        NONE,       // nothing yet
        READ,       // read the source, and showed the buffer as it was (or the empty plot)
        REDRAW,     // drew the buffer again and copied it
        COPY,       // copied the buffer
        DIRECT      // drew straight to the screen: always-on, or no buffer to be had
    }

    // A step that walked more samples takes its update (see above).
    const SHARE = 60;
    // Plot data worked out over more minutes leaves the buffer's redraw to the next update.
    const BIG_BUILD = 180;

    var lastAction as Number = NONE;
    var lastMs as Number = 0;
    // Counted up at each update the plot did something in, so that a log can tell a new one.
    var serial as Number = 0;
    // How long the last step of the source took, how many samples it walked, how many minutes
    // the last plot data went over, and how many buckets the last drawing drew.
    var readMs as Number = 0;
    var lastWalked as Number = 0;
    var lastBuilt as Number = 0;
    var lastBuckets as Number = 0;
    // What creating the buffer took from the face's memory (System.getSystemStats().usedMemory
    // before and after), or -1 before it was created.
    var bufferBytes as Number = -1;
    // The texts at the axis's ends when the plot was last drawn, for the same log.
    var lastEnds as [String, String] = ["", ""];

    // The gauge's bottom lines' font, and the face that draws their texts (Face.drawTextAt),
    // both set by the face; the face by a weak reference, since the face holds the plot.
    var endsFont as Graphics.FontType?;
    private var _sink as WeakReference?;

    // The source of the plot data: the face's own recording (RecorderSource, #15).
    private var _source as PlotSource;
    private var _clock as Period.Clock;
    private var _data as PlotData?;
    private var _lastRead as Number?;
    // Set when the plot data is to be worked out again from the source; and whether the last
    // update worked it out over more than BIG_BUILD minutes.
    private var _rebuild as Boolean = true;
    private var _bigBuild as Boolean = false;

    // The day period's window, local midnight to local midnight, and the local 06:00, 12:00 and
    // 18:00 between them (§7.4), worked out again when the day or the time zone changes.
    private var _dayStart as Number = 0;
    private var _dayEnd as Number = 0;
    private var _dayMarks as Array<Number>?;
    private var _dayOffset as Number = 0;

    private var _buffer as Graphics.BufferedBitmapReference?;
    private var _noBuffer as Boolean = false;
    // What the buffer was last drawn for: when any of it differs, it is drawn again. The bitmap
    // itself too: a reference the graphics pool emptied and made again holds no picture.
    private var _drawnBitmap as Graphics.BufferedBitmap?;
    private var _drawnData as PlotData?;
    private var _drawnFrame as Layout.Frame?;
    private var _drawnSettings as Settings?;
    private var _drawnOpen as Number = -1;
    private var _drawnStart as Number = -1;
    private var _drawnNow as Number = -1;
    private var _drawn24 as Boolean = false;
    private var _drawnOffset as Number = 0;
    private var _drawnZones as Array<Number>?;

    function initialize(source as PlotSource, clock as Period.Clock) {
        _source = source;
        _clock = clock;
    }

    function setSink(face as Face) as Void {
        _sink = face.weak();
    }

    // The plot data, or null before the first read; for the development build's log.
    function data() as PlotData? {
        return _data;
    }

    // Brings the plot's input up to date, before anything is drawn: a step of the source (a
    // read is due at every fifth minute, every minute for the hour, Period.readDue), and the
    // plot data taken again when the step changed it or the window moved. A read that fails
    // keeps what was held, and is not tried again before the next due minute; while the source
    // rebuilds its plot data, there is none to draw (§16.7). Returns whether the step took the
    // update (more than SHARE samples). now is the current UTC minute; offset the local time's
    // offset from UTC, in minutes.
    function update(settings as Settings, now as Number, offset as Number) as Boolean {
        var window = windowFor(settings.period, now, offset);
        var due = Period.readDue(_lastRead, now, settings.period);
        if (due) {
            _lastRead = now;
        }
        var started = System.getTimer();
        var status = _source.step(now, due, window);
        lastWalked = _source.walked;
        if (status != PlotSource.IDLE) {
            readMs = System.getTimer() - started;
        }
        var data = _data;
        if (status == PlotSource.DONE || data == null || !data.window.equals(window)) {
            _rebuild = true;
        }
        var heavy = lastWalked > SHARE;
        // The source's own work in this update: minutes added or scanned.
        lastBuilt = _source.built;
        _bigBuild = lastBuilt > BIG_BUILD;
        if (_rebuild && !heavy) {
            var fresh = _source.plotData(window);
            if (_source.built > lastBuilt) {
                lastBuilt = _source.built;
                _bigBuild = lastBuilt > BIG_BUILD;
            }
            if (fresh != null) {
                _rebuild = false;
                if (!fresh.sameAs(data)) {
                    _data = fresh;
                }
            } else if (_source.rebuilding()) {
                _data = null;
            }
        }
        return heavy;
    }

    // A read at the next update, whatever the minute: the face is shown again.
    function force() as Void {
        _source.force();
    }

    // The plot, awake, before anything else is drawn (the buffer is the whole screen, black where
    // the plot is not). direct: drawn straight to the screen, as on MIP with the wrist down
    // (§16.8). heavy: the update was taken by the source's step (update).
    function draw(dc as Graphics.Dc, frame as Layout.Frame, settings as Settings, mip as Boolean, font as Graphics.FontType,
                  now as Number, offset as Number, is24Hour as Boolean, heavy as Boolean, direct as Boolean) as Void {
        var started = System.getTimer();
        var window = windowFor(settings.period, now, offset);
        var buffer = direct ? null : bufferFor(frame);
        var bitmap = (buffer != null) ? buffer.get() as Graphics.BufferedBitmap? : null;
        if (buffer != null && bitmap == null) {
            // The graphics pool took it back: a new one, drawn from scratch.
            _buffer = null;
            buffer = bufferFor(frame);
            bitmap = (buffer != null) ? buffer.get() as Graphics.BufferedBitmap? : null;
        }
        if (buffer == null || bitmap == null) {
            paint(dc, frame, settings, mip, font, window, offset, is24Hour, heavy ? null : _data);
            finish(DIRECT, started);
            return;
        }
        var stale = bitmap != _drawnBitmap || staleFor(frame, settings, window, now, offset, is24Hour);
        // A plot data worked out over a whole held span (up to 30,000 instructions, measured)
        // and a redraw (up to 48,000) would pass the update's 60,000 together: the redraw waits
        // a second. Drawn directly, once a minute, the plot is drawn at once (§16.8).
        if (stale && (heavy || _bigBuild)) {
            if (bitmap == _drawnBitmap && _drawnFrame == frame) {
                dc.drawBitmap(0, 0, bitmap);
            } else {
                // Nothing drawn yet for this frame: the empty plot, straight to the screen.
                paint(dc, frame, settings, mip, font, window, offset, is24Hour, null);
            }
            finish(READ, started);
            return;
        }
        var action = COPY;
        if (stale) {
            var bdc = bitmap.getDc();
            bdc.setColor(Colours.BLACK, Colours.BLACK);
            bdc.clear();
            paint(bdc, frame, settings, mip, font, window, offset, is24Hour, _data);
            _drawnBitmap = bitmap;
            _drawnData = _data;
            _drawnFrame = frame;
            _drawnSettings = settings;
            _drawnOpen = window.openBucket();
            _drawnStart = window.start;
            _drawnNow = (window.period == Period.HOUR) ? now : -1;
            _drawn24 = is24Hour;
            _drawnOffset = offset;
            _drawnZones = Colours.zones;
            action = REDRAW;
        }
        dc.drawBitmap(0, 0, bitmap);
        finish(action, started);
    }

    // The plot in always-on (§14.2), straight to the screen, before the mask: in an update the
    // source's step took, the baseline or the base arc alone.
    function drawLowPower(dc as Graphics.Dc, frame as Layout.Frame, settings as Settings, now as Number, offset as Number,
                          heavy as Boolean) as Void {
        var started = System.getTimer();
        if (settings.plot == Settings.PLOT_DISTRIBUTION) {
            var dist = distribution(frame, settings, false, null);
            dist.data = heavy ? null : _data;
            dist.lowPower(dc);
            lastBuckets = dist.drawn;
            finish(DIRECT, started);
            return;
        }
        var p = new TimelineDraw(frame, windowFor(settings.period, now, offset));
        p.data = heavy ? null : _data;
        if (frame.gauge) {
            p.gaugeLowPower(dc);
        } else {
            p.centreLowPower(dc);
        }
        lastBuckets = p.drawn;
        finish(DIRECT, started);
    }

    private function finish(action as Number, started as Number) as Void {
        lastAction = action;
        lastMs = System.getTimer() - started;
        serial++;
    }

    // Whether the buffer must be drawn again: anything it was drawn from has changed.
    private function staleFor(frame as Layout.Frame, settings as Settings, window as Period.Window,
                              now as Number, offset as Number, is24Hour as Boolean) as Boolean {
        return _drawnFrame != frame || _drawnSettings != settings || _drawnData != _data
            || _drawnStart != window.start || _drawnOpen != window.openBucket()
            || _drawnNow != ((window.period == Period.HOUR) ? now : -1)
            || _drawn24 != is24Hour || _drawnOffset != offset || !Colours.sameZones(_drawnZones, Colours.zones);
    }
    // The buffer, of the frame's size, made when first needed; null where it cannot be had.
    private function bufferFor(frame as Layout.Frame) as Graphics.BufferedBitmapReference? {
        var buffer = _buffer;
        if (buffer != null && _drawnFrame != null && (_drawnFrame.width != frame.width || _drawnFrame.height != frame.height)) {
            buffer = null;
        }
        if (buffer != null || _noBuffer) {
            return buffer;
        }
        if (!(Graphics has :createBufferedBitmap)) {
            _noBuffer = true;
            return null;
        }
        _drawnFrame = null;
        _buffer = null;
        var before = System.getSystemStats().usedMemory;
        try {
            buffer = Graphics.createBufferedBitmap({ :width => frame.width, :height => frame.height });
        } catch (e) {
            buffer = null;
        }
        bufferBytes = System.getSystemStats().usedMemory - before;
        _buffer = buffer;
        if (buffer == null) {
            _noBuffer = true;
        }
        return buffer;
    }

    // Draws the plot awake into dc from data (null: the baseline or the base arc alone), the
    // timeline or the distribution as the settings say, and keeps what it drew for the log; then
    // the lowest, average and highest heart rate (§11, #48), from the same data, through the
    // face: shown by the derived settings (always in Lite), and only with a valid minute in the
    // period, so neither while the plot data is being built nor for an empty history (§13).
    private function paint(dc as Graphics.Dc, frame as Layout.Frame, settings as Settings, mip as Boolean,
                           font as Graphics.FontType, window as Period.Window, offset as Number, is24Hour as Boolean,
                           data as PlotData?) as Void {
        if (settings.plot == Settings.PLOT_DISTRIBUTION) {
            var dist = distribution(frame, settings, mip, font);
            dist.data = data;
            dist.awake(dc);
            lastBuckets = dist.drawn;
            lastEnds = ["", ""];
        } else {
            var p = painter(frame, settings, mip, font, window, offset, is24Hour);
            p.data = data;
            p.awake(dc, frame.gauge);
            lastBuckets = p.drawn;
            lastEnds = p.ends;
        }
        var ref = _sink;
        var face = (ref != null) ? ref.get() as Face? : null;
        if (settings.showStats && data != null && !data.isEmpty() && face != null) {
            face.drawStats(dc, frame, data, settings.statColours, mip);
        }
    }

    // A drawing of the distribution (§9): always in the centre layout's rectangle, with the
    // bands and range of the settings, the wearer's zones and maximum as Colours holds them
    // (§9.2), and the face to draw its texts and rectangles through.
    private function distribution(frame as Layout.Frame, settings as Settings, mip as Boolean,
                                  font as Graphics.FontType?) as DistributionDraw {
        var p = new DistributionDraw(frame);
        p.bands = settings.bands;
        p.range = settings.distRange;
        p.zones = Colours.zones;
        p.colours = settings.colours;
        p.mip = mip;
        p.font = font;
        var ref = _sink;
        p.sink = (ref != null) ? ref.get() as Face? : null;
        return p;
    }

    // A drawing of the timeline, with what it needs worked out: the window, the texts at the
    // axis's ends and the marks along it.
    private function painter(frame as Layout.Frame, settings as Settings, mip as Boolean, font as Graphics.FontType,
                             window as Period.Window, offset as Number, is24Hour as Boolean) as TimelineDraw {
        var p = new TimelineDraw(frame, window);
        p.data = _data;
        p.theme = settings.theme;
        p.colours = settings.colours;
        p.mip = mip;
        p.font = font;
        p.endsFont = endsFont;
        var ref = _sink;
        p.sink = (ref != null) ? ref.get() as Face? : null;
        p.marks = Timeline.marks(window, (window.period == Period.WEEK)
            ? Period.midnights(window.start, window.start + window.span(), _clock) : _dayMarks);
        var last = (window.period == Period.LAST_24H) ? window.start + window.span() : window.now;
        p.ends = Timeline.ends(window.period, local(window.start), local(last), is24Hour);
        return p;
    }

    // The window of a period at a minute. The day's is worked out from the local midnights,
    // again only when the day or the offset has changed.
    private function windowFor(period as Number, now as Number, offset as Number) as Period.Window {
        if (period == Period.DAY && (now < _dayStart || now >= _dayEnd || offset != _dayOffset)) {
            _dayOffset = offset;
            var day = Period.day(now, _clock);
            _dayStart = day[0];
            _dayEnd = day[1];
            _dayMarks = [day[2], day[3], day[4]] as Array<Number>;
        }
        return Period.window(period, now, _dayStart, _dayEnd);
    }

    // The local time of a UTC minute.
    private function local(minute as Number) as Timeline.Local {
        var info = Gregorian.info(new Time.Moment(minute * 60), Time.FORMAT_SHORT);
        return [info.day_of_week as Number, info.day, info.month as Number, info.hour, info.min] as Timeline.Local;
    }

}


// The local time of day from Gregorian.info, which the day across a change of the clocks rests
// on (§7.4): that it applies the rules of the moment it is given is [measure] (§20).
class GregorianClock extends Period.Clock {

    function initialize() {
        Clock.initialize();
    }

    function minuteOfDay(minute as Number) as Number {
        var info = Gregorian.info(new Time.Moment(minute * 60), Time.FORMAT_SHORT);
        return info.hour * 60 + info.min;
    }

}
