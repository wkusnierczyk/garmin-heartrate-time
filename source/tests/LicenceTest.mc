using Toybox.Graphics;
using Toybox.Math;
using Toybox.System;
using Toybox.Test;
using Toybox.WatchUi;

import Toybox.Lang;


// The licence page (DESIGN.md §15.5; owner, 2026-12-06, #66): its blocks and their kinds, the
// page's turn and its clamp, the scroll bar's thumb, the blocks wrapped within the column on this
// watch with its own fonts and on every family with them scaled, the drawing into a recorder, and
// that hidden it holds nothing. That the strings are the licence file word for word is
// tools/check-font-config.py's to check (make check).
(:test)
class LicenceTest {

    static function near(got as Float, want as Float, what as String) as Void {
        Test.assertMessage((got - want).abs() < 0.0001, what + ": " + want + ", not " + got);
    }

    // The licence file's blocks in order: the copyright line first, the About page's word for word;
    // the title white; the five headings grey; every paragraph light grey, the disclaimer's
    // capitals included.
    (:test)
    static function theBlocksAreTheLicencesWithTheirKinds(logger as Test.Logger) as Boolean {
        var ids = Licence.ids();
        Test.assertEqual(ids.size(), 23);
        Test.assertEqualMessage(WatchUi.loadResource(ids[0]) as String, WatchUi.loadResource(Rez.Strings.AboutCopyright) as String,
            "the page starts with the copyright line, as the file does");
        var headings = {3 => "PREAMBLE", 6 => "DEFINITIONS", 12 => "PERMISSION & CONDITIONS", 19 => "TERMINATION",
            21 => "DISCLAIMER"} as Dictionary<Number, String>;
        for (var i = 0; i < ids.size(); i++) {
            var text = WatchUi.loadResource(ids[i]) as String;
            var kind = Licence.kindOf(text);
            if (i == 2) {
                Test.assertEqual(text, "SIL OPEN FONT LICENSE Version 1.1 - 26 February 2007");
                Test.assertEqualMessage(kind, About.TITLE, "the title is white");
            } else if (headings.hasKey(i)) {
                Test.assertEqual(text, headings[i] as String);
                Test.assertEqualMessage(kind, About.LABEL, text + " is a heading, grey");
            } else {
                Test.assertEqualMessage(kind, About.NOTE, "block " + (i + 1) + " is a paragraph, light grey");
            }
        }
        Test.assertEqual(Licence.kindOf("THE FONT SOFTWARE IS PROVIDED \"AS IS\""), About.NOTE);
        Test.assertEqual(About.colourOf(About.LABEL, false), 0xAAAAAA);
        Test.assertEqual(About.colourOf(About.NOTE, false), 0xD0D0D0);
        Test.assertEqual(About.colourOf(About.NOTE, true), 0xAAAAAA);
        // The owner, 2026-12-06: on MIP the licence's headings are white, as its title; the About
        // page's labels stay grey, and on AMOLED the headings too.
        Test.assertEqual(About.pageColourOf(About.LABEL, true, true), 0xFFFFFF);
        Test.assertEqual(About.pageColourOf(About.LABEL, false, true), 0xAAAAAA);
        Test.assertEqual(About.pageColourOf(About.LABEL, true, false), 0xAAAAAA);
        Test.assertEqual(About.pageColourOf(About.NOTE, true, true), 0xAAAAAA);
        Test.assertEqual(About.pageColourOf(About.TITLE, true, true), 0xFFFFFF);
        return true;
    }

    // A page's turn is the window less one line, in whole lines; a line at least.
    (:test)
    static function aTurnIsTheWindowLessALine(logger as Test.Logger) as Boolean {
        Test.assertEqualMessage(Licence.step(292, 31), 248, "the epix: 9 lines in the window, 8 turned");
        Test.assertEqual(Licence.step(182, 26), 156);
        Test.assertEqual(Licence.step(310, 31), 279);
        Test.assertEqualMessage(Licence.step(62, 31), 31, "two lines: one");
        Test.assertEqualMessage(Licence.step(40, 31), 31, "a line at least");
        return true;
    }

