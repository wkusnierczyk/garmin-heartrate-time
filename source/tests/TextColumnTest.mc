using Toybox.Test;

import Toybox.Lang;


// The About page's column (TextColumn, DESIGN.md §15.4, #66): the window, the column's width, the
// greedy wrap with its break after @ or a full stop, the scroll's clamp and the centring. Widths
// are measured by CharWidths, ten pixels a character unless told otherwise.
(:test)
class TextColumnTest {

    static function tens() as Method(text as String) as Number {
        return new CharWidths(10).method(:of) as Method(text as String) as Number;
    }

    static function assertLines(got as Array<String>, want as Array<String>, what as String) as Void {
        Test.assertEqualMessage(got.size(), want.size(), what + ": " + want.size() + " lines, not " + got.toString());
        for (var i = 0; i < want.size() && i < got.size(); i++) {
            Test.assertMessage(want[i].equals(got[i]), what + ": line " + i + " is \"" + want[i] + "\", not \"" + got[i] + "\"");
        }
    }

    // 15 % of the height above and below, rounded; a rectangle's height is its own.
    (:test)
    static function theWindowLeavesTheTopAndBottomBandsClear(logger as Test.Logger) as Boolean {
        var w = TextColumn.window(416);
        Test.assertEqual(w[0], 62);
        Test.assertEqual(w[1], 354);
        w = TextColumn.window(360);
        Test.assertEqual(w[0], 54);
        Test.assertEqual(w[1], 306);
        return true;
    }

    // The mock's figures: 262 px on the epix (416), 177 on the fenix 7X (280), 165 on the fenix 7
    // (260); on a rectangle, the width less 4 % each side.
    (:test)
    static function theColumnIsTheChordAtTheWindowsTopLessTheMargins(logger as Test.Logger) as Boolean {
        Test.assertEqual(TextColumn.width(416, 416, true), 262);
        Test.assertEqual(TextColumn.width(280, 280, true), 177);
        Test.assertEqual(TextColumn.width(260, 260, true), 165);
        Test.assertEqual(TextColumn.width(320, 360, false), 294);
        return true;
    }

    // Greedily by words: as many as fit on each line, one space between them.
    (:test)
    static function wordsWrapGreedily(logger as Test.Logger) as Boolean {
        assertLines(TextColumn.wrap("Saira Semi Condensed", 100, tens()), ["Saira Semi", "Condensed"], "100 px");
        assertLines(TextColumn.wrap("Saira Semi Condensed", 200, tens()), ["Saira Semi Condensed"], "200 px");
        assertLines(TextColumn.wrap("a bb ccc dddd", 60, tens()), ["a bb", "ccc", "dddd"], "60 px");
        assertLines(TextColumn.wrap("", 60, tens()), [], "no text, no line");
        assertLines(TextColumn.wrap("one  two", 200, tens()), ["one two"], "a double space is one");
        return true;
    }

    // A word wider than the column breaks after its @ when what comes before it fits, and the
    // pieces join with no space; the piece after the @ starts the next line, and the line goes on.
    (:test)
    static function anAddressBreaksAfterItsAt(logger as Test.Logger) as Boolean {
        assertLines(TextColumn.wrap("Authors (omnibus.type@gmail.com), with", 150, tens()),
            ["Authors", "(omnibus.type@", "gmail.com),", "with"], "150 px");
        assertLines(TextColumn.wrap("(omnibus.type@gmail.com), with", 200, tens()),
            ["(omnibus.type@", "gmail.com), with"], "200 px");
        // The piece before the @ goes on the line before when it fits there.
        assertLines(TextColumn.wrap("x name@host.example", 120, tens()), ["x name@", "host.example"], "after a word");
        return true;
    }

    // Without an @ that fits, after the last full stop that leaves a piece that fits.
    (:test)
    static function elseAfterTheLastFullStopThatFits(logger as Test.Logger) as Boolean {
        assertLines(TextColumn.wrap("openfontlicense.org", 170, tens()), ["openfontlicense.", "org"], "170 px");
        assertLines(TextColumn.wrap("a.b.c.d", 40, tens()), ["a.b.", "c.d"], "the last that fits, not the first");
        Test.assertEqual(TextColumn.cutOf("a.b.c.d", 40, tens()), 4);
        Test.assertEqual(TextColumn.cutOf("name@host.example", 120, tens()), 5);
        Test.assertEqual(TextColumn.cutOf("abc.", 30, tens()), -1);
        return true;
    }

