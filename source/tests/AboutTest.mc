using Toybox.Application.Properties;
using Toybox.Graphics;
using Toybox.Math;
using Toybox.System;
using Toybox.Test;
using Toybox.WatchUi;

import Toybox.Lang;


// The About row and its page (DESIGN.md §15.4; owner, 2026-12-05, #66), in every edition: the
// stamp, the row, the routing, the page's lines on every screen family, the drawing and the
// scrolling. The fonts are the device's own, measured on a real Dc, so the CI products (the epix
// Pro (Gen 2) 47 mm, the fenix 7 and 7X, the Venu Sq 2) each check the page with their fonts.
(:test)
class AboutTest {

    // MAJOR.MINOR.PATCH, the edition's manifest's, as make stamps it. Here rather than in About:
    // the page loads its strings by id, and a function only the tests call would cost every
    // edition's memory.
    static function version() as String {
        return WatchUi.loadResource(Rez.Strings.AppVersion) as String;
    }

    // The first seven hex digits of the commit, with -dirty after them for uncommitted work.
    static function commit() as String {
        return WatchUi.loadResource(Rez.Strings.AppCommit) as String;
    }

    // make writes the stamp before every build, this suite's included, so the build under test
    // carries a real version and commit, not the Unknown fallbacks. A failure here means the stamp
    // no longer reaches the build: the edition's jungle lost <edition>/resources-stamp, or make
    // test stopped writing it. That export writes it is build.yml's to check.
    (:test)
    static function theBuildIsStampedWithItsVersionAndCommit(logger as Test.Logger) as Boolean {
        Test.assertMessage(isVersion(version()), "\"" + version() + "\" is MAJOR.MINOR.PATCH");
        Test.assertMessage(isCommit(commit()), "\"" + commit() + "\" is seven hex digits, -dirty or not");
        return true;
    }

    // The last row of the face's menu, a plain one, saying that it leads somewhere rather than
    // holding a value.
    (:test)
    static function theMenuEndsWithAboutAndCredits(logger as Test.Logger) as Boolean {
        var menu = SettingsMenu.build();
        var at = menu.findItemById(About.ID);
        Test.assertEqualMessage(at, MenuRows.keys().size(), "About comes after the settings, Clear history last of them");
        Test.assertMessage(menu.getItem(at + 1) == null, "and is the last row");
        var item = menu.getItem(at);
        Test.assertMessage(item != null && SettingsMenuTest.plain(item), "a plain row");
        if (item != null) {
            Test.assertEqual(item.getLabel(), "About");
            Test.assertEqual(item.getSubLabel() as String, "Credits");
        }
        SettingsMenu.close();
        return true;
    }

    // Selecting About opens its page rather than falling through to a step, which would write an
    // undeclared "about" property.
    (:test)
    static function selectingAboutOpensItsPageAndWritesNothing(logger as Test.Logger) as Boolean {
        var page = SettingsMenu.pageFor(About.ID);
        Test.assertMessage(page != null && page[0] instanceof AboutView, "About opens AboutView");
        Test.assertMessage(page != null && page[1] instanceof AboutDelegate, "with AboutDelegate");
        Test.assertMessage(page != null && !(page[0] as AboutView).licence, "the About page, not the licence's");
        SettingsMenu.tried = null;
        Test.assertMessage(!SettingsMenu.step(About.ID), "About is never stepped");
        Test.assertMessage(SettingsMenu.tried == null, "and no write is tried");
        Test.assertMessage(new Face().settingsView(new AboutView(false)), "the face waits under the page as under the menu");
        return true;
    }

    // The screen families of DESIGN.md §3 (resources/fonts/resolutions.json): width, height, round.
    static function families() as Array<[Number, Number, Boolean]> {
        return [[260, 260, true], [280, 280, true], [360, 360, true], [390, 390, true], [416, 416, true],
            [454, 454, true], [466, 466, true], [320, 360, false], [448, 486, false]] as Array<[Number, Number, Boolean]>;
    }