    // Down a turn at a time to the end, the last turn shorter, and no further; up a turn, and to the
    // top and no further; hidden, the page lets its counts go.
    (:test)
    static function thePageTurnsAndIsClamped(logger as Test.Logger) as Boolean {
        var dc = LineDrawnTest.measuringDc();
        if (dc == null) {
            return false;
        }
        var settings = System.getDeviceSettings();
        var view = new AboutView(true);
        var delegate = new AboutDelegate(view);
        var layout = view.layOut(dc, settings.screenWidth, settings.screenHeight);
        var most = layout.maxScroll();
        Test.assertMessage(most > layout.step, "the licence is pages long");
        Test.assertEqual(layout.step, Licence.step(layout.bottom - layout.top, layout.line));
        Test.assertMessage(!view.scroll(-1), "nothing above the top");
        Test.assertMessage(delegate.onNextPage(), "down is handled");
        Test.assertEqualMessage(view.offset, layout.step, "a turn down");
        var turns = 1;
        while (view.scroll(1)) {
            turns += 1;
        }
        Test.assertEqualMessage(view.offset, most, "to the end, and no further");
        Test.assertEqualMessage(turns, (most + layout.step - 1) / layout.step, "a turn at a time, the last shorter");
        Test.assertMessage(delegate.onPreviousPage(), "up is handled");
        Test.assertEqualMessage(view.offset, most - layout.step, "a turn up");
        while (view.scroll(-1)) {
        }
        Test.assertEqualMessage(view.offset, 0, "back to the top");
        Test.assertMessage(delegate.onSelect(), "select is handled, and so goes nowhere");
        Test.assertMessage(view.layOut(dc, settings.screenWidth, settings.screenHeight) == layout, "counted once");
        view.onHide();
        Test.assertMessage(!view.scroll(1), "hidden, the page holds nothing");
        logger.debug(settings.screenWidth + "x" + settings.screenHeight + ": " + layout.total + " px in a window of "
            + (layout.bottom - layout.top) + ", turn " + layout.step + ", " + turns + " turns to the end");
        return true;
    }

    // The thumb is the window's share of the bar, 8 % of it at least, and it moves from the bar's
    // top end at the top of the text to its bottom end at the end.
    (:test)
    static function theThumbIsTheWindowsShareAndMoves(logger as Test.Logger) as Boolean {
        var t = Licence.thumb(292, 2920, 0);
        near(t[0], 0.0, "at the top, at the top end");
        near(t[1], 0.1, "the window's share");
        t = Licence.thumb(292, 2920, 1314);
        near(t[0], 0.45, "half way, half way along what is left");
        t = Licence.thumb(292, 2920, 2628);
        near(t[0], 0.9, "at the end, at the bottom end");
        t = Licence.thumb(292, 2920, 5000);
        near(t[0], 0.9, "clamped");
        t = Licence.thumb(100, 10000, 0);
        near(t[1], 0.08, "8 % at least");
        t = Licence.thumb(100, 10000, 9900);
        near(t[0], 0.92, "the short thumb's end");
        t = Licence.thumb(292, 200, 0);
        near(t[0], 0.0, "text that fits: the whole bar");
        near(t[1], 1.0, "text that fits: the whole bar");
        return true;
    }

