using Toybox.Application;
using Toybox.Graphics;
using Toybox.System;
using Toybox.WatchUi;

import Toybox.Lang;


// The settings menu's last row, About, and the page it opens (DESIGN.md §15.4; owner, 2026-12-05,
// #66), in every edition: the version installed on the watch and the build, the commit it was made
// from, as Matrix Time Premium's About page has them, and the edition, Lite or Premium (#122); then
// the typeface's credit, so that the build itself carries the font's copyright notice, which the SIL
// Open Font License's condition 2 asks of every copy. The page is the mock the owner approved: grey labels over white values, notes in a
// lighter grey, a column wrapped to the round screen (TextColumn) that scrolls a line at a time. Its
// last line, Select: full text, says that select (or a tap) opens the licence's full text (Licence,
// §15.5; owner, 2026-12-06), which the build carries too.
//
// An app cannot read its own version: the SDK has no call for it, and the manifest's version never
// reaches the .prg. So make writes the manifest's version and the commit into string resources
// before every build, <edition>/resources-stamp/, which replace the fallbacks in resources/strings
// (STAMP in the Makefile). A build that does not go through make shows the stamp the last make
// build left, or Unknown.
//
// Nothing of the page is held while it is closed: the menu's row is two strings. Open, the page
// holds no text either: AboutLayout keeps each block's line count, and each draw loads and wraps
// again the blocks in the window. The licence page (Licence) is the same view, layout and drawing,
// with the licence's blocks: one page's code for both, since all code is in the face's memory all
// the time, and the settings are its tightest moment (§15.2).
module About {

    const ID = "about";

    // What a block of the page is: a label, grey in FONT_XTINY; a value, white in FONT_SMALL; a
    // note, light grey in FONT_XTINY; a gap, GAP of FONT_XTINY's height; or a title, white in
    // FONT_XTINY (the way to the licence; on the licence page, its title).
    enum {
        LABEL,
        VALUE,
        NOTE,
        SPACE,
        TITLE
    }

    const GAP = 0.45;
    const LABEL_COLOUR = 0xAAAAAA;
    const VALUE_COLOUR = 0xFFFFFF;
    // The mock's light grey; on a 64-colour MIP screen, which takes its palette's colours alone
    // (Colours), the nearest of them, the labels' grey.
    const NOTE_COLOUR = 0xD0D0D0;
    const NOTE_COLOUR_MIP = 0xAAAAAA;
    // The arrows saying there is more above or below: ARROW of the screen, from the window's edge.
    const ARROW = 0.03;

    // The page's blocks, in order: what each is, and its text (null for a gap). The edition, after
    // the build (owner, 2026-12-08, #122), is asked of Edition.isPremium() each time the page is laid
    // out, so that the development build's page names the edition its switch selects.
    function kinds() as Array<Number> {
        return [LABEL, VALUE, LABEL, VALUE, LABEL, VALUE, SPACE, LABEL, VALUE, NOTE, NOTE, SPACE, LABEL, VALUE, NOTE, SPACE,
            TITLE] as Array<Number>;
    }

    function texts() as Array<ResourceId?> {
        return [Rez.Strings.AboutVersion, Rez.Strings.AppVersion, Rez.Strings.AboutBuild, Rez.Strings.AppCommit,
            Rez.Strings.AboutEdition, Edition.isPremium() ? Rez.Strings.AboutPremium : Rez.Strings.AboutLite, null,
            Rez.Strings.AboutFont, Rez.Strings.AboutFontName, Rez.Strings.AboutCopyright, Rez.Strings.AboutModified,
            null, Rez.Strings.AboutLicence, Rez.Strings.AboutLicenceName, Rez.Strings.AboutLicenceLink, null,
            Rez.Strings.AboutFullText] as Array<ResourceId?>;
    }

    function fontOf(kind as Number) as Graphics.FontType {
        return (kind == VALUE) ? Graphics.FONT_SMALL : Graphics.FONT_XTINY;
    }

    function colourOf(kind as Number, mip as Boolean) as Number {
        if (kind == VALUE || kind == TITLE) {
            return VALUE_COLOUR;
        }
        if (kind == NOTE) {
            return mip ? NOTE_COLOUR_MIP : NOTE_COLOUR;
        }
        return LABEL_COLOUR;
    }

    // A block's colour on the page: colourOf's, but on the licence page on a 64-colour MIP screen a
    // heading is white, like the title, since the text's grey is the labels' grey there (owner,
    // 2026-12-06, #66). On AMOLED, and on the About page, colourOf's.
    function pageColourOf(kind as Number, mip as Boolean, licence as Boolean) as Number {
        return (licence && mip && kind == LABEL) ? VALUE_COLOUR : colourOf(kind, mip);
    }

