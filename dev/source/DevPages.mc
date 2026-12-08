using Toybox.Graphics;
using Toybox.Math;
using Toybox.System;
using Toybox.Time;
using Toybox.Time.Gregorian;

import Toybox.Lang;


// Formatting shared by the page and the log.
module DevText {

    // hh:mm, local; --:-- for never.
    function clock(time as Number) as String {
        if (time <= 0) {
            return "--:--";
        }
        var info = Gregorian.info(new Time.Moment(time), Time.FORMAT_SHORT);
        return info.hour.format("%02d") + ":" + info.min.format("%02d");
    }

    // MM-DD hh:mm, local.
    function stamp(time as Number) as String {
        if (time <= 0) {
            return "never";
        }
        var info = Gregorian.info(new Time.Moment(time), Time.FORMAT_SHORT);
        return (info.month as Number).format("%02d") + "-" + info.day.format("%02d") + " " + clock(time);
    }

    function code(value as Number) as String {
        switch (value) {
            case DevCalls.OK_VALUE: return "ok val";
            case DevCalls.OK_NO_VALUE: return "ok none";
            case DevCalls.NO_SYMBOL: return "no sym";
            case DevCalls.RETURNED_NULL: return "null";
            case DevCalls.EXCEPTION: return "threw";
        }
        return "not run";
    }

    function signed(value as Number) as String {
        return ((value >= 0) ? "+" : "") + value;
    }

    // The age of a timestamp at `now`, in minutes, or - for none.
    function minutesAgo(now as Number, time as Number) as String {
        return (time <= 0) ? "-" : ((now - time) / 60) + "m";
    }

    function secondsAgo(now as Number, time as Number) as String {
        return (time <= 0) ? "-" : (now - time) + "s";
    }

    // A sum over a count, to one decimal.
    function mean(sum as Number, count as Number) as String {
        if (count <= 0) {
            return "-";
        }
        var tenths = sum * 10 / count;
        return (tenths / 10) + "." + (tenths % 10);
    }

    function head(text as String, length as Number) as String {
        return (text.length() > length) ? (text.substring(0, length) as String) : text;
    }

    // One summary as one line, for the device log: the call, the time, the number of samples,
    // the oldest one's age and the number of invalid ones, then the rest.
    function summaryLine(h as Array<Number>, slot as Number, tag as String) as String {
        var at = slot * Hist.SIZE;
        var now = h[at + Hist.TIME];
        return tag + " " + clock(now)
            + " " + h[at + Hist.N]
            + " " + minutesAgo(now, h[at + Hist.OLDEST])
            + " i" + h[at + Hist.INVALID]
            + " nw=" + h[at + Hist.NO_WHEN]
            + " c=" + h[at + Hist.CODE]
            + " new=" + secondsAgo(now, h[at + Hist.NEWEST])
            + " d=" + h[at + Hist.MIN_GAP] + "/" + h[at + Hist.MEDIAN] + "/" + h[at + Hist.MAX_GAP]
            + " gaps=" + h[at + Hist.GAPS] + " short=" + h[at + Hist.SHORT] + " back=" + h[at + Hist.BACKWARDS]
            + " at=" + clock(h[at + Hist.MAX_GAP_AT])
            + " lo=" + h[at + Hist.LOW] + " hi=" + h[at + Hist.HIGH] + " sum=" + h[at + Hist.SUM]
            + " ms=" + h[at + Hist.MS];
    }

}


// The measurements page: what each of its screens says, as lines of text, and where the
// lines go. The first line of a screen is its title. Only the screen shown is laid out, from the
// collectors and from what that screen read for itself (DevScreen), never every screen at once;
// and what the screens say is data, a resource per screen that tools/dev-screens.py writes, read
// for the screen shown, not code held all day (#78: about 6 KB). Pure but for the clock
// conversions and screen 7's free memory now, so that a test can read every screen and check it.
module DevPages {

    // Screen 1 is the update times awake since #79 (check A's until #95), and 16 those in always-on.
    enum {
        AWAKE_TIMES, SENSOR, MONITOR, MINUTES, DISPLAY, LOW_POWER, STARTS, SAVES, SERVICE, RUNS, PROBES, DEPTH,
        SHAPE, RECORDER, STORE, LOW_TIMES,
        COUNT
    }