    // Drawn at the top: block by block, the first lines in order, centred, in FONT_XTINY, clipped to
    // the window, no more lines than reach into it; an arrow below; the bar's track, then its
    // thumb at the top end. At the end: the licence's last line, an arrow above, the thumb at the
    // bottom end. On MIP, the palette's colours alone.
    (:test)
    static function thePageDrawsTheWindowTheArrowsAndTheBar(logger as Test.Logger) as Boolean {
        var dc = LineDrawnTest.measuringDc();
        if (dc == null) {
            return false;
        }
        var settings = System.getDeviceSettings();
        var w = settings.screenWidth;
        var h = settings.screenHeight;
        var layout = new AboutLayout(dc, w, h, settings.screenShape == System.SCREEN_SHAPE_ROUND, null, true);
        var most = layout.maxScroll();
        var window = layout.bottom - layout.top;

        var page = new AboutRecorder(dc);
        About.draw(page as Graphics.Dc, layout, 0, false);
        var first = PageLines.linesOf(layout, dc, 0);
        Test.assertMessage(page.texts.size() > first.size(), "the first block and more");
        for (var i = 0; i < first.size(); i++) {
            Test.assertMessage(page.texts[i].equals(first[i]), "line " + i + " in order");
            Test.assertEqual(page.colours[i], 0xD0D0D0);
        }
        for (var i = 0; i < page.texts.size(); i++) {
            Test.assertEqual(page.xs[i], w / 2);
            Test.assertEqual(page.justifies[i], Graphics.TEXT_JUSTIFY_CENTER);
            Test.assertEqual(page.fonts[i], Graphics.FONT_XTINY);
        }
        var lines = new PageLines(dc, layout);
        Test.assertEqualMessage(page.texts.size(), lines.reaching(layout, 0), "only the blocks that reach into the window");
        Test.assertMessage(page.texts.size() < window / layout.line * 4, "a few blocks, not the licence");
        Test.assertEqualMessage(page.clip.size(), 4, "the text is clipped");
        Test.assertMessage(page.clip.size() == 4 && page.clip[1] == layout.top && page.clip[3] == window, "to the window");
        Test.assertMessage(page.cleared, "the clip is cleared after the text");
        Test.assertMessage(page.arrows.size() == 1 && page.arrows[0] > layout.bottom, "one arrow, below");
        checkBar(page, layout, 0, false);

        page = new AboutRecorder(dc);
        About.draw(page as Graphics.Dc, layout, most, true);
        var last = PageLines.linesOf(layout, dc, layout.counts.size() - 1);
        var n = page.texts.size();
        Test.assertMessage(n > 0 && page.texts[n - 1].equals(last[last.size() - 1]), "the licence's last line, at the end");
        Test.assertMessage(page.arrows.size() == 1 && page.arrows[0] < layout.top, "one arrow, above");
        Test.assertEqualMessage(n, lines.reaching(layout, most), "only the blocks that reach into the window");
        for (var i = 0; i < n; i++) {
            Test.assertMessage(page.colours[i] == 0xAAAAAA || page.colours[i] == 0xFFFFFF, "on MIP, palette colours only");
        }
        checkBar(page, layout, most, true);

        // Scrolled to the last heading: white on MIP (the owner, 2026-12-06), grey on AMOLED; the
        // paragraph under it the text's grey on either.
        var at = TextColumn.clamp(layout.ys[21], most);
        var mips = [true, false] as Array<Boolean>;
        for (var m = 0; m < mips.size(); m++) {
            page = new AboutRecorder(dc);
            About.draw(page as Graphics.Dc, layout, at, mips[m]);
            var heading = -1;
            for (var i = 0; i < page.texts.size() && heading < 0; i++) {
                if (page.texts[i].equals("DISCLAIMER")) {
                    heading = i;
                }
            }
            Test.assertMessage(heading >= 0 && heading + 1 < page.texts.size(), "the last heading and its paragraph are drawn");
            if (heading >= 0 && heading + 1 < page.texts.size()) {
                Test.assertEqualMessage(page.colours[heading], mips[m] ? 0xFFFFFF : 0xAAAAAA,
                    mips[m] ? "on MIP, a heading is white" : "on AMOLED, a heading is grey");
                Test.assertEqualMessage(page.colours[heading + 1], mips[m] ? 0xAAAAAA : 0xD0D0D0, "its paragraph, the text's grey");
            }
        }
        return true;
    }

    // The bar as drawn: on a round screen two arcs, clockwise around the centre at half the screen
    // less max(3, 0.012 of it), the track over the whole SPAN centred on 3 o'clock and the thumb
    // where Licence.thumb puts it; on a rectangle two lines at the right edge. The pen
    // max(2, 0.008 of the screen), and 1 again after.
    static function checkBar(page as AboutRecorder, layout as AboutLayout, scroll as Number, mip as Boolean) as Void {
        var side = (layout.width < layout.height) ? layout.width : layout.height;
        var pen = Math.round(side * 0.008).toNumber();
        pen = (pen < 2) ? 2 : pen;
        var inset = side * 0.012;
        inset = (inset < 3) ? 3 : inset;
        var r = side / 2.0 - inset;
        var t = Licence.thumb(layout.bottom - layout.top, layout.total, scroll);
        var track = mip ? 0x555555 : 0x333333;
        Test.assertEqualMessage(page.pen, 1, "the pen put back");
        if (layout.round) {
            Test.assertEqualMessage(page.arcs.size(), 2, "the track and the thumb");
            if (page.arcs.size() != 2) {
                return;
            }
            var a = page.arcs[0];
            var b = page.arcs[1];
            Test.assertEqual(a[0], track);
            Test.assertEqual(b[0], 0xAAAAAA);
            Test.assertEqual(a[1], pen);
            Test.assertEqual(a[2], layout.width / 2);
            Test.assertEqual(a[3], layout.height / 2);
            near(a[4].toFloat(), r, "the radius");
            near(a[5].toFloat(), 30.0, "the track from 30 degrees above 3 o'clock");
            near(a[6].toFloat(), 330.0, "to 30 below");
            var from = 30.0 - t[0] * 60;
            var to = from - t[1] * 60;
            near(b[5].toFloat(), (from < 0) ? from + 360 : from, "the thumb's start");
            near(b[6].toFloat(), (to < 0) ? to + 360 : to, "the thumb's end");
        } else {
            Test.assertEqualMessage(page.lines.size(), 2, "the track and the thumb");
            if (page.lines.size() != 2) {
                return;
            }
            var a = page.lines[0];
            var b = page.lines[1];
            var y = (layout.height - r) / 2;
            Test.assertEqual(a[0], track);
            Test.assertEqual(b[0], 0xAAAAAA);
            near(a[2].toFloat(), (layout.width - inset).toFloat(), "at the right edge");
            near(a[3].toFloat(), y, "the track's top");
            near(a[5].toFloat(), y + r, "its bottom");
            near(b[3].toFloat(), y + t[0] * r, "the thumb's top");
            near(b[5].toFloat(), y + (t[0] + t[1]) * r, "its bottom");
        }
    }

