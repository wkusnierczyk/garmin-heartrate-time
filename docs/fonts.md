# Fonts

Every text on the face is drawn in bitmap fonts of one typeface,
[Saira Semi Condensed](https://fonts.google.com/specimen/Saira+Semi+Condensed), in two weights:
SemiBold for the time and for everything always-on draws, Medium for everything else (chosen on the
wrist: #43 for the line, #52 for the labels; always-on picked from a mock, #67). It is under the SIL Open Font License 1.1 and unchanged from
[google/fonts](https://github.com/google/fonts/tree/659809eda7ec80537c26fcc286990c183a71dab0) at
commit `659809eda7ec80537c26fcc286990c183a71dab0`: `SairaSemiCondensed-SemiBold.ttf` and
`SairaSemiCondensed-Medium.ttf`, from
[`ofl/sairasemicondensed`](https://github.com/google/fonts/tree/659809eda7ec80537c26fcc286990c183a71dab0/ofl/sairasemicondensed),
with its licence beside them,
[`resources/fonts/OFL-SairaSemiCondensed.txt`](../resources/fonts/OFL-SairaSemiCondensed.txt). The
bitmap fonts made from them are a Modified Version of the font, distributed under the same licence,
and named **Heartrate Semi Condensed** (`HeartrateSemiCondensed-*`), because the licence reserves the
name "Saira" ([below](#the-bitmaps-name)).

## The bitmaps' name

Saira Semi Condensed is Copyright 2016 The Saira Project Authors (omnibus.type@gmail.com), with
reserved font name "Saira" (the first line of its licence). The SIL Open Font License lets anyone
modify the font, but a Modified Version may not use a Reserved Font Name, and the
[OFL FAQ](https://openfontlicense.org/ofl-faq/) counts a conversion to another format as a
modification: "A change in font format normally is considered modification, and Reserved Font Names
(RFNs) cannot be used" (FAQ 2.2; the one exception is a WOFF file whose font data is otherwise
unchanged). A bitmap font is a rasterisation of the outlines at one size into a `.fnt` and a `.png`,
so the face's bitmaps are a Modified Version (owner, 2026-12-03, #50). The FAQ says the same of fonts
built into a device's software: "If you do transform the fonts and change their formats when you
include them in your firmware you must respect any names reserved by the font authors via the RFN
mechanism and pick your own font name" (FAQ 1.21).

So they carry another name: **`HeartrateSemiCondensed`**, after the face they are made for, with the
typeface's width kept so that the name still says what they are, and the weight and size after it
(`HeartrateSemiCondensed-Medium-52.fnt`). The name is in the bitmaps' file names, in the `info face=`
line inside each `.fnt` (`face="HeartrateSemiCondensed-Medium.ttf"`, as `ttf2bmp` writes it) and in its
`page file=` line. It follows the FAQ: FAQ 5.4 forbids using a whole word of the reserved name and
allows parts of one, while not recommending them; the name uses neither. It also neither looks nor
sounds like the original (FAQ 5.2), so no one is led to take the bitmaps for the original. The original's name stays where it identifies the original: the unchanged
TTFs, `SairaSemiCondensed-SemiBold.ttf` and `SairaSemiCondensed-Medium.ttf`, and the licence keep
their names, and this page and the README credit the design to Saira Semi Condensed and its
authors, which the FAQ welcomes as acknowledgement (FAQ 5.2: "The best way to
acknowledge the source of the design is to thank the original authors"). In this repository the
copyright notice and the licence go with the bitmaps unchanged, beside them in `resources/fonts/`. The
licence's condition 2 asks that each copy contain the notice and the licence, and OFL FAQ 1.20 that
an app include them, mentioning an About box with a link as good practice. The owner chose the store
description as the place for the credit (2026-12-04, #66): its last paragraph, in
`store/lite/description.txt`, gives the copyright statement with the reserved name, says that the
bitmaps are a modified version under the same licence, and links the licence's full text. Premium's
description, `store/premium/description.txt`, written with Premium's first release (#89), ends
with the same paragraph. **The build carries the credit too** (owner, 2026-12-05, #66): the settings
menu's last row, *About*, opens a page that, under the version, the build and the edition, gives *Font* Saira
Semi Condensed, the licence's copyright line word for word, "Drawn here as Heartrate Semi Condensed, a modified version.", and *Licence* SIL Open Font
License 1.1 with `openfontlicense.org`, in every edition (`design/DESIGN.md` §15.4). **And the
licence's full text** (owner, 2026-12-06, #66): the About page's last line, *Select: full text*, opens a
page with the licence file's text, from its copyright line to its disclaimer, word for word, its hard
line breaks rejoined and its dashed rules left out (`design/DESIGN.md` §15.5). So every edition's
`.prg` contains the copyright notice and the licence, and both can be read on the watch, as condition
2 asks of each copy and FAQ 1.20 of an app. `make check-fonts` holds both to the licence file: the
About page's copyright line to its first line, and the licence page's strings
(`resources/strings/licence.xml`), in order, to its paragraphs.

`make fonts` makes the name, nothing renames the files afterwards: the scaler reads a bitmap's TTF
by the bitmap's name, and `ttf2bmp` names its files and the `face=` line after the TTF it reads, so
the run reads the unchanged TTFs through links named `HeartrateSemiCondensed-<weight>.ttf` in a
staging directory it removes after (the Makefile's `FONT_NAME`, `TYPEFACE` and `FONT_STAGE`). The
renaming changed nothing on the watch: every `.png` came out byte for byte the same as under the old
name, and every `.fnt` the same but for its `face=` and `page file=` lines. `make check-fonts` fails if
any bitmap, its `.fnt` lines, its PNG's metadata or a `fonts.xml` filename carries the reserved name,
which it reads from the licence.

## The fonts

A watch draws a bitmap font at the one size it was made at, so every screen resolution has its own
set, in `resources-<shape>-<width>x<height>/fonts/`. The settings menu is the watch's own and uses
the watch's fonts, so it has none here (#57):

- **`Time`**, Saira Semi Condensed SemiBold: the time's digits and colon.
- **`Figures`**, Saira Semi Condensed Medium, at the time's size: the heart rate, and the dashes of a
  missing one.
- **`LineLabels`**, Saira Semi Condensed Medium, at half the time's size: `AM` and `PM` (its glyphs
  `AMP`: the `B` went with the `BPM` under the heart rate, #91).
- **`Labels`**, Saira Semi Condensed Medium: the date.
- **`Axis`**, Saira Semi Condensed Medium, 21 px at 416: the plots' scale, the timeline's times at
  its ends, the distribution's band limits and zone names, and the empty-history text.
- **`BottomLine`**, Saira Semi Condensed Medium, 28 px at 416: the line under the gauge (the
  interval's names, the scale's bounds and their en dash), and the lowest, average and highest heart
  rate's values (#75; they were in `Axis` before). It replaced `GaugeEnds`, 24 px, the gauge's two
  bottom lines.
- **`AlwaysOnFigures`**, Saira Semi Condensed SemiBold, 90 px at 416: always-on's time and heart
  rate, and the dashes of a missing one (#67).
- **`AlwaysOnLabels`**, Saira Semi Condensed SemiBold, 45 px at 416: always-on's `AM` and `PM`
  (`AMP`; no `BPM` since #91).

The heart in the line is as tall as the digits, in a box of its own width: their cap height, which
`make check-fonts` measures in every bitmap of the time, the figures and always-on's figures. It also
works out the widest always-on block on every screen family and checks that it stays on the screen.

## How they are made

[`ttf2bmp`](https://github.com/wkusnierczyk/ttf2bmp) turns a typeface into `.fnt` and `.png` pairs, and
[`garmin-font-scaler`](https://github.com/wkusnierczyk/garmin-font-scaler) runs it once per resolution,
from the sizes in `resources/fonts/fonts.xml`, the glyphs in `resources/fonts/charsets.json` and the
resolutions in `resources/fonts/resolutions.json`: a target's size is the reference size times
min(W / W<sub>ref</sub>, H / H<sub>ref</sub>), rounded.

The reference resolution is 416x416, the epix Pro (Gen 2) 47 mm the face is tried on, as
`resources/fonts/resolutions.json` declares it: the sizes set there are the ones seen on that watch.
The design gives every size as a fraction of the shorter side of the screen, which is the scaler's
factor from a square reference too, so each derived size is the design's; `make check-fonts` holds
them to it.

`make fonts` regenerates all of it, under the bitmaps' own name ([above](#the-bitmaps-name);
`make install-ttf2bmp` and `make install-garmin-font-scaler` install the two tools), and `make check-fonts`, which needs neither, checks the result against the
configuration. The bitmaps and the typefaces are stored with [Git LFS](https://git-lfs.com), and their
SHA-256 recorded in [`fonts.sha256`](../fonts.sha256).

## Sizes

Every font's size on every screen family the fonts are made for, by element. The table is generated by
`garmin-font-scaler --table` into the root [`fonts.md`](../fonts.md), which also lists the sizes by
resolution, and copied here by `make fonts`; never edit it by hand.

<!-- fonts.md: start -->
|      Element      |              Font               | round<br/>416x416 | round<br/>260x260 | round<br/>280x280 | round<br/>360x360 | round<br/>390x390 | round<br/>454x454 | round<br/>466x466 | rectangle<br/>320x360 | rectangle<br/>448x486 |
| :---------------- | :------------------------------ | ----------------: | ----------------: | ----------------: | ----------------: | ----------------: | ----------------: | ----------------: | --------------------: | --------------------: |
| Time              | HeartrateSemiCondensed semibold |                52 |                32 |                35 |                45 |                49 |                57 |                58 |                    40 |                    56 |
| Figures           | HeartrateSemiCondensed medium   |                52 |                32 |                35 |                45 |                49 |                57 |                58 |                    40 |                    56 |
| Line labels       | HeartrateSemiCondensed medium   |                26 |                16 |                18 |                22 |                24 |                28 |                29 |                    20 |                    28 |
| Labels            | HeartrateSemiCondensed medium   |                22 |                14 |                15 |                19 |                21 |                24 |                25 |                    17 |                    24 |
| Axis              | HeartrateSemiCondensed medium   |                21 |                13 |                14 |                18 |                20 |                23 |                24 |                    16 |                    23 |
| Bottom line       | HeartrateSemiCondensed medium   |                28 |                18 |                19 |                24 |                26 |                31 |                31 |                    22 |                    30 |
| Always on figures | HeartrateSemiCondensed semibold |                90 |                56 |                61 |                78 |                84 |                98 |               101 |                    69 |                    97 |
| Always on labels  | HeartrateSemiCondensed semibold |                45 |                28 |                30 |                39 |                42 |                49 |                50 |                    35 |                    48 |
<!-- fonts.md: end -->

## The fit

`make check-fonts` also works out, from every resolution's bitmaps, the widest line a 12- or 24-hour
watch can draw and fails if it overruns the screen or the gauge anywhere (#43); the table is in
[`design/DESIGN.md`](../design/DESIGN.md) §6.2. It does the same for the widest lowest, average and
highest (three three-digit values): inside the gauge or on the screen, and clear of what is above and
below it (§11).

## The site's web fonts

The site's landing page, [`docs/index.html`](index.html), draws its headings in Saira Semi Condensed
too, from `docs/fonts/SairaSemiCondensed-Medium.woff2` and `SairaSemiCondensed-SemiBold.woff2`, with
the licence beside them, `docs/fonts/OFL-SairaSemiCondensed.txt`. Nothing is fetched from elsewhere.
The two files are the TTFs above compressed whole to WOFF2 with fontTools (`fontTools.ttLib.woff2`):
not subset and with no WOFF metadata, so the outlines and every table come back unchanged but for
what the WOFF2 format itself changes (the transformed `glyf` and `loca`, the `head` flag and checksum,
and the 8-byte, empty `DSIG` stub, which the conversion drops). OFL FAQ 2.2.1 lets such a file keep
the font's name. A subset would be a Modified Version (FAQ 2.6), which keeps the name only as a
Functionally Equivalent web font (FAQ 2.7, 2.8); converting the whole font avoids that question. The
page credits the typeface and links the licence in its footer.