    // A screen has its title and at most this many lines.
    const MAX_LINES = 8;
    const FONT = Graphics.FONT_XTINY;

    // The screens' resources, in the order above (tools/dev-screens.py writes them).
    function resource(page as Number) as ResourceId {
        return [Rez.JsonData.DevScreen1, Rez.JsonData.DevScreen2, Rez.JsonData.DevScreen3, Rez.JsonData.DevScreen4,
            Rez.JsonData.DevScreen5, Rez.JsonData.DevScreen6, Rez.JsonData.DevScreen7, Rez.JsonData.DevScreen8,
            Rez.JsonData.DevScreen9, Rez.JsonData.DevScreen10, Rez.JsonData.DevScreen11, Rez.JsonData.DevScreen12,
            Rez.JsonData.DevScreen13, Rez.JsonData.DevScreen14, Rez.JsonData.DevScreen15, Rez.JsonData.DevScreen16][page]
            as ResourceId;
    }

    // What a screen's lines are made of (tools/dev-screens.py, which checks these against its own and
    // says how a line is written): a figure is fmt * 100000 + src * 1000 + index, an index from 500 on
    // counting from the end.
    enum {
        F_NUM, F_CLOCK, F_STAMP, F_CODE, F_SIGNED, F_MIN_AGO, F_SEC_AGO, F_MEAN, F_OUTCOME, F_FLOOR, F_FLAG,
        F_LATE, F_TEXT, F_PAGE_BYTES, F_FREE
    }
    enum {
        S_COUNTERS, S_HISTORY, S_MATCH, S_PROBES, S_ALL, S_ASLEEP, S_STARTS, S_NUMBERS, S_MORE, S_SCREEN_TEXT, S_ERROR,
        S_WORDS
    }
    // A line's guard, a figure of format GUARD + kind: the line is shown only when the figure is above
    // 0, or its source empty.
    enum { G_POSITIVE, G_EMPTY }
    const GUARD = 98;

    // The screen's title, numbered as tools/dev-screens.py writes it (screen 1 is the update times since
    // #79, 13 the history's shape since #107, 16 is new with #79, and every screen keeps its number, out
    // of 16 since #79), then each of its
    // lines that has its figures. No line is longer than about 20 characters with a day's figures: the
    // smallest font is wide on some products (a Venu Sq 2 has room for 22).
    function lines(page as Number, s as DevStats, screen as DevScreen) as Array<String> {
        var spec = screen.spec;
        var out = [spec[0]] as Array<String>;
        for (var i = 1; i < spec.size(); i++) {
            var text = line(spec[i], s, screen);
            if (text != null) {
                out.add(text);
            }
        }
        return out;
    }

    // One line, its text with each figure between bars written out, or null when a figure is
    // missing or its guard says no.
    function line(spec as String, s as DevStats, screen as DevScreen) as String? {
        var text = "";
        var rest = spec;
        var figure = false;
        // The first figure of a format of two, waiting for the second.
        var first = null as Number?;
        var firstFmt = 0;
        while (true) {
            var bar = rest.find("|");
            var part = (bar == null) ? rest : rest.substring(0, bar) as String;
            if (!figure) {
                text += part;
            } else {
                var code = part.toNumber() as Number;
                var fmt = code / 100000;
                var v = (fmt == F_TEXT || fmt == F_FREE) ? 0 : figureOf(code, s, screen);
                if (fmt >= GUARD) {
                    var shown = (fmt - GUARD == G_EMPTY) ? size(source(code, s, screen)) == 0 : v > 0;
                    if (!shown) {
                        return null;
                    }
                } else if (v == MISSING) {
                    return null;
                } else if (first != null) {
                    text += (firstFmt == F_MEAN) ? DevText.mean(first, v)
                        : ((firstFmt == F_MIN_AGO) ? DevText.minutesAgo(v, first) : DevText.secondsAgo(v, first));
                    first = null;
                } else if (fmt == F_MEAN || fmt == F_MIN_AGO || fmt == F_SEC_AGO) {
                    first = v;
                    firstFmt = fmt;
                } else if (fmt == F_TEXT) {
                    var from = source(code, s, screen);
                    var t = (from instanceof Lang.String) ? from : at(from, code);
                    if (!(t instanceof Lang.String) || t.length() == 0) {
                        return null;
                    }
                    text += DevText.head(t, 20);
                } else if (fmt == F_FREE) {
                    text += System.getSystemStats().freeMemory;
                } else {
                    text += format(fmt, v);
                }
            }
            if (bar == null) {
                return text;
            }
            rest = rest.substring(bar + 1, rest.length()) as String;
            figure = !figure;
        }
        return text;
    }