    // On this watch's own screen, with its own fonts: every block wraps within the column, keeps
    // every word, and wraps at draw time as it was counted.
    (:test)
    static function theBlocksFitThisScreen(logger as Test.Logger) as Boolean {
        var dc = LineDrawnTest.measuringDc();
        if (dc == null) {
            return false;
        }
        var settings = System.getDeviceSettings();
        checkFamily(dc, settings.screenWidth, settings.screenHeight, settings.screenShape == System.SCREEN_SHAPE_ROUND, logger);
        return true;
    }

    // On every family of DESIGN.md §3, the same with this watch's fonts scaled to the family's
    // screen, as AboutTest.thePageFitsEveryFamily scales them (no larger for the screen than the
    // epix's). In three parts, so that no test runs long enough to trip the watchdog.
    (:test)
    static function theBlocksFitTheSmallFamilies(logger as Test.Logger) as Boolean {
        return checkFamilies(0, 3, logger);
    }

    (:test)
    static function theBlocksFitTheMiddleFamilies(logger as Test.Logger) as Boolean {
        return checkFamilies(3, 6, logger);
    }

    (:test)
    static function theBlocksFitTheLargeFamilies(logger as Test.Logger) as Boolean {
        return checkFamilies(6, 9, logger);
    }

    static function checkFamilies(from as Number, to as Number, logger as Test.Logger) as Boolean {
        var dc = LineDrawnTest.measuringDc();
        if (dc == null) {
            return false;
        }
        var settings = System.getDeviceSettings();
        var own = (settings.screenWidth < settings.screenHeight) ? settings.screenWidth : settings.screenHeight;
        var unit = 31.0 / 416 / dc.getFontHeight(Graphics.FONT_XTINY);
        if (unit > 1.0 / own) {
            unit = 1.0 / own;
        }
        var fams = AboutTest.families();
        for (var f = from; f < to; f++) {
            var w = fams[f][0];
            var h = fams[f][1];
            var scaled = new ScaledDc(dc, ((w < h) ? w : h) * unit) as Graphics.Dc;
            checkFamily(scaled, w, h, fams[f][2], logger);
        }
        return true;
    }

    // Laid out and measured with measure, this watch's Dc or its fonts scaled.
    static function checkFamily(measure as Graphics.Dc, w as Number, h as Number, round as Boolean,
            logger as Test.Logger) as Void {
        var layout = new AboutLayout(measure, w, h, round, null, true);
        var what = w + "x" + h;
        var ids = Licence.ids();
        var y = 0;
        for (var i = 0; i < ids.size(); i++) {
            var lines = PageLines.linesOf(layout, measure, i);
            Test.assertEqualMessage(lines.size(), layout.counts[i], what + ": block " + (i + 1) + " wraps as counted");
            var got = "";
            for (var j = 0; j < lines.size(); j++) {
                var width = measure.getTextWidthInPixels(lines[j], Graphics.FONT_XTINY);
                Test.assertMessage(width <= layout.column, what + ": \"" + lines[j] + "\" is " + width
                    + " px, in a column of " + layout.column);
                got += AboutTest.unspaced(lines[j]);
            }
            Test.assertMessage(AboutTest.unspaced(WatchUi.loadResource(ids[i]) as String).equals(got),
                what + ": block " + (i + 1) + "'s lines hold every word");
            if (i > 0 && layout.kinds[i - 1] != About.LABEL) {
                y += Math.round(About.GAP * layout.line).toNumber();
            }
            Test.assertEqualMessage(layout.ys[i], y, what + ": block " + (i + 1) + " stands after the one before");
            y += layout.counts[i] * layout.line;
        }
        Test.assertEqual(layout.total, y);
        logger.debug(what + ": " + layout.total + " px in a window of " + (layout.bottom - layout.top) + ", column "
            + layout.column + ", " + ((layout.maxScroll() + layout.step - 1) / layout.step) + " turns to the end");
    }

}