    // Draws the page laid out as layout, scrolled by scroll: the blocks that reach into the window,
    // loaded and wrapped for this draw alone, their lines centred and clipped to it; a grey triangle
    // above the window while there is more above, and below it while there is more below; on the
    // licence page, the scroll bar (Licence.bar). Apart from the view so that a test can draw it
    // into a recorder.
    function draw(dc as Graphics.Dc, layout as AboutLayout, scroll as Number, mip as Boolean) as Void {
        var top = layout.top;
        var bottom = layout.bottom;
        var most = layout.maxScroll();
        var y0 = TextColumn.textTop(top, bottom - top, layout.total, scroll);
        var cx = layout.width / 2;
        dc.setClip(0, top, layout.width, bottom - top);
        for (var i = 0; i < layout.counts.size(); i++) {
            var y = y0 + layout.ys[i];
            var kind = layout.kinds[i];
            var h = layout.heightOf(kind);
            if (y > bottom) {
                break;
            }
            if (layout.counts[i] == 0 || y + layout.counts[i] * h < top) {
                continue;
            }
            dc.setColor(pageColourOf(kind, mip, layout.licence), Graphics.COLOR_TRANSPARENT);
            // Each line drawn as the wrap makes it, none kept (#95).
            layout.drawBlock(dc, i, cx, y, h);
        }
        dc.clearClip();
        var shown = TextColumn.clamp(scroll, most);
        var a = Geometry.len(ARROW, layout.side);
        dc.setColor(LABEL_COLOUR, Graphics.COLOR_TRANSPARENT);
        if (shown > 0) {
            dc.fillPolygon([[cx - a, top - a], [cx + a, top - a], [cx, top - 2 * a]]);
        }
        if (shown < most) {
            dc.fillPolygon([[cx - a, bottom + a], [cx + a, bottom + a], [cx, bottom + 2 * a]]);
        }
        if (layout.licence && most > 0) {
            Licence.bar(dc, layout, shown, mip);
        }
    }

    // What select (or a tap) on the page opens: the licence's full text. Apart from the delegate
    // so that a test can check it: a watch face's tests may not push a view.
    function licence() as [AboutView, AboutDelegate] {
        var view = new AboutView(true);
        return [view, new AboutDelegate(view)];
    }

}


// A page's blocks, worked out once for a screen, the About page's or the licence's: each block's
// kind, its line count (none for a gap) and its top from the text's top; the window and the column;
// the text's height. No text is kept: drawBlock loads and wraps a block again when it is drawn, which
// gives the lines it was counted with, the column and the fonts being the same.
class AboutLayout {

    var width as Number;
    var height as Number;
    // The screen's shorter side, which the arrows and the bar are sized by.
    var side as Number;
    var round as Boolean;
    var licence as Boolean;
    var top as Number;
    var bottom as Number;
    var column as Number;
    var kinds as Array<Number> = [] as Array<Number>;
    var counts as Array<Number> = [] as Array<Number>;
    var ys as Array<Number> = [] as Array<Number>;
    var total as Number = 0;
    // A line of FONT_XTINY.
    var line as Number;
    // A scroll's step: a line on the About page, a page's turn on the licence's (Licence.step).
    var step as Number;
    private var _valueHeight as Number;
    // The blocks' texts' ids, while the page is open: a short array, not the texts.
    private var _ids as Array<ResourceId?>;
    // The Build value to lay out, or null for the stamp's commit.
    private var _build as String?;
    // What widthOf measures with, while a block is wrapped; let go after.
    private var _dc as Graphics.Dc?;
    private var _font as Graphics.FontType = Graphics.FONT_XTINY;

    // Measured with dc, which only measures: it may be smaller than the screen. build is the Build
    // value to lay out, or null for the stamp's commit: a test gives the widest, a -dirty one.
    // licence: the licence's blocks rather than the About page's. Each block is loaded, wrapped and
    // let go in turn. The About page's gaps are its blocks without text; the licence's go between
    // its blocks, but not after a heading.
    function initialize(dc as Graphics.Dc, width_ as Number, height_ as Number, round_ as Boolean, build as String?,
            licence_ as Boolean) {
        width = width_;
        height = height_;
        side = (width_ < height_) ? width_ : height_;
        round = round_;
        licence = licence_;
        _build = build;
        var window = TextColumn.window(height_);
        top = window[0];
        bottom = window[1];
        column = TextColumn.width(width_, height_, round_);
        line = dc.getFontHeight(Graphics.FONT_XTINY);
        _valueHeight = dc.getFontHeight(Graphics.FONT_SMALL);
        step = licence_ ? Licence.step(bottom - top, line) : line;
        var gap = Geometry.len(About.GAP, line);
        var kinds_ = licence_ ? null : About.kinds();
        _ids = licence_ ? Licence.ids() : About.texts();
        var y = 0;
        for (var i = 0; i < _ids.size(); i++) {
            var n = 0;
            var kind = About.SPACE;
            if (_ids[i] == null) {
                y += gap;
            } else {
                if (kinds_ == null && i > 0 && kinds[i - 1] != About.LABEL) {
                    y += gap;
                }
                var text = textOf(i);
                kind = (kinds_ == null) ? Licence.kindOf(text) : kinds_[i];
                _font = About.fontOf(kind);
                _dc = dc;
                n = TextColumn.count(text, column, method(:widthOf) as Method(text as String) as Number);
                // Let go before the next block is loaded, not when its text replaces this one.
                text = null;
            }
            kinds.add(kind);
            counts.add(n);
            ys.add(y);
            y += n * heightOf(kind);
        }
        _dc = null;
        total = y;
    }