    // A word that cannot be broken keeps a line of its own, too wide, rather than being lost.
    (:test)
    static function aWordThatCannotBreakKeepsItsOwnLine(logger as Test.Logger) as Boolean {
        assertLines(TextColumn.wrap("openfontlicense.org", 120, tens()), ["openfontlicense.org"], "no full stop fits");
        assertLines(TextColumn.wrap("ab abcdefgh cd", 50, tens()), ["ab", "abcdefgh", "cd"], "between two words");
        return true;
    }

    // Spaces at either end, runs of them, and words longer than the span the search copies at a
    // time (#95): the words as they stand, one space between them, nothing lost or doubled.
    (:test)
    static function spacesAnywhereAndLongWordsKeepEveryWord(logger as Test.Logger) as Boolean {
        assertLines(TextColumn.wrap(" one two ", 200, tens()), ["one two"], "spaces at the ends");
        assertLines(TextColumn.wrap("   ", 200, tens()), [], "spaces alone");
        assertLines(TextColumn.wrap("a   b", 200, tens()), ["a b"], "a run of spaces");
        var long = "abcdefghijklmnopqrstuvwxyz0123456789";
        assertLines(TextColumn.wrap(long + " " + long, 1000, tens()), [long + " " + long], "words past the span, one line");
        assertLines(TextColumn.wrap(long + " " + long, 400, tens()), [long, long], "words past the span, a line each");
        assertLines(TextColumn.wrap("x" + long, 400, tens()), ["x" + long], "a word past the span alone");
        return true;
    }

    // The first space at or after a place, found in pieces of SPAN characters: across a piece's
    // end, at the very end, and none.
    (:test)
    static function theNextSpaceIsFoundAcrossTheSpans(logger as Test.Logger) as Boolean {
        var span = TextColumn.SPAN;
        var text = "";
        for (var i = 0; i < span; i++) {
            text += "a";
        }
        text += " b ";
        var n = text.length();
        Test.assertEqual(TextColumn.spaceAfter(text, 0, n), span);
        Test.assertEqual(TextColumn.spaceAfter(text, span, n), span);
        Test.assertEqual(TextColumn.spaceAfter(text, span + 1, n), span + 2);
        Test.assertEqual(TextColumn.spaceAfter(text, n, n), n);
        Test.assertEqual(TextColumn.spaceAfter("abc", 0, 3), 3);
        Test.assertEqual(TextColumn.spaceAfter("", 0, 0), 0);
        return true;
    }

    // A long paragraph wraps as a copy of the rest at each word wrapped it before #95 (the old
    // way, kept here as the reference): the same lines, in the same order.
    (:test)
    static function aLongParagraphWrapsAsBefore(logger as Test.Logger) as Boolean {
        var text = "THE FONT SOFTWARE IS PROVIDED \"AS IS\", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, "
            + "INCLUDING BUT NOT LIMITED TO ANY WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE "
            + "AND NONINFRINGEMENT OF COPYRIGHT, PATENT, TRADEMARK, OR OTHER RIGHT. Write to omnibus.type@gmail.com "
            + "or see openfontlicense.org for more.";
        var widths = [40, 90, 120, 165, 177, 262] as Array<Number>;
        for (var i = 0; i < widths.size(); i++) {
            assertLines(TextColumn.wrap(text, widths[i], tens()), wrapByCopies(text, widths[i], tens()), widths[i] + " px");
        }
        return true;
    }