    // Half the width of a circle of the given diameter at height y.
    static function chord(y as Number, diameter as Number) as Float {
        var r = diameter / 2.0;
        var dy = y - r;
        return (dy * dy >= r * r) ? 0.0 : Math.sqrt(r * r - dy * dy).toFloat();
    }

    // The page's texts, in order, one string, without spaces: what the lines must add up to.
    static function unspaced(text as String) as String {
        var out = "";
        var chars = text.toCharArray();
        for (var i = 0; i < chars.size(); i++) {
            if (chars[i] != ' ') {
                out += chars[i].toString();
            }
        }
        return out;
    }

    // On this watch's own screen, with its own fonts (CI runs the suite on the epix Pro (Gen 2)
    // 47 mm, the fenix 7 and 7X and the Venu Sq 2: four of the nine families, each with its real
    // fonts): no line wider than the column; the lines add up to the texts, nothing lost; and at
    // every scroll position, every line's part in the window is inside the circle (on a
    // rectangle, the screen).
    (:test)
    static function thePageFitsThisScreen(logger as Test.Logger) as Boolean {
        var dc = LineDrawnTest.measuringDc();
        if (dc == null) {
            return false;
        }
        var settings = System.getDeviceSettings();
        var round = settings.screenShape == System.SCREEN_SHAPE_ROUND;
        checkFamily(dc, settings.screenWidth, settings.screenHeight, round, null, logger);
        checkFamily(dc, settings.screenWidth, settings.screenHeight, round, widest(), logger);
        return true;
    }

    // On every family of DESIGN.md §3, the same, with this watch's fonts scaled to the family's
    // screen (a test can measure no other watch's fonts): the window, the column and the scrolling
    // hold on every screen size and shape. Scaled with the screen, or less where this watch's
    // FONT_XTINY takes more of its screen than the epix Pro (Gen 2) 47 mm's, 31 px of 416, the
    // mock's reference. This watch's fonts at their own size would not do (the epix's FONT_SMALL on
    // a 260 px column is wider than any 260 px watch's), nor scaled with the screen alone from the
    // Venu Sq 2 (its FONT_XTINY is 39 px of 320, its column a rectangle's, and scaled to a round
    // 260 px it makes openfontlicense.org wider than the column).
    (:test)
    static function thePageFitsEveryFamily(logger as Test.Logger) as Boolean {
        var dc = LineDrawnTest.measuringDc();
        if (dc == null) {
            return false;
        }
        var settings = System.getDeviceSettings();
        var own = (settings.screenWidth < settings.screenHeight) ? settings.screenWidth : settings.screenHeight;
        var xtiny = dc.getFontHeight(Graphics.FONT_XTINY);
        var unit = 31.0 / 416 / xtiny;
        if (unit > 1.0 / own) {
            unit = 1.0 / own;
        }
        var fams = families();
        for (var f = 0; f < fams.size(); f++) {
            var w = fams[f][0];
            var h = fams[f][1];
            var scaled = new ScaledDc(dc, ((w < h) ? w : h) * unit);
            checkFamily(scaled as Graphics.Dc, w, h, fams[f][2], null, logger);
            checkFamily(scaled as Graphics.Dc, w, h, fams[f][2], widest(), logger);
        }
        return true;
    }

    // The widest Build value the page can show: a commit of uncommitted work, in FONT_SMALL, a word
    // that cannot break. Every check is also made with it.
    static function widest() as String {
        return "0123456-dirty";
    }