    function format(fmt as Number, v as Number) as String {
        switch (fmt) {
            case F_CLOCK: return DevText.clock(v);
            case F_STAMP: return DevText.stamp(v);
            case F_CODE: return DevText.code(v);
            case F_SIGNED: return DevText.signed(v);
            case F_OUTCOME: return DevRec.outcome(v);
            case F_FLOOR: return DevRec.floor(v);
            case F_FLAG: return DevRec.flag(v);
            case F_LATE: return (v == DevCalls.NONE) ? "-" : DevText.signed(v);
            case F_PAGE_BYTES: return (v * Page.SIZE).toString();
        }
        return v.toString();
    }

    // Where a figure is read from.
    function source(code as Number, s as DevStats, screen as DevScreen) as Array<Number> or Array<String> or String {
        switch ((code / 1000) % 100) {
            case S_COUNTERS: return s.counters;
            case S_HISTORY: return s.history;
            case S_MATCH: return s.match;
            case S_PROBES: return s.probes;
            case S_ALL: return s.minutes.all;
            case S_ASLEEP: return s.minutes.asleep;
            case S_STARTS: return s.starts;
            case S_NUMBERS: return screen.numbers;
            case S_MORE: return screen.more;
            case S_SCREEN_TEXT: return screen.text;
            case S_WORDS: return screen.words;
        }
        return s.error;
    }

    function size(from as Array<Number> or Array<String> or String) as Number {
        return (from instanceof Lang.String) ? from.length() : from.size();
    }

    // The element a figure names, or null past either end.
    function at(from as Array<Number> or Array<String>, code as Number) as Number or String or Null {
        var i = code % 1000;
        if (i >= 500) {
            i = from.size() - (1000 - i);
        }
        return (i >= 0 && i < from.size()) ? from[i] : null;
    }

    // What figureOf answers for a figure that is missing: no figure is this.
    const MISSING = -99998;

    // A figure's number, or MISSING.
    function figureOf(code as Number, s as DevStats, screen as DevScreen) as Number {
        var from = source(code, s, screen);
        var v = (from instanceof Lang.Array) ? at(from, code) : null;
        return (v instanceof Lang.Number) ? v : MISSING;
    }

    // ---- Where the lines go ----

    // The distance between lines: the font's height, or less when count lines would not
    // fit in four fifths of the screen's height.
    function pitch(fontHeight as Number, count as Number, height as Number) as Number {
        var room = height * 4 / 5;
        return (count * fontHeight > room) ? room / count : fontHeight;
    }

    // The top of line i of count, the block centred on the screen.
    function top(i as Number, count as Number, linePitch as Number, height as Number) as Number {
        return (height - count * linePitch) / 2 + i * linePitch;
    }

    // The width a line has from y to y + lineHeight: the screen's, or on a round screen the
    // shorter of the chords at its two edges, less a margin.
    function room(y as Number, lineHeight as Number, width as Number, height as Number, round as Boolean) as Number {
        if (!round) {
            return width - 8;
        }
        var radius = width / 2;
        var a = y - height / 2;
        var b = y + lineHeight - height / 2;
        if (a < 0) {
            a = -a;
        }
        if (b < 0) {
            b = -b;
        }
        var d = (a > b) ? a : b;
        if (d >= radius) {
            return 0;
        }
        return (2 * Math.sqrt(radius * radius - d * d)).toNumber() - 8;
    }

    function draw(dc as Graphics.Dc, text as Array<String>) as Void {
        var width = dc.getWidth();
        var height = dc.getHeight();
        var count = text.size();
        var linePitch = pitch(dc.getFontHeight(FONT), count, height);
        for (var i = 0; i < count; i++) {
            dc.setColor((i == 0) ? Graphics.COLOR_YELLOW : Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.drawText(width / 2, top(i, count, linePitch, height), FONT, text[i], Graphics.TEXT_JUSTIFY_CENTER);
        }
    }

}
