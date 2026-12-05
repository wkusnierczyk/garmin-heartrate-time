using Toybox.Application;
using Toybox.Graphics;
using Toybox.System;
using Toybox.WatchUi;

import Toybox.Lang;


// The settings menu's last row, About, and the page it opens (DESIGN.md §15.4; owner, 2026-12-05,
// #66), in every edition: the version installed on the watch and the build, the commit it was made
// from, as Matrix Time Premium's About page has them; then the typeface's credit, so that the build
// itself carries the font's copyright notice, which the SIL Open Font License's condition 2 asks of
// every copy. The page is the mock the owner approved: grey labels over white values, notes in a
// lighter grey, a column wrapped to the round screen (TextColumn) that scrolls a line at a time.
//
// An app cannot read its own version: the SDK has no call for it, and the manifest's version never
// reaches the .prg. So make writes the manifest's version and the commit into string resources
// before every build, <edition>/resources-stamp/, which replace the fallbacks in resources/strings
// (STAMP in the Makefile). A build that does not go through make shows the stamp the last make
// build left, or Unknown.
//
// Nothing of the page is held while it is closed: the menu's row is two strings, and the page loads
// its texts when it is first drawn and lets them go when it is hidden.
module About {

    const ID = "about";

    // What a block of the page is: a label, grey in FONT_XTINY; a value, white in FONT_SMALL; a
    // note, light grey in FONT_XTINY; or a gap, GAP of FONT_XTINY's height.
    enum {
        LABEL,
        VALUE,
        NOTE,
        SPACE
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

    // MAJOR.MINOR.PATCH, the edition's manifest's.
    function version() as String {
        return Application.loadResource(Rez.Strings.AppVersion) as String;
    }

    // The first seven hex digits of the commit, with -dirty after them for a build of uncommitted
    // work.
    function commit() as String {
        return Application.loadResource(Rez.Strings.AppCommit) as String;
    }

    // The page's blocks, in order: what each is, and its text (null for a gap).
    function kinds() as Array<Number> {
        return [LABEL, VALUE, LABEL, VALUE, SPACE, LABEL, VALUE, NOTE, NOTE, SPACE, LABEL, VALUE, NOTE] as Array<Number>;
    }

    function texts() as Array<ResourceId?> {
        return [Rez.Strings.AboutVersion, Rez.Strings.AppVersion, Rez.Strings.AboutBuild, Rez.Strings.AppCommit, null,
            Rez.Strings.AboutFont, Rez.Strings.AboutFontName, Rez.Strings.AboutCopyright, Rez.Strings.AboutModified,
            null, Rez.Strings.AboutLicence, Rez.Strings.AboutLicenceName, Rez.Strings.AboutLicenceLink] as Array<ResourceId?>;
    }

    function fontOf(kind as Number) as Graphics.FontType {
        return (kind == VALUE) ? Graphics.FONT_SMALL : Graphics.FONT_XTINY;
    }

    function colourOf(kind as Number, mip as Boolean) as Number {
        if (kind == VALUE) {
            return VALUE_COLOUR;
        }
        if (kind == NOTE) {
            return mip ? NOTE_COLOUR_MIP : NOTE_COLOUR;
        }
        return LABEL_COLOUR;
    }

    // Draws the page laid out as layout, scrolled by scroll: the lines that reach into the window,
    // centred, clipped to it; a grey triangle above the window while there is more above, and below
    // it while there is more below. Apart from the view so that a test can draw it into a recorder.
    function draw(dc as Graphics.Dc, layout as AboutLayout, scroll as Number, mip as Boolean) as Void {
        var top = layout.top;
        var bottom = layout.bottom;
        var y0 = TextColumn.textTop(top, bottom - top, layout.total, scroll);
        var cx = layout.width / 2;
        dc.setClip(0, top, layout.width, bottom - top);
        for (var i = 0; i < layout.texts.size(); i++) {
            var kind = layout.kinds[i];
            var y = y0 + layout.ys[i];
            if (y + layout.heightOf(kind) < top || y > bottom) {
                continue;
            }
            dc.setColor(colourOf(kind, mip), Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, y, fontOf(kind), layout.texts[i], Graphics.TEXT_JUSTIFY_CENTER);
        }
        dc.clearClip();
        var most = TextColumn.maxScroll(layout.total, bottom - top);
        var shown = TextColumn.clamp(scroll, most);
        var side = (layout.width < layout.height) ? layout.width : layout.height;
        var a = Geometry.len(ARROW, side);
        dc.setColor(LABEL_COLOUR, Graphics.COLOR_TRANSPARENT);
        if (shown > 0) {
            dc.fillPolygon([[cx - a, top - a], [cx + a, top - a], [cx, top - 2 * a]]);
        }
        if (shown < most) {
            dc.fillPolygon([[cx - a, bottom + a], [cx + a, bottom + a], [cx, bottom + 2 * a]]);
        }
    }

}


// The page's lines, worked out once for a screen: each line's text, its block's kind, and its top
// from the text's top; the text's height; the window and the column.
class AboutLayout {