    // build: the Build value to lay out, or null for the stamp's commit.
    static function checkFamily(dc as Graphics.Dc, w as Number, h as Number, round as Boolean, build as String?,
            logger as Test.Logger) as Void {
        var ids = About.texts();
        var want = "";
        for (var i = 0; i < ids.size(); i++) {
            var id = ids[i];
            if (id != null) {
                want += unspaced((build != null && id == Rez.Strings.AppCommit) ? build : WatchUi.loadResource(id) as String);
            }
        }
        var layout = new AboutLayout(dc, w, h, round, build, false);
        var lines = new PageLines(dc, layout);
        var what = w + "x" + h + ((build == null) ? "" : " with " + build);
        var got = "";
        for (var i = 0; i < lines.texts.size(); i++) {
            var width = dc.getTextWidthInPixels(lines.texts[i], About.fontOf(lines.kinds[i]));
            Test.assertMessage(width <= layout.column, what + ": \"" + lines.texts[i] + "\" is " + width
                + " px, in a column of " + layout.column);
            got += unspaced(lines.texts[i]);
        }
        Test.assertMessage(want.equals(got), what + ": the lines hold every word");
        var most = layout.maxScroll();
        var scroll = 0;
        while (true) {
            checkOnTheGlass(layout, lines, scroll, round, what);
            if (scroll >= most) {
                break;
            }
            scroll = TextColumn.clamp(scroll + layout.step, most);
        }
        logger.debug(what + ": " + lines.texts.size() + " lines, " + layout.total + " px in a window of "
            + (layout.bottom - layout.top) + ", column " + layout.column + ", scrolls " + most + " px");
    }

    static function checkOnTheGlass(layout as AboutLayout, lines as PageLines, scroll as Number, round as Boolean,
            what as String) as Void {
        var top = TextColumn.textTop(layout.top, layout.bottom - layout.top, layout.total, scroll);
        for (var i = 0; i < lines.texts.size(); i++) {
            var y = top + lines.ys[i];
            var y2 = y + layout.heightOf(lines.kinds[i]);
            if (y < layout.top) {
                y = layout.top;
            }
            if (y2 > layout.bottom) {
                y2 = layout.bottom;
            }
            if (y >= y2) {
                continue;
            }
            var half = layout.column / 2.0;
            if (round) {
                Test.assertMessage(half <= chord(y, layout.width) && half <= chord(y2, layout.width),
                    what + " at " + scroll + ": \"" + lines.texts[i] + "\" is inside the circle");
            } else {
                Test.assertMessage(half <= layout.width / 2, what + ": \"" + lines.texts[i] + "\" is on the screen");
            }
        }
    }

    // On the three screens of the mock the owner approved (#66), the lines are the mock's, which
    // it measured with the same fonts read from the watches' font files.
    (:test)
    static function thePageIsTheMocks(logger as Test.Logger) as Boolean {
        var dc = LineDrawnTest.measuringDc();
        var settings = System.getDeviceSettings();
        if (dc == null || settings.screenShape != System.SCREEN_SHAPE_ROUND) {
            return true;
        }
        var w = settings.screenWidth;
        var head = ["Version", version(), "Build", commit(), "Edition", Edition.isPremium() ? "Premium" : "Lite", "Font",
            "Saira Semi", "Condensed",
            "Copyright 2016 The Saira", "Project Authors", "(omnibus.type@"] as Array<String>;
        var tail = ["Drawn here as Heartrate", "Semi Condensed, a", "modified version.", "Licence", "SIL Open Font",
            "License 1.1", "openfontlicense.org", "Select: full text"] as Array<String>;
        var middle;
        if (w == 416 || w == 280) {
            middle = ["gmail.com), with reserved", "font name \"Saira\"."];
        } else if (w == 260) {
            middle = ["gmail.com), with", "reserved font name", "\"Saira\"."];
        } else {
            return true;
        }
        var layout = new AboutLayout(dc, w, settings.screenHeight, true, null, false);
        TextColumnTest.assertLines(new PageLines(dc, layout).texts, head.addAll(middle).addAll(tail), w + " px");
        return true;
    }