    // The wrap as it was before #95, which copied the rest of the text at every word.
    static function wrapByCopies(text as String, width as Number, measure as Method(text as String) as Number)
            as Array<String> {
        var lines = [] as Array<String>;
        var line = "";
        var rest = text;
        while (rest.length() > 0) {
            var at = rest.find(" ");
            var word = (at == null) ? rest : rest.substring(0, at) as String;
            rest = (at == null) ? "" : rest.substring(at + 1, rest.length()) as String;
            if (word.length() == 0) {
                continue;
            }
            var glue = true;
            while (measure.invoke(word) > width) {
                var cut = TextColumn.cutOf(word, width, measure);
                if (cut < 0) {
                    break;
                }
                line = placeIn(lines, line, word.substring(0, cut) as String, glue, width, measure);
                word = word.substring(cut, word.length()) as String;
                glue = false;
            }
            line = placeIn(lines, line, word, glue, width, measure);
        }
        if (line.length() > 0) {
            lines.add(line);
        }
        return lines;
    }

    // The old wrap's place: the line with piece after it while that fits, else the line kept.
    static function placeIn(lines as Array<String>, line as String, piece as String, glue as Boolean, width as Number,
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

    // Counted without the lines made (#95): as many as the old wrap makes, at every width, for
    // the long paragraph, the address and the short texts; and walk hands the same lines in order.
    (:test)
    static function aCountIsTheOldWrapsLines(logger as Test.Logger) as Boolean {
        var texts = ["", "   ", "one  two", "Authors (omnibus.type@gmail.com), with", "openfontlicense.org",
            "THE FONT SOFTWARE IS PROVIDED \"AS IS\", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING "
            + "BUT NOT LIMITED TO ANY WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND "
            + "NONINFRINGEMENT. Write to omnibus.type@gmail.com or see openfontlicense.org."] as Array<String>;
        var widths = [40, 90, 120, 165, 177, 262, 1000] as Array<Number>;
        for (var t = 0; t < texts.size(); t++) {
            for (var i = 0; i < widths.size(); i++) {
                var want = wrapByCopies(texts[t], widths[i], tens());
                Test.assertEqualMessage(TextColumn.count(texts[t], widths[i], tens()), want.size(),
                    "text " + t + " at " + widths[i] + " px");
                var got = new TextLines(true);
                TextColumn.walk(texts[t], widths[i], tens(), got);
                assertLines(got.lines as Array<String>, want, "text " + t + " at " + widths[i] + " px, walked");
                Test.assertEqualMessage(got.n, want.size(), "and counted as it went");
            }
        }
        return true;
    }

    // Text taller than the window scrolls by as much as it overflows, no more and no less; text
    // that fits does not scroll.
    (:test)
    static function theScrollIsClamped(logger as Test.Logger) as Boolean {
        Test.assertEqual(TextColumn.maxScroll(713, 292), 421);
        Test.assertEqual(TextColumn.maxScroll(292, 292), 0);
        Test.assertEqual(TextColumn.maxScroll(200, 292), 0);
        Test.assertEqual(TextColumn.clamp(-31, 421), 0);
        Test.assertEqual(TextColumn.clamp(31, 421), 31);
        Test.assertEqual(TextColumn.clamp(434, 421), 421);
        Test.assertEqual(TextColumn.clamp(31, 0), 0);
        return true;
    }

    // Scrolled text stands at the window's top less the scroll; text that fits is centred in the
    // window, whatever the scroll says.
    (:test)
    static function shortTextIsCentredAndTallTextScrolls(logger as Test.Logger) as Boolean {
        Test.assertEqual(TextColumn.textTop(62, 292, 713, 0), 62);
        Test.assertEqual(TextColumn.textTop(62, 292, 713, 31), 31);
        Test.assertEqual(TextColumn.textTop(62, 292, 713, 1000), 62 - 421);
        Test.assertEqual(TextColumn.textTop(62, 292, 200, 0), 108);
        Test.assertEqual(TextColumn.textTop(62, 292, 200, 99), 108);
        Test.assertEqual(TextColumn.textTop(62, 292, 201, 0), 108);
        Test.assertEqual(TextColumn.textTop(62, 292, 292, 0), 62);
        return true;
    }

}


// Every character the same width.
(:test)
class CharWidths {

    private var _each as Number;

    function initialize(each as Number) {
        _each = each;
    }

    function of(text as String) as Number {
        return text.length() * _each;
    }

}
