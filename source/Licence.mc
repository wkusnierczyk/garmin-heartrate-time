using Toybox.Graphics;

import Toybox.Lang;


// The font licence's full text, a page that select (or a tap) opens from the About page (DESIGN.md
// §15.5; owner, 2026-12-06, #66), in every edition: with the copyright notice the About page already
// gives, the build then carries the notice and the licence, as the SIL Open Font License's
// condition 2 asks of every copy. The page is the mock the owner picked: the licence file's text word
// for word, one string resource per block (resources/strings/licence.xml), headings grey, the title
// white, the rest light grey, all in FONT_XTINY, in the About page's window and column; up and down
// turn a page, the window less a line; the arrows, and a scroll bar along the right edge.
//
// It is the About page's view, layout and drawing (About.mc, AboutView with licence), given these
// blocks: the whole text, about 4.2 KB, is more than the development build can spare while the
// settings are open (§15.2, §16.7), and the About page's layout already keeps no text, only each
// block's line count, kind and top, loading and wrapping a block again only while it reaches into
// the window. What is the licence's own is here: its blocks, their kinds, the page's turn and the bar.
module Licence {

    // The scroll bar: an arc of SPAN degrees centred on 3 o'clock, its thumb the window's share of
    // the text and never less than THUMB of the arc. The track is the mock's dark grey, or on a
    // 64-colour MIP screen the palette's nearest, 0x555555; the thumb is the arrows' grey.
    const SPAN = 60.0;
    const THUMB = 0.08;
    const TRACK_COLOUR = 0x333333;
    const TRACK_COLOUR_MIP = 0x555555;
    // No heading is longer: PERMISSION & CONDITIONS, the longest, is 23 characters
    // (tools/check-font-config.py holds every heading to it).
    const HEADING_MAX = 32;

    // The licence's blocks, in the file's order. tools/check-font-config.py holds the strings equal
    // to resources/fonts/OFL-SairaSemiCondensed.txt, and this list to licence.xml's ids.
    function ids() as Array<ResourceId> {
        var r = Rez.Strings;
        return [r.Licence01, r.Licence02, r.Licence03, r.Licence04, r.Licence05, r.Licence06, r.Licence07, r.Licence08,
            r.Licence09, r.Licence10, r.Licence11, r.Licence12, r.Licence13, r.Licence14, r.Licence15, r.Licence16,
            r.Licence17, r.Licence18, r.Licence19, r.Licence20, r.Licence21, r.Licence22, r.Licence23] as Array<ResourceId>;
    }

    // A block's kind, in the About page's terms, from its text: the licence's title (SIL OPEN FONT
    // LICENSE Version 1.1 ...) is a title, white; a heading (PREAMBLE, PERMISSION & CONDITIONS),
    // capitals, spaces and & alone, is a label, grey; anything else is a note, light grey. A text
    // longer than any heading is a note at once, without an array of its characters beside it
    // (the disclaimer's would be 591), at the page's lowest moment.
    function kindOf(text as String) as Number {
        if (text.find("SIL OPEN FONT LICENSE") == 0) {
            return About.TITLE;
        }
        if (text.length() > HEADING_MAX) {
            return About.NOTE;
        }
        var chars = text.toCharArray();
        for (var i = 0; i < chars.size(); i++) {
            var c = chars[i].toNumber();
            if (c != 32 && c != 38 && (c < 65 || c > 90)) {
                return About.NOTE;
            }
        }
        return About.LABEL;
    }

    // A page's turn in a window this high, of lines this high: the window less one line, in whole
    // lines, so that the last line in view stays in view; a line at least.
    function step(window as Number, line as Number) as Number {
        var lines = window / line - 1;
        return (lines < 1) ? line : lines * line;
    }

    // The thumb on the bar, as fractions of the bar from its top end: where it starts, and how long
    // it is, the window's share of the text (THUMB at least, the whole bar at most). It moves from
    // the top end at the top of the text to the bottom end at its end.
    function thumb(window as Number, total as Number, scroll as Number) as [Float, Float] {
        var length = (total > window) ? window.toFloat() / total : 1.0;
        if (length < THUMB) {
            length = THUMB;
        }
        var most = TextColumn.maxScroll(total, window);
        var from = (most > 0) ? (1.0 - length) * TextColumn.clamp(scroll, most) / most : 0.0;
        return [from, length];
    }

    // The scroll bar along the right edge: on a round screen an arc of SPAN degrees centred on 3
    // o'clock, at half the screen less max(3, 0.012 of it) from the centre; on a rectangular one, as
    // the About page's column takes the rectangle as it is, a straight bar as long as that arc's
    // chord (its radius), centred on the middle of the right edge, as far in. The line is max(2,
    // 0.008 of the screen) wide; the watches' Dc has no round caps. The track, then the thumb.
    function bar(dc as Graphics.Dc, layout as AboutLayout, scroll as Number, mip as Boolean) as Void {
        var w = layout.width;
        var h = layout.height;
        var side = layout.side;
        var inset = side * 0.012;
        if (inset < 3) {
            inset = 3;
        }
        var pen = Geometry.len(0.008, side);
        dc.setPenWidth((pen < 2) ? 2 : pen);
        var r = side / 2.0 - inset;
        var t = thumb(layout.bottom - layout.top, layout.total, scroll);
        var track = mip ? TRACK_COLOUR_MIP : TRACK_COLOUR;
        if (layout.round) {
            // In drawArc's degrees, counter-clockwise from 3 o'clock, 0 to 360: the bar runs
            // clockwise from SPAN / 2 above 3 o'clock to as far below it.
            var a = SPAN / 2;
            var from = a - t[0] * SPAN;
            dc.setColor(track, Graphics.COLOR_TRANSPARENT);
            dc.drawArc(w / 2, h / 2, r, Graphics.ARC_CLOCKWISE, a, 360 - a);
            dc.setColor(About.LABEL_COLOUR, Graphics.COLOR_TRANSPARENT);
            dc.drawArc(w / 2, h / 2, r, Graphics.ARC_CLOCKWISE, degrees(from), degrees(from - t[1] * SPAN));
        } else {
            var x = w - inset;
            var y = (h - r) / 2;
            dc.setColor(track, Graphics.COLOR_TRANSPARENT);
            dc.drawLine(x, y, x, y + r);
            dc.setColor(About.LABEL_COLOUR, Graphics.COLOR_TRANSPARENT);
            dc.drawLine(x, y + t[0] * r, x, y + (t[0] + t[1]) * r);
        }
        dc.setPenWidth(1);
    }

    // An angle of the bar, -SPAN / 2 to SPAN / 2, as drawArc takes it, 0 to 360.
    function degrees(angle as Float) as Float {
        return (angle < 0) ? angle + 360 : angle;
    }

}