    // Drawn at the top: the lines that reach into the window, from the first, centred, in their
    // fonts and colours, clipped to the window; an arrow below only, while there is more.
    // Scrolled to the end: the last line drawn, and an arrow above only.
    (:test)
    static function thePageDrawsTheWindowAndItsArrows(logger as Test.Logger) as Boolean {
        var dc = LineDrawnTest.measuringDc();
        if (dc == null) {
            return false;
        }
        var settings = System.getDeviceSettings();
        var w = settings.screenWidth;
        var h = settings.screenHeight;
        var layout = new AboutLayout(dc, w, h, settings.screenShape == System.SCREEN_SHAPE_ROUND, null, false);
        var lines = new PageLines(dc, layout);
        var most = layout.maxScroll();
        Test.assertMessage(most > 0, "the page is taller than its window on every watch (the mock's finding)");

        var page = new AboutRecorder(dc);
        About.draw(page as Graphics.Dc, layout, 0, false);
        Test.assertMessage(page.texts.size() > 0 && page.texts[0].equals("Version"), "the first line is drawn first");
        for (var i = 0; i < page.texts.size(); i++) {
            Test.assertMessage(page.texts[i].equals(lines.texts[i]), "line " + i + " in order");
            Test.assertEqual(page.xs[i], w / 2);
            Test.assertEqual(page.ys[i], layout.top + lines.ys[i]);
            Test.assertEqual(page.justifies[i], Graphics.TEXT_JUSTIFY_CENTER);
            Test.assertEqual(page.fonts[i], About.fontOf(lines.kinds[i]));
            Test.assertEqual(page.colours[i], About.colourOf(lines.kinds[i], false));
        }
        Test.assertEqualMessage(page.texts.size(), lines.reaching(layout, 0), "the lines of the blocks that reach into the window");
        Test.assertMessage(page.texts.size() < lines.texts.size(), "not the blocks below the window");
        var clip = [0, layout.top, w, layout.bottom - layout.top] as Array<Number>;
        Test.assertEqualMessage(page.clip.size(), 4, "the text is clipped");
        for (var i = 0; i < page.clip.size(); i++) {
            Test.assertEqualMessage(page.clip[i], clip[i], "to the window");
        }
        Test.assertMessage(page.cleared, "the clip is cleared after the text");
        Test.assertEqualMessage(page.arrows.size(), 1, "one arrow at the top");
        Test.assertMessage(page.arrows.size() == 1 && page.arrows[0] > layout.bottom, "below the window");

        page = new AboutRecorder(dc);
        About.draw(page as Graphics.Dc, layout, most, true);
        var n = page.texts.size();
        Test.assertMessage(n > 0 && page.texts[n - 1].equals(lines.texts[lines.texts.size() - 1]), "the last line, at the end");
        Test.assertEqualMessage(n, lines.reaching(layout, most), "the lines of the blocks that reach into the window");
        Test.assertEqualMessage(page.arcs.size() + page.lines.size(), 0, "no scroll bar on the About page");
        Test.assertEqualMessage(page.arrows.size(), 1, "one arrow at the end");
        Test.assertMessage(page.arrows.size() == 1 && page.arrows[0] < layout.top, "above the window");
        for (var i = 0; i < n; i++) {
            var c = page.colours[i];
            Test.assertMessage(c == 0xAAAAAA || c == 0xFFFFFF, "on MIP, palette colours only");
        }
        return true;
    }

    // Down a line of FONT_XTINY at a time to the end and no further, up to the top and no further;
    // hidden, the page lets its lines go.
    (:test)
    static function thePageScrollsALineAtATime(logger as Test.Logger) as Boolean {
        var dc = LineDrawnTest.measuringDc();
        if (dc == null) {
            return false;
        }
        var settings = System.getDeviceSettings();
        var view = new AboutView(false);
        var delegate = new AboutDelegate(view);
        var layout = view.layOut(dc, settings.screenWidth, settings.screenHeight);
        var most = layout.maxScroll();
        Test.assertMessage(!view.scroll(-1), "nothing above the top");
        Test.assertMessage(delegate.onNextPage(), "down is handled");
        Test.assertEqualMessage(view.offset, layout.step, "a line down");
        var steps = 1;
        while (view.scroll(1)) {
            steps += 1;
        }
        Test.assertEqualMessage(view.offset, most, "to the end, and no further");
        Test.assertEqualMessage(steps, (most + layout.step - 1) / layout.step, "a line at a time, the last step shorter");
        Test.assertMessage(delegate.onPreviousPage(), "up is handled");
        Test.assertEqualMessage(view.offset, most - layout.step, "a line up");
        while (view.scroll(-1)) {
        }
        Test.assertEqualMessage(view.offset, 0, "back to the top");
        Test.assertMessage(view.layOut(dc, settings.screenWidth, settings.screenHeight) == layout,
            "the lines are worked out once");
        view.onHide();
        Test.assertMessage(!view.scroll(1), "hidden, the page holds no lines");
        return true;
    }

