using Toybox.Graphics;
using Toybox.System;
using Toybox.Time;
using Toybox.Time.Gregorian;

import Toybox.Lang;


// The timeline (DESIGN.md §8) as the face keeps it: its input from a PlotSource, when that is
// read again, and the plot buffer (§16.8). Awake, the plot is drawn into a BufferedBitmap of
// the screen's size only when what it is drawn from changes, a bucket closing, the data, a
// setting, the watch's 12 or 24 hours, the time zone, and the buffer is copied to the screen at
// every update; where no buffer can be had it is drawn straight to the screen. In always-on it
// is drawn directly, as the grey line of §14.2.
//
// What one update did is kept in lastAction and lastMs, and what the buffer cost the face's
// memory in bufferBytes, for the development build's measurements (#16).
class Plot {

    // What an update did with the plot.
    enum {
        NONE,       // nothing yet
        READ,       // read the source, and showed the buffer as it was (or the empty plot)
        REDRAW,     // drew the buffer again and copied it
        COPY,       // copied the buffer
        DIRECT      // drew straight to the screen: always-on, or no buffer to be had
    }

    var lastAction as Number = NONE;
    var lastMs as Number = 0;
    // How long the last read of the source took.
    var readMs as Number = 0;
    // What creating the buffer took from the face's memory (System.getSystemStats().usedMemory
    // before and after), or -1 before it was created.
    var bufferBytes as Number = -1;
    // The texts at the axis's ends when the buffer was last drawn, for the same log.
    var lastEnds as [String, String] = ["", ""];

    // The source of the plot data. #15 replaces the system history with the recorder.
    private var _source as PlotSource = new HistorySource();
    private var _data as PlotData?;
    private var _lastRead as Number?;

    // The day period's window, local midnight to local midnight, and the local 06:00, 12:00 and
    // 18:00 between them (§7.4), worked out again when the day or the time zone changes.
    private var _dayStart as Number = 0;
    private var _dayEnd as Number = 0;
    private var _dayMarks as Array<Number>?;
    private var _dayOffset as Number = 0;

    private var _buffer as Graphics.BufferedBitmapReference?;
    private var _noBuffer as Boolean = false;
    // What the buffer was last drawn for: when any of it differs, it is drawn again.
    private var _drawnData as PlotData?;
    private var _drawnFrame as Layout.Frame?;
    private var _drawnSettings as Settings?;
    private var _drawnOpen as Number = -1;
    private var _drawnStart as Number = -1;
    private var _drawnNow as Number = -1;
    private var _drawn24 as Boolean = false;
    private var _drawnOffset as Number = 0;
    private var _drawnZones as Array<Number>?;

    function initialize() {
    }

    // The plot data, or null before the first read; for the development build's log.
    function data() as PlotData? {
        return _data;
    }

    // Brings the plot's input up to date, before anything is drawn: reads the source when the
    // window has moved or a read is due (Period.readDue). Returns whether it read, in which
    // case the update has spent its budget on the read (§16.4, *What it costs*) and the buffer
    // is drawn again at the next one. now is the current UTC minute; offset the local time's
    // offset from UTC, in minutes.
    function update(settings as Settings, now as Number, offset as Number) as Boolean {
        var window = windowFor(settings.period, now, offset);
        var data = _data;
        if (data != null && data.window.equals(window) && !Period.readDue(_lastRead, now, settings.period)) {
            return false;
        }
        _lastRead = now;
        var started = System.getTimer();
        var fresh = _source.read(window);
        readMs = System.getTimer() - started;
        if (fresh == null) {
            // Nothing to be had now: what was read before stands while it is for this window.
            if (data != null && !data.window.equals(window)) {
                _data = null;
            }
        } else if (!fresh.sameAs(data)) {
            _data = fresh;
        }
        return true;
    }

