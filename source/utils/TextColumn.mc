using Toybox.Math;

import Toybox.Lang;


// The About page's column of text (DESIGN.md §15.4; owner, 2026-12-05, #66), as the mock that the
// owner approved lays it out: the arithmetic and the decisions, with the text's widths measured by
// a function passed in, so that a test can give one of its own. About draws.
//
// The text stands in a window from WINDOW of the screen's height to 1 - WINDOW, the bands above and
// below left clear, so that no line is ever cut by a round screen's edge. The column is as wide as
// the round screen at the window's top, less MARGIN of the screen each side (on a rectangular
// screen, the screen's width less the margins), so every line in the window is on the glass. Each
// block wraps greedily by words to that width. Text taller than the window scrolls; shorter text is
// centred in it.
module TextColumn {

    const WINDOW = 0.15;
    const MARGIN = 0.04;
    // The characters spaceAfter copies at a time to look for a space.
    const SPAN = 16;

    // The window's top and bottom on a screen this high.
    function window(height as Number) as [Number, Number] {
        var top = Math.round(height * WINDOW).toNumber();
        return [top, height - top];
    }

    // The column's width on a screen of this size: on a round one, the chord at the window's top
    // less the margins, rounded down.
    function width(screenWidth as Number, screenHeight as Number, round as Boolean) as Number {
        var margin = Math.round(screenWidth * MARGIN).toNumber();
        if (!round) {
            return screenWidth - 2 * margin;
        }
        var r = screenWidth / 2.0;
        var dy = r - window(screenHeight)[0];
        return Math.floor(2 * Math.sqrt(r * r - dy * dy) - 2 * margin).toNumber();
    }

    // text in lines no wider than width, as measure measures them: greedily, a word at a time,
    // words parted by single spaces. A word wider than the column on its own (the e-mail address)
    // is broken where cutOf says, its pieces joined with no space; one that cannot be broken keeps
    // a line of its own, too wide.
    //
    // It walks the text by index and copies out only the word at hand (#95): no copy of the rest
    // of the text is made at each word, which on the watch, under the settings, the licence's
    // longest block (591 characters) could not afford beside the text itself.
    function wrap(text as String, width as Number, measure as Method(text as String) as Number) as Array<String> {
        var lines = [] as Array<String>;
        var line = "";
        var n = text.length();
        var from = 0;
        while (from < n) {
            var to = spaceAfter(text, from, n);
            if (to == from) {
                from += 1;
                continue;
            }
            var word = text.substring(from, to) as String;
            from = to + 1;
            var glue = true;
            while (measure.invoke(word) > width) {
                var cut = cutOf(word, width, measure);
                if (cut < 0) {
                    break;
                }
                line = place(lines, line, word.substring(0, cut) as String, glue, width, measure);
                word = word.substring(cut, word.length()) as String;
                glue = false;
            }
            line = place(lines, line, word, glue, width, measure);
        }
        if (line.length() > 0) {
            lines.add(line);
        }
        return lines;
    }

    // Where the first space at or after from stands in text, n long; n if there is none. It looks
    // through the text SPAN characters at a time, so that what it copies to search is no longer
    // than that, whatever the text's length.
    function spaceAfter(text as String, from as Number, n as Number) as Number {
        while (from < n) {
            var to = (from + SPAN < n) ? from + SPAN : n;
            var at = (text.substring(from, to) as String).find(" ");
            if (at != null) {
                return from + at;
            }
            from = to;
        }
        return n;
    }

    // The line with piece after it, after a space if glue, while that fits; otherwise the line is
    // done, added to lines, and piece starts the next. Returns the line now open.
    function place(lines as Array<String>, line as String, piece as String, glue as Boolean, width as Number,
            measure as Method(text as String) as Number) as String {
        if (line.length() == 0) {
            return piece;
        }
        var joined = glue ? line + " " + piece : line + piece;
        if (measure.invoke(joined) <= width) {
            return joined;
        }
        lines.add(line);
        return piece;
    }

    // Where a word too wide for the column breaks: after its @ if what comes before fits, else
    // after the last . (or @) that leaves a piece that fits and something after it; -1 where
    // there is none.
    function cutOf(word as String, width as Number, measure as Method(text as String) as Number) as Number {
        var n = word.length();
        var at = word.find("@");
        if (at != null && at + 1 < n && measure.invoke(word.substring(0, at + 1) as String) <= width) {
            return at + 1;
        }
        var chars = word.toCharArray();
        for (var i = n - 1; i >= 1; i--) {
            var c = chars[i - 1];
            if ((c == '.' || c == '@') && measure.invoke(word.substring(0, i) as String) <= width) {
                return i;
            }
        }
        return -1;
    }

    // How far text total high scrolls in a window this high: none when it fits.
    function maxScroll(total as Number, window as Number) as Number {
        return (total > window) ? total - window : 0;
    }

    // A scroll offset kept between none and the most.
    function clamp(offset as Number, most as Number) as Number {
        if (offset > most) {
            offset = most;
        }
        return (offset < 0) ? 0 : offset;
    }

    // Where the text's top stands, for a window from top, window high: scrolled up by scroll
    // (clamped) when the text is taller, else centred in the window.
    function textTop(top as Number, window as Number, total as Number, scroll as Number) as Number {
        var most = maxScroll(total, window);
        if (most > 0) {
            return top - clamp(scroll, most);
        }
        return top + Math.round((window - total) / 2.0).toNumber();
    }

}