    // Back from the licence page returns to the About page where it was: hidden under the licence,
    // the page lets its counts go but keeps its offset, and counted again on the same screen it
    // stands where it stood and scrolls on from there. The licence page keeps its place the same way.
    (:test)
    static function thePageKeepsItsPlaceWhileHidden(logger as Test.Logger) as Boolean {
        var dc = LineDrawnTest.measuringDc();
        if (dc == null) {
            return false;
        }
        var settings = System.getDeviceSettings();
        var pages = [new AboutView(false), new AboutView(true)] as Array<AboutView>;
        for (var p = 0; p < pages.size(); p++) {
            var view = pages[p];
            var what = view.licence ? "the licence page" : "the About page";
            var layout = view.layOut(dc, settings.screenWidth, settings.screenHeight);
            view.scroll(1);
            view.scroll(1);
            var at = view.offset;
            Test.assertMessage(at == 2 * layout.step && at < layout.maxScroll(), what + ": two steps down, short of the end");
            view.onHide();
            Test.assertMessage(!view.scroll(1), what + ": hidden, it holds no layout");
            Test.assertEqualMessage(view.offset, at, what + ": hidden, it keeps its offset");
            var again = view.layOut(dc, settings.screenWidth, settings.screenHeight);
            Test.assertMessage(again != layout, what + ": counted again");
            Test.assertEqualMessage(view.offset, at, what + ": shown again, where it was");
            Test.assertMessage(view.scroll(1), what + ": and it scrolls on");
            Test.assertEqualMessage(view.offset, at + again.step, what + ": from there");
            view.onHide();
        }
        return true;
    }

    // The edition, after the build (owner, 2026-12-08, #122): a label, Edition, over its value, as
    // Version over the version, then the gap and the font's credit. Each store edition's suite holds
    // its own value; the development build's holds both, its switch set each way.
    (:test :lite)
    static function theLitePageNamesItsEdition(logger as Test.Logger) as Boolean {
        return checkEdition(topOfThePage(), "Lite", "Lite");
    }

    (:test :premium)
    static function thePremiumPageNamesItsEdition(logger as Test.Logger) as Boolean {
        return checkEdition(topOfThePage(), "Premium", "Premium");
    }

    // The page is laid out and drawn in each position, and the switch put back as it was found (the
    // simulator keeps the property table across runs), before anything is asserted: the layout keeps
    // the ids it was made with, so its lines are the same after.
    (:test :dev)
    static function theDevelopmentPageNamesTheEditionItsSwitchSelects(logger as Test.Logger) as Boolean {
        var before = PropertyUtils.getPropertyElseDefault(Edition.DEV_PREMIUM, false);
        Properties.setValue(Edition.DEV_PREMIUM, true);
        var premium = topOfThePage();
        Properties.setValue(Edition.DEV_PREMIUM, false);
        var lite = topOfThePage();
        Properties.setValue(Edition.DEV_PREMIUM, (before instanceof Lang.Boolean) ? before as Boolean : false);
        return checkEdition(premium, "Premium", "the switch on") && checkEdition(lite, "Lite", "the switch off");
    }

    // The page on this watch's screen, laid out now, and its draw at the top recorded; nothing
    // asserted, so that the development build's test can put its switch back first.
    static function topOfThePage() as [Graphics.Dc, AboutLayout, AboutRecorder]? {
        var dc = LineDrawnTest.measuringDc();
        if (dc == null) {
            return null;
        }
        var settings = System.getDeviceSettings();
        var layout = new AboutLayout(dc, settings.screenWidth, settings.screenHeight,
            settings.screenShape == System.SCREEN_SHAPE_ROUND, null, false);
        var page = new AboutRecorder(dc);
        About.draw(page as Graphics.Dc, layout, 0, false);
        return [dc, layout, page];
    }