    // The plot, awake: the buffer copied, drawn again first if it is stale; or in an update
    // that read the source, the buffer as it was. Before anything else is drawn: the buffer is
    // the whole screen, black where the plot is not.
    function draw(dc as Graphics.Dc, frame as Layout.Frame, settings as Settings, mip as Boolean, font as Graphics.FontType,
                  now as Number, offset as Number, is24Hour as Boolean, read as Boolean) as Void {
        var started = System.getTimer();
        var window = windowFor(settings.period, now, offset);
        var buffer = bufferFor(frame);
        if (buffer == null) {
            // §16.8: where the buffer cannot be had, the plot is drawn at each update, after a
            // read too. Every product of the list has the buffer (API level 4.0.0 and up).
            painter(frame, settings, mip, font, window, offset, is24Hour).awake(dc, frame.gauge);
            finish(DIRECT, started);
            return;
        }
        var stale = staleFor(frame, settings, window, now, offset, is24Hour);
        if (read && stale) {
            if (_drawnFrame == null || _drawnFrame != frame) {
                // Nothing drawn yet for this frame: the empty plot, straight to the screen.
                var empty = painter(frame, settings, mip, font, window, offset, is24Hour);
                empty.data = null;
                empty.awake(dc, frame.gauge);
            } else {
                dc.drawBitmap(0, 0, buffer);
            }
            finish(READ, started);
            return;
        }
        var action = COPY;
        if (stale) {
            var bitmap = buffer.get() as Graphics.BufferedBitmap?;
            if (bitmap == null) {
                // The graphics pool took it back: made again at the next update.
                _buffer = null;
                painter(frame, settings, mip, font, window, offset, is24Hour).awake(dc, frame.gauge);
                finish(DIRECT, started);
                return;
            }
            var bdc = bitmap.getDc();
            bdc.setColor(Colours.BLACK, Colours.BLACK);
            bdc.clear();
            var p = painter(frame, settings, mip, font, window, offset, is24Hour);
            lastEnds = p.ends;
            p.awake(bdc, frame.gauge);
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
        dc.drawBitmap(0, 0, buffer);
        finish(action, started);
    }

    // The plot in always-on (§14.2), straight to the screen, before the mask.
    function drawLowPower(dc as Graphics.Dc, frame as Layout.Frame, settings as Settings, now as Number, offset as Number) as Void {
        var started = System.getTimer();
        var p = new TimelineDraw(frame, windowFor(settings.period, now, offset));
        p.data = _data;
        if (frame.gauge) {
            p.gaugeLowPower(dc);
        } else {
            p.centreLowPower(dc);
        }
        finish(DIRECT, started);
    }

    private function finish(action as Number, started as Number) as Void {
        lastAction = action;
        lastMs = System.getTimer() - started;
    }

    // Whether the buffer must be drawn again: anything it was drawn from has changed.
    private function staleFor(frame as Layout.Frame, settings as Settings, window as Period.Window,
                              now as Number, offset as Number, is24Hour as Boolean) as Boolean {
        return _drawnFrame != frame || _drawnSettings != settings || _drawnData != _data
            || _drawnStart != window.start || _drawnOpen != window.openBucket()
            || _drawnNow != ((window.period == Period.HOUR) ? now : -1)
            || _drawn24 != is24Hour || _drawnOffset != offset || _drawnZones != Colours.zones;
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
        p.marks = Timeline.marks(window, offset, _dayMarks);
        var last = (window.period == Period.LAST_24H) ? window.start + window.span() : window.now;
        p.ends = Timeline.ends(window.period, local(window.start), local(last), is24Hour);
        return p;
    }

    // The window of a period at a minute. The day's is worked out from the local midnights,
    // again only when the day or the offset has changed.
    private function windowFor(period as Number, now as Number, offset as Number) as Period.Window {
        if (period == Period.DAY && (now < _dayStart || now >= _dayEnd || offset != _dayOffset)) {
            _dayOffset = offset;
            var since = ((now + offset) % Period.DAY_MINUTES + Period.DAY_MINUTES) % Period.DAY_MINUTES;
            _dayStart = localAt(now - since, 0);
            _dayEnd = localAt(_dayStart + Period.DAY_MINUTES, 0);
            _dayMarks = [localAt(_dayStart + 360, 360), localAt(_dayStart + 720, 720), localAt(_dayStart + 1080, 1080)]
                as Array<Number>;
        }
        return Period.window(period, now, _dayStart, _dayEnd);
    }

    // The minute near a guess whose local time of day is `want`, minutes after midnight: the
    // guess put right by what Gregorian.info says it reads, across a change of the clocks.
    private function localAt(guess as Number, want as Number) as Number {
        var t = local(guess);
        return Period.adjust(guess, want, t[3] * 60 + t[4]);
    }

    // The local time of a UTC minute.
    private function local(minute as Number) as Timeline.Local {
        var info = Gregorian.info(new Time.Moment(minute * 60), Time.FORMAT_SHORT);
        return [info.day_of_week as Number, info.day, info.month as Number, info.hour, info.min] as Timeline.Local;
    }

}