    var width as Number;
    var height as Number;
    var top as Number;
    var bottom as Number;
    var column as Number;
    var texts as Array<String> = [] as Array<String>;
    var kinds as Array<Number> = [] as Array<Number>;
    var ys as Array<Number> = [] as Array<Number>;
    var total as Number = 0;
    // A scroll's step: a line of FONT_XTINY.
    var step as Number;
    private var _valueHeight as Number;
    // What widthOf measures with, while the lines are worked out; let go after.
    private var _dc as Graphics.Dc?;
    private var _font as Graphics.FontType = Graphics.FONT_XTINY;

    // Measured with dc, which only measures: it may be smaller than the screen.
    function initialize(dc as Graphics.Dc, width_ as Number, height_ as Number, round as Boolean) {
        width = width_;
        height = height_;
        var window = TextColumn.window(height_);
        top = window[0];
        bottom = window[1];
        column = TextColumn.width(width_, height_, round);
        step = dc.getFontHeight(Graphics.FONT_XTINY);
        _valueHeight = dc.getFontHeight(Graphics.FONT_SMALL);
        _dc = dc;
        var gap = Geometry.len(About.GAP, step);
        var kinds_ = About.kinds();
        var ids = About.texts();
        var y = 0;
        for (var i = 0; i < kinds_.size(); i++) {
            var kind = kinds_[i];
            var id = ids[i];
            if (id == null) {
                y += gap;
                continue;
            }
            _font = About.fontOf(kind);
            var text = Application.loadResource(id) as String;
            var lines = TextColumn.wrap(text, column, method(:widthOf) as Method(text as String) as Number);
            for (var j = 0; j < lines.size(); j++) {
                texts.add(lines[j]);
                kinds.add(kind);
                ys.add(y);
                y += heightOf(kind);
            }
        }
        total = y;
        _dc = null;
    }

    // A text's width in the font of the block being laid out: what TextColumn measures with.
    function widthOf(text as String) as Number {
        return (_dc as Graphics.Dc).getTextWidthInPixels(text, _font);
    }

    function heightOf(kind as Number) as Number {
        return (kind == About.VALUE) ? _valueHeight : step;
    }

    function maxScroll() as Number {
        return TextColumn.maxScroll(total, bottom - top);
    }

}


// The page: a view of text, not a menu, so that nothing on it looks selectable. Up and down (and a
// swipe) scroll it a line at a time; back returns to the menu; select does nothing.
class AboutView extends WatchUi.View {

    private var _layout as AboutLayout? = null;
    private var _scroll as Number = 0;

    function initialize() {
        View.initialize();
    }

    // The lines, worked out for this screen when the page is first drawn after it is shown.
    function layOut(dc as Graphics.Dc, width as Number, height as Number) as AboutLayout {
        var layout = _layout;
        if (layout == null || layout.width != width || layout.height != height) {
            var round = System.getDeviceSettings().screenShape == System.SCREEN_SHAPE_ROUND;
            layout = new AboutLayout(dc, width, height, round);
            _layout = layout;
            _scroll = TextColumn.clamp(_scroll, layout.maxScroll());
        }
        return layout;
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var layout = layOut(dc, dc.getWidth(), dc.getHeight());
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();
        About.draw(dc, layout, _scroll, !(System has :getDisplayMode));
    }

    // Hidden, the page lets its lines go; it lays them out again if it is shown again.
    function onHide() as Void {
        View.onHide();
        _layout = null;
    }

    // Scrolls by lines of FONT_XTINY, down for more, clamped; returns whether it moved.
    function scroll(lines as Number) as Boolean {
        var layout = _layout;
        if (layout == null) {
            return false;
        }
        var next = TextColumn.clamp(_scroll + lines * layout.step, layout.maxScroll());
        if (next == _scroll) {
            return false;
        }
        _scroll = next;
        WatchUi.requestUpdate();
        return true;
    }

    function scrolled() as Number {
        return _scroll;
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

    function onSelect() as Boolean {
        return true;
    }

    function onBack() as Boolean {
        WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
        return true;
    }

}