    // The page's first lines are Version, Build and Edition, each a label over its value, then the
    // font: the edition's label a label (grey FONT_XTINY) and its value a value (white FONT_SMALL), as
    // Version over the version; right under the build, and a gap before the font. The draw at the top
    // draws them in that order, as many as reach into the window (on the Venu Sq 2's larger fonts,
    // not the font's).
    static function checkEdition(top as [Graphics.Dc, AboutLayout, AboutRecorder]?, edition as String, what as String)
            as Boolean {
        if (top == null) {
            return false;
        }
        var lines = new PageLines(top[0], top[1]);
        var page = top[2];
        var want = ["Version", version(), "Build", commit(), "Edition", edition, "Font"] as Array<String>;
        Test.assertMessage(lines.texts.size() > want.size(), what + ": the page has its lines");
        for (var i = 0; i < want.size(); i++) {
            Test.assertMessage(lines.texts[i].equals(want[i]), what + ": line " + i + " is \"" + want[i] + "\", not \""
                + lines.texts[i] + "\"");
        }
        Test.assertEqualMessage(lines.kinds[4], About.LABEL, what + ": Edition is a label, as Version");
        Test.assertEqualMessage(lines.kinds[5], About.VALUE, what + ": the edition a value, as the version");
        Test.assertEqual(About.fontOf(About.LABEL), Graphics.FONT_XTINY);
        Test.assertEqual(About.colourOf(About.LABEL, false), 0xAAAAAA);
        Test.assertEqual(About.fontOf(About.VALUE), Graphics.FONT_SMALL);
        Test.assertEqual(About.colourOf(About.VALUE, false), 0xFFFFFF);
        var value = lines.ys[2] - lines.ys[1];
        Test.assertEqualMessage(lines.ys[4] - lines.ys[3], value, what + ": right under the build, as Build under the version");
        Test.assertMessage(lines.ys[6] - lines.ys[5] > value, what + ": a gap before the font");
        Test.assertMessage(page.texts.size() >= 5, what + ": the draw at the top reaches the edition's label");
        for (var i = 0; i < page.texts.size() && i < want.size(); i++) {
            Test.assertMessage(page.texts[i].equals(want[i]), what + ": drawn " + i + ", \"" + want[i] + "\"");
            Test.assertEqual(page.fonts[i], About.fontOf(lines.kinds[i]));
            Test.assertEqual(page.colours[i], About.colourOf(lines.kinds[i], false));
        }
        return true;
    }

    // The page's last line, after a gap, says that select opens the licence's full text: white, in
    // FONT_XTINY, the last line drawn at the end of the page; and select opens the licence page (as
    // far as a test reaches: what onSelect pushes, About.licence), which the face waits under too.
    (:test)
    static function theLastLineLeadsToTheLicence(logger as Test.Logger) as Boolean {
        var kinds = About.kinds();
        var ids = About.texts();
        var n = kinds.size();
        Test.assertEqualMessage(kinds[n - 1], About.TITLE, "the last block is a title");
        Test.assertEqualMessage(kinds[n - 2], About.SPACE, "after a gap");
        Test.assertMessage(ids[n - 1] == Rez.Strings.AboutFullText, "the way to the full text");
        Test.assertEqual(WatchUi.loadResource(Rez.Strings.AboutFullText) as String, "Select: full text");
        Test.assertEqual(About.colourOf(About.TITLE, false), 0xFFFFFF);
        Test.assertEqualMessage(About.colourOf(About.TITLE, true), 0xFFFFFF, "white on MIP too");
        Test.assertEqual(About.fontOf(About.TITLE), Graphics.FONT_XTINY);

        var dc = LineDrawnTest.measuringDc();
        if (dc == null) {
            return false;
        }
        var settings = System.getDeviceSettings();
        var layout = new AboutLayout(dc, settings.screenWidth, settings.screenHeight,
            settings.screenShape == System.SCREEN_SHAPE_ROUND, null, false);
        var lines = new PageLines(dc, layout).texts;
        Test.assertEqual(lines[lines.size() - 1], "Select: full text");
        var page = new AboutRecorder(dc);
        About.draw(page as Graphics.Dc, layout, layout.maxScroll(), false);
        var drawn = page.texts.size() - 1;
        Test.assertMessage(drawn >= 0 && page.texts[drawn].equals("Select: full text"), "drawn last at the end");
        Test.assertEqual(page.colours[drawn], 0xFFFFFF);
        Test.assertEqual(page.fonts[drawn], Graphics.FONT_XTINY);

        var licence = About.licence();
        Test.assertMessage(licence[0].licence, "select opens the page with the licence's blocks");
        Test.assertMessage(licence[1] instanceof AboutDelegate, "with the page's delegate");
        Test.assertMessage(new Face().settingsView(licence[0]), "the face waits under the licence as under the menu");
        return true;
    }