    // Block i's text: its string, loaded now, or the Build value given to lay out.
    function textOf(i as Number) as String {
        var id = _ids[i];
        return (_build != null && id == Rez.Strings.AppCommit) ? _build : Application.loadResource(id as ResourceId) as String;
    }

    // Block i drawn with dc, its lines centred on cx from y down, h apart, each drawn as the wrap
    // makes it: the lines it was counted with, none of them kept.
    function drawBlock(dc as Graphics.Dc, i as Number, cx as Number, y as Number, h as Number) as Void {
        _dc = dc;
        _font = About.fontOf(kinds[i]);
        TextColumn.walk(textOf(i), column, method(:widthOf) as Method(text as String) as Number,
            new TextLines(false).draw(dc, cx, y, h, _font));
        _dc = null;
    }

    // A text's width in the font of the block being wrapped: what TextColumn measures with.
    function widthOf(text as String) as Number {
        return (_dc as Graphics.Dc).getTextWidthInPixels(text, _font);
    }

    function heightOf(kind as Number) as Number {
        return (kind == About.VALUE) ? _valueHeight : line;
    }

    function maxScroll() as Number {
        return TextColumn.maxScroll(total, bottom - top);
    }

}


// The page: a view of text, not a menu, so that nothing on it looks selectable; the About page, or
// with licence the licence's. Up and down (and a swipe) scroll it, the About page a line at a time,
// the licence's a page; back returns to the menu, or from the licence to the About page; select (or
// a tap) on the About page opens the licence's full text, and back from there returns to it where
// it was: it keeps its offset while hidden.
class AboutView extends WatchUi.View {

    private var _layout as AboutLayout? = null;
    var licence as Boolean;
    // How far the page is scrolled, in pixels from the top.
    var offset as Number = 0;

    function initialize(licence_ as Boolean) {
        View.initialize();
        licence = licence_;
    }

    // The blocks, counted for this screen when the page is first drawn after it is shown.
    function layOut(dc as Graphics.Dc, width as Number, height as Number) as AboutLayout {
        var layout = _layout;
        if (layout == null || layout.width != width || layout.height != height) {
            var round = System.getDeviceSettings().screenShape == System.SCREEN_SHAPE_ROUND;
            layout = new AboutLayout(dc, width, height, round, null, licence);
            _layout = layout;
            offset = TextColumn.clamp(offset, layout.maxScroll());
        }
        return layout;
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var layout = layOut(dc, dc.getWidth(), dc.getHeight());
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();
        About.draw(dc, layout, offset, !(System has :getDisplayMode));
    }

    // Hidden, the page lets its counts go; it counts again if it is shown again, where it was
    // (offset stays): under the licence page, the About page holds nothing.
    function onHide() as Void {
        View.onHide();
        _layout = null;
    }

    // Scrolls by steps, down for more, clamped; returns whether it moved.
    function scroll(steps as Number) as Boolean {
        var layout = _layout;
        if (layout == null) {
            return false;
        }
        var next = TextColumn.clamp(offset + steps * layout.step, layout.maxScroll());
        if (next == offset) {
            return false;
        }
        offset = next;
        WatchUi.requestUpdate();
        return true;
    }

}


class AboutDelegate extends WatchUi.BehaviorDelegate {

    private var _view as AboutView;

    function initialize(view as AboutView) {
        BehaviorDelegate.initialize();
        _view = view;
    }

    function onNextPage() as Boolean {
        _view.scroll(1);
        return true;
    }

    function onPreviousPage() as Boolean {
        _view.scroll(-1);
        return true;
    }

    // Select, or a tap on a touch screen (BehaviorDelegate sends a tap as select; the swipes stay
    // with the scrolling): on the About page, the licence's full text; on the licence's, nothing.
    function onSelect() as Boolean {
        if (!_view.licence) {
            var page = About.licence();
            WatchUi.pushView(page[0], page[1], WatchUi.SLIDE_IMMEDIATE);
        }
        return true;
    }

    function onBack() as Boolean {
        WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
        return true;
    }

}