    // Three runs of digits separated by dots, as tools/release-notes.py requires of a manifest.
    static function isVersion(text as String) as Boolean {
        var parts = 1;
        var run = 0;
        var chars = text.toCharArray();
        for (var i = 0; i < chars.size(); ++i) {
            if (chars[i] == '.') {
                if (run == 0) {
                    return false;
                }
                parts += 1;
                run = 0;
            } else if (isDigit(chars[i])) {
                run += 1;
            } else {
                return false;
            }
        }
        return parts == 3 && run > 0;
    }

    // Seven lower-case hex digits, as the Makefile cuts them, then nothing or -dirty.
    static function isCommit(text as String) as Boolean {
        var chars = text.toCharArray();
        if (chars.size() != 7 && !(chars.size() == 13 && "-dirty".equals(text.substring(7, 13)))) {
            return false;
        }
        for (var i = 0; i < 7; ++i) {
            if (!isDigit(chars[i]) && "abcdef".find(chars[i].toString()) == null) {
                return false;
            }
        }
        return true;
    }

    static function isDigit(char as Char) as Boolean {
        var code = char.toNumber();
        return code >= '0'.toNumber() && code <= '9'.toNumber();
    }

}


// Stands in for the screen's Dc and records what About.draw does: every drawText, in order, with
// its colour; the clip; and the arrows, by their tips' y. Font metrics come from a real Dc.
(:test)
class AboutRecorder {

    private var _dc as Graphics.Dc;
    private var _colour as Number = 0;

    var texts as Array<String> = [] as Array<String>;
    var xs as Array<Number> = [] as Array<Number>;
    var ys as Array<Number> = [] as Array<Number>;
    var fonts as Array<Graphics.FontType> = [] as Array<Graphics.FontType>;
    var colours as Array<Number> = [] as Array<Number>;
    var justifies as Array<Number> = [] as Array<Number>;
    var arrows as Array<Number> = [] as Array<Number>;
    var clip as Array<Number> = [] as Array<Number>;
    var cleared as Boolean = false;
    // The licence page's scroll bar: each drawArc as [colour, pen, x, y, r, start, end], each
    // drawLine as [colour, pen, x1, y1, x2, y2]; the pen width last set.
    var arcs as Array<Array<Numeric>> = [] as Array<Array<Numeric>>;
    var lines as Array<Array<Numeric>> = [] as Array<Array<Numeric>>;
    var pen as Number = 1;

    function initialize(dc as Graphics.Dc) {
        _dc = dc;
    }

    function setColor(foreground as Graphics.ColorType, background as Graphics.ColorType) as Void {
        _colour = foreground as Number;
    }

    function setClip(x as Numeric, y as Numeric, width as Numeric, height as Numeric) as Void {
        clip = [x as Number, y as Number, width as Number, height as Number];
    }

    function clearClip() as Void {
        cleared = true;
    }

    function drawText(x as Numeric, y as Numeric, font as Graphics.FontType, text as String, justify as Number) as Void {
        texts.add(text);
        xs.add(x as Number);
        ys.add(y as Number);
        fonts.add(font);
        colours.add(_colour);
        justifies.add(justify);
    }

    function setPenWidth(width as Number) as Void {
        pen = width;
    }

    function drawArc(x as Numeric, y as Numeric, r as Numeric, attr as Graphics.ArcDirection, start as Numeric,
            end as Numeric) as Void {
        arcs.add([_colour, pen, x, y, r, start, end] as Array<Numeric>);
    }

    function drawLine(x1 as Numeric, y1 as Numeric, x2 as Numeric, y2 as Numeric) as Void {
        lines.add([_colour, pen, x1, y1, x2, y2] as Array<Numeric>);
    }

    function fillPolygon(points as Array<Graphics.Point2D>) as Void {
        arrows.add((points[2] as Array<Numeric>)[1] as Number);
    }

    function getFontHeight(font as Graphics.FontType) as Number {
        return _dc.getFontHeight(font);
    }

    function getTextWidthInPixels(text as String, font as Graphics.FontType) as Number {
        return _dc.getTextWidthInPixels(text, font);
    }

}


// Every line of a page, laid out as layout, as its draws would wrap them: each line's text, its
// block's kind, and its top from the text's top. The page holds no lines itself (AboutLayout). The
// lines are the wrap's from before #95, which made them all and copied the rest of the text at each
// word (TextColumnTest.wrapByCopies): the counts the layout makes now (TextColumn.count) and the
// lines its draws draw one by one (AboutLayout.drawBlock) are held to them.
(:test)
class PageLines {

    // Block i of layout wrapped as before #95, measured with dc in the block's font.
    static function linesOf(layout as AboutLayout, dc as Graphics.Dc, i as Number) as Array<String> {
        var font = new FontWidths(dc, About.fontOf(layout.kinds[i]));
        return TextColumnTest.wrapByCopies(layout.textOf(i), layout.column,
            font.method(:of) as Method(text as String) as Number);
    }

    var texts as Array<String> = [] as Array<String>;
    var kinds as Array<Number> = [] as Array<Number>;
    var ys as Array<Number> = [] as Array<Number>;

    function initialize(dc as Graphics.Dc, layout as AboutLayout) {
        for (var i = 0; i < layout.counts.size(); i++) {
            var lines = (layout.counts[i] == 0) ? [] as Array<String> : linesOf(layout, dc, i);
            Test.assertEqualMessage(lines.size(), layout.counts[i], "block " + i + " wraps as it was counted");
            for (var j = 0; j < lines.size(); j++) {
                texts.add(lines[j]);
                kinds.add(layout.kinds[i]);
                ys.add(layout.ys[i] + j * layout.heightOf(layout.kinds[i]));
            }
        }
    }

    // How many lines a draw scrolled by scroll draws: those of every block that reaches into the
    // window, whole (the clip cuts them).
    function reaching(layout as AboutLayout, scroll as Number) as Number {
        var y0 = TextColumn.textTop(layout.top, layout.bottom - layout.top, layout.total, scroll);
        var n = 0;
        for (var i = 0; i < layout.counts.size(); i++) {
            var y = y0 + layout.ys[i];
            if (y <= layout.bottom && y + layout.counts[i] * layout.heightOf(layout.kinds[i]) >= layout.top) {
                n += layout.counts[i];
            }
        }
        return n;
    }

}


// This watch's fonts scaled to another screen, standing in for the Dc AboutLayout measures with:
// heights rounded, widths rounded up.
(:test)
class ScaledDc {

    private var _dc as Graphics.Dc;
    private var _k as Float;

    function initialize(dc as Graphics.Dc, k as Float) {
        _dc = dc;
        _k = k;
    }

    function getFontHeight(font as Graphics.FontType) as Number {
        return Math.round(_dc.getFontHeight(font) * _k).toNumber();
    }

    function getTextWidthInPixels(text as String, font as Graphics.FontType) as Number {
        return Math.ceil(_dc.getTextWidthInPixels(text, font) * _k).toNumber();
    }

}


// Widths in one font, as a Dc measures them.
(:test)
class FontWidths {

    private var _dc as Graphics.Dc;
    private var _font as Graphics.FontType;

    function initialize(dc as Graphics.Dc, font as Graphics.FontType) {
        _dc = dc;
        _font = font;
    }

    function of(text as String) as Number {
        return _dc.getTextWidthInPixels(text, _font);
    }

}
