# Heartrate Time. Design

Status: Lite and Premium released ([`CHANGELOG.md`](../CHANGELOG.md)), written from the mock the owner approved on 2026-12-02 and its later revisions (§22); three parts provisional (§21); measured on one watch so far ([`measurements/`](measurements/), [`docs/performance.md`](../docs/performance.md)), the rest still to measure (§20)  
Version: 0.2  
Date: 2026-12-03  
Owner: Wacek  
Platform: Garmin Connect IQ watch face, Monkey C  
Reference simulator: [`heartrate-time-simulator.html`](heartrate-time-simulator.html)

The product name is **Heartrate Time**, and `HeartrateTime` the internal one. The paid edition is
**Heartrate Time Premium**.

## Contents

1. [Overview](#1-overview)
2. [Editions](#2-editions)
3. [Target devices](#3-target-devices)
4. [Screen, units and angles](#4-screen-units-and-angles)
5. [Elements and layouts](#5-elements-and-layouts)
6. [The line: time and heart rate](#6-the-line-time-and-heart-rate)
7. [Periods, buckets and scales](#7-periods-buckets-and-scales)
8. [The timeline](#8-the-timeline)
9. [The distribution](#9-the-distribution)
10. [Colours](#10-colours)
11. [Lowest, average, highest](#11-lowest-average-highest)
12. [The range arc](#12-the-range-arc)
13. [Empty, partial and gappy history](#13-empty-partial-and-gappy-history)
14. [Low power and always-on](#14-low-power-and-always-on)
15. [Settings](#15-settings)
16. [Recording, storage and retention](#16-recording-storage-and-retention)
17. [User data and *Clear history*](#17-user-data-and-clear-history)
18. [Permissions](#18-permissions)
19. [The development build](#19-the-development-build)
20. [To measure on the watch](#20-to-measure-on-the-watch)
21. [Provisional, awaiting the owner](#21-provisional-awaiting-the-owner)
22. [Calls made in this document](#22-calls-made-in-this-document)

## 1. Overview

A watch face that shows the heart rate over time and not only its current value: one line with the
time, a heart and the current heart rate; a plot of the heart rate the face has recorded; and the
period's lowest, average and highest value. The plot is either the **timeline** (heart rate as the
period went by) or the **distribution** (time spent per heart-rate band).

The face keeps its own recording, because the watch's own history is too short for a day or a week
(§16). Nothing leaves the watch (§17).

**The rules and constants in this document are authoritative.** The simulator
(`design/heartrate-time-simulator.html`: the mock the owner approved on 2026-12-02, with the changes
made since, §22) is the behavioural
reference: where this document is silent, match the simulator. Where the two disagree, this document
wins and the simulator is to be corrected; the known disagreements are in §22. The owner's decisions
and the reasoning behind them are in [`docs/considerations.md`](../docs/considerations.md); the
evidence is in four notes beside this file: [`system-heart-rate.md`](system-heart-rate.md),
[`recording.md`](recording.md), [`user-data.md`](user-data.md) and [`devices.md`](devices.md).

### 1.1 How claims are marked

Nothing here has run on a watch or in the Connect IQ simulator. A statement about the platform
carries the mark its note gave it:

| Mark | Meaning |
|---|---|
| **[doc]** | Documented by Garmin, in the SDK page the note names. |
| **[def]** | Read from the device definitions or another SDK file. They configure the simulator; they are not a promise about the firmware. |
| **[report]** | A developer-forum post. Not documentation. |
| **[assumed]** | An inference, not checked. |
| **[measure]** | Only a watch, or the Connect IQ simulator, can tell: §20. |
| **[mock]** | Measured in the browser simulator, which is not the watch. |

A **decision of the design** is numbered (R1, R2, ...) in §16 and listed in §22 with every other call
this document makes where neither the mock nor the owner's record says.

### 1.2 Goals

- The time readable at a glance, in one size in every setting, with digits that never move or resize
  as they change.
- A plot that is read in a second: few ticks, little text, real times at its ends.
- A recording that cannot count a minute twice, survives being stopped at any point, and keeps
  nothing the edition cannot show.
- An always-on scene inside the burn-in limits by construction, not by luck.

### 1.3 Not in 0.1.0

- Premium. Lite is built and released first (owner, 2026-12-02); Premium's rules are written down
  here so that Lite is built to grow into them, and are marked where they are less settled.
- Complications, weather, steps or any data beyond the time and the heart rate.
- Any network use, companion app or analytics, in any edition (§17).
- An *About* page with the version (Matrix Time Premium's).

## 2. Editions

Decided by the owner, 2026-12-02 (`docs/considerations.md`, *The editions*). Lite is free; Premium is
a separate store app.

| | Lite | Premium |
|:--|:--|:--|
| Plot | The wearer chooses: the timeline, drawn as the gauge, or the distribution, drawn in the centre. Not both at once. | Timeline or distribution, in either layout for the timeline. |
| Period | The last 24 hours. | Hour, day, last 24 hours, week. |
| Timeline theme | Bars or curve. | Bars or curve. |
| Distribution bands | 10 bpm or zones. | 10 bpm or zones. |
| Distribution range | Fixed. | Fixed or adaptive. |
| Lowest, average, highest | Always shown, uncoloured. | Shown or hidden; coloured or not. |
| Colours | Ember. | Ember, zones, Ice, Mono. |
| Date | Off. | A setting. |
| Range arc | No. | Later (#56): not drawn yet, so no setting until it is (owner, 2026-12-07, #100). |
| The gauge's interval names (#75) | Short: `1h`, `1d`, `24h`, `1w`. | A setting: short or long (`1 hour`, `1 day`, `24 hours`, `1 week`). |

Neither edition has seconds: the owner removed them, to keep the line one line at a size that reads
on the wrist (2026-12-02, #43; §6).

Lite keeps the whole settings menu, with the options it does not offer marked as Premium under their
names (`Last 24 h · Premium`) and doing nothing (§15.3).

**One function decides what is drawn.** The stored settings and the edition go through `derive`, and
everything else reads its result (the simulator's `derive()` is the reference):

```
derive(settings, premium):
  o = copy of settings
  if not premium:
    o.period = LAST_24H; o.colours = EMBER; o.showDate = false
    o.showStats = true;  o.statColours = false; o.distRange = FIXED
    o.layout = (o.plot == TIMELINE) ? GAUGE : CENTRE
    o.intervalNames = SHORT
  if o.plot == DISTRIBUTION: o.layout = CENTRE        the gauge is for the timeline only
  return o
```

The edition is one value the code asks for (`Edition.isPremium()`): a compile-time constant in the
Lite and Premium builds, a setting in the development build only (§19). The repository is laid out
for both editions from the start, as `playbook/reference/editions.md` describes: `monkey.jungle`
shared, `lite.jungle`, `premium.jungle`, two manifests with their own application ids.

## 3. Target devices

**Decided (owner, 2026-12-04, #4):** the list `design/devices.md` recommends as option B260, **69
products**: every AMOLED product downloaded (54) and the 64-colour MIP products with a screen of 260 px
or more (15). It is Climber Time's product list, id for id; the ids are in `design/devices.md` §5 and
in the three manifests, which list the same products (`make check-manifests`). From #38 to #42 the
manifests listed `epix2pro47mm` alone, for development; #42 listed the 69 again, with CI's nine
families, the full export and the launcher icons' eight sizes. `tools/check-font-config.py` holds the
manifest's families to exactly the fonts' targets, and its fit checks hold the line, the always-on
block, the gauge's bottom line, low / avg / high and the plots' labels to every family's screen.

| Class | Resolutions | Products | Notes |
|---|---|--:|---|
| Round AMOLED | 360, 390, 416, 454, 466 | 51 | Always-on scene with the burn-in limits (§14.2). |
| Rectangular AMOLED | 320 × 360, 448 × 486 | 3 | The same, laid out in the centred square (§4). |
| Round MIP, 64 colours | 260, 280 | 15 | Palette colours (§10.3); wrist down, the whole face once a minute (§14.3). |

- `minApiLevel` 5.0.0, the lowest Connect IQ version among the 69 **[def]**.
- Memory: 131,072 B for the face and 65,536 B for the background service on all 69 **[def]**.
- The lowest `watchdogCount` is 120,000, on `fr255`; 240,000 elsewhere **[def]**.
- The reference device is the owner's epix Pro (Gen 2) 47 mm, `epix2pro47mm`, 416 × 416, and it is the
  default `DEVICE`.
- Out: screens under 260 px, the 2-colour Instincts (half the memory, no colours), and everything
  below Connect IQ 5 (`design/devices.md` §9).
- A Windows-only behaviour is not a defect (family rule).

The simulator draws 416 × 416 only. **The layout has not been seen at 260 px, 454 px or 320 × 360**,
which `design/devices.md` asks for before the list is fixed: §20.

## 4. Screen, units and angles

- W and H are the screen's width and height in pixels, **s = min(W, H)**, and the centre is
  (cx, cy) = (W/2, H/2). **Every length in this document is a fraction of s**, with the figure at the
  reference resolution (s = 416) beside it; positions are measured in the square of side s centred on
  the screen, so x = cx − s/2 + fraction·s, and the same for y. On a round screen that square is the
  screen's bounding box. On a rectangular screen the margins outside the square stay black.
- Lengths are rounded to whole pixels after scaling; a stroke never goes below 1 px.
- **Text sizes are the font's em in pixels** (the browser's `font-size`, and `ttf2bmp`'s size), and
  **text positions are baselines**. Connect IQ places text by the top of the font's box: subtract the
  font's ascent.
- **Angles** are given as the simulator has them: degrees clockwise from 3 o'clock, with y pointing
  down. The gauge and the range arc start at **135°** (lower left) and sweep **270° clockwise**
  through 9, 12 and 3 o'clock to **45°** (lower right), leaving the bottom quarter open. In
  `Dc.drawArc`, whose angles run counter-clockwise from 3 o'clock, that is from 225° clockwise to
  315°.
- A point at angle a and radius r is (cx + r·cos a, cy + r·sin a).

## 5. Elements and layouts

| Element | What | Section |
|---|---|---|
| Date | Weekday, day and month, above the line. Premium, a setting. | §6.5 |
| The line | Time, heart, current heart rate; `AM`/`PM` under the time. | §6 |
| The plot | Timeline or distribution, over the selected period. | §7 to §9 |
| Lowest, average, highest | Three symbols with a value each, under the line or the plot. | §11 |
| Range arc | An optional arc in the centre layout. Premium, later (#56). | §12 |

Two layouts. The background is black in both, on every display type.

### 5.1 Plot in the centre

Premium's default; in Lite, the layout of the distribution.

| Item | Fraction of s | At 416 |
|---|---|---|
| Date baseline | y 0.180 | 75 |
| Line baseline | y 0.291 | 121 |
| `AM`/`PM` baseline (the labels' row) | line + 0.058 | 145 |
| Plot rectangle, left edge | x 0.149 | 62 |
| Plot rectangle, top | y 0.401 | 167 |
| Plot rectangle, width | 0.712 | 296 |
| Plot rectangle, height, without the low/avg/high line | 0.2813 | 117 |
| Plot rectangle, height, with it | 0.2332 | 97 |
| Low/avg/high baseline | y 0.822 | 342 |

The vertical arrangement is the mock of the settled line's (owner, 2026-12-03, #43): the digits' top
at 85, so the line's baseline at 85 plus their cap height; the date 10 px above the digits' top; the
plot from 22 px under the labels' baseline to where it ended before (280 with low/avg/high, 300
without), so it lost 27 px of height to the larger line; and 16 px more to its labels at 21 px
(#52), which stand lower under it (§8.1), so that it ends at 264 and 284.

The plot's height follows the *derived* `showStats` only, never the data: an empty history does not
change it. Always-on draws neither the plot nor the line (§14.2).

### 5.2 Plot as a gauge

The timeline round the inside of the bezel, the rest in the centre. In Lite, the layout of the
timeline; in Premium, a setting, for the timeline only.

| Item | Fraction of s | At 416 |
|---|---|---|
| Gauge base radius `GR` (the outside, where a bar starts) | 0.481 | 200 |
| Gauge depth `GD` (how far the highest value reaches inwards) | 0.106 | 44 |
| Date baseline | y 0.399 | 166 |
| Line baseline | y 0.514 | 214 |
| `AM`/`PM` baseline (the labels' row) | line + 0.058 | 238 |
| Low/avg/high baseline (owner, 2026-12-04, #75: 6 px above the 278 of #48; higher where a screen needs it, below) | y 0.6538 | 272 |
| "recording starts now" baseline, when the history is empty | y 0.769 | 320 |
| The bottom line, `{interval} ♥ {lo}–{hi}`, baseline (owner, 2026-12-04, #75) | y 0.8894 | 370 |
| Its size, and low/avg/high's (Saira Semi Condensed, weight 500) | 0.06731 | 28 |

The line's block, from the digits' top to the labels' baseline (178 to 238), is centred on cy, as the
mock of the settled line has it (#43); the date stands 12 px above the digits' top, low/avg/high 34
px under the labels' baseline, and the empty-history text 82 px under it (320). Low/avg/high was 40
px under the labels' baseline (278) until #75: at 28 px its widest group, three three-digit values,
reached past the gauge's inside there, so the owner raised it 6 px (mock round 5, 2026-12-04). On a
screen where the widest group would still reach past it, it stands higher still: at the lowest
baseline where the group's box is inside `GR − GD` (`Stats.gaugeBase`; 177 in place of 183 at
280, and 295 in place of 297 at 454), worked out from the widest group, never the values shown, so
that the row never moves as they change. The bottom line stands
where the upper of the two lines it replaced stood (369 at 24 px; #75): the lower one, at 398, had
too little room on a round screen for the one line.

The gauge covers 270° and is open at the bottom, so its start (lower left, oldest) and end (lower
right, newest) are plain. Higher heart rates reach further towards the centre. Details in §8.2.

## 6. The line: time and heart rate

The line is the time, the heart and the current heart rate: `time  ♥ heart rate`. Under it, at half
size, `AM` or `PM` stands under the time on a 12-hour watch; above it, the date. Nothing stands under
the heart rate.

**No `BPM`** (owner, 2026-12-06, #91): "it's obvious, and the text only adds visual noise." The
`BPM` that stood under the heart rate, right-aligned to it, went in every layout, edition and
setting, and with it the `B` of the line labels' font (§6.7). The labels' row takes no width of the
line and keeps its baseline, so nothing else moved: the time, the heart, the heart rate, `AM`/`PM`,
the date, the plot and low/avg/high stand where they stood. Always-on's `BPM` went too (§14.2).

**Settled by the owner on 2026-12-03 (#43)**, from the mock of the line (`linestyle` "Under the line",
`bpmalign` "Right-aligned", typeface Saira Semi Condensed, time size 52) after two trials on the
wrist: **Saira Semi Condensed, the time at 52 px at 416; `AM`/`PM` under the time, right-aligned to
the minutes' right edge; `BPM` under the heart rate, right-aligned to its right edge (gone since #91,
above); the date above the time, right-aligned to the minutes' right edge.** The labels moved under the line to make room
for the larger time: no overrun of the screen or the gauge is acceptable (owner, 2026-12-03), and the
widest line now fits both on every screen family (§6.2).

**No seconds** (owner, 2026-12-02, #43): the owner removed them, in every edition, to keep the line
one line at a size that reads on the wrist. With them went the *Seconds* setting, their drawing and
the room kept for them on MIP.

### 6.1 Sizes and colours

| Part | Size, fraction of s (at 416) | Typeface, weight | Colour |
|---|---|---|---|
| Time, `H:MM` or `HH:MM` | 0.125 (52) | Saira Semi Condensed 600 | white `#FFFFFF` |
| Heart | as tall as the digits' cap height, 0.688 of the time's em (36 px): half-width unit hs = cap height / 1.5328 (23.5) | | the colour of the current heart rate (§10), `#555555` when there is none |
| Heart rate | 0.125 (52) | Saira Semi Condensed 500 | white; `--` in `#777777` when there is none |
| `AM`, `PM`, under the time | 0.0625 (26), half the time's | Saira Semi Condensed 500 | dim |
| Date, above the time (Premium) | 0.053 (22) | Saira Semi Condensed 500 | dim |

The time, the heart and the heart rate stand on one baseline; `AM`/`PM` on a second, 0.058
of s (24 px at 416) under it, which is the mock's half size × 0.75 + 4. **The time is this size in
every setting and both layouts.**

The fonts are made at these sizes by `garmin-font-scaler`, which rounds half to even: where a size
falls on a half pixel (the time at 260 px, 32.5; the labels at 360 px, 22.5) the font is the even
neighbour, a pixel under what `Geometry.len` would give, so the face reads the line's em back from
its time font's ascent (`Layout.em`: ttf2bmp makes the ascent the em × 1.135, Saira's ascender,
rounded up) and derives the gaps and the heart from it, never from the fraction.

### 6.2 The line and its width

With em the time's size, the parts and the gaps between them, left to right:

| Part | Width |
|---|---|
| Time | its digit cells plus the colon |
| Gap | 0.273 of the em (14 px at 52) |
| Heart | 1.64 hs, the heart's own width (39 px at 416, in whole pixels), centred in it; then 0.091 of the em (5 px) |
| Heart rate | its digits as drawn, a cell each (two or three; `--` is two dashes, each its own width) |

**The line is centred on cx on what is drawn** (owner, 2026-12-03, #43): the time with as many hour
digits as it has, the heart and the heart rate's digits as drawn. The labels under it take no width
of the line. **Its width depends on how many digits the hour and the heart rate have, never on which
digits are shown** (owner, mock 4): digits never move as they tick.

- **`AM` or `PM`** (12-hour watch only) ends at the minutes' right edge, on the labels' baseline.
- Nothing stands under the heart rate (#91, above).
- **The date** (Premium) ends at the minutes' right edge too, on its own baseline (§5); it follows the
  line when the line moves.
- The whole line moves by half a cell when the heart rate passes between 99 and 100, or the hour
  between 9 and 10 (12 and 1) on a 12-hour watch, and when the reading becomes `--` or comes back;
  the labels and the date move with it. Nothing else moves it.
- The heart stands on the baseline: its tip is on it and the top of its lobes at the digits' cap
  height, so its centre is 0.8 hs above the baseline (18.8 px at 416). The owner asked on the wrist
  for the heart to be the size of the text (#43).
- Always-on draws a block of its own, the time over the heart rate, larger (§14.2, #67).
- **The face draws a list of operations** (`LineLayout.awake`, `date`: what, at which x
  and baseline, with which justification). `Face.drawOps` takes one step for each (`Face.place`: the
  font, the x, the top of the box, the justification, the cells) and draws through two calls only,
  `drawTextAt` and `fillPolygonAt`. A unit test (`LineDrawnTest`) runs `drawOps` itself on a face
  whose two calls are recorded, and measures every recorded text in the font it was drawn in, so a
  change of justification, font or x anywhere in the drawing fails it.

**The fit.** No overrun is acceptable (owner, 2026-12-03). The line's box runs from its leftmost to its
rightmost part, and from the digits' top to 0.010 of s (4 px) under the labels' baseline; its
farthest corner must stay inside the room: in the centre layout the round screen less 0.024 of s (10
px), in the gauge layout the inside of the gauge (`GR − GD`); on a rectangular screen the centre
layout has the screen's width less the margin. The widest line is a two-digit hour and a three-digit
heart rate; `AM`/`PM` stands under the time, so 12 and 24 hours are equally wide. A 24-hour line,
with nothing under it since #91, is held to the 12-hour line's box, down to the labels' row: never
less than it draws. From the bitmaps of
every family the production fonts target (`tools/check-font-config.py`, which fails on any overrun;
the unit test `DevLineTest` measures 416 on the simulator and agrees), the widest line and what it
has to spare, in pixels:

| Family | Time em | Widest line | Centre layout | Gauge |
|---|--:|--:|--:|--:|
| round 260 × 260 | 32 | 177 | 6 | 5 |
| round 280 × 280 | 35 | 195 | 4 | 4 |
| round 360 × 360 | 45 | 250 | 7 | 6 |
| round 390 × 390 | 49 | 269 | 8 | 8 |
| round 416 × 416 | 52 | 288 | 8 | 8 |
| round 454 × 454 | 57 | 316 | 8 | 7 |
| round 466 × 466 | 58 | 324 | 9 | 8 |
| rectangle 320 × 360 | 40 | 223 | 40 | 5 |
| rectangle 448 × 486 | 56 | 310 | 58 | 8 |

The development build's *Line sample*, which drew that line on the face so that the owner could judge
the fit on the wrist, is gone (owner, 2026-12-04, #15: the memory it took), and so is its face label's
` · wide` (#78): on the watch the line fits both layouts with 8 px to spare; the unit tests
(`DevLineTest`) and `make check-fonts` check the fit.

### 6.3 Fixed cells

Every digit is drawn in its own cell, whose width is the widest of the ten digits in that font
(`dw` in the simulator), centred in it. The colon and the letters take their own width. Draw each
character separately; never draw the time as one string. Digits then keep their place as they
change, with any typeface.

### 6.4 Time format

- **12 or 24 hours follows the watch** (`System.getDeviceSettings().is24Hour`): it is not a setting
  of the face. The simulator's *Watch's time format* switch stands in for the watch's setting.
- 24-hour: two hour digits, with a leading zero (`09:05`). 12-hour: 1 to 12 without a leading zero
  (`9:05`), `AM` or `PM` under the time, ending at the minutes' right edge (§6.2).
- The hour and minute come from the clock; nothing is derived from counting updates
  (`playbook/reference/defects.md`).

### 6.5 Date

Premium, a setting, default on. `WED 2 DEC`: the weekday's three letters, the day without a leading
zero, the month's three letters, upper case, in English. Saira Semi Condensed, size 0.053 (22), weight
500, dim, on the baseline of §5, **right-aligned to the minutes' right edge** (owner, 2026-12-03,
#43).

### 6.6 The current heart rate

- `Activity.getActivityInfo().currentHeartRate`, guarded by `has` and a `null` check; no permission
  **[doc]**. Whether a watch face may call it is contradicted between two SDK tables and taken as
  yes **[assumed]**, **[measure]** (§20, check A).
- When it is `null` (off the wrist, or not available): the newest sample of the **system's**
  history, read with `:period => 1` at most once a minute, if it is valid and no more than 3
  minutes old; otherwise `--`. It is read, not stored, and not taken from the face's recording,
  whose newest minute is up to 5 minutes old between runs.
- Read at every `onUpdate()`, in high power and in always-on (once a minute there, §14.2), never
  stored from here: the recording comes from the system's history (§16).
- The heart is drawn from two cubic curves; with the centre (x, y) and hs as above, the simulator's
  path is the reference (its height is 1.5328 hs, from 0.8 hs under the centre to 0.7328 hs above it,
  at t = 3/4 of each curve): from (x, y + 0.8 hs), a curve through control points (x − 1.5 hs,
  y − 0.2 hs) and (x − 0.6 hs, y − 1.25 hs) to (x, y − 0.45 hs), and its mirror image back. On the
  watch it is a polygon, each curve walked in sixteen straight pieces (`source/utils/Heart.mc`); it
  never beats or animates.

### 6.7 Fonts

Every text is **Saira Semi Condensed** (owner, 2026-12-03, #43; for the labels, on the wrist after
the trial of #52, 2026-12-03): the time weight 600 and the heart rate 500; every label, everything
that is not their digits, weight 500: `AM`/`PM`, the date, the gauge's bottom line, the
axis's labels and values, the end labels, the band limits and zone names, the empty-history text and
low/avg/high's values. It is under the SIL Open Font License, with
the licence beside the TTFs in `resources/fonts/`. The bitmaps made from them are a Modified Version
under it and so do not carry its reserved name, "Saira": they are `HeartrateSemiCondensed-*` (#50,
`docs/fonts.md`). On the watch: bitmap fonts made with `ttf2bmp` and `garmin-font-scaler`
from the 416 px reference, as in the sibling faces (`playbook/reference/fonts.md`).

| Font | Typeface | Size at 416 | Glyphs |
|---|---|--:|---|
| Time, weight 600 | Saira Semi Condensed | 52 | `0123456789:` |
| Figures, weight 500 | Saira Semi Condensed | 52 | `0123456789-` |
| LineLabels, weight 500 | Saira Semi Condensed | 26 | `AMP`: `AM`, `PM` (no `B` since `BPM` went, #91) |
| Labels, weight 500 | Saira Semi Condensed | 22 | `ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 ` (the date; the heart is a polygon, §6.6) |
| Axis, weight 500 | Saira Semi Condensed | 21 | `ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 :.<` and `hm`, and the lower-case letters of the two empty-history texts, `recording starts now` and `recording is off`: `acdefginorstw` |
| (Axis small) | — | — | Not needed: the range arc's ends are the bottom line's (§12, #75), and the 13 px of the gauge's ruler went with the ruler (#16). |
| BottomLine, weight 500 | Saira Semi Condensed | 28 | the gauge's bottom line (§8.2, #75): the interval's short and long names, the bounds and their en dash, `0123456789 –adehkorsuwy`; and low/avg/high's values (§11), digits only |
| AlwaysOnFigures, weight 600 | Saira Semi Condensed | 90 | always-on's time and heart rate (§14.2, #67): `0123456789:-` |
| AlwaysOnLabels, weight 600 | Saira Semi Condensed | 45 | always-on's `AM` and `PM`: `AMP` (no `B` since `BPM` went, #91) |

- The scaler names a bitmap by face and size alone, so two font ids of one weight and size with
  different glyph sets overwrite each other without a word: one id per weight and size, with the
  union of the glyphs.
- **As built** (#16, #52): the axis font is `Axis`, Saira Semi Condensed Medium 21 at 416, 1.5
  times the former 14 (the owner's choice on the wrist, 2026-12-03), whose size on each screen is
  `Layout.AXIS_SIZE`, 0.05048 of s (21/416 to five places, so that it rounds as
  `garmin-font-scaler` rounds). The gauge's bottom line and low/avg/high's values are
  `BottomLine`, Saira Semi Condensed Medium 28 (`Layout.BOTTOM_SIZE` and `VALUE_SIZE`, 0.06731 of
  s; the owner's pick in the mock of #75, 2026-12-04), one font object for both; it replaced the
  two bottom lines' `GaugeEnds` (24), and low/avg/high left `Axis` for it. The range arc's ends are
  drawn in it too, as a bottom line of their own (§12), so the 12 px font they would have had is not
  needed.
- The simulator draws the empty-history text at the axis's size, 21 px, as the face does.
- Always-on draws in two fonts of its own (#67, the owner's pick): `AlwaysOnFigures`, SemiBold 90
  (`0123456789:-`), and `AlwaysOnLabels`, SemiBold 45 (`AMP`), filled in grey: there is no outline
  font (§14.2).
- The trial of #43 (Saira Semi Condensed at 48 and 50 px, Barlow Semi Condensed at 52, in the
  development build only) is over; its fonts are gone, and Barlow Condensed with them (#52). So is
  #52's trial of the plots' small texts (*Legend size* 1x to 2x, *Bottom lines size* 16 to 26 px,
  *Label typeface* Barlow or Saira Semi Condensed, in the development build), from which the owner
  chose Saira, 1.5x and 24 px on the wrist; Barlow Semi Condensed went with it.
- A loaded bitmap font costs about 320 B of the face's memory whatever its size (measured for Matrix
  Time, `playbook/reference/settings.md`).
- The on-watch menu is the watch's own (§15.3, #57), drawn in the watch's fonts: the face has no
  font for it. (#18's four menu fonts went with its drawn menu.)

## 7. Periods, buckets and scales

### 7.1 Periods

| Period | Edition | Window | Buckets | Bucket |
|---|---|---|--:|---|
| Hour | Premium | the last 60 minutes, ending with the current minute | 60 | 1 min |
| Day | Premium | since the last local midnight | 96 (other counts when the clocks change, §7.4) | 15 min |
| Last 24 hours | Lite, Premium | the 96 quarter hours ending with the current, still open one | 96 | 15 min |
| Week | Premium | the 168 hours ending with the current, still open one | 168 | 1 h |

With `now` the current time in whole minutes:

```
hour:  start = now − 59
day:   start = the last local midnight
24 h:  start = (floor(now / 15) − 95) · 15
week:  start = (floor(now / 60) − 167) · 60
```

Buckets are aligned to UTC quarter hours and hours. Every time zone's offset is a multiple of 15
minutes, so local midnight falls on a quarter-hour boundary; in a zone offset by 30 or 45 minutes
the week's hourly buckets do not start on the local hour, which a week plot does not show.

### 7.2 What a bucket is

The recording holds **one value a minute** (§16). A bucket is worked out from the minutes it covers
when the plot's data is built, never stored:

- **n**: the minutes of the bucket that have a value.
- **mean**: their sum over n, rounded to a whole number. This is what the timeline draws.
- A bucket with n = 0 is **empty**: a gap (§13).

The bucket lengths above are the mock's (15 minutes and an hour), not the 5 and 30 minutes of
`design/recording.md`. They are drawing constants: because the recording is by the minute, changing
them changes no stored byte (R3, §16.2).

### 7.3 The vertical scale of the timeline

From the lowest and the highest **minute** value in the window (not the bucket means):

```
lo = floor(lowest / 10) · 10
hi = ceil(highest / 10) · 10
if hi − lo < 40: hi = lo + 40
empty history: lo = 40, hi = 120
```

### 7.4 The day when the clocks change

The period since local midnight is 25 hours on the day the clocks go back and 23 on the day they go
forward (24 and a half or 23 and a half where the shift is 30 minutes). The day window is always
"since the last local midnight", and its bucket count is the length of that local day in quarter
hours: 100 on the long day and 92 on the short one (98 and 94 for a 30-minute shift), laid out over
the same width or sweep by elapsed time. The axis keeps `00:00` (or
`12:00 AM`) and `24:00` (or `12:00 AM`) at its ends on both days, and the disks between stand at
local 06:00, 12:00 and 18:00, wherever those fall along the axis (on the long day, 06:00 is 7/25 of
the way). On every other day that is the quarter points. Only Premium has the day period; its
recording spans a week, so the 25 hours are always there. Lite's only period is the last 24 hours,
which is 96 buckets every day of the year.

## 8. The timeline

Heart rate as the period went by, one bar or one curve point per bucket, at the bucket's mean,
coloured by the mean (§10).

### 8.1 In the centre

In the plot rectangle (x, y, w, h) of §5.1, with n buckets, bw = w / n, and
Y(v) = y + h − (v − lo) / (hi − lo) · h.

| Part | Rule |
|---|---|
| Baseline | 1 px line under the plot, at y + h, full width, `#3A3F3C`. |
| **Bars** (default) | Bucket k: from x + k·bw, as wide as bw − 1 when bw ≥ 3 px (one black pixel between bars) and bw otherwise (touching), from Y(mean) down to the baseline. Edges are x + round(k·w / n), so the n bars share w exactly. A bar at the scale's floor keeps 1 px (§22). |
| **Curve** | A line 3 px (0.0072) wide with round ends through the bucket centres (x + (k + 0.5)·bw, Y(mean)) of consecutive non-empty buckets; under each segment the area down to the baseline is filled with the segment's colour at 26 % (§10.4). The first bucket of every run of non-empty buckets is a 3 × 3 px square at its point: under the line's end where the run goes on, and all there is of a bucket with no neighbour, at a window's edge too. |
| Segment colour | A curve segment and its fill take the colour of the bucket it ends in. |
| Vertical ticks | Five 1 px marks, 4 px long, ending 1 px left of the plot, at 0, ¼, ½, ¾ and the full height. |
| Vertical labels | `hi` at the top and `lo` at the bottom, axis font (21), dim, right-aligned 9 px (0.022) left of the plot, baselines 8 px (0.0192) below the tick (#52: 5 + 7 / 2.8, the mock's `L(14) / 2.8`). Nothing between. |
| Horizontal marks | Disks of radius 2 px, `#5F6763`, 14 px (0.034) under the baseline: at ¼, ½ and ¾ of the width; for the week, at each local midnight inside the window; for the day, §7.4. None at the ends. |
| Horizontal labels | The actual time at each end, axis font, dim, baseline 33 px (0.0793) under the plot's baseline, so that a capital's top (0.7 of 21) stands 2 px under the marks (#52; the mock's `5 + L(14)`, 26, ran them into the quarter marks): the start left-aligned to the plot's left edge, the end right-aligned to its right edge. |
| "Now" mark, day period only (owner, 2026-12-04, #75) | A red disk (`#FF3B30`, on MIP `#FF0000`), radius 3.5 px (0.008413), anti-aliased, over the middle of the current bucket, its centre 9 px (0.021635) above the bucket's bar top or curve point, Y(mean); when the bucket has no data yet, 9 px above the baseline. It replaced a white 1 px tick at the bucket's right edge. |

End labels, with `clock` the time as in §6.4 plus ` AM` or ` PM` in 12-hour time. The last 24 hours'
are the time alone, in 12- and 24-hour time (owner, 2026-12-03, #52): with the weekday the gauge's
first bottom line of #16 was wider than the screen, `TUE 10:45 AM` in 12-hour time, and at 24 px
`MON 08:00` in 24-hour time.

| Period | Start | End |
|---|---|---|
| Hour | `clock(start)` | `clock(now)` |
| Day | `00:00`, or `12:00 AM` | `24:00`, or `12:00 AM` |
| Last 24 hours | `clock(start)`: `11:00 AM`, `11:00` | the time the open bucket will close: `11:00 AM`, `11:00` |
| Week | the start's day and month: `25 NOV` | today's: `2 DEC` |

### 8.2 As the gauge

The same n buckets round the bezel: bucket k covers the angles from 135° + k·da to 135° + (k + 1)·da,
da = 270° / n (2.8125° for 96 buckets, 4.5° for 60, 1.607° for 168).

| Part | Rule |
|---|---|
| Base arc | 1 px arc of radius `GR` over the whole sweep, `#3A3F3C`. |
| Radius of a value | R(v) = GR − 3 px − (v − lo) / (hi − lo) · (GD − 3 px): the lowest value still reaches 3 px (0.0072) in, the highest `GD`. |
| **Bars** | Bucket k: the ring segment between `GR` and R(mean) over its angles, narrowed by 0.17° (0.003 rad) at each side when n ≤ 96, so that neighbours do not touch. |
| **Curve** | A line 3 px wide with round ends between the points (135° + (k + 0.5)·da, R(mean)) of consecutive non-empty buckets; the area between each segment and the base arc filled at 26 %. The first bucket of every run is a 3 × 3 px square at its point, as in the centre. |
| Marks along the sweep | Disks of radius 2 px, `#5F6763`, at radius GR + 5 px, at the positions of §8.1's horizontal marks. |
| **The bottom line** (owner, 2026-12-04, #75) | In the opening, one line centred on cx, on the baseline of §5.2, in Saira Semi Condensed Medium, 28 px (`BottomLine`): the **interval** the period covers, white; a **heart** in the dim grey (`#8F9A94`); the scale's **bounds**, `{lo}–{hi}`, an en dash and no spaces (`40–160`), white. The interval's names are a Premium setting (§15.1, *Interval names*): short, `1h`, `1d`, `24h`, `1w` (the default, and Lite's), the number and the unit 0.08 em apart (2 px at 28), drawn as two texts, since the font's space is a quarter of an em and it has no thinner one; or long, `1 hour`, `1 day`, `24 hours`, `1 week`, one text. **The long names only from 280 px** (owner, 2026-12-04, #42): on a screen smaller than that (`BottomLine.LONG_MIN`, by `Layout.Frame`'s s; the 260 px products) the short names are drawn whatever the setting says (`BottomLine.drawsLong`). Between the interval and the heart's box 0.55 em (15 px), the box 1.64 hs wide (16 px) with hs half of 0.70 em (9.8 px), the heart centred in it at 0.35 em above the baseline (§6.6's outline), and 0.22 em (6 px) to the bounds. It replaces the two lines of #16 (`{start} to {end}` over `{lo} to {hi}`, each ` to ` centred on cx), which had replaced the end labels and the ruler. |
| "Now" mark, day period only (owner, 2026-12-04, #75) | The red disk of §8.1, at the current bucket's middle angle, its centre 9 px towards the centre from the bucket's bar end or curve point, R(mean); when the bucket has no data yet, 9 px inside the base arc. It replaced a white 1 px line along the radius at the bucket's end. |

There are no vertical ticks in the gauge: the bottom line's bounds replace them.

The widest bottom line is a long name with three-digit bounds: at 416, `24 hours ♥ 200–260`, 254 px
(`1 week ♥ 200–260` 228 px; the widest short one, `24h`, 196 px), whose ink keeps 4 px to the round
screen's edge and 11 px to the gauge's ends; `tools/check-font-config.py` works out every period's
short and long name with every scale's bounds a heart rate can give (lo 0 to 220, hi up to 260) on
every family, measures the ink and the line's box (its ends, from the digits' cap height to the
baseline) against the screen's edge and its box against the gauge's ends, and prints the room.
`BottomLineTest` measures the box on the simulator's screen with the face's own drawing. At 260 the
long names left the ink 0 px and the box 1.4 px past the edge (`24 hours ♥ 200–240`, CI on `fenix7`,
#42), so 260 draws the short names only: its widest line is `24h ♥ 200–240`, 129 px, its ink 11 px
and its box 9.9 px from the edge, 17.7 px clear of the gauge's ends. The least room is now at 280,
`24 hours ♥ 200–240`: 2 px by the ink, 0.5 px by the box.

## 9. The distribution

Time spent per heart-rate band over the selected period. **Always bars, always in the centre**
(§5.1), whatever the timeline's theme and layout.

### 9.1 Bands

Setting *Distribution bands*:

- **10 bpm** (default). Bands [v, v + 10) from `from` to `to`:
  - *Fixed range* (default; the only one in Lite): `from` = 40, `to` = the wearer's maximum heart
    rate rounded up to the next multiple of 10 (190 and 15 bands for a maximum of 185).
  - *Adaptive range* (Premium): `from` and `to` are `lo` and `hi` of §7.3.
  - A value below `from` counts in the first band, a value at or above `to` in the last.
- **Zones**. Six bands of equal width on the plot: below zone 1, then zones 1 to 5, labelled `<Z1`,
  `Z1`, `Z2`, `Z3`, `Z4`, `Z5`. The range setting does not apply.

### 9.2 The wearer's maximum and zones

From `UserProfile.getHeartRateZones(UserProfile.HR_ZONE_SPORT_GENERIC)`, which returns six
thresholds: the minimum of zone 1, then the maximum of each of zones 1 to 5 **[doc:
`Toybox/UserProfile.html`]**. With z that array:

- the maximum heart rate is z[5];
- a value v is below zone 1 if v < z[0], in zone 1 if v ≤ z[1], in zone k if z[k − 1] < v ≤ z[k],
  and in zone 5 if v > z[4], however high.

Read at start, whenever the settings change and once an hour (the wearer may change the profile
while the face runs), never stored (§17). If the call gives no usable
array, the maximum is 190 and the zones start at 50, 60, 70, 80 and 90 % of it, as Garmin's default
does and as the simulator does for its 185.

### 9.3 Drawing

With nb bands, bw = w / nb and c[k] the minutes in band k, cmax the largest:

| Part | Rule |
|---|---|
| Baseline | As the timeline's. |
| Bars | Band k: from x + k·bw + 1 px, bw − 2 px wide, height c[k] / cmax · h. A band with no minutes draws nothing. Colour: that of the band's middle value, (from + to) / 2 (§10); for a zone band, the middle of its two limits, with 40 as the lower limit of `<Z1` and the maximum as the upper limit of `Z5` (§22: the simulator has 70 for `<Z1` where this rule gives 66.5; the colour differs by a shade). |
| Vertical ticks | As the timeline's five. Labels: the duration of cmax at the top, `0` at the bottom. |
| Duration | Under an hour: whole minutes and `m` (`45m`). From an hour: hours and `h`, one decimal under ten hours (`2.5h`), none from ten (`11h`). |
| Labels, 10 bpm | The band limits under the band boundaries, axis font, dim, baseline 33 px under the plot's baseline (§8.1). With step the fewest bands whose width holds 1.5 times the last limit's width and 6 px (0.0144), at least 1 (#52): the last boundary is always labelled; boundary k before it is labelled when k is a multiple of step and at least step boundaries from the last, so that no label runs into the last one. The first is left-aligned to the plot's edge, the last right-aligned, the others centred. For 40 to 190 at 416, `190` 34 px wide and 15 bands of 19.7 px: a step of 3, so 40, 70, 100, 130, 160 and 190. |
| Labels, zones | The six names centred under their bars. |

A minute counts as one minute of time: the distribution's durations assume the system records one
sample a minute **[def]**, **[measure]** (§20; R9 says what changes if not).

**As built** (#17; `source/utils/Distribution.mc`, `source/DistributionDraw.mc`):

- The bands are summed from the plot data's counts of minutes per heart rate (§16.7), so neither
  scheme nor range reads anything from the store, and both are drawn from the same plot data as the
  timeline, through the same buffer (§16.8). The maximum and the zones are the timeline's
  (`Colours.zones`, read by `ZoneSource` at start, after a change of the settings and once an hour,
  Garmin's default for 190 when unusable).
- The band boundaries are those of the timeline's buckets, x + round(k·w / nb) (`Timeline.edge`), so
  that the bands share w exactly; a bar stands from 1 px (0.0024) in from its left boundary to 1 px in
  from its right one, and is c[k] / cmax of h high, rounded half up. **A band with minutes keeps
  1 px** (§22, 32h); one without draws nothing. A zone band's middle is rounded half up (67.5 is 68).
  With a first zone threshold of 40 or less, which no real profile has but `Colours.usable` admits,
  the middle of `<Z1` falls in zone 1, and under the Zones colour set that bar takes zone 1's grey,
  not the darker grey below it: left so, as a note (review of #51).
- A fixed range whose maximum is 40 or less has one band, 40 to 50.
- Labelled boundaries are step bands apart, step = max(1, ⌈nb·(1.5·last + round(0.0144·s)) / w⌉),
  last the last limit's width in the axis font, not always the widest label (at 21 px `100` is 34 px
  as `190` is, `200` 38): the rule below drops a label that would still meet the last one, and
  `make check-fonts` measures every range (`Distribution.step`, #52: the mock's `distRect`;
  the former rule, every boundary while bands were 30 px wide, put larger labels into each other);
  **a centred
  label that would still come within a pixel of the last one, measured in the axis font, is dropped**
  too (`Distribution.clearOf`; §22, 32i). The count of boundaries alone does not keep two three-digit
  limits apart when the bands are narrow and their number even: the adaptive range 30 to 250 (22 bands
  of 13.5 px at 416) put `230` into `250`.
- The duration is rounded half up to tenths of an hour, so 597 minutes reads `10h`, where the
  simulator's `toFixed` gave `10.0h` (§22, 32j; the simulator now does the same).
- Every rectangle and text goes through the face (`Face.colourAt`, `fillRectangleAt`, `drawTextAt`),
  which the unit tests record (`DistributionDrawnTest`).
- `tools/check-font-config.py` holds the labels of every range that can be drawn (fixed, 40 to each
  maximum from 50 to 260; adaptive, each lo to hi at least 40 apart from 0 to 260; the zones), with
  and without low/avg/high, to being a pixel apart and on the screen, in every family's bitmap. The
  narrowest gap is 1 px (at 260, 280 for the adaptive range; for Lite's fixed range, a maximum of 220
  to 240 brings two limits within 1 px at 260, 360 and 390, and 4 px at 416); the nearest a label
  comes to the round screen's edge is 1 px at 260, 3 px at 416.

## 10. Colours

A heart rate has a colour; bars, curve segments, the heart and the range arc use it. Four sets; Lite
has Ember only.

### 10.1 The sets

Ember, Ice and Mono are ramps: with t = (v − 45) / 130 clamped to 0 … 1, the colour is interpolated
linearly, channel by channel, between equally spaced stops. So 45 bpm and below take the first stop,
175 bpm and above the last.

| Set | Stops, from 45 to 175 bpm | At bpm |
|---|---|---|
| **Ember** (default) | `#6B5A1E`, `#C9A227`, `#FF9F1C`, `#FF5A1F`, `#FF2D2D` | 45, 77.5, 110, 142.5, 175 |
| **Ice** | `#12305C`, `#1565C0`, `#29B6F6`, `#80DEEA`, `#E8FBFF` | the same |
| **Mono** | `#4A4A4A`, `#9A9A9A`, `#FFFFFF` | 45, 110, 175 |

Ember runs from dim amber for a low heart rate, through orange, to bright red for a high one (owner,
mock 4: red for low read as backwards).

**Zones** is not a ramp: the colour of the wearer's zone (§9.2), as Garmin colours them.

| Below zone 1 | Zone 1 | Zone 2 | Zone 3 | Zone 4 | Zone 5 |
|---|---|---|---|---|---|
| `#6E6E6E` | `#B4B4B4` | `#2F8FFF` | `#4CD964` | `#FF9500` | `#FF3B30` |

Grey up to the top of zone 1 is intended (owner, mock 4).

### 10.2 Fixed colours

| Use | Colour |
|---|---|
| Background | `#000000` |
| Time, heart rate | `#FFFFFF` |
| Dim text (labels, date, axis), the bottom line's heart | `#8F9A94` |
| The bottom line's interval and bounds | `#FFFFFF` |
| The day's "now" mark (#75) | `#FF3B30` |
| Ticks, disks | `#5F6763` |
| Baseline, base arc | `#3A3F3C` |
| Low/avg/high values | `#DFE5E1` |
| Low/avg/high, unlit bars | `#4A4F4C` |
| Low/avg/high, lit bar, coloured: highest, average, lowest | `#FF3B30`, `#FFD60A`, `#4CD964` |
| No heart rate: digits, heart | `#777777`, `#555555` |
| Always-on: everything it draws (owner's pick, 2026-12-04, #67) | `#A8A8A8` |

### 10.3 On a 64-colour MIP screen

Every 8-bit MIP product shows 64 colours: each channel is `00`, `55`, `AA` or `FF`, with no alpha
blending **[def]**. A colour outside that palette is rounded by the device, and not as one would
choose (Climber Time's slate came out navy). **On MIP the face asks only for palette colours**,
chosen here, and a ramp becomes steps. MIP is told from AMOLED by `!(System has :getDisplayMode)`
**[def]**.

| Set | On MIP |
|---|---|
| Ember | Four steps: under 70 bpm `#AA5500`, 70 to 109 `#FFAA00`, 110 to 149 `#FF5500`, 150 and above `#FF0000`. |
| Zones | `#555555`, `#AAAAAA`, `#00AAFF`, `#00AA00`, `#FFAA00`, `#FF0000`. |
| Ice | Five steps with limits at 61, 94, 126 and 159 bpm: `#0055AA`, `#00AAFF`, `#55FFFF`, `#AAFFFF`, `#FFFFFF`. |
| Mono | Three steps with limits at 78 and 143 bpm: `#555555`, `#AAAAAA`, `#FFFFFF`. |
| Dim text | `#AAAAAA` |
| Ticks, disks, baseline, base arc, unlit bars | `#555555` |
| Low/avg/high values | `#FFFFFF` |
| Lit bar, coloured | `#FF0000`, `#FFFF00`, `#00AA00` |
| The day's "now" mark | `#FF0000` |
| No heart rate | `#AAAAAA` digits, `#555555` heart |

- Ember's low end is `#AA5500` and not the nearer `#555500`: a dark low end is expected to be lost
  on a reflective screen in daylight **[assumed]**, **[measure]** by eye (§20).
- The curve has no fill under it on MIP (no blending, and a darkened palette colour is a different
  hue). The range arc outside the period's span is a 0.012 s arc in `#555555`.
- Only Ember ships in Lite, so only its four steps and the fixed colours are needed for 0.1.0.

### 10.4 Translucent fills are solid colours

Everything the simulator draws with an alpha value is drawn over black, so it equals the colour with
each channel multiplied by that value: the curve's fill is the segment's colour × 0.26, the range
arc's unlit part × 0.22. The face computes that colour and draws it opaque; it needs no blending on
any display.

## 11. Lowest, average, highest

Over the valid minutes of the selected period: the lowest, the mean rounded to a whole number, and
the highest. In Lite always shown, white symbols; in Premium a setting shows or hides the line
(default hidden) and another colours the symbols.

- Three items in the order lowest, average, highest, centred as a group on cx, on the baseline of
  §5, with **twice the gap between a symbol and its value** between items: 20 px at 416 (owner,
  2026-12-04, #75).
- An item is a symbol, 9.8 px (0.02356; 10 once rounded), then the value at the gauge's bottom
  line's size, 28 px (owner, 2026-12-04, #75: it was 20 in the simulator and 21 on the face),
  `#DFE5E1`, left-aligned.
- The symbol is three horizontal bars, scaled with the values by 1.4 from their former 14 px: 19.6
  px wide (0.04712) and 4.2 px high (0.0101), their tops 19.6, 11.9 and 4.2 px above the baseline (20,
  12 and 4 once rounded), one lit and two unlit: the **bottom** bar lit for the lowest, the
  **middle** for the average, the **top** for the highest.
- Uncoloured, the lit bar is white. Coloured (Premium), it is green for the lowest, yellow for the
  average, red for the highest (§10.2). The colours are on the symbols only, never on the values
  (owner, mock 4).
- An item is as wide as its symbol, the gap and its value, so the group's width follows the values'
  digit counts **[mock]**.
- Nothing is drawn while the period has no valid minute (§13), and nothing in always-on (§14.2).

**As built** (#48; `source/utils/Stats.mc`, `Face.drawStatsWith`):

- The values are the plot data's (§16.7): `PlotData.lowest`, `average()` and `highest`, the first and
  last heart rate with a count and the weighted mean rounded half up, as the timeline's scale and the
  distribution read them. Nothing is read a second time.
- They are drawn by the plot (`Plot.paint`), after the timeline or the distribution, into the same
  buffer and so redrawn by the same rules (§16.8): only when the plot data or a setting changes, not
  at every update. Not while the plot data is being built (§13), and not in always-on.
- **Its cost**, measured as §16.8's: the widest group (three three-digit values, coloured), drawn
  1, 2, 3, ... times in successive updates of `epix2pro47mm` until the watchdog (240,000) tripped,
  fitted 74 times in one update with the update's own work (with 75, the watchdog tripped later in
  that update, in the development build's collectors), so one drawing is ≤ 3,300 instructions:
  nine rectangles and up to nine digits, a tenth of a plot redraw, and paid only when the buffer is
  drawn again.
- The values are Saira Semi Condensed Medium in the gauge's bottom line's font (`BottomLine`, 28 at
  416, #75; `Layout.VALUE_SIZE` is `BOTTOM_SIZE`; the plot's small texts' `Axis`, 21, before), the
  same font object as the plot's, drawn **a digit to a cell**, each digit centred in a cell as wide as the font's widest digit, as the line's
  digits are (§6.3): an item's width follows its value's digit count alone, so that nothing moves as
  a digit changes (owner, mock 4). The simulator measures each value's own width (§22, 32l).
- The bars' tops stand 20, 12 and 4 px above the baseline at 416: the middle one halfway between the
  others, rounded down where that falls on a half pixel (§22, 32l). Each bar is 0.0101 of s high,
  never under a pixel. The gap between items is twice the symbol-to-value gap as rounded
  (`Stats.ITEMS_PER_GAP`), so that the 2:1 holds on every screen.
- Every rectangle and digit goes through the face (`Face.colourAt`, `fillRectangleAt`, `place` and
  `drawTextAt`, as the line's digits), which `StatsDrawnTest` records.
- `tools/check-font-config.py` holds the widest group, three three-digit values, to every family's
  bitmaps: inside the gauge's inside (`GR − GD`) and clear of the labels' row (`AM`/`PM`) above and of the
  bottom line below in the gauge layout; on the screen and clear of the plot's end labels and band
  limits above in the centre layout, its room measured **by ink**: the bars' pixels and every
  digit's inked pixels in every cell. At 28 px (#75), at 416 it is 283 px wide (cells of 17 px).
- **The gauge layout's row, raised (owner, 2026-12-04, #75, mock round 5).** On the baseline of
  #48 (278 at 416), that widest group reached past the gauge's inside at its lower corners, where
  the gauge's highest bars at the oldest and newest ends of the sweep (about 27° below the horizontal)
  can reach: by ink 0.7 px at 416 and at 260, 3.0 at 280, 2.0 at 454 and 1.0 at 320 × 360 (none
  elsewhere). Raised 6 px at 416 (0.6538), and further where a screen needs it (`Stats.gaugeBase`,
  §5.2), its ink keeps at 416 1.8 px inside `GR − GD`, 14 px under the labels and 77 over the bottom
  line, and at least 0.9 px on every family (280); in the centre layout 14 px to the screen's edge
  and 25 under the plot's labels.

## 12. The range arc

**Deferred to #56 (owner, 2026-12-07, #100).** Premium's first release, 0.1.1, ships without the
range arc, and without its two settings, *Range arc* and *Range arc ends*: nothing draws the arc, so
they would change nothing ("since we do not ship the arc now, the menu makes no sense, delete"). They
were taken out of the properties, the phone's settings and the watch's menu, Lite's included, where
they were rows marked Premium (§15.1 to §15.3). This section is the arc's design for #56, which brings
them back as described here and in §15.1.

Premium, a setting, default off; only in the centre layout. An arc of radius 0.476 (198) over the
sweep of §4, from a low to a high heart rate.

| Part | Rule |
|---|---|
| Ends | Setting *Range arc ends*: 40 to 190 (default), 50 to 170, or adaptive: the lowest and highest heart rate stored for the last 7 days, rounded outwards to multiples of 10 and at least 40 apart; 40 to 190 while there is none. They come from the table `"r"` (§16.2, §16.7), not from the plot data, which covers the selected period only. Premium only, so Lite never writes `"r"`. |
| Angle of a value | 135° + clamp((v − low) / (high − low), 0, 1) · 270°. |
| Segments | One per 2 bpm, coloured by its middle value (§10). Inside the period's lowest-to-highest span: 9 px wide (0.022), full colour. Outside: 5 px (0.012), the colour × 0.22. |
| Average | A black notch 3 px wide across the arc at the period's average, from radius 0.457 to 0.495 (190 to 206). |
| Now | At the current heart rate: a black disk of radius 8 px (0.019) with a white disk of radius 6 px (0.014) on it, centred on the arc. Not drawn when there is no current heart rate. |
| Its bounds (owner, 2026-12-04, #75, mock round 7) | The gauge's bottom line (§8.2), in the same font and with the same interval names: the period, a heart and the arc's ends, `1d ♥ 40–190`, centred on cx, baseline y 0.9231 (384), under low/avg/high. In place of the two end labels (12 px, dim, at radius 178 at the sweep's ends), which collided with low/avg/high. |
| The plot with the arc (owner, 2026-12-04, #75, mock round 9) | Inset 16 px (0.0385) each side: from x 0.1875 (78), 0.6346 (264) wide, so that its scale labels clear the arc. |

Not drawn in the gauge layout (the gauge has the bezel) and not in always-on.

**Not built yet (#56).** The arc, its bounds' line and the plot's inset come together with the arc:
the face does not draw the arc, so it draws neither of the two (#75 records the decisions here and in
the simulator). To settle with #56: at 384 the round screen at 416 is about 221 px wide, so the
short names fit with any bounds (`1d ♥ 200–260`, 196 px), but a long name with the adaptive range's
three-digit bounds does not (`24 hours ♥ 200–260`, 254 px; `1 week ♥ 200–260`, 228 px).

## 13. Empty, partial and gappy history

The plot never invents a value. A minute with no sample is simply missing (§16.6), and:

| Case | What is drawn |
|---|---|
| **Empty**: no valid minute in the period (just installed with an empty system history, just cleared, or back after a long time on another face) | Centre: the baseline and `recording starts now`, axis font, dim, centred in the plot rectangle; no ticks, labels or marks. Gauge: the base arc and the same text; no marks and no bottom line. No low/avg/high. The line as usual. With *Record history* off the text is `recording is off`. |
| **Partial**: the recording covers less than the period | The axis always spans the whole period. Buckets before the first recorded minute are empty and draw nothing; the end labels are the period's, not the data's. |
| **A gap**: empty buckets inside the period (the watch off the wrist, another face selected, a stretch the system's history no longer held) | Bars: no bar. Curve: the line and its fill stop at the last bucket before the gap and start again after it; a lone bucket is a point (§8). The gap is not bridged, dimmed or marked. |
| **A thin bucket**: some of its minutes missing | Drawn at the mean of the minutes it has, like any other. |
| The day period, later today | Buckets after the current one are empty; the "now" mark, the red disk (§8.1), shows where today has got to, over the current bucket's bar or just above the baseline (inside the base arc) while that bucket has no data yet. |
| No current heart rate | `--` and a grey heart (§6.6). The plot is unaffected. |
| **The plot data is being rebuilt** (§16.7: a few seconds, and only on a first start, a change of period or after an absence of hours) | As *empty*, without the text: the line and the date, the baseline or the base arc, and nothing that depends on the data: no bars, curve, labels, marks, bottom line, low/avg/high or range arc. |
| Distribution with few minutes | Bars are relative to the fullest band, and the top label says how long that is, so a short history reads as short. |

Low, average and highest, the scale and the distribution are computed over the valid minutes only.

## 14. Low power and always-on

### 14.1 Which scene

`onUpdate()` decides the scene from the display, read at each call; the sleep callbacks only set a
flag and request a redraw (`playbook/reference/defects.md`, Matrix Time's two always-on defects).

```
mip      = !(System has :getDisplayMode)
if mip:  scene = lowPowerFlag ? MIP_LOW : FULL
else:    mode = System.getDisplayMode()
         if mode == DISPLAY_MODE_OFF:        clear the screen, draw nothing
         else if mode == DISPLAY_MODE_HIGH_POWER and not lowPowerFlag: scene = FULL
         else:                                scene = ALWAYS_ON
```

Every `System.getDisplayMode()` call is guarded by `has`, whatever the `minApiLevel`: the one MIP
product tried lacked it (Climber Time, fenix 7X). **The recorder runs in every case, the display off
included** (§16.4): only the drawing is skipped.

| | AMOLED, high power | AMOLED, always-on | AMOLED, display off | MIP, wrist up | MIP, wrist down |
|---|---|---|---|---|---|
| Scene | everything | §14.2 | nothing | everything | everything |
| Redrawn | every second | at every update; what it shows changes once a minute, from the clock | never | every second | once a minute |
| Burn-in limits | none | yes | none | none | none |

`onUpdate()` comes far more often than once a minute in always-on on the epix Pro (measured for
Matrix Time; on Heartrate Time's day 1, about 21 a minute on average and up to 57 over two hours:
[Performance](../docs/performance.md)), so the always-on scene is a function of the clock minute
alone: drawn twice in a minute, it lights the same pixels. `onPartialUpdate()` is not used on any display.

### 14.2 AMOLED always-on

**The limits.** The burn-in protector switches the screen off if more than 10 % of the pixels are
lit, or if any pixel stays lit for longer than 3 minutes **[doc]** for the original Venu; since the
Venu 2 the documented rule is 10 % of the screen's luminance **[doc]**. Both limits were measured
for Matrix Time on the epix Pro (Gen 2), where the protector blanks the screen; for the other 53
AMOLED products the 3-minute limit is **[assumed]** (`design/devices.md` §3.1). The face designs to
the strictest reading: 10 % of the round screen's pixels counted as any pixel that is not black
(about 13,600 of 135,900 at 416 px), and no pixel lit 3 minutes.

**The scene** (owner, 2026-12-02: filled in grey, through a checkerboard that swaps every minute,
the lit share calculated; and the owner's pick of 2026-12-04, #67, mock round 2: the time and the
heart rate alone, larger, in every layout, without the plot's line):

| Part | Rule |
|---|---|
| Figures | The time over the heart rate, both in Saira Semi Condensed **SemiBold at 90 px** (at 416; `AlwaysOnFigures`), **filled** in `#A8A8A8`, **right-aligned to one edge**. The digits keep the face's fixed cells (§6.3). The heart rate is the current value, read once a minute, at the first always-on update of each absolute minute, so that the scene is a function of the minute alone (§14.1, §6.6): live, as measured on the epix Pro (Gen 2) on 2026-12-04 (screen 6 of the measurements page): 1,124 low-power reads gave a value and 6 none; they stood closer to the history's next sample than to any earlier one, and within 1.2 bpm on average of the value read seconds later, awake. Without a reading it is `--`, as awake. |
| Suffix | `AM` or `PM` (12-hour only) after the time, SemiBold at **45 px** (`AlwaysOnLabels`), filled in `#A8A8A8`, on the time's baseline, placed by its ink as the mock places it (owner, 2026-12-04): its ink starts 0.28 of its em (13 px) after the ink of the widest last digit, in one column for `AM` and `PM`. The face has no ink at run time, so `AlwaysOn` takes the ink's margins as constants: the furthest-reaching digit's ink stops 0.045 of the figures' em (4 px) short of its cell, and A's ink starts 0.022 of the labels' em (1 px) into its glyph, P's 0.072 (3 px). `tools/check-font-config.py` holds the three to every family's bitmaps within a pixel. **No `BPM` after the heart rate** (owner, 2026-12-06, #91, as awake, §6): it stood there in the same column until then. |
| Heart | Before the heart rate, filled in `#A8A8A8`: the face's heart (§6.6), 0.4836 of the figures' em high (44 px), its middle at half the digits' height, 0.17 of the em (15 px) left of the heart rate's first glyph. |
| Lines | The time's baseline and the heart rate's digits' top 0.22 of the em (20 px) apart. |
| Place | The block **stands still but for its digits' count** (owner, 2026-12-04): it is **centred on the screen both ways on its widest form for the hour's number of digits and the heart rate's class**: one or two hour digits (on a 24-hour watch always two), and a heart rate of three digits or of fewer (two digits, one, and `--` are one class). So it **moves only at 9:59 → 10:00 and 12:59 → 1:00, and when the heart rate crosses 99 and 100**; where the time is the wider line (a two-digit hour), the heart rate's class leaves it in place. Across, the widest form runs from its first glyph's own left edge (a 1 is narrower than its cell) to the figures' right edge, or on a 12-hour watch to the end of `AM`, whose box reaches 3 px further than `PM`'s (#91: until then to `BPM`'s end); down, from the time's digits' top (their cap height, 62 px) to the heart rate's baseline. The widest time has a 1 first on a 12-hour watch under a two-digit hour, any digit under a one-digit hour, and a 0, 1 or 2 first on a 24-hour watch; the widest heart rate is three digits with a 1 or 2 first, or two with any. A shorter form of its class keeps the figures' right edge and the suffix's column, so its ink sits a little off the exact centre; and since #91 the ink's right end follows the last digits on a 24-hour watch, where nothing stands after them: a 1, whose ink stops well short of its cell, can end both lines (00:01 with 11 bpm). Over every minute of a day and every heart rate's first and last digit (`tools/aod-burnin-sim.py`, 2026-12-06), the ink stands **on a 24-hour watch from 7 px left of the centre (a 1 last on both lines) to 4 px right (19:59); on a 12-hour watch from 1.5 px left to the centre under a two-digit hour (PM's box is 3 px shorter than AM's, which places it), and under a one-digit hour from 2.5 px left to 3 px right with three digits and from 0.5 px left to 5 px right with two digits or `--`**. With `BPM`, before #91, the script's own sample (heart rates of 72, 100, 172, 208 and `--`) gave 1.5 to 5 px right on a 24-hour watch; on a 12-hour one none under a two-digit hour, and at most 3 px right with three digits and 5 px with two or `--` under a one-digit hour. Down, every form is centred. |
| Layouts | The same block in every layout, the gauge included, and in both editions. |
| Hidden | Everything else: the plot (its line, baseline and base arc), the date, low/avg/high, every tick, mark and label, the gauge's bottom lines, the range arc, the empty-history text (§22). |
| **Mask** | After the block is drawn, every other pixel is blacked out as a checkerboard fixed to the screen: **a pixel (x, y) stays lit only where x + y + minute is even**, minute being the absolute minute. The other half the next minute. |
| Movement | None: the scene does not shift. |

On the other screens every length follows the fonts, as the line's do (§6.1): the two fonts are
made by `garmin-font-scaler` at 90 × s / 416 and 45 × s / 416 (`Layout.ALWAYS_ON_SIZE` and
`ALWAYS_ON_LABEL_SIZE`, 56 and 28 at 260, 101 and 50 at 466; `docs/fonts.md`), the face reads each
em back from its font's ascent (`Layout.em`), and the cap height, the gaps and the heart are
fractions of those ems (`AlwaysOn.measures`). `tools/check-font-config.py` works out the widest
block on every family from its bitmaps and holds its corners to the screen: on a 12-hour watch 27 px
to spare at 260, 42 at 416, 49 at 466; on a 24-hour one 44, 68 and 78 (15, 22 and 27 either way
with `BPM`, before #91).

**Why a mask and not a shift, and why the time is filled.** The mock the owner approved moved the
scene by 3 px a minute round a square and drew the time as an outline. Its own check, run for this
document over a simulated day, found pixels lit the whole day in every layout: in the time's
outline, where a stroke moved by 3 px lands on its neighbour, and at the corners of the
distribution's steps; no square from 3 to 12 px cured it **[mock]** (Climber Time found the same
for its time). The simulator was changed to the mask, which the owner has seen and accepted
(2026-12-02). With it no pixel can be lit two minutes running whatever the scene: that holds by
construction, not by measurement. The outline was there to light fewer pixels; the mask already
halves them, so the owner asked for the time filled, which reads better through a checkerboard and
needs no second font.

**How the watch does it cheaply** (as Climber Time masks its time; its `Draw.lowPower`): not pixel by
pixel. A bitmap resource, `resources/drawables/checker.png`, declared with `dithering="none"`, has
its pixels alternately black and transparent, with **both sides even** (Climber Time's is
258 × 130), so that tiles laid side by side keep the phase. After the scene is drawn:

```
box  = what the scene can light: the block's box, padded by 2 px
ox   = box.x − ((box.x + box.y + minute + 1) mod 2)   moves the origin by 0 or 1 px to set the phase
dc.setClip(box)
for ty from box.y step CHECKER_H, for tx from ox step CHECKER_W: dc.drawBitmap(tx, ty, checker)
dc.clearClip()
```

where the bitmap's black pixels are those with even x + y counted from its own corner, so that the
pixels left lit are those of the rule (the clip starts at box.x, so the extra column is not drawn). That is four `drawBitmap` calls a minute at 416.

**As built** (#67, §22): the block is `AlwaysOn.ops` (pure, `source/utils/AlwaysOn.mc`) drawn by
`Face.drawAlwaysOn`, and the one box masked is `AlwaysOn.box`: exactly what the block draws, from
its first glyph's left edge (or the heart's) to the figures' right edge or `AM`'s or `PM`'s end, and
from the top of the time's font box to the bottom of the heart rate's, padded by 2 px (at most 303 ×
228 px at 416; 337 × 228 with `BPM`, before #91). The heart rate is
read once per absolute minute (`Face.onUpdate` keeps the minute it was read in). The two fonts
are loaded when always-on is first drawn and kept; a loaded font costs the face's memory a few
hundred bytes each (§6.7); the two together took 1,544 B in the Connect IQ simulator on
2026-12-04 and 1,608 B on 2026-12-06 (`tools/aod-geometry-dump.mc`): the simulator's difference from
run to run, since the fonts got smaller in between (#91 dropped their `B`, and their atlases shrank). What the tests check: `SceneTest` that the tiled bitmap, from the origin
`Scene.checkerOrigin` gives, leaves lit exactly the pixels of the rule, pixel by pixel over four
consecutive minutes, so that none is lit two minutes running; `AlwaysOnTest` the block's
arithmetic against figures worked out by hand from the real fonts' measures at 416; and
`LowPowerTest` drives the face itself into always-on (`onEnterSleep`, then `onUpdate` on a 416
buffer, in both layouts, for both plots, low/avg/high on and off, in both clock modes, for twelve times
and heart rates (eight in 12 hours, four in 24), the widest forms, a heart leftmost and no reading among them) and checks that it
draws the time, AM or PM and the heart rate in the always-on grey and fonts, exactly one heart, and
neither `BPM` nor anything of the plot; that every text and every point of the heart lies inside the one box it passes
to `Face.maskAt`, the one call that masks, and that nothing is drawn after it; that the box is
exactly the union of what was drawn, padded; that the widest forms are centred, every form centred
down, and AM's or PM's ink GAP_LABELS after the widest last digit's; that the block
stands still for a given number of hour digits and heart rate class; and that every layout draws the
same block. Without the mask, or with the block drawn after it, it fails. It also walks every minute
of a day in both clock modes, the heart rate changing every minute through both classes, and checks
that the block moves only where the hour's digits or the heart rate's class change, and does move
wherever the widest form changes with them; with the hour alone anchoring it, it fails. Whatever lies inside
the masked box is lit one minute at most, by construction; a pixel outside it would be the only way
to fail the 3-minute limit.

**The face-geometry simulation** (#19, #67, 2026-12-04, `epix2pro47mm`; `tools/aod-burnin-sim.py`;
rerun on 2026-12-06 for the block without `BPM`, #91, from a fresh dump):
a reconstruction, not the check of record. Every minute of a day from 10:42, in 12 and 24 hours, is
drawn from the face's own bitmap fonts at 416 and its `checker.png`, with the block worked out by a
port of `AlwaysOn.ops` and `AlwaysOn.box` from the measures the face takes of its fonts
(`tools/aod-geometry-416.txt`, printed in the Connect IQ simulator by the one-off test
`tools/aod-geometry-dump.mc`); before simulating, the script checks that the port gives exactly what
the face drew for the dumped cases (every text's position, the heart's polygon, the mask's box).
The heart is filled with anti-aliasing, any covered pixel counted as lit, and the mask tiled as
`Face.maskAt` tiles it. Lit is any pixel that is not black; the share is of the round screen's
135,948 pixels; the luminance is the scene's grey summed against a screen all white. Heart rates: a
plausible day (52 bpm at night, about 75 by day, a run to 165 at 18:00); the three-digit rate whose
glyphs light the most pixels (208 bpm), all day; no reading (`--`), all day. Every time of the
day is drawn, the widest included. The scene is the same in every layout and both editions, so these
rows hold for all of them:

| Clock, heart rate | Lit, lowest to highest | Luminance | Longest any pixel stayed lit | Drawn outside the mask |
|---|--:|--:|--:|--:|
| 12 hours, a plausible day | 3.0 to 4.8 % | 2.9 % | 1 min | 0 |
| 12 hours, 208 bpm all day | 4.0 to 5.4 % | 3.2 % | 1 min | 0 |
| 12 hours, no reading (`--`) all day | 2.3 to 3.7 % | 2.2 % | 1 min | 0 |
| 24 hours, a plausible day | 2.9 to 4.8 % | 2.9 % | 1 min | 0 |
| 24 hours, 208 bpm all day | 4.0 to 5.4 % | 3.2 % | 1 min | 0 |
| 24 hours, no reading (`--`) all day | 2.2 to 3.6 % | 2.2 % | 1 min | 0 |

With `BPM`, until #91, the same rows read 3.6 to 5.4, 4.6 to 6.0 and 2.9 to 4.3 % in 12 hours and
3.5 to 5.4, 4.6 to 6.0 and 2.8 to 4.2 % in 24 hours, the luminance 3.2, 3.6 and 2.5 %: `BPM` lit
about 0.6 % of the screen. The same plausible day without the mask lights up to 9.7 % (10.8 % with
`BPM`) and keeps pixels lit the whole day, so the check sees what it is for.
**Every case is inside both limits with room**: at most 5.4 % of the pixels, no pixel lit two minutes
running. The rows of the plot's always-on line are gone with the line: **Premium's timeline in the
centre, which reached 13.4 % by pixel count in its worst case (buckets swinging between 45 and 185
bpm), no longer exists in always-on**, and with it the only case over the 10 % this section designs
to. The owner's mock computed about 5 % for the same block. **The checks of record are still to do**:
the Connect IQ simulator's heat map over 24 hours and the wrist, §20, item 16, both the owner's;
and whether the block reads well through the checkerboard is the owner's to judge, item 17.

### 14.3 MIP, wrist down

MIP screens never switch off and cannot burn in **[def]**: with the wrist down the face draws the
same scene as awake, in palette colours, once a minute. No mask, no grey scene. There were seconds, hidden here since
nothing redraws them; the owner removed them (#43, §6).

## 15. Settings

### 15.1 The settings

Each is a Connect IQ property with a phone setting and an entry in the on-watch menu, in this order
(the simulator's switches'). List values are numbers, in the order given, from 0.

| Key | Name | Type | Values | Default | Edition |
|---|---|---|---|---|---|
| `plot` | Plot | number | 0 Timeline, 1 Distribution | 0 | Lite, Premium |
| `period` | Period | number | 0 Hour, 1 Day, 2 Last 24 h, 3 Week | 2 | Premium. Lite: 2 |
| `theme` | Timeline theme | number | 0 Bars, 1 Curve | 0 | Lite, Premium |
| `bands` | Distribution bands | number | 0 10 bpm, 1 Zones | 0 | Lite, Premium |
| `distRange` | Distribution range | number | 0 40 to max HR, 1 Adaptive | 0 | Premium. Lite: 0 |
| `showStats` | Low/avg/high | boolean | on, off | off | Premium. Lite: on |
| `statColours` | Low/avg/high colours | boolean | on, off | off | Premium. Lite: off |
| `layout` | Layout | number | 0 Plot in the centre, 1 Plot as a gauge | 0 | Premium. Lite: follows `plot` |
| `intervalNames` | Interval names | number | 0 Short, 1 Long | 0 | Premium. Lite: 0. Long applies from 280 px only (§8.2) |
| `colours` | Colours | number | 0 Ember, 1 Zones, 2 Ice, 3 Mono | 0 | Premium. Lite: 0 |
| `showDate` | Date | boolean | on, off | on | Premium. Lite: off |
| `recordHistory` | Record history | boolean | on, off: §17.3 | on | Lite, Premium |
| `clearHistory` | Clear history | boolean | an action: §17.2 | off | Lite, Premium |
| `devPremium` | Edition | boolean | off Lite, on Premium | off | development build only (§19) |

There is no `showSeconds`: the owner removed the seconds (2026-12-02, #43; §6).

Nor, until the range arc is drawn (§12, #56), are there `rangeArc` and `rangeArcEnds`: Premium ships
without the arc, so its two settings went (owner, 2026-12-07, #100). #56 brings them back after
`colours`, as they were: `rangeArc`, *Range arc*, boolean, on or off, off by default; `rangeArcEnds`,
*Range arc ends*, number, 0 40 to 190, 1 50 to 170, 2 Adaptive, 0 by default; both Premium, Lite off
and 0. `rangeArc` has no effect while the plot is the gauge, and `rangeArcEnds` only with it on.
The simulator keeps the two switches, for #56, but its sketch of the watch's menu has no rows for
them.

Dependencies:

- `theme` applies to the timeline; `bands` and `distRange` to the distribution; `distRange` has no
  effect with zones.
- `layout` 1 applies to the timeline only: with the distribution selected, the centre layout is
  drawn and the setting keeps its value.
- `intervalNames` names the period in the gauge's bottom line (§8.2, owner, 2026-12-04, #75): short,
  `1h`, `1d`, `24h`, `1w`, or long, `1 hour`, `1 day`, `24 hours`, `1 week`; it has an effect in the
  gauge layout only, and from 280 px only: smaller screens draw the short names (§8.2, #42).
- `statColours` only with `showStats` on.
- 12 or 24 hours is the watch's own setting (§6.4) and has no entry.

`tools/check-settings.py` (`make check`) holds every build's properties, the phone's screens and the
menu's rows (`MenuRows`) to this table: keys, types, defaults, order, names and the number of values.

`resources/properties/properties.xml` therefore always declares at least one property (family rule).
A value outside its list is read as the default. The settings are read at start and in
`onSettingsChanged()`, which runs the recorder's switch step (§16.4), brings the plot data to the
selected period (§16.7) and redraws the plot (§16.8).

### 15.2 On the watch

Every setting is changeable on the watch, in every edition (family rule): `getSettingsView()` returns
the watch's own menu, a `WatchUi.Menu2`, with one row per setting, the thirteen of §15.1 in that
order, the name as the label and the current value under it, and last a row that is no setting,
*About* (§15.4). *Select* steps a list to its next value
and toggles a boolean; the phone and the watch read and write the same properties.

- Title: the application's name, `Heartrate Time` or `Heartrate Time Premium` (`Heartrate Time Dev`
  in the development build).
- The value shown is the **derived** one (§2): in Lite, *Period* reads `Last 24 h` and *Layout*
  reads what the plot gives it.
- A list or a switch is a `MenuItem` with its value as the sub-label, a switch's `On` or `Off`, as
  the menu was before #18 (no toggles: the owner approves any visible change first, 2026-12-03).
  *Clear history* is a `MenuItem` with no sub-label, and asks before it acts (§17.2).
- The menu covers the face, so a value is stepped blind and seen after backing out. Accepted for
  0.1.0, as Matrix Time accepted it.
- **The face waits under the menu (#78).** On the watch the face's `onUpdate()` still comes while
  the menu is open, and a change of *Period* there started the plot data's rebuild on top of the
  menu's memory (about 7.2 KB in the simulator for the development build's menu as Lite, 5.3 KB
  once the locked rows shared one star; the star has gone since, #82, and the menu has not been
  measured again): the face ran out of memory before the property was saved
  (at `onStop()`, §17.4), so the change was lost. So while a view of the settings covers the face,
  `onUpdate()` does nothing: no recorder run, no rebuild, no settings read again. Either of two
  signals says it is covered: `onHide()` with no `onShow()` since; or `WatchUi.getCurrentView()`
  naming a `Menu2`, the About page (§15.4), the licence page (§15.5) or the development build's measurements page on top, trusted for two minutes
  after it first says so and then taken as stale, so that it can never keep the face from drawing.
  A rebuild under way is let go when the settings view is about to be made (`getSettingsView()`
  comes before `onHide()`), not at every hide, and starts again once the face updates (§16.7). The
  change takes effect at the face's first update after the menu closes. The owner keeps the
  properties saved at `onStop()`, with no mirror in storage (2026-12-04, #78).
- The names of the two low/avg/high rows are `Low/avg/high` and `Low/avg/high colours`, without
  spaces round the slashes (#18). The system lays the texts out in its own fonts and shortens what
  does not fit; the face checks no width. On the epix Pro (Gen 2) 47 mm a row's text may be 343 px
  wide (`simulator.json`, `menu2.items.stringWidths.basic`; every row is a plain `MenuItem` since
  #82), the name in `FONT_SMALL` and the value in `FONT_TINY`. Every name fits, the widest
  *Low/avg/high colours* (332). A locked row's value carries ` · Premium` (151 px). Measured in the
  simulator (`SettingsMenuTest.theLockedRowsTextsAreMeasured`), `Fixed, 40 to max HR · Premium` was
  425 px; on the watch its mark fell off the screen, so *Distribution range*'s values became
  `40 to max HR` and `Adaptive` (owner, 2026-12-05, #82, a change the phone's list shares):
  `40 to max HR · Premium` is 335 px. *Layout*'s `Plot in the centre · Premium` (389) and `Plot as a
  gauge · Premium` (363) exceed 343 px by the simulator's figures, yet on the watch the owner found
  only *Distribution range* too long (2026-12-05); they are not renamed. The rest fit, the widest
  `Last 24 h · Premium` (277; `40 to 190 · Premium`, 280, went with the range arc's rows, #100). The
  other products' widths, worked out from their device definitions, are in §15.3. How the watch shortens a value is **[measure]** (§20, row 14).
- The values' names are the phone's: one string per value in `resources/strings/strings.xml`, shared
  by `settings.xml` and the menu (`MenuRows.labelsOf`); *Distribution range*'s read `40 to max HR`
  and `Adaptive` (`Fixed, 40 to max HR` until 2026-12-05, #82), and a switch reads `On` or `Off`.
- **As built (#18, #57, #82)**: `source/SettingsMenu.mc` (the menu, its rows, a locked row's
  mark and the delegates) and `source/utils/MenuRows.mc` (which rows, their values, what select
  writes, what Lite locks). The mark is the strings `LockedValue` (`$1$ · Premium`) and `Locked`
  (`Premium`).
  Select on a list writes the next stored value, after the last the first; a value outside its list
  was read as the default and steps from it; a switch flips. *Record history* and *Clear history* have
  their properties, rows and phone switches, and the confirmation, but the face records nothing yet:
  what they switch and erase comes with the recorder (#15), which takes `SettingsMenu.clearHistory()`
  over and acknowledges a clearing asked for on the phone (§17.4). Until then the phone's *Clear
  history* stays as it was set. The range arc (§12) is not drawn yet either (#56), so it has no rows
  (#100). The menu is let go whenever it is hidden (back, the system, or a view over it)
  and taken back when it is shown again.

### 15.3 Lite: the Premium settings marked

Lite shows the same thirteen rows. A setting Lite fixes is **locked** (owner, 2026-12-02; `LOCKED` in
the simulator):

- its row is a **plain `MenuItem`**, like every other row: left-aligned, at the system's normal size
  (owner, 2026-12-05, #82);
- under its name it reads the value Lite uses followed by **` · Premium`**: `Last 24 h · Premium`;
  a locked row with no value would read `Premium` alone (none has one today);
- *Select* on it does nothing;
- it is **not dimmed**: a `Menu2` cannot dim a row **[doc, by absence: `Toybox/WatchUi/Menu2.html`,
  `MenuItem.html`]**, and the owner accepted that (2026-12-03, #57).

Locked in Lite: `period`, `distRange`, `showStats`, `statColours`, `layout`, `intervalNames` (#75),
`colours`, `showDate` (and `rangeArc` and `rangeArcEnds` once #56 brings them back; #100). Open in
Lite: `plot`, `theme`, `bands`, `recordHistory`, `clearHistory`.

**The star, and why it went (owner, 2026-12-05, #82).** From 2026-12-03 a locked row was an
`IconMenuItem` whose icon was an amber star at the row's right, with no text (replacing the tag
`PREMIUM`). Its side was set with `:alignment => MENU_ITEM_LABEL_ALIGN_RIGHT`, which the SDK says sets
the side of an item's icon, check or toggle **[doc: `docs/Core_Topics/Native_Controls.html`]**; the
epix's `simulator.json` places an icon at x 282 on the right. That was **[measure]** on the watch, and
is now answered, both ways rejected: with `MENU_ITEM_LABEL_ALIGN_RIGHT` the epix Pro (Gen 2) 47 mm and
the fēnix 7X Solar draw the row's name and value right-aligned against the star; with
`MENU_ITEM_LABEL_ALIGN_LEFT` (trial build `34e3a2a`) the epix puts the star at the left and the texts
after it, larger than the other rows. An `IconMenuItem` cannot keep its texts left-aligned at the
normal size with the star at the right, and neither watch's menu font has a star character (the
epix's `small` and `tiny` have only `•`, `·` and `¤`; the fēnix 7X's are Latin up to U+01C0, going by
the fonts' ranges in the SDK). So the star left the menu and the value line says Premium instead.
The store covers' gold star (`docs/graphics.md`) is not the menu's and stays.

**Fit.** The value line is the row's sub-label, in the device's sub-label font, within the plain
row's width (`simulator.json`, `menu2.items.stringWidths.basic`, and `menu2.items.item.subLabelFont`).
On the epix Pro (Gen 2) 47 mm (343 px, `FONT_TINY`), `Fixed, 40 to max HR · Premium` was 425 px, and on
the watch its mark fell off the screen. **The owner's decision (2026-12-05, #82)**: *Distribution
range*'s values become `40 to max HR` and `Adaptive`, on the watch and on the phone, which share the
strings. Now `40 to max HR · Premium` is 335 px on the epix (8 to spare) and 245 on the fēnix 7X,
whose row is 231; `Adaptive · Premium` is 273 and 197, and Lite never shows it. *Layout*'s `Plot in
the centre · Premium` (389) and `Plot as a gauge · Premium` (363) exceed the epix's 343 px by these
figures, but the owner saw only *Distribution range* too long on the watch; on the fēnix 7X they are
282 and 265. The rest fit (`40 to 190 · Premium`, 280 on the epix and 207 on the fēnix 7X, went
with the range arc's rows, #100). Worked out for the 69 products from their device definitions (the bitmap fonts' glyph advances, which give the
epix's simulator figures exactly; the TrueType fonts estimated at their stated size and density, at
the default font scale): `40 to max HR · Premium` overruns on 30 (60 before the change), 10 of them
by the bitmap fonts (the approach S50, fēnix 7 Pro and 7X Pro with and without Wi-Fi, fēnix 7X,
Forerunner 255, 255 Music and 955, Instinct Crossover AMOLED) and 20 by the estimates, most by under
3 % (up to 14 %); `Adaptive · Premium` on none; `Plot in the centre · Premium` on 55 and `Plot as a
gauge · Premium` on 47. The fēnix 7's definition gives its row 1,211 px, most likely a slip (the fēnix
7 Pro's is 211). Without the mark every value Lite shows fits every
product. **Names overrun too**, in the device's label font (`menu2.items.item.labelFont`), in both
editions and before #82 as well: every name fits the epix Pro (Gen 2) 47 mm, but *Low/avg/high
colours* is 242 px against the fēnix 7X's 231 (the fēnix 7X Pro's too), and overruns on 12 products
by their bitmap fonts' advances (the fēnix 7 Pro and 7X Pro, each with and without Wi-Fi, the fēnix
7X, the Forerunner 255 and 255 Music, the Venu Sq 2 and Sq 2 Music, the approach S50, the Instinct Crossover
AMOLED and the vívoactive 5); the TrueType estimates put it over on 28 more, most of them by 0.3 to
4 %, inside the estimate's error. No other name overruns anywhere. How the watch shortens a name or
a value too long (cut, ellipsis, scrolled when focused) is **[measure]** (§20, row 14); nothing else
is renamed until the owner has seen it.

### 15.4 About: the version, the build, the edition and the font's credit

**Decided (owner, 2026-12-05, #66, picked in a mock).** The menu's last
row, in every edition, is **About**, with **Credits** under it: a row that leads somewhere rather
than holding a value. In the development build it comes before the build's own rows (§19). It is no
property and has no phone setting (`settings.xml` is unchanged): the phone shows the store's version
already. *Select* opens a page of text; *back* returns to the menu; *select* (or a tap) on the page
opens the licence's full text (§15.5).

The page puts the typeface's copyright notice in the build itself, under the version installed on
the watch and the build, as Matrix Time Premium's About page has them. Between the two comes the
edition, so that the page says which app it is (owner, 2026-12-08, #122). The SIL Open Font License's
condition 2 asks that each copy contain the notice and the licence; the page carries the notice word
for word and names the licence with its address, and its last line leads to the licence's full text,
a page of its own (§15.5), so that the `.prg` carries both (`docs/fonts.md`). Top to bottom:

| Kind | Text |
|---|---|
| label | `Version` |
| value | the edition's manifest's version, `0.1.1` |
| label | `Build` |
| value | the commit, seven hex digits, `-dirty` after them for uncommitted work |
| label | `Edition` (owner, 2026-12-08, #122, no mock) |
| value | `Lite` or `Premium`, as `Edition.isPremium()` says when the page is laid out: Lite's and Premium's own, and the development build's the one its switch selects, with no mark of its own |
| gap | |
| label | `Font` |
| value | `Saira Semi Condensed` |
| note | `Copyright 2016 The Saira Project Authors (omnibus.type@gmail.com), with reserved font name "Saira".` (the first line of `resources/fonts/OFL-SairaSemiCondensed.txt`, word for word; `make check-fonts` holds the two equal) |
| note | `Drawn here as Heartrate Semi Condensed, a modified version.` |
| gap | |
| label | `Licence` |
| value | `SIL Open Font License 1.1` |
| note | `openfontlicense.org` |
| gap | |
| title | `Select: full text` (§15.5; owner, 2026-12-06) |

- **Type.** A label is grey (`0xAAAAAA`) in `FONT_XTINY`, a value white in `FONT_SMALL`, a title white
  in `FONT_XTINY`, a note light
  grey in `FONT_XTINY`: the mock's `0xD0D0D0`, and on a 64-colour MIP screen, which is asked only for
  its palette's colours (§10.3), the nearest of them, `0xAAAAAA`, the labels' grey. A gap is 0.45 of
  `FONT_XTINY`'s height. The background is black. Every text is a string resource.
- **The column.** The text stands in a window from 0.15 of the screen's height to 0.85, the bands
  above and below left clear. The column is as wide as the round screen at the window's top, less
  0.04 of the screen on each side (on a rectangular screen, the screen's width less the margins), so
  every line in the window is on the glass: 262 px on the epix Pro (Gen 2) 47 mm, 177 on the fēnix
  7X, 165 on the fēnix 7. Each block wraps greedily by words to that width, measured with
  `getTextWidthInPixels`; a word wider than the column breaks after its `@`, else after the last `.`
  that fits (the e-mail address needs it), the pieces joined with no space. Lines are centred.
- **Scrolling.** The page is taller than its window on every watch (22 lines, 836 px in a window of
  292 on the epix, since the edition, #122). *Up* and *down* (`onPreviousPage`, `onNextPage`, which
  a swipe also sends) move it by one `FONT_XTINY` line, clamped at the top and the end; text shorter
  than its window would be centred in it. The text is drawn clipped to the window. A small grey triangle (0.03 of the screen)
  above the window says there is more above, one below it that there is more below.
- **The build stamp.** An app cannot read its own version: the SDK has no call for it, and the
  manifest's version never reaches the `.prg`. So every `make` target that compiles (`build`, `test`,
  `export`) first writes `<edition>/resources-stamp/strings/stamp.xml` with `AppVersion`, the
  edition's manifest's version, and `AppCommit`, the first seven hex digits of `HEAD` and `-dirty`
  when `git status --porcelain` is not empty; each edition's jungle puts its stamp directory after its
  `resources-base`, so the stamp replaces the `Unknown` fallbacks in `resources/strings/strings.xml`.
  The directories are gitignored, and `make clean` removes them. A build outside `make` (the capture
  builds of `make graphics`) shows the fallbacks, or the last stamp. CI's export step deletes the
  stamps first and fails unless `make export` wrote each again, with a commit without `-dirty`;
  `release.yml` checks the same. As Matrix Time Premium's (playbook, `reference/settings.md`).
- **Memory.** The settings are the face's tightest moment (§15.2, #78). The menu holds the row's two
  strings and nothing of the page; the page counts each block's lines when it is first drawn, once,
  keeping no text (since the licence page, §15.5: each draw loads and wraps again the blocks that
  reach into the window), and lets the counts go when it is hidden or popped. Its code is in the
  face's memory all the time, as all code is: `--build-stats` (release, `epix2pro47mm`) gives the foreground 3,022 bytes
  more code and about 860 more data in every edition (Lite and Premium 55,290 to 59,166 bytes; the
  development build 82,223 to 86,108), about 3.9 KB less free at every moment, the settings'
  included. What only the tests read (the stamp's strings by name, the scroll offset) is in the
  tests, not in `About`.
  The edition's two blocks (#122) cost 79 bytes of code and 39 of data in every edition
  (`--build-stats`, release, `epix2pro47mm`: Lite and Premium 62,179 to 62,297 bytes; the development
  build 86,930 to 87,048): three string ids (`AboutEdition`, `AboutLite`, `AboutPremium`) and
  `Edition.isPremium()` in `About.texts`, and two more entries in the layout's arrays while the page
  is open. Its strings are loaded only while the page is laid out and drawn.
  Measured in the simulator (`epix2pro47mm`, 2026-12-06) on the development build as Lite at
  `cb5510a`, the worst case (its code is about 27 KB more than Lite's), with a probe build that
  opens the settings from the face's update; free bytes at the face's 4th and 8th updates, with the
  plot drawn while its data was still filling. **These are #90's figures, before the licence page:
  the code it added takes about 2 KB from every moment below; the current figures are §15.5's.**

  | Moment | Free | Cost |
  |---|--:|--:|
  | Steady, between updates | 13,184 / 12,928 | |
  | The menu open | 10,896 / 10,704 | 2,288 / 2,224 |
  | The menu and About, after its first draw | 9,000 / 8,952 | 1,896 / 1,752 |
  | The menu, About popped | 10,568 / 10,520 | |
  | The menu and the measurements page, its lowest screen (15) | 9,208 | |

  Drawing the page allocates nothing that stays (the same free before and after). Before the
  licence page, the lowest, the menu and About, left about 760 bytes above the 8,192-byte floors (`RecorderSource.REBUILD_FREE`,
  `RecorderIO.MIN_FREE`), which do not apply while a view of the settings covers the face: the face
  then waits (§15.2), unless it is trusted to be shown again after `COVER_BOUND`. At steady state
  the face kept about 4.7 KB above them (since the licence page, less: §15.5); #81 measured about 15.9 KB there before the page, so about
  3 KB went, near the code's 3.9 KB (the simulator's state was not the same). The measurements page
  here had little data: its worst screen on the watch, 9 with eight service runs (#81: 2,192 bytes),
  is estimated at about 7 KB free over the menu, not measured.
- **As built (#66)**: `source/About.mc` (the page's blocks, the drawing, the view and its
  delegate, shared with the licence page since §15.5) and `source/utils/TextColumn.mc` (the window,
  the column, the wrap and the scroll's arithmetic); `SettingsMenu.pageFor` routes the row to the page. Tested by `TextColumnTest`
  and `AboutTest`: the stamp's shape, the row, the routing, the edition after the build (Lite's,
  Premium's, and the development build's in both positions of its switch, #122), the lines against the mock's on the epix
  and the fēnix 7 and 7X, the page on the watch's own screen with its own fonts and on every family
  with those fonts scaled to it, no larger for the screen than the epix's, each with the stamp's
  commit and with the widest Build value, `0123456-dirty` (no line wider than
  the column, every word kept, every line inside the circle while in the window), the drawing into a
  recorder, and the scrolling. Real fonts are checked only on the four products CI runs the suites
  on (the epix Pro (Gen 2) 47 mm, the fēnix 7 and 7X, the Venu Sq 2), four of the nine families; the
  every-family check uses scaled fonts, so it holds the window, the column and the scrolling, not
  another watch's own glyphs, which a test cannot measure.

**Why the watch's own menu (#57; owner, 2026-12-03).** #18 drew the menu itself, a
`WatchUi.CustomMenu` whose rows (`CustomMenuItem.draw(dc)`) and title the face drew in Saira Semi
Condensed, so that Lite's locked rows could be dimmed. On the watch (build `2acc566`) it looked
wrong, for reasons the SDK documents or the device definition shows:

- the epix Pro (Gen 2) 47 mm is a touch product (`simulator.json`: `isTouch`), and `CustomMenu`'s
  `:focusItemHeight` "is ignored on products with touch screens" **[doc:
  `Toybox/WatchUi/CustomMenu.html`]**: the system kept its own focused row, at the screen's centre;
- on a device with menu themes (Connect IQ 4.1.8 and later; the watch is 5.2), `:theme` defaults to
  `MENU_THEME_DEFAULT`, and "the background color will not be used if themes are supported and the
  theme is non-null" **[doc: the same page]**: the system drew its themed focus highlight, a light
  bar across the row, and its scroll indicator, over the face's dark band;
- the device's own menu rows are 109 px high under a header of 130 px (`personality.mss`:
  `system_size__menu_item`, `system_size__menu_header`), and the face asked for 52 px rows and drew
  everything at fixed places from the row's top, in fonts of 14 to 24 px, sized from the screen and
  not from the `Dc` it was given: the owner saw "small bars within the proper space for menu items";
- the row widths were checked at the sketch's places, not at the system's.

So the owner chose the standard menu, readable as before (the development build's `Menu2` before
#18), with the star on the right and no dimming; the star gave way to the value line's ` · Premium`
on 2026-12-05 (#82). The simulator's *Settings menu* screen is now a
sketch of the watch's menu, not a target the face draws.

On a touch product a tap on a row is *select*: it steps an open setting and does nothing on a
locked one; the list scrolls by swiping. On a button product *select* acts on the focused row. The
rule that a locked row does nothing is the same on both. The confirmation of *Clear history* is the
system's `WatchUi.Confirmation`.

**On the phone**, Lite's settings screen lists Lite's five settings only. The SDK's `resources.xsd`
gives `settingConfig` a `readonly` attribute, and the Connect IQ documentation offers it for every
type but `list` and `password`: Premium's settings are mostly lists, which cannot be shown read-only,
and a read-only switch would show a value Lite does not use as if it were the wearer's. So the teaser
is on the watch only (§22). Lite declares only its own five properties;
Premium's `properties.xml` adds the rest (a Premium table joins Lite's, proved in Matrix Time).
Settings files merge in the order of the resource path (seen in the compiled `*-settings.json`,
SDK 9.3.0), so Lite's screen is a file of its own, `lite/resources-base/settings/settings.xml`, on
Lite's resource path alone, and Premium's lists all thirteen in §15.1's order.

### 15.5 The licence's full text

**Decided (owner, 2026-12-06, #66, picked in a mock).** The licence's full text is on the watch too,
in every edition, so that the build carries the font's copyright notice (§15.4) and the licence, as
the SIL Open Font License's condition 2 asks of each copy and OFL FAQ 1.20 of an app. The owner's
picks: the way in is the About page's last line, *Select: full text*, in white `FONT_XTINY` after a
gap; up and down turn a page; a scroll bar as well as the arrows.

- **The way in.** On the About page, *select* (the START/ENTER button, and a tap on a touch screen,
  which `BehaviorDelegate` sends as select) pushes the licence page, wherever the About page is
  scrolled; *back* pops it, and the About page comes back where it was (it keeps its offset while
  hidden, and lays its lines out again). On the About page a tap did nothing before (select was
  swallowed); swipes scroll it, and still do.
- **The text** is `resources/fonts/OFL-SairaSemiCondensed.txt` word for word, from the copyright line
  to the disclaimer: each paragraph's hard line breaks rejoined with single spaces, the dashed rules
  left out. It is 23 blocks, one string resource each, `Licence01` to `Licence23` in
  `resources/strings/licence.xml`, shared by every edition: a paragraph's all-capital first line
  (`PREAMBLE`, `DEFINITIONS`, `PERMISSION & CONDITIONS`, `TERMINATION`, `DISCLAIMER`) is a block of its
  own, a heading, grey (`0xAAAAAA`), and white on a 64-colour MIP screen, where the text's grey is
  the headings' (owner, 2026-12-06: so that they stand out; `About.pageColourOf`); the title line,
  `SIL OPEN FONT LICENSE Version 1.1 - 26 February 2007`, is white; the rest is a note's light grey
  (`0xD0D0D0`, `0xAAAAAA` on MIP). The About page's labels stay grey on MIP. The kind is read from
  the text (`Licence.kindOf`). A gap of 0.45 of `FONT_XTINY`'s height goes between blocks, not
  between a heading and its paragraph. Every line is `FONT_XTINY`. `make check-fonts`
  (`tools/check-font-config.py`) fails unless the strings, in order, are the file's blocks so made,
  and unless `Licence.ids()` loads them all in order.
- **The column** is the About page's: the window from 0.15 to 0.85 of the height, the chord less 0.04
  each side, the greedy wrap with the break after `@` or the last `.` that fits (`TextColumn`).
- **Turning a page.** *Up* and *down* (`onPreviousPage`, `onNextPage`, and the swipes) move the text
  by `(floor(window / line) - 1) × line`, a line at least, clamped at both ends: the last line in view
  stays in view. On the epix Pro (Gen 2) 47 mm that is 248 px of a 292 px window, 8 lines. The
  arrows are the About page's, drawn by the same `About.draw`.
- **The scroll bar**, while the text scrolls: on a round screen an arc along the right edge, 60°
  centred on 3 o'clock, at half the screen less `max(3, 0.012 × S)` from the centre, `S` the
  screen's shorter side, `max(2, round(0.008 × S))` wide. The track is `0x333333`, or on a 64-colour
  MIP screen the palette's nearest, `0x555555`; the thumb is the arrows' grey, as long as the window's
  share of the text (8 % of the arc at least), and moves from the arc's top end at the top of the text
  to its bottom end at the end. The watches' `Dc` has no line caps, so the ends are square. **On a
  rectangular screen** (the Venu Sq 2), as the About page's column takes the rectangle as it is (the
  width less the margins), the bar is a straight line at the same distance from the right edge,
  centred on its middle, as long as the arc's chord (its radius).
- **Memory.** The whole text is about 4.2 KB, more than the development build can spare with the
  settings open (§15.2, §16.7), so the page never holds it. When it is first drawn after it is shown,
  it loads each block in turn, wraps it, keeps only its line count, its kind and its top, and lets the
  string and its lines go: three arrays of 23 numbers, and the 23 ids. Each draw loads and wraps again
  only the blocks that reach into the window (two or three) and drops them after. Hidden, the page
  lets everything go; under it the About page holds nothing either (§15.4). The code is the larger
  cost, since all code is in the face's memory all the time: the licence page is the About page's
  view, delegate, layout and drawing, given the licence's blocks (`AboutView` with `licence`), which
  the About page now shares, keeping no text either. `--build-stats` (release, `epix2pro47mm`):
  the foreground 1,607 bytes more code and 450 more data in every edition than `dev-0.1.0` with the
  About page (Lite and Premium 58,944 to 61,001 bytes; the development build 85,886 to 87,943),
  about 2 KB less free at every moment; the
  background 18 bytes more; the `.prg` 6.5 KB larger, the text being in it. A licence page of its own
  beside the About page's (its own layout, drawing, view and delegate) cost 3,650 bytes, which is
  why the two share one.
  Measured in the simulator (`epix2pro47mm`, 2026-12-06) as §15.4's figures were, with probe builds
  of the development build that print the free memory at each of the face's updates, after the plot's
  update; each run on a freshly started simulator, at `24680b2` (the white headings on MIP came
  after, 63 bytes more).

  *The settings and the licence page, as Lite* (the menu and the About page at the 4th update, the
  licence page at the 5th, then every turn of it; the plot drawn while its data was still filling).
  This probe's own code takes about 1.1 KB more than the next one's, so the face alone would have
  about that much more at every moment; the differences between moments hold:

  | Moment | Free | Below steady |
  |---|--:|--:|
  | Steady, at an update | 10,352 | |
  | The menu open | 8,016 | 2,336 |
  | The menu and About, after its first draw (lowest while it was laid out) | 6,656 (6,336) | 3,696 |
  | The menu, About hidden under the licence page | 7,248 | 3,104 |
  | The licence page counted (1,040 held) | 6,216 | 4,136 |
  | Lowest while the licence page counts its blocks | 4,288 | 6,064 |
  | Lowest over every turn of the licence page | 5,024 | 5,328 |

  The lowest moment is the licence page's first draw, while `TextColumn.wrap` breaks up its longest
  paragraph (591 characters): the string, the rest of it as it is cut, and the lines. **Since #95**
  the wrap walks the text by index and copies out only the word at hand, looking for the next space
  16 characters at a time (`TextColumn.SPAN`), so no copy of the rest is made at each word. On the
  watch (the development build, 2026-12-06) the page crashed in the wrap, the text being wrapped
  `null` there (#95); a second run of the same build, with the free memory logged, opened the page
  without crashing and logged 1,696 to 3,056 bytes free while the licence was laid out. Which
  allocation failed in the first run is not confirmed. Not reading a
  long block's characters to tell its kind (`Licence.HEADING_MAX`), and letting a block's text and
  lines go before the next is loaded, did not move it (6,064 below steady before and after: it is
  inside the wrap). The floors (`RecorderSource.REBUILD_FREE`, `RecorderIO.MIN_FREE`, 8,192) do not
  apply while the face waits under a view of the settings (§15.2); if it updates again after
  `COVER_BOUND`, a rebuild waits and a page write is skipped below them. Drawing a turn keeps nothing
  (the same free before and after); `onHide` gives everything back.

  *A Week rebuild, as Premium* (the edition switch and the period set by the probe, no settings
  open), against `dev-0.1.0` with the same probe, before this PR. The page's code takes the same
  2,488 bytes from every moment:

  | Moment | Before | With the licence page |
  |---|--:|--:|
  | Steady, Last 24 h, the plot drawn with data | 11,536 | 9,048 |
  | During the Week rebuild (33 updates, the plot held) | 7,616 | 5,128 |
  | Steady, Week, after it | 11,416 | 8,928 |

  The rebuild started at once both times (no wait for memory). **During a Day or Week rebuild in
  the development build, the face's own page writes are skipped**: the free memory at its updates is
  under `RecorderIO.MIN_FREE` for the rebuild's 34 updates (it already was before this PR, 576 bytes
  under; now 3,064 under). A skipped write is counted (`skipped`, screen 14), its lease let go, and
  the background service keeps recording meanwhile (§16.4), and nothing crashes;
  the face's recording resumes after the rebuild, at 736 bytes above the floor (Week, Premium). The
  Week rebuild was measured; §16.7 gives a Day rebuild's dip as similar. The simulator had a few
  hours of history, so the plot's data, and the steady figures, are lighter than on a worn watch.
  Lite and Premium store builds carry about 27 KB less code (`--build-stats`: 61,001 against
  87,943), so the same moments leave them about 27 KB more and the floors are not in reach; their
  figures were not measured here.

  *#95: a lighter rebuild and wrap, in every edition.* The plot data's counts are bytes (§16.7), the
  rebuild keeps one bucket's sum (§16.7, *Memory*), and the wrap copies no rest. The code is 255
  bytes more in every edition (`--build-stats`, release, `epix2pro47mm`: Lite and Premium 61,523 to
  61,778 bytes; the development build 88,465 to 88,720); what it frees is in the data the face holds:
  by the arithmetic, about 0.7 KB at every moment (one plot data), about 2.2 KB more during a
  rebuild, more while the plot data is copied before a slide, and the rest of a 591-character text
  at each word wrapped. Measured in the simulator (`epix2pro47mm`, 2026-12-08, freshly
  restarted, so a store of a few hours), the development build as Premium, with probe builds (debug,
  as `make build` makes them) whose own code takes about 1.9 KB from every figure (93,040 bytes
  against 91,184), before (`dev-0.1.2`) and after:

  | Moment | Before | After |
  |---|--:|--:|
  | Steady, Last 24 h (two runs) | 7,200 / 7,024 | 7,608 / 7,432 |
  | The menu open (4,384 below steady) | 2,816 | 3,224 |
  | The menu and About, lowest while laid out and drawn | 920 | 1,352 |
  | The menu, About hidden as under the licence page (5,720 below steady) | 1,480 | 1,888 |
  | The menu closed | 6,224 | 6,632 |
  | The licence's blocks wrapped one by one, no menu: lowest (the disclaimer, 591 characters) | 4,536 | 4,968 |
  | The menu, About and the licence page | crashed | crashed |
  | Lowest at an update while *Week* rebuilds; steady on *Week* after | 8,008; 8,896 | 8,416; 8,544 |

  So about 410 bytes more at every moment (0.7 KB of data less, 255 bytes of code more). The
  licence page still does not fit over the menu in the development build: from steady, the menu and
  the hidden About page take 5,720 bytes, and laying the licence out about 2,400 more, the
  disclaimer's text and its 31 lines at once (the lines dominate: the wrap's rest copies are gone,
  and the lowest the probe sees inside the wrap moved little, 2,040 to 2,016 below), plus the counts
  it keeps. Before, the page failed with the watch's `Unexpected Type Error` in `TextColumn.wrap`;
  after, with `Out Of Memory`. The *Week* figures do not show a rebuild's dip: with a store of a few
  hours the rebuild ends within its first update, before the probe reads; the 34-update rebuild of
  the table above needs a fuller store.

  *#95, the owner's four choices (2026-12-08):* `make sideload` makes a release build (`-r`; the
  development build 86,829 bytes, against 90,913 for the debug build sideloaded until then); the
  About and licence pages are counted and drawn a line at a time (`TextColumn.walk`, `count`,
  `AboutLayout.drawBlock`), so no block's lines are held; the plot's log line (`DevPlot`) and
  screens 1 and 13 left the development build. Measured in the simulator (`epix2pro47mm`, freshly
  restarted, 2026-12-08), the development build as Premium, with the probe that now holds only the
  views and delegates the view stack holds and turns the licence a page an update. The probe's own
  code takes 2,133 bytes from every figure in a debug build and 1,897 in a release one:

  | Moment | Before (`dev-0.1.2`, debug) | After, debug | After, release (`-r`, as sideloaded) |
  |---|--:|--:|--:|
  | Steady, Last 24 h | 7,032 | 10,144 | 12,792 |
  | The menu open | 2,616 | 5,680 | 8,328 |
  | The menu and About, lowest while laid out and drawn | 792 | 3,904 | 6,552 |
  | The menu, About hidden under the licence page | 2,008 | 5,072 | 7,720 |
  | The licence page over both: lowest while counting | crashed | 2,800 | 5,448 |
  | The licence page: lowest over its 26 turns | | 2,816 | 5,464 |
  | All closed | | 9,592 | 12,240 |

  So the licence page opens over the menu: at its lowest 5,448 bytes free in the release build the
  watch gets, about 7.3 KB without the probe; before, it crashed (`Unexpected Type Error` in the
  wrap, as on the watch). The menu takes about 4.4 KB. Hidden, the About page holds 608 bytes over
  the menu alone (its view, its delegate and what the system keeps for a view on its stack): the
  1,336 measured before was mostly the probe's own reference to the page's layout, which
  `AboutView.onHide` lets go. The watch's steady figure is lower than the simulator's (a heavier
  plot), so the margin there is less; the owner checks the page on the watch. The release build of
  `dev-0.1.2` and the *Week* rebuild were not measured: the simulator stopped answering after the
  release probe.
- **As built (#66)**: `source/Licence.mc` (the blocks' ids and kinds, the turn, the thumb and the
  bar), `resources/strings/licence.xml`; in `source/About.mc`, `AboutLayout` with `licence` (counts,
  no text, for both pages), `About.draw` (the bar on the licence page), `About.licence` and
  `AboutDelegate.onSelect`. Tested by `LicenceTest`: the blocks and their kinds, the first the About
  page's copyright line; the turn and its clamp, through the view and its delegate; the thumb's
  length and position; every block wrapped within the column, every word kept, as counted, on the
  watch's own screen with its own fonts and on every family with them scaled as `AboutTest` scales
  them; the drawing into a recorder (the first and last lines, only the blocks in the window, the
  clip, the arrows, the bar's arcs or lines, MIP's colours). `AboutTest.theLastLineLeadsToTheLicence`
  checks the About page's new last line and that select's page is the licence's (a test cannot push
  a view).

## 16. Recording, storage and retention

The four periods need up to a week of heart rate. The system keeps a history of its own, modelled as
**360 samples, one a minute: 6 hours**, on the epix Pro and 65 other definitions, and 48 hours on
ten **[def]**; the real depth and interval are **[measure]**, and one forum author reports a sample
every two minutes **[report]**. The history goes back only to the last power cycle **[doc]**. So
the face keeps its own recording and fills it by **copying the system's history before the system
forgets it** (`design/recording.md`), from the face while it runs and from a background service
while it does not.

This section is the design's own: the notes leave it open. Each decision is numbered, with its
reason and with what a measurement could overturn. It also answers three defects a review found in
the first recorder of `design/recording.md`; §16.10 says how.

### 16.1 The decisions

| | Decision | Reason | A measurement that could overturn it, and what would change |
|---|---|---|---|
| **R1** | **The recording is one byte per minute: the heart rate, 0 for no sample.** No buckets, no band counts, no histogram are stored. | Bands are a setting and the zones are the wearer's, so anything counted into bands at recording time goes stale. From the minutes, every band scheme, both ranges, any bucket length and the low, average and high follow exactly. It is also the smallest form that can do so (§16.3), and a minute written twice is the same minute, so the recorder needs no counting rule. | If building the plot's data from the minutes costs too many instructions on `fr255` (§20, work per call): build over more updates (§16.7 already does), before any change of format. |
| **R2** | **Minutes are kept in pages of 6 hours**, each its own storage value. | `Storage.setValue()` rewrites a whole value **[doc]**. Six hours is the system's depth, so a run touches two pages at most and usually writes one value of 372 B, where a ring per period is 3.3 to 4.7 KB a write. A damaged page costs 6 hours, not the whole recording. | If a write of 372 B proves slow enough to show (§20, time per write): flush less often than every 5 minutes; the system's history covers the difference. |
| **R3** | **Buckets are a matter of drawing: 15 minutes for the day and the last 24 hours, an hour for the week, a minute for the hour**, as in the approved mock, not the 5 and 30 minutes of `design/recording.md`. | At 0.712 s the plot is 296 px at 416 and 185 px at 260: 96 buckets are 3 px and 1.9 px bars; 288 would be 1 px bars with no gaps at 416 and less than a pixel at 260. On the gauge, 96 buckets are 9.8 px of arc each. Since R1 stores minutes, this is a constant of §7, not a property of the store. | None needed: the owner can ask for other lengths at any time and no stored byte changes. |
| **R4** | **Lite keeps 24 hours. Premium keeps a week.** Each edition keeps exactly the longest period it can show. | The retention rule (R6), the data statement (§17) and the developer agreement's "not longer than needed" (`design/user-data.md`). Lite and Premium are separate store apps, and storage belongs to the app **[assumed]**: a week kept by Lite would most likely never reach Premium, so it would be kept for nothing. | If Lite's storage turned out to be readable by Premium (it cannot be tried before Premium exists): still no, unless the owner decides that an upgrade should start with a full week and the statement says so (§21). |
| **R5** | **One recorder, one schedule, for everything the edition keeps**, whatever plot is selected. The face and the service take turns by leases (§16.4). | There is one store, so there is no ring that only a selected plot keeps current. | If one process does not see the other's lease at once (§20): the loss is bounded in §16.4's table; nothing changes. |
| **R6** | **Nothing older than the edition's longest period is kept: minutes are erased as they leave the window**, at every run, not when their page happens to be reused. | So that "at most 24 hours" (or 7 days) is true at the end of every run, page boundaries included (§16.5), and can be stated (§17). | — |
| **R7** | **A minute is written once**: a run sets a byte only if it is 0. | A stopped or repeated run then changes nothing, two runs that saw different minutes add up, and it does not matter whether the system returns the same value for a minute twice **[assumed]**. | — |
| **R8** | **The hour plot (Premium) is drawn from the same store**, not read from the system at draw time. | One data path for all four periods. `design/recording.md` reads the hour from the system instead and stores nothing for it; here the hour is the last 60 bytes of a store that exists anyway. | — |
| **R9** | **One sample is one minute.** | The definitions say 60 s **[def]**. | If the watch records every two minutes **[report]**, [measure]: every other byte stays 0. The timeline's 15-minute and hourly means are unaffected; the hour plot's buckets become 2 minutes; the distribution's durations and its top label are multiplied by the measured interval. The store does not change. |
| **R10** | **Every watch is treated as a 6-hour one**: a read is capped at 360 samples. | The 48-hour history is unmeasured, has acknowledged defects on the Venu 2 **[report]**, and 2,880 samples in one call is at the edge of the watchdog (`design/system-heart-rate.md`). | If the watch's depth is under 6 hours: the background interval (R11) shrinks to a third of it. A read of 360 is 55 % of `fr255`'s watchdog in the simulator (§16.4, *What it costs*); if the watch shows more: the walk is continued over two updates. |
| **R11** | **A background service copies the history every 2 hours** while the face is selected but not running. Provisional (§21). | Without it, any stretch off the face longer than the system's depth is a gap. Two hours is a third of the assumed depth: two runs in a row may be missed. | If the history cannot be read in a face's background process (§20): no service, and the gaps are accepted. If it can, but an activity leaves a hole in the history **[report]**: the service samples the current value once per run during an activity, as one minute. |
| **R13** | ***Record history* off stops the copying and nothing else**: retention goes on, so what is stored ages out within the edition's period; *Clear history* erases it at once. Turning it on again erases nothing either: it sets the **copy** floor, not the keep floor (§16.2). The switch's last seen state is stored, and the face and the service both act on it (§17.3). | The switch is the wearer's way to withdraw without uninstalling (`design/user-data.md`, option D). The copy floor keeps the time it was off from being copied afterwards from the system's history. | If the service cannot read the settings, or reads them late (§20, §17.4): storage already overrules the property for what was set on the watch; a change made on the phone then takes effect when the face next runs. |
| **R12** | **If the system's history is not usable in a watch face at all**, the face records by sampling: at the first `onUpdate()` of each minute it writes the current heart rate into that minute's byte. | The fallback of `design/recording.md`. The store is already by the minute, so nothing else changes; the recording then covers only the minutes the face was drawn. | This *is* the overturn of the whole approach, decided by check A of §20. |

### 16.2 The store

`Application.Storage`, never `Properties` (settings are synchronised to the phone). All times are
UTC minutes since the epoch, so a change of time zone or of daylight saving moves nothing in it.

| Key | Value | Size |
|---|---|---|
| `"v"` | The layout version, a `Number`. 1 in 0.1.0. | a few bytes |
| `"p0"` … `"p4"` (Lite), `"p0"` … `"p28"` (Premium) | A **page**: a `ByteArray` of 372 bytes. | 372 B each |
| `"k"` | The **keep floor**: no minute before it is kept, and so none is copied either. A `Number`, set by *Clear history* (§17.2) to the minute after the one it happens in; absent until then. | a few bytes |
| `"c"` | The **copy floor**: no minute before it is copied from the system's history, though what is stored stays. A `Number`, set when *Record history* is found on again (§17.3), to the minute after. | a few bytes |
| `"t"` | The **erasure count**: a `Number` raised by one, and written, **before** anything is erased from the pages (§16.5), and before a rescan fills a minute behind the cursor (§16.4, #104). Whatever was worked out from the pages carries the count it was worked out under, and is only good while the two agree (§16.7). | a few bytes |
| `"o"` | **Off since**: the minute at which a run first found *Record history* off. Absent while recording is on. | a few bytes |
| `"q"` | 1 when a *Clear history* asked for through the property has been carried out and the property may still read as set (§17.4). | a few bytes |
| `"d"` | 1 once a read has found more than one entry a minute in the system's history: every read then asks for 360 (§16.4, step 4). | a few bytes |
| `"w"` | *Record history* as last set **on the watch**, 1 for off and 2 for on, until the property is known to be saved with that value (§17.4). | a few bytes |
| `"f"`, `"b"` | The **leases** of the face and of the service (§16.4): the minute and second of its last run, 0 when released. | a few bytes |
| `"m"` | The **plot data** of the selected period as the face last had it (§16.7): a `ByteArray` of 16 + n + 512 bytes. | 624 B in Lite, up to 696 B |
| `"r"` | Premium only: for each page slot, **the page number it speaks for** (its low 16 bits) and that page's lowest and highest stored heart rate: 4 bytes a slot, for the range arc's adaptive ends (§12, §16.7). | 116 B |

That a `ByteArray` can be stored at all rests on the `Storage.ValueType` typedef alone: the prose
list in *Persisting Data* does not name it **[doc: the typedef only]**, **[measure]** (§20). If it
cannot, a page becomes an `Array` of 93 `Number`s holding four bytes each, about 480 B in memory,
and nothing else changes.

A page holds the 360 minutes of one UTC quarter of a day. Page number P = floor(minute / 360); it is
stored under slot P mod `PAGES`.

| Bytes | Field | Meaning |
|---|---|---|
| 0 to 3 | `page` | P, unsigned, big-endian. |
| 4, 5 | `from` | Minutes of this page before this offset (0 to 360) have been erased by retention (R6). |
| 6, 7 | `upto` | The system's history has been taken in up to this offset (0 to 360): the **cursor**. It lives in the page it describes, so one `setValue()` writes the minutes and the cursor together. |
| 8 to 367 | `bpm[0…359]` | The heart rate of each minute, 1 to 254; 0 for none. A sample above 254 is stored as 254. |
| 368 to 371 | `from`, `upto` again | The same two values as bytes 4 to 7: the integrity check. |

**Every page loaded is checked** before anything is read from it:

| Found in the slot | Treated as |
|---|---|
| Nothing | Absent. |
| A `ByteArray` of 372 bytes whose `page` is the P asked for, whose bytes 368 to 371 equal bytes 4 to 7, and whose `from` and `upto` are at most 360 | The page. |
| The same, but with another `page` | **Stale**: another page's remains. Absent for the reader; the sweep and the trim decide whether it is deleted (§16.5). |
| Anything else: not a `ByteArray`, another length, the two copies differing, an offset over 360 | **Damaged**: `"t"` is raised, then it is deleted, and it is absent. What is lost is that page's minutes older than the system's history still holds, at most 6 hours of the recording; the next run fills in the rest. |

The two copies of `from` and `upto` catch a value cut short or written in order and stopped
part-way, since nearly every write changes one of them; they do not catch every possible damage,
which a checksum over the page would, at some thousand instructions a load. Whether a write can be
torn at all is **[measure]** (§20).

| Constant | Lite | Premium |
|---|--:|--:|
| `RETAIN`, minutes kept | 1,440 | 10,080 |
| `STEP`, the bucket of the longest period | 15 | 60 |
| `PAGES` | 5 | 29 |
| `windowStart`, of the longest period | (floor(now / 15) − 95) · 15 | (floor(now / 60) − 167) · 60 |

```
keepFrom = max(windowStart, "k")        nothing before it is kept
copyFrom = max(keepFrom, "c")           nothing before it is copied
```

A window of 24 hours that slides over 6-hour pages touches five of them, and a week touches 29: that
is `PAGES`. `STEP` divides 360 and the windows are aligned to it in UTC, so the minutes that leave a
window in one step always lie in one page.

### 16.3 The arithmetic

Stored (payload; the serialised size is **[assumed]** to be the payload plus a small header per
value, as in `design/recording.md`; **[measure]**):

| | Lite | Premium |
|---|--:|--:|
| Pages | 5 × 372 = **1,860 B** | 29 × 372 = **10,788 B** |
| The plot data, the range table and the small values | about 0.7 KB | about 0.9 KB |
| Of the 10 MB the definitions give an app **[def]**, enforcement **[assumed]** | 0.02 % | 0.11 % |
| Largest single value, of the 32 KB limit **[doc]** | 624 B, 1.9 % | 696 B, 2.1 % |

Against the alternatives, for the same periods, both band schemes and both ranges:

| What is stored | Last 24 hours | Week |
|---|--:|--:|
| **Minutes (R1)** | **1,440 B** (1,860 B in pages) | **10,080 B** (10,788 B in pages) |
| Buckets of the mock's lengths with the note's mask-and-sum record and a 5 bpm histogram of 40 bins (15 min: 6 + 40 B; 1 h: 12 + 40 B) | 4,416 B | 8,736 B |
| The same with 16 bands of 10 bpm and 6 zone counts, which go stale when the zones change (15 min: 6 + 22 B; 1 h: 12 + 22 B) | 2,688 B | 5,712 B |
| `design/recording.md` as revised: 5-minute and 30-minute buckets with six band counts, which cannot draw 10 bpm bands | 3,308 B | 4,712 B |

For 24 hours the minutes are the smallest of all that can draw both band schemes. For the week they
are 1.2 to 1.9 times a histogram's size and exact where a 5 bpm histogram places a zone limit to the
nearest 5 bpm; the difference is 2 to 5 KB of storage that is never loaded at once.

In memory, with the costs `design/recording.md` assumes (a `ByteArray` of n about 15 + n bytes, an
`Array` of n `Number`s about 15 + 5n) **[assumed]**, **[measure]**:

| Held | Lite | Premium | Of the limit **[def]** |
|---|--:|--:|--:|
| The plot data while the face runs (§16.7): bucket means, a count per bpm, the band counts | 111 + 1,295 + 110 ≈ **1.5 KB** | 183 + 1,295 + 110 ≈ **1.6 KB** | 1.2 % of 131,072 |
| A run of the recorder, at its peak: the two newest pages, 2 × 387 B, and 387 B more if a write needs a second copy | **1.2 KB** | 1.2 KB | 0.9 % of 131,072 |
| The face's data at its peak | about **2.7 KB** | about 2.8 KB | 2.1 % of 131,072 |
| The background service's data at its peak | **1.2 KB** | 1.2 KB | 1.8 % of 65,536 |

The pages are never all in memory: a run holds two, the retention step one, a rebuild one at a
time. These shares exclude the code, the fonts, the menu and the plot's buffer (§16.8), which are
unknown until they exist. `design/recording.md` puts its rings' peak in the face at 8 to 13 KB.

Written, if the face were on screen all day: 288 runs of one page and 96 retention writes in Lite,
about **143 KB a day**, and as much again in small values (the lease at every run); in Premium 288
and 24, about 116 KB, or 545 KB with the hour plot selected (a run a minute).
`design/recording.md`'s rings write about 1.2 MB.

### 16.4 The recorder

One routine, the same code in the face and in the background service (annotated `(:background)`).
`now` is the current UTC minute, P = floor(now / 360). **No write starts from a copy held from an
earlier run**: every page a run writes, it has loaded from storage in the same run.

**0. Take the turn.** The face and the service never work on the store at once (the writer protocol
of `design/recording.md`, adapted):

1. *Announce, then look.* The run writes its own lease with the present time (`"f"` for the face,
   `"b"` for the service), and only then reads the other's. **The service looks first as well**:
   finding `"f"` younger than 10 minutes before it announces, it exits having written and deleted
   nothing (#132, below).
2. *Give way.* The service, finding `"f"` younger than 10 minutes after announcing (the face came
   in between), deletes `"b"` and exits: the face is running and records every 5 minutes itself.
   The face, finding `"b"` younger than 30 seconds (the longest a service may run **[doc]**), does
   nothing at this update and tries again at the next.
3. *Run and release.* The service deletes `"b"` when it ends. The face deletes `"f"` in
   `onHide()` and `onStop()`, so that a service run right after it leaves is not turned away.

Because each side writes before it reads, both cannot find the other's lease clear, **provided a
`setValue()` by one process is seen by the next `getValue()` of the other** **[assumed]**,
**[measure]** (§20). A lease left by a process that was stopped expires by its age, and **a lease
dated after the present moment counts as expired** (the clock was set back): otherwise it would
hold the other side off for as long as the clock was moved.

*Why the service looks first (#132).* On 2026-12-09 the face's stored pages went back to an older
version eleven times, found at a start of the face or at its first run after a service run. Every
service run logged that day had given way to the face, and still wrote: its lease, written and
deleted, and, since the watch ran the development build (`964fa7c`), the development service's own
figures (its measurement screens) and a property. The cause is not known (Garmin's forum reports
`Application.Storage` seen differently by an app and its background process). It did not show in
two days of the store build (2026-12-13 to 15, the owner's eye on the plot) nor in 19 hours of
logs of the development build `640e94b` on 2026-12-15 and 16, whose service writes as `964fa7c`'s
did. Looking first is defensive: in the store builds, a service run that finds the face at work,
the case of every daytime run, now writes and deletes nothing in storage. The development build's
service still stores its figures at every run, so wearing it does not test this. It keeps the
protocol's guarantee, since a service that finds the face away still announces and looks again.

**1. Version.** If `"v"` is not this build's layout version: raise `"t"`, delete `"m"` and `"r"`,
delete every page, and **last** set `"v"`. Stopped anywhere before that last write, the next run
finds the old version and does it all again. **The floors, `"o"` and `"q"` are kept**: an update
must not undo an erasure. (0.1.0 has nothing to convert.)

**2. The switches** (§17.2 to §17.4), in the face and in the service alike. `fresh` is true in
every run of the service, and in the face's first run after it starts: the runs in which a property
is read as it was last saved.

```
if fresh and clearHistory is not set and "q" is present:  delete "q"       a stale acknowledgement
if fresh and "w" is present and recordHistory agrees with it:  delete "w"  the property is saved
record = "w" is present ? ("w" == 2) : recordHistory

if clearHistory is set and "q" is absent:
    clear (§17.2); then "q" = 1; then, in the face, clearHistory = false
if record is off:
    if "o" is absent: "o" = now
    go to step 8                              nothing is read or copied; retention goes on
if record is on and "o" is present:
    "c" = now + 1; then delete "o"            nothing from the time it was off is ever copied
```

The order within each line is the order of the writes, and each is safe to be stopped in: `"o"`
is written before a run that copies nothing, and `"c"` before `"o"` is removed, so a run stopped
between the two finds `"o"` again and only sets the copy floor later. Neither switch erases
anything by itself. Why `"q"` and `"w"` exist, and every interruption between two of these writes,
is §17.4.

**3. Cursor.** The cursor is the first minute not yet taken in; `upto` is its offset. Load pages P
and P − 1 (checked, §16.2). The cursor is the largest of (first minute of the page + its `upto`)
over those of the two that are present; now − 360 if neither is. Then: not earlier than now − 360
and not earlier than `copyFrom`. **It is at most now + 1**, which is where it stands when the
current minute's sample has been taken in. If a page puts it later than now + 1 (the clock was set
back), `"t"` is raised, then that page's bytes after `now` are set to 0 and its `upto` to the
offset of `now`, the page is written, and the cursor is `now`.

**4. Read.** `SensorHistory.getHeartRateHistory({ :period => count, :order =>
SensorHistory.ORDER_NEWEST_FIRST })` with count = now − cursor + 2 (so at least 1), at most 360, and 360 whenever `"d"` is set: a `Number` of
entries, never a `Duration`, never without a cap (R10). Walk the samples newest first; for each,
the minute is floor(`when` / 60). Ignore the iterator's index, `getMin()` and `getMax()`
(`design/system-heart-rate.md`).

- A sample with no `when` is skipped.
- A sample later than `now` is skipped **altogether**: it is not placed, it does not count towards
  N, and it does not count as reaching anything. (After a clock correction the history can hold
  entries stamped with the old, later time.)
- **The walk has reached the cursor** when it meets a sample whose minute is before the cursor, or
  when the iterator ends before `count` entries. It stops there.
- **If it has not reached the cursor and count was under 360**: the samples read are placed and the
  cursor does not advance. If two of the samples read share a minute (the history holds more than
  one entry a minute, so the newest `count` entries did not go back far enough), `"d"` is stored,
  so that the next run and every later one asks for 360; otherwise the entries were stamped after
  `now` (the clock set back) or carried no time, nothing is stored, and a later run, asking for more,
  reaches the cursor. The read is not repeated in the same call: two walks in one call could pass
  `fr255`'s watchdog (below). After a read of 360 the walk counts as having reached as far as the
  design goes (R10), and a read of 360 in which no two samples share a minute deletes `"d"`: the
  history is back to one entry a minute. (As built, #15: the first version stored `"d"` for any
  read that fell short, so a clock set back left every later read at 360.)
- **N is the minute after the newest sample at or before `now`**, valid or not: a sample whose
  value is `null` (or 255, the older call's marker) stores nothing, but its minute counts as taken
  in. So N is at most now + 1, and the cursor never passes it. If the walk saw no sample at or
  before `now`, there is no N and nothing advances.

**5. Place.** For each valid sample whose minute is at or after the cursor and at or after
`copyFrom`, in the page it belongs to (P or P − 1; an absent page starts as 360 zeros with `from`
= 0 and `upto` = 0): **if the minute's byte is 0, set it** (R7). A minute before the cursor is
written only by a rescan, below.

**The rescan (#104, #107).** The system's history is not final either: on the owner's epix Pro
(Gen 2), 2026-12-09, entries written without a value just after the watch came off its charging
cable got their value one to two hours later, behind a cursor that had passed them
(`design/activity-history.md`, section 2). A recorded activity's minutes were all in the history at
the face's return, for both activities that day; whether they are there during the activity is not
measured. On 2026-12-07 the minutes of three activities stayed blank in the record until a rescan
filled them on the watch (#104); why is open (`design/activity-history.md`, section 3: a stored page
going back, #132, fits part of it). And a page that goes back (#132) leaves minutes behind the
cursor empty. A run from the cursor never sees such minutes again. A **rescan** reads as if the
cursor were now − 360 (or `copyFrom`, if later): count 360, every valid sample at or after that
minute placed into a byte still 0. R7 holds, so nothing stored changes, not even a minute the
history no longer has a value for; nothing before `copyFrom` is filled, so neither a clearing nor a time with
Record history off is undone. Steps 6 and 7 are as for any run. The service rescans at every run;
the face at its start, when shown again 10 minutes or more after its last rescan (an activity is
longer; a glance at a widget is not, and a rescan walks 360 samples), at least every hour on screen
(on 2026-12-09 the hourly rescan is the one that found late values after the cable), and at once after
the clock was set back. A rescan that read samples is not due again before those times even if its
write was refused, so that a face short of memory does not walk 360 samples at every run. A rescan
that fills a minute before the cursor the run started from **raises `"t"` before it writes**, as an
erasure does (§16.5). The face's own rescan hands the minutes it filled (a bit each, 45 bytes) to
its plot data, which adds them in place and takes the new `"t"`, so the plot is not blanked for a
rebuild; a plot data that cannot (a rebuild under way, or anything else moved `"t"`) and a face's
alive while the service rescans are built again (§16.7).

**6. Advance**, only if the walk reached the cursor and N is later than the cursor. N − 1 is the
newest sample's minute, so the test is on N − 1, not on N:

```
if N − 1 ≥ first minute of P:              the newest sample lies in page P
    upto(P) = N − first minute of P
    if page P − 1 is present or was written to: upto(P − 1) = 360
else:                                      the newest sample lies in page P − 1
    upto(P − 1) = N − first minute of P − 1
```

So the cursor moves on whichever page the newest sample lies in, and a run just after a page
boundary does not read the same samples again. At the boundary itself: a newest sample in the last
minute of page P − 1 gives N = the first minute of P, the second branch, and `upto`(P − 1) = 360;
one in the first minute of P gives `upto`(P) = 1.

**7. Write** page P − 1 if it changed, then page P if it changed: one `setValue()` each, the older
first; in Premium then `"r"` (§16.7). **If the slot of either held another page's remains** (stale,
§16.2: in Lite, the page of a day before, whose last minutes may still be counted by a plot data
that has not been slid since), writing over it erases them: `"t"` is raised first, as for any
erasure (as built, #15).

**8. Retain** (§16.5). In the face, the plot data is brought up to date between steps 7 and 8
(§16.7), because retention erases bytes the plot data still has to take off; and while the plot
data is being rebuilt, this step waits for the rebuild to finish (§16.7).

**When it runs.**

- In the face: at start, at `onShow()`, and at the first `onUpdate()` of every fifth minute of the
  hour (:00, :05, …); with the hour plot selected (Premium), at the first `onUpdate()` of every
  minute. In every display mode, the display off included, and before drawing; never while the
  settings cover the face (§15.2, #78). Whether `onUpdate()`
  comes at all with the display off is **[measure]**; the background service covers it if not.
- In the background (R11): a temporal event every 2 hours, registered at start when none is
  registered (`Background.registerForTemporalEvent(new Time.Duration(7200))`; the minimum is 5
  minutes and a service is stopped after 30 seconds **[doc]**). The service runs the routine, with
  the full sweep of §16.5, and ends with `Background.exit(null)`. It runs only while this face is
  the selected one **[doc]**.
- **The service is best effort.** The system may delay an event or stop the service to free memory
  **[doc]**, and it gives way to the face. A run that does not happen is not made up: once the
  system's history has rolled over, that stretch is a gap. With a run every 2 hours a single missed
  one is covered by the next.

**Stopped, raced or damaged: what is left, and what is lost.**

| Case | State left | Next run | Lost |
|---|---|---|---|
| Stopped before any write | As before. | Reads from the same cursor and sets the same bytes. | Nothing. |
| Stopped after page P − 1, before page P | P − 1 written with its own `upto`; P as it was. | The cursor is the larger of the two: the same minutes are read, and those already set are skipped. | Nothing. |
| Two runs each saw different minutes of one bucket | Both sets of bytes are in the page. | Nothing to do: a bucket is worked out from its bytes when drawn. | Nothing. |
| The face and the service want the store at once | The leases let one go. | The other runs later. | Nothing; a run is put off by an update, or by 2 hours for the service. |
| Both run in spite of the leases (the assumption above fails) | Each loaded the same page and read the same stretch of history seconds apart; the later `setValue()` wins whole, with the `upto` that belongs to it. | — | At most the minute that left the system's history between the two reads, and only in a run that reaches its far end. |
| A write was torn | The page fails its check. | It is deleted and filled again from the system's history. | That page's minutes older than 6 hours: at most 6 hours of the recording. |
| A minute the system has dropped (older than its depth, or before a restart of the watch) that no run had copied | Its byte stays 0. | — | That minute: a gap. This is the limit of copying, not of the format. |
| The history holds more than 360 entries for the stretch since the cursor | The newest 360 are placed. | — | The older part of the stretch (R10). |

**That a `setValue()` is all-or-nothing is not documented, and the design does not rely on it**:
the page's check detects a write that stopped part-way, at the price above. A lease, a floor or
`"o"` is a single `Number`: a damaged lease can at worst delay a run; the floors are written only
by *Clear history* and by the switch.

**What it costs.** A normal run reads about 7 samples and writes one 372-byte value and a lease. A
run after six hours away reads 360 and writes two, and so does a rescan (#104): every service run,
the face's start, its return after 10 minutes or more, and once an hour on screen. A walk of the history costs **170 to 190
instructions a sample, about 65,000 for 360 samples: 27 % of the 240,000 a call may run on the epix
Pro and every product but one, and 55 % of `fr255`'s 120,000** (measured in the Connect IQ simulator for the development build (PR #33), not on a watch; the
development build's loop does more per sample than the recorder's will, so the recorder's own
figure is still to measure, §20). So:

- a read of 360 fits one call on every product, `fr255` included, but not twice, which is why a
  read is never repeated in the same call (step 4);
- **an update's budget is 60,000 instructions**, half of `fr255`'s watchdog, for everything the face
  does in one `onUpdate()`. A run that reads more than 180 samples takes it whole: in that update
  the face does the recorder's steps 0 to 7 and nothing else, and the plot data (§16.7), retention
  (step 8) and the plot's drawing follow at the next update;
- the read cannot be split by asking for less, because a `Number` period means the *newest* N. If
  the watch shows a higher cost than the simulator, the face keeps the iterator and continues the
  walk at the next update, 180 samples at a time, as the development build's full walk did (an
  iterator kept across updates stays valid in the simulator; on the watch **[measure]**), and the
  service reads what it can.

### 16.5 Retention

Rule (R6): **when a run has finished, no stored byte holds a heart rate of a minute before
`keepFrom`.** It is enforced by erasing, not by ignoring. `keepFrom` is at most `RETAIN` back and
moves on by `STEP`, so the oldest minute kept is under 24 hours old (a week in Premium) at every
run, and older than that between runs by no more than the time since the last one: 5 minutes while
the face is on screen, 2 hours while only the service runs, and without limit while another face is
selected (below).

With Pk the page that contains `keepFrom` and off its offset in that page:

- **Trim**, at the end of every run, face or service. If either step below has something to
  erase, `"t"` is raised and written first:
  1. Page Pk: if its `from` is less than off, set the bytes before off to 0, set `from` (both
     copies), and write the page.
  2. Page Pk − 1: if its slot holds it, delete it (`Storage.deleteValue()`). This is the step that
     makes a page boundary exact: when `keepFrom` moves onto offset 0 of a new page, the last
     `STEP` minutes of the page before are still stored, and nothing in step 1 touches them.

  That is one or two small reads per run (none for a slot the run already has in hand), and one
  write or delete per `STEP`.
- **Sweep**: look at every slot and, after raising `"t"` if there is anything to delete, delete
  whatever lies wholly before `keepFrom` or after P, and whatever is damaged. At the face's start, in every background run, after *Clear history*, and in
  the face whenever Pk is more than one page on from its last run (the face was not updated for
  hours). Between two of the face's ordinary runs Pk moves by one page at most, and the trim is
  enough.
- **Readers clip too.** The plot's data never includes a minute before `keepFrom` or after `now`,
  whatever a page holds.

**Mark first, erase second.** Every erasure in this design follows one order: the value that makes
the erasure hold (a floor) or that disowns what was worked out from the bytes (`"t"`) is written
**before** the bytes go. A run stopped between the two leaves bytes that every reader already
ignores and that the next trim or sweep removes; it never leaves a result that still counts bytes
which are gone, nor erased bytes that can come back. The cases: the trim and the sweep (`"t"`),
a damaged page (`"t"`), the clock set back (`"t"`), a layout change (`"t"`, and `"v"` last),
*Clear history* (`"t"`, then `"k"`: §17.2), *Record history* (`"o"`, `"c"`: nothing erased); and,
though it erases nothing, a rescan's fill behind the cursor (`"t"`, §16.4).

What each event does:

| Event | The face's store | The plot |
|---|---|---|
| **The face restarts** (leaving it for a widget or an app and coming back) | Kept **[doc]**. At start: sweep, then a run, which copies up to 6 hours back. | Complete if the time away was under the system's depth; otherwise a gap for the rest. |
| **The watch restarts** | Kept **[doc]**. The system's history is probably empty: "up to the last power cycle" **[doc]**, **[measure]**. | What had been copied before the restart stays. The minutes since the last run before it are lost: at most 5 minutes if the face was on screen, at most 2 hours otherwise. |
| **Another face is selected**, then this one again | Kept **[assumed]**, **[measure]**. **Nothing of this face runs meanwhile**, neither the recorder nor the service **[doc]**, so nothing is recorded and nothing is erased: the store stays as it was, growing older. On coming back, the sweep and the trim erase everything older than the window before anything is drawn, and the run copies the last 6 hours. | A gap from the last run before leaving until 6 hours before coming back. After a day away in Lite, or a week in Premium: empty but for those 6 hours. |
| **An update from the store** | Kept **[assumed]**, **[measure]**. If the update changes the layout version, step 1 of the recorder deletes the pages, keeps the floors, and the recording starts again from the system's 6 hours. | Unchanged, or 6 hours. |
| **Uninstalling** | Deleted **[assumed]**, **[measure]**. | — |
| **Lite replaced by Premium** | Not carried over **[assumed]**: Premium starts with the system's 6 hours. | — |
| ***Clear history*** | §17.2: the keep floor set to the next minute, then every page deleted. | Empty: "recording starts now". |
| ***Record history* turned off** | §17.3: nothing more is copied; the trim and the sweep go on. | What is stored stays, and shrinks from the old end as it leaves the window. |
| **The clock is set back** | The sweep deletes pages after P; in page P the bytes after `now` are erased and the cursor is brought back to `now` (§16.4, step 3). A lease from the future counts as expired. A floor that now lies in the future stays: nothing is recorded until the clock reaches it again, which errs on the side of the erasure. | The repeated time is recorded afresh. |
| **The time zone or daylight saving changes** | Nothing: the store is in UTC. | The windows are worked out again; for the day period it is a jump of local midnight, so its plot data is rebuilt (§16.7), and §7.4 applies. |

A consequence the data statement must carry (§17): the face can only delete while it is the selected
face. If the wearer switches to another face, the last day (Lite) or week (Premium) of heart rate
recorded up to then stays on the watch until the wearer comes back, clears it or uninstalls.

**Not in the simulator.** Issue #5 asks for the policy to be exercised in the mock with recorded
gaps. The simulator shows gaps and short histories (its *History* scenarios), which is what the
policy looks like on the face; it has no store, so the trim, the sweep and the floors are exercised
by unit tests on the recorder instead: a run at each page boundary, a day and a week skipped, each
row of the table above, and the off-and-on sequences of §17.3.

### 16.6 Gaps

A gap is not stored as anything: it is minutes whose byte is 0, whatever the cause (off the wrist,
another face, the watch restarted, more than 6 hours away with no service run, an invalid sample,
recording switched off). A bucket with no valid minute is empty and is drawn as §13 says. The store
does not distinguish "no sample" from "not recorded", and the plot does not either.

### 16.7 From the store to the plot

The face holds, for the selected period only, the **plot data**:

| Part | In memory | Stored in `"m"` |
|---|---|---|
| Header | the erasure count it is good for | bytes 0 to 15: the layout version, the period, the window's start (4 bytes), `upto` (4 bytes): the cursor the data reflects, a count of buckets, and the erasure count `"t"` it is good for (4 bytes) |
| The mean of each bucket, 0 for empty | a `ByteArray` of n | n bytes |
| A count of minutes per heart rate, 0 to 255, over the window | a `ByteArray` of 512, two bytes a count, low byte first (an `Array` of 256 `Number`s, about 1.3 KB, until #95) | 512 bytes, two a count |

Everything drawn follows from it: the timeline from the means; the lowest and the highest as the
first and last heart rate with a count, the average as the weighted mean, the scale of §7.3; the
bands of §9, for any scheme and range, by summing counts. So changing *Distribution bands* or
*Distribution range* reads nothing from the store.

**Invariant**: the plot data reflects exactly the stored bytes of the minutes from its window's
start up to, not including, its `upto`, **as long as its erasure count equals `"t"`**. A minute
before the cursor is written only by a rescan, which raises `"t"` first (§16.4, step 5), so nothing
is added behind its back unseen; and
nothing is erased without `"t"` being raised first (§16.5), so nothing is taken away behind its
back either. The plot data counts bytes that the slide must later take off again: if someone else
has erased them meanwhile, they can no longer be read, and the counts could never be put right.
That is what the count detects.

**In a run of the face**, after the recorder's write and **before the trim and the sweep**, at the
face's start too, with the pages the run has in hand:

0. **Check.** Read `"t"`. If it is not the plot data's count, someone else has erased since: stop
   here and rebuild. This is done in every run, not only at start: the service can run while the
   face is alive but not being updated (its lease is then older than 10 minutes), and the face must
   not depend on being told.

1. **Slide.** If the window's start has moved on: for each minute between the old start and the
   new one, take its byte off the counts, then move the means along. The bytes are read before the
   trim erases them.

   | Period | The window moves | The bytes that leave are in |
   |---|---|---|
   | Hour | every minute, by a minute | one of the two newest pages, in hand |
   | Day | at local midnight | nowhere: the plot data is emptied and starts again |
   | Last 24 hours | every 15 minutes, by 15 | Lite: page Pk or Pk − 1, which the trim loads next; it is loaded here first and handed on. Premium: the page 24 hours back, one read more per 15 minutes |
   | Week | every hour, by an hour | page Pk or Pk − 1, as for Lite |

   A step's minutes always lie in one page (§16.2). If the window has moved by more than 150
   minutes, the plot data is rebuilt instead.
2. **Add.** Each minute from the plot data's `upto` up to, not including, the new cursor whose byte
   is set is added to the counts, and the buckets it touches are worked out again from the page.
3. `upto` becomes the cursor.
4. Then the trim, and the sweep where one is due: they raise `"t"` if they erase, and the plot
   data, which has just taken those very minutes off, takes the new count as its own.

**At start**: load `"m"`, before anything is trimmed or swept. It is used only if **all** of these
hold; otherwise the plot data is rebuilt:

- it is there and passes its length and header check, for this layout version and the selected
  period;
- **its erasure count equals `"t"`**: nothing has been erased since it was last brought up to date,
  so every byte it will have to take off is still stored;
- its `upto` is not after the cursor, and at most 150 minutes behind it.

Then slide and add as above, which goes over 300 bytes at most, a single update's budget (below),
and only then trim and sweep. `"m"` is written in `onHide()` and `onStop()` and when a rebuild completes,
with the count the plot data holds at that moment.

Two absences, in Lite, at the turn of a page (times in UTC; the counts are examples):

| | What happens | `"t"` | `"m"` |
|---|---|---|---|
| 05:55 | The face is left. `onHide()` writes `"m"`: its window starts at 06:00 the day before, and it counts the minutes 06:00 to 06:15 of that day, which are still stored. | 41 | good for 41 |
| 06:05, **no service run between** | The face starts. `"m"` is good: the counts agree. **Slide first**: the window now starts at 06:15, the bytes of 06:00 to 06:15 are read from their page and taken off. Then the trim raises `"t"` and erases them. | 42 | in memory, good for 42 |
| 06:05, **a service run at 06:02** | The service's trim raised `"t"` to 42 and erased 06:00 to 06:15 of the day before. The face starts, finds `"m"` good for 41 against 42, and **rebuilds** from the pages: the erased minutes are in neither. | 42 | rebuilt, good for 42 |

So a short absence with no service run, the common case of a glance at a widget, starts from the
cached data in one update; an absence in which the service erased something costs a rebuild; and in
neither does a count survive the byte it stands for. A face stopped without `onHide()` or
`onStop()` leaves an `"m"` good for an older count: rebuilt.

**On `onStorageChanged()`**: the service has written. That happens while the face is alive when
the face has not been updated for more than 10 minutes (the display off, say), so its lease had
lapsed; the service may then have copied minutes, moved retention on, or both. The face does
exactly what a run does, steps 0 to 3, without recording:

| What the service did | Step that answers it |
|---|---|
| Erased anything: a trim that moved on, a sweep, a damaged page | It raised `"t"` first, so step 0 finds the counts differ: **rebuild**. The plot data is never slid over bytes that are gone, and never keeps a count of them. |
| Copied minutes only | Step 2 adds them. |
| Nothing was erased, but the window has moved since the face last ran (time passed) | Step 1 slides: the bytes that left the window are still stored, precisely because nothing was erased, so they can be read and taken off. Adding alone would leave them in. |
| The window has moved by more than 150 minutes | Rebuild (step 1). |

If the callback does not come at all, the face's next run does the same, starting with step 0.

**The other value worked out from the pages** is `"r"` (§12): per slot, a page number and that
page's lowest and highest value. A slot is reused by another page 174 hours later, so an entry is
only ever read or widened **for the page it names**:

- *Writing.* When a run has written page X to its slot: if the slot's entry does not name X, it is
  first reset to "X, no values"; then it is widened by the bytes the run set. So a new page never
  inherits the extremes of the page that had its slot before.
- *Trimming.* When the trim erases bytes of page Pk, its entry is worked out again from the bytes
  left.
- *Reading.* The adaptive ends are the lowest and the highest over the entries that name a page of
  the window, Pk to P. An entry naming any other page (a deleted one, or the slot's last tenant) is
  ignored, so nothing has to be cleared when a page is deleted.
- *Stopped between the page and `"r"`*: the entry lacks what that one run added, or still counts
  what that one trim erased, for that page. The range arc's ends are rounded outwards to 10 and
  nothing else reads it; the entry is put right when the trim next reaches the page.

**Rebuild**: scan the minutes of the window, oldest first, `SCAN_MINUTES` per `onUpdate()`, in any
display mode. It happens when there is no usable `"m"`: the first start after installing or after
a layout change, a period chosen in the menu (Premium), an absence in which the service erased
or filled something or that lasted more than two and a half hours, a damaged page, a jump of the
clock or of local midnight. The face's own rescan does not need one: it adds what it filled in
place (§16.4). *Clear history* does not need one: the plot data is simply empty.

**Memory (#78).** A rebuild holds its sums and counts between its updates besides the plot data:
measured in the simulator for the development build, the least free memory between updates fell by
about 3 to 4 KB below the steady state for *Day* and *Week*. **Since #95** it holds much less: it
builds into the plot data it will hand over (the means and the counts in bytes, above), and keeps
only the sum and the minutes of the bucket it is in, since it goes over the minutes in order and a
bucket's minutes come together: a bucket's mean is written once its last minute is behind. For the
week that is, by arithmetic (about 5 bytes a `Number` in an `Array`), about 0.7 KB where an `Array`
of sums, one of minutes and one of 256 counts took about 3 KB; and the plot data the plot keeps
while it runs is about 0.7 KB rather than 1.4. `PlotWorkTest` checks the figures against the plot
data built from the same stored minutes (§15.5 has what the simulator measured). So a rebuild **starts only with at least
8,192 bytes free** (`RecorderSource.REBUILD_FREE`, the store's floor for a write), once the source's
own plot data is let go (the plot keeps what it drew until the new data is there); short of it, it waits, an update at a time, the plot empty meanwhile, and the face
never stops and starts again over a saved period it cannot yet afford. A rebuild under way is let go
when the settings view is about to be made (§15.2), and starts again at the face's next update. Once
started, nothing checks the floor again for its steps; in the development build the face's own page
writes, which do check it, are then skipped for the rebuild's updates while the service records
(measured for a Premium *Week* rebuild, §15.5).

A rebuild takes several updates, and the store must not change under it. Three rules see to that:

1. **It fixes what it builds when it starts**: the window's start W0, the cursor C0 and the erasure
   count T0, all as they are at its first step. It counts only the minutes from W0 up to, not
   including, C0, whatever a page holds beyond: what the recorder adds meanwhile lies at or after
   C0 (a minute before the cursor is written only by a rescan, which raises `"t"`, and the rebuild
   starts again) and is added at the end.
2. **While it runs, the face holds its own retention back.** Its runs still record (§16.4, steps 0
   to 7), but step 8, the trim and the sweep, waits until the rebuild is complete. So the face
   itself erases nothing the rebuild has counted or has yet to count.
3. **Before each step it reads `"t"`.** If it is no longer T0, someone else has erased (the
   service, which can only run if the face's lease has lapsed): the rebuild **starts again** from
   the beginning, with a new W0, C0 and T0.

**When it completes**, the plot data is exact for W0 to C0 under T0, and is brought to the present
by the ordinary steps of a run, in order: **slide** from W0 to the window's present start (the
bytes that left are still stored, because of rule 2), **add** from C0 to the present cursor, then
the retention that was held back, which raises `"t"`; the plot data takes that count, and `"m"` is
written.

The case of a rebuild across a retention step, in Lite, in low power (an update a minute; times in
UTC):

| | What happens |
|---|---|
| 06:14 | The rebuild starts: W0 = 06:15 the day before, C0 = 06:14, T0 = 41. It scans the oldest 300 minutes, 06:15 to 11:15 of the day before, which include 06:15 to 06:30. |
| 06:15 | The window's start is now 06:30 the day before. The face's run records and **does not trim**: 06:15 to 06:30 stay stored. `"t"` is still 41, so the rebuild goes on: 11:15 to 16:15. |
| 06:16 to 06:18 | Three more steps; the last ends at C0. |
| 06:18 | Complete. **Slide**: the bytes of 06:15 to 06:30 of the day before are read and taken off the counts. **Add**: 06:14 to the cursor. **Then** the trim raises `"t"` to 42 and erases those fifteen minutes. The plot data is good for 42, and counts nothing that is gone. |
| If instead the service had run at 06:15 | It could only do so with the face's lease lapsed. Its trim raises `"t"` to 42 and erases 06:15 to 06:30. The rebuild's next step finds 42 against T0 = 41 and starts again at W0 = 06:30: the erased minutes are in neither the store nor the counts. |

Retention is late by the length of a rebuild at most: five minutes in Lite in low power, five
seconds awake (thirty-four of each for Premium's week). That is inside the bound §16.5 already states for the time between runs.

- **The budget.** An update has 60,000 instructions (§16.4, *What it costs*). What a scanned minute
  costs is **[measure]** (§20): the loop reads a byte and updates a sum and two counts, without the
  iterator and the sample objects of a history walk, so it should cost well under the walk's 170
  to 190 a sample. Until it is measured the walk's figure is taken as the bound:
  **`SCAN_MINUTES` = 300** (54,000 at 180). A Lite rebuild is then five updates, a Premium week
  thirty-four. At 60 a minute, `SCAN_MINUTES` becomes 1,000 and Lite's rebuild two updates.
- The slide and the add of an ordinary run or start go by the same budget: at most 300 minutes in
  an update between them, which is why a cached `"m"` more than 150 minutes behind is rebuilt
  instead.
- A low-power update has the same watchdog and so the same `SCAN_MINUTES`: a rebuild that falls in
  low power takes five minutes in Lite. It can only start there after an absence or a clock jump;
  a period is chosen with the watch awake.
- **While a rebuild runs**, the face draws as for an empty history without its text (§13): the
  line, the date, the baseline or the base arc, and nothing that depends on the data. Always-on
  draws no plot, and is unaffected. Nothing is drawn from half-built data, so no scale or bar
  jumps.

The current heart rate on the line is not part of this: §6.6.

### 16.8 Drawing, and when the plot is redrawn

The plot changes when its data does: after a run that added or slid minutes, after a rebuild, and
when something else it is drawn from changes: a setting, the wearer's zones or maximum (§9.2), the
watch's 12 or 24 hours, the time zone (its labels are local times). That is what the simulator means by "the plot redraws when a bucket
closes". The line changes every minute, and with the heart rate.

- **Awake**: the plot (everything of §8, §9, §11 and §12 but the range arc's "now" disk) is drawn
  into a `BufferedBitmap` of the screen's size when it changes, and copied to the screen at each
  `onUpdate()`; the line, the date and the "now" disk are drawn over it. Climber Time keeps its
  static layer the same way (`Graphics.createBufferedBitmap`, guarded by `has`).
- Where the buffer cannot be had, the plot is drawn directly at each update.
- **MIP wrist down**: drawn directly, once a minute; no buffer is needed. **Always-on**: not drawn
  (§14.2, #67); the plot's input is still read at every update.
- The gauge's bars are up to 168 ring segments, each a polygon with four computed corners; their
  corner coordinates are worked out when the buffer is drawn, not per update.
- What the buffer costs in memory, and what a direct draw of 168 segments costs in instructions on
  `fr255`, are **[measure]** (§20).
- **As built** (#16, `source/Plot.mc`): awake on AMOLED, the buffer is drawn again when the window
  has moved (a bucket closed), the plot data differs from what it was drawn from (its means, totals or
  counts per heart rate: the distribution can change while the rest does not, #17; the comparison is
  ≤ 8,000 instructions for a week of every heart rate, measured as below), the derived
  settings or the frame change, the open bucket moves (the day's "now" mark), the minute moves for
  the hour period (its end label), the watch's 12 or 24 hours, the time zone's offset or the
  wearer's zones change (compared by value), or the buffer's bitmap is not the one last drawn into
  (the graphics pool took it back and it was made again, empty). On MIP with the wrist down and
  where no buffer can be had, the plot is drawn directly; in always-on it is not drawn (#67). **The budget**: a step of
  the source that walked more than 60 samples (`Plot.SHARE`) takes its update: nothing of the plot
  is worked out or drawn again in it (the buffer as it was is copied; drawn directly, only the
  baseline or the base arc), and the plot data and the drawing follow at the next update. A
  smaller step shares its update with them, so the plot drawn once a minute (MIP wrist down) is
  never starved by its reads. Plot data worked out over more than 180 minutes (a
  bucket closing in the last 24 hours or the week) leaves the buffer's redraw to the next update
  too; drawn directly, the plot is drawn in the same update. **Measured in the Connect IQ
  simulator** (#16; the watchdog as a meter: the work repeated 1, 2, 3, ... times in successive
  updates of `epix2pro47mm`, whose watchdog is 240,000, until it trips; each figure is an upper
  bound, the update's own drawing included in it): a step of 180 samples ≤ 26,700 (about 148 a
  sample, so a full read of 360, in two steps, ≤ 53,300); the plot data over 360 minutes
  ≤ 30,000; a redraw of the week with all 168 buckets filled ≤ 34,300 as bars in the gauge,
  ≤ 40,000 as the curve in the centre and ≤ 48,000 as the curve in the gauge (and, before #67 took
  the plot out of always-on, its always-on line of the week in the gauge ≤ 26,700). Every one fits 60,000 and so `fr255`'s 120,000; on the watch
  §20, 6. **The distribution** (#17) is drawn by the same `Plot`, into the same buffer, from the same
  plot data, and so by the same rules; measured the same way, a redraw of it, the bands summed from the
  counts and everything drawn through the face, costs ≤ 20,000 for 10 bpm over 360 minutes, ≤ 20,000
  over a full week (10 bpm, fixed range, and the zones alike: the sum runs over the 256 counts, not the
  minutes) and ≤ 26,700 for the adaptive range's widest case (30 to 250, 22 bands). The costs
  measured in the Connect IQ simulator are in #16's PR. **Since #15** the plot data comes from the
  face's own recording, behind the same `PlotSource` interface (`RecorderSource`; §16.11); until then
  it came from the system's last six hours, held in memory.
- **The day across a change of the clocks** (§7.4) is worked out from the local time of day of
  given UTC minutes (`Period.day`, `Period.midnights`, tested with a made-up zone); on the watch
  the local time comes from `Gregorian.info`. That `Gregorian.info` applies the rules of the moment
  it is given (a moment before the change read with the offset before it) and not today's offset
  is **[measure]** (§20, 23): if it does not, on the two days of a change the day's window and its
  marks are an hour off until midnight.

### 16.9 What the service adds, and what it does not

- It runs for the selected face only: it cannot record while another face is selected.
- It adds the `Background` permission and its line on the store page (§18), a second process, and
  some battery; every 2 hours is twelve short runs a day.
- Its code and data count against 65,536 B **[def]**; the recorder's data is 1.2 KB of it.
- Without it (if the owner decides against, §21), nothing else in this section changes: stretches
  away from the face longer than the system's depth become gaps, and the lease `"b"` is never
  written.

### 16.10 Three defects this design does not inherit

A review of the first recorder in `design/recording.md` found three defects. That note has since
been revised (a mask of counted minutes and a sum per bucket, a schedule per ring, a 25-hour day
ring). This design departs from the revised note by storing minutes instead of buckets (R1), and
meets the three like this:

1. **Every ring archived on its own schedule, whatever plot is selected.** There are no rings to
   fall behind: one store holds everything the edition keeps, and every run, in the face or the
   service, copies into it (R5).
2. **Disjoint partial coverage of a bucket must merge.** A bucket is not stored. Two runs that each
   saw ten different minutes of a quarter hour leave twenty bytes set (R7), and the bucket drawn
   from them has n = 20. Nothing is lost that the system still held when a run happened.
3. **The day is 25 hours when the clocks go back.** The day window is defined as "since the last
   local midnight", up to 100 buckets (§7.4). Only Premium has it, and Premium keeps a week, so the
   25 hours are always in the store; Lite's last 24 hours is unaffected.

### 16.11 As built (#15)

The recorder of §16.4 is `source/utils/Recorder.mc`, one routine on an injected store, history and
switches, the same in the face and in the service; the pages are `source/utils/Page.mc`, the
constants and floors `source/utils/Retention.mc`, the plot data's slide, add and rebuild
`source/utils/PlotWork.mc`; around them, thin, the store's adapter, the history and the properties
(`source/RecorderIO.mc`), the service (`source/RecorderService.mc`) and the face's source
(`source/RecorderSource.mc`). The tests run every step on a store in a dictionary and a made-up
history (`source/tests/RecorderTest.mc`, `PlotWorkTest.mc`, `RecorderSourceTest.mc`, `PageTest.mc`).

**What the owner's watch settled** (epix Pro (Gen 2) 47 mm, the development build, 2026-12-02 to
12-04, the measurements page and the device log; summed up in #15's pull request): the three calls work in the face
and in the service (R12's sampling is not needed); the history is 360 samples, one every 60 s, an
invalid minute an entry, the two calls alike (R9, R10 hold); the service ran every 2 hours on the
dot, reading 360 samples each time, while in sleep mode the system called no `onUpdate()` at all
(about 22:10 to 06:00) and a USB cable stopped the face (R11: the service is what records the night);
the service can read storage and properties but not write a property (§17.4 holds); a 372-byte
`ByteArray` stores and reads back whole, about 18 ms a write and 14 ms a read, the time per call
(R2 holds; §16.2's fallback to an `Array` of `Number`s is not needed); and **a `Storage.setValue()` of
5,000 bytes ended the face with an Out Of Memory error no catch stops**, with about 26 KB of 127 KB
free.

**Where the build departs from this section, and why:**

- **`"m"` is not stored.** It is 16 + n + 512 bytes, 624 in Lite and up to 696 in Premium: larger than
  a page, and a value larger than a page is not stored in one call after the crash above. So every
  start of the face rebuilds its plot data (five updates in Lite, up to 34 for Premium's week), the
  plot drawn empty meanwhile, as §16.7's rebuild is; the cached start is not built. **So it stays
  for 0.1.0 (owner, 2026-12-04).** Storing `"m"` in pieces no larger than a page (the header and the
  means, 184 bytes at most; the counts in two halves of 256), three writes at `onHide()`, is for
  later, when Premium's week makes a start's rebuild 34 updates long.
- **`"r"` is not built**: only the range arc's adaptive ends read it, and the range arc is #56.
- **Every write is guarded by the free memory**: none is tried with less than 8,192 bytes free
  (`StorageStore.MIN_FREE`). A page write not made stops the copy where it is, which §16.4's table
  shows to be safe, and the system's history still holds what it would have written. Three more
  rules make the other writes safe too:
  - **a lease is released by deleting it**, never by writing 0, so the guard cannot leave one behind;
    the face deletes `"f"` after a run, or a retention, that could not write, so that the service is
    not kept off the store by a face that cannot write;
  - **the service runs retention after every run in which it won the turn**, whether or not its copy
    could be written, and never without the turn (its sweep could delete a page the face has just
    written into a shared slot); the face runs retention after every run that completed or was
    stopped by a write not made, taking the turn again for it after a stopped one, so that expired
    bytes do not wait for the service. **A trimmed page that cannot be written is deleted** instead: R6 holds, at
    the price of that page's minutes after keepFrom;
  - ***Clear history* and *Record history* set on the watch stay pending** when their write (`"t"`
    and `"k"`; `"w"`) is not made: the face tries them again at every update and once more at
    `onStop()`, a settings view running without the face once at its `onStop()`. The floor is for
    the minute the clearing was confirmed in, and `"t"` is raised once over the tries. When the
    floor lands, the plot data is dropped and rebuilt from it, so nothing cleared stays drawn;
  - **a process that has set a property** (*Record history* on the watch, or the face setting a
    switch back) no longer takes its runs as reading the properties as saved (`fresh`, §16.4,
    step 2), so that it cannot remove `"w"` while the watch's setting is unsaved.
- **A rebuild that completes is not followed by retention in the same update**: the slide and the
  add come first, at the next update (§16.7's order), so that retention never erases bytes the new
  plot data still counts and forces a second rebuild.
- **§16.4, steps 4 and 7, are corrected** (the review of #74): `"d"` is stored only when two samples
  of a read share a minute, and lapses when a read of 360 finds one entry a minute; and a run that
  writes a page into a slot holding another page's remains raises `"t"` first, an erasure like any
  other.
- **The face also sweeps when the clock goes back** (Pk or P earlier than at its last retention):
  pages after the present one, which §16.5's sweep deletes, are otherwise left by a face that sees
  the setback alone.
- A page made new takes as `from` the keep floor's offset in it, where §16.4 makes it 0 and the
  trim sets it later: the same page, one write fewer.
- The trim does nothing new while keepFrom has not moved since the process last trimmed (the reads
  of page Pk are spared); the sweep always reads every slot.
- In the face the sweep is due at start, when the keep floor has moved since the last retention of
  the process (so a *Clear history* made where only the settings view ran is swept at the face's
  next run), and when Pk has moved on by more than a page.
- The face's own erasures leave its plot data good, and it takes the new `"t"`, only when none of
  them touched a minute it counts (a damaged page inside the window, say) and `"t"` had not moved
  meanwhile; otherwise it rebuilds.
- `onStorageChanged()` only marks the plot data for its upkeep at the next update.
- `SCAN_MINUTES` stays 300: the scan has not been measured on the watch.
- **The development build's memory.** The recorder added about 17 KB of code and data to the
  development build, which then held about 121 KB of its 127 KB steady, in the Connect IQ simulator
  (whose figures for the build before matched the watch's): too little free for the 8 KB floor, so
  its writes were skipped after the first run. The owner dropped three finished tools to make room
  (§19).

## 17. User data and *Clear history*

Not legal advice; the reasoning is `design/user-data.md`'s. **Provisional (§21):** the design follows
that note's recommended option C.

### 17.1 The statement, and what makes it true

Nothing leaves the watch, in any edition: no network, no companion app, no analytics. The full
statement is [`docs/privacy.md`](../docs/privacy.md), *Your data*, which the README links and which
is given as the listing's privacy-policy URL; each edition's store description
(`store/lite/description.txt`, `store/premium/description.txt`) opens with its short form, before
the features (#21). The wording is `design/user-data.md`'s, with these corrections from this design:

| The statement says | What keeps it true |
|---|---|
| The face records your heart rate on your watch. | §16: `Application.Storage` only. |
| It reads the heart-rate history the watch already keeps and stores its own copy. | R1, §16.4. At installation it copies up to the last 6 hours. |
| **Lite: for 24 hours. Premium: for 7 days.** Older readings are deleted automatically **while the face is your watch face**, within two hours. | R4, R6; the two hours are §16.5's bound between the service's runs, so the listing cannot say "at most" without it. `design/user-data.md` proposes "at most 7 days" for every edition; Lite's figure is 24 hours. The clause on being the selected face is §16.5's consequence and must be in the wording: "If you switch to another watch face, what was recorded up to then stays on the watch until you switch back, clear it or uninstall." |
| Nothing is sent anywhere; the developer never receives your data. | The manifest declares none of `Communications`, `PushNotification`, `BluetoothLowEnergy`, `Ant`, and `make check` fails a build that does (§18). |
| Your heart-rate zones are read from your Garmin profile and never stored. | §9.2. |
| To erase the record, choose *Clear history*, or uninstall the face. To stop recording, turn *Record history* off: it stops from the next time the face runs. | §17.2, §17.3; "or uninstall" only once §20 has confirmed it, so `docs/privacy.md` and the listing leave it out until then (row 13 is not measured). |
| Not a medical device; for information only. | Nothing in the face names a condition, a warning or a target. |

Every sentence is a promise the build must keep: a change to §16 or §18 changes the statement in the
same PR.

### 17.2 *Clear history*

In both editions, on the watch and on the phone.

- **What it does, in this order.** Steps 1 and 2 are done at once, turn or no turn; steps 3 and 4
  need the turn (§16.4, step 0) and wait for it:
  1. raise `"t"`, so that nothing worked out from the pages is trusted any more;
  2. set the **keep floor** `"k"` to **now + 1, the first minute after the one the clearing
     happens in**. **This one write is the clearing**: from here on `keepFrom` is that minute, no
     reader sees anything before it, and no run copies anything before it (`copyFrom` is never
     before `keepFrom`, §16.2). The floor is a whole minute because the store is: were it `now`, a
     sample taken earlier in the current minute, before the clearing, would carry the floor's own
     minute and be copied back at the next run. So the minute of the clearing is erased with what
     came before it and is never recorded, and the recording starts with the next;
  3. delete `"m"` and `"r"`, and empty the plot data in memory;
  4. sweep and trim (§16.5), which now delete every page before the floor and erase the earlier
     minutes of the current one (`Storage.deleteValue()` on each slot, not `Storage.clearValues()`,
     which would also remove the version, the floors and the switch's state);
  5. on the phone's path, store `"q"`, and in the face set the property back (§17.4).

  The plot shows `recording starts now`.
- **Stopped at any point, it holds or it did not happen.**

  | Stopped | State | What follows |
  |---|---|---|
  | Before step 2 | Nothing erased; at most `"m"` is no longer trusted. | The clearing did not happen. From the phone the property is still set, and the next run does it. On the watch the confirmation has not yet returned: the history is still shown, and the wearer chooses it again. |
  | After step 2, anywhere | The floor is stored; pages or `"m"` may remain. | **Nothing before the floor is ever drawn or copied again.** The next run, in the face or the service, starts with the sweep and ends with the trim, which finish the deletion before anything is drawn; `"m"` is not good for the raised `"t"`. No marker of a pending clearing is needed, because the floor is one. |
  | After step 4, before step 5 (the phone's path) | Cleared; the property still set. | The next run clears again, with a later floor. That costs the minutes recorded in between and nothing else. |

- **The floor is what makes it an erasure.** Without it the next run would copy the last 6 hours
  back from the system within minutes. With it, no minute before the clearing is kept or copied
  again, and a layout change does not remove it (§16.4, step 1). The system's own history is
  Garmin's and is not the face's to erase; the statement says so.
- **Nothing from before survives it.** The floor is written the moment the wearer confirms, without
  waiting for the turn: it is a single value that only ever makes readers see less, so it cannot
  harm a service run in flight, and it does not depend on the face living long enough to get the
  turn. If the service's lease is young, the deletion waits for the face's next update, within the
  30 seconds a service may last; a page that service run writes with earlier minutes is trimmed to
  the floor by the next run, and no reader sees those minutes meanwhile.
- **On the watch**: the menu's last row. *Select* opens a confirmation (`Clear history?`); *yes*
  clears. No value is shown under it.
- **On the phone**: a setting is a value, not a button **[assumed]**, so it is a switch, `Clear
  history`. Whichever of the two processes first finds `clearHistory` set carries it out and
  acknowledges it (§16.4, step 2; §17.4).

### 17.3 *Record history*

A switch in both editions, **on by default**, as the simulator's menu has it. It goes one step past
option C, to `design/user-data.md`'s option D: the wearer can stop the recording without
uninstalling. Provisional with the rest of the consent step (§21).

- **Off**: the recorder copies nothing (R13), in the face and in the service; the background event
  stays registered, because retention still has to run. The line still shows the current heart
  rate, which is read and not stored. What is already stored is not erased by the switch: it stays
  in the plot and ages out; *Clear history* is the erasure. Once nothing is left the plot reads
  `recording is off`.
- **On again**: nothing is erased. The **copy floor** `"c"` is set to the minute after, and only
  then `"o"` removed, so the system's history of the time it was off is not copied, and the plot
  goes on from there with a gap.
- **The state is stored**, because the switch can change while nothing of the face runs: `"o"` is
  the minute at which a run first found it off. Both processes apply §16.4's step 2 at the start of
  every run, and the face also in `onSettingsChanged()` and when the row is toggled on the watch
  (§17.4).

The sequence that matters, from the phone, with the face not running (in an activity, say). The
service runs every 2 hours:

| Time | What happens | Store |
|---|---|---|
| 10:00 | A service run, recording on. | Copied up to 10:00. |
| 10:40 | The wearer turns *Record history* off on the phone. | Nothing runs: nothing changes. |
| 12:00 | A service run finds it off and `"o"` absent. | `"o"` = 12:00. **Nothing is read**: 10:00 to 12:00 is not copied. |
| 13:10 | The wearer turns it on again. | Nothing runs. |
| 14:00 | A service run finds it on and `"o"` present. | `"c"` = 14:01, `"o"` deleted. The read starts at the copy floor: nothing before 14:01 is placed. |
| 16:00 | A service run. | 14:01 to 16:00 is copied. |

Nothing from the time it was off, 10:40 to 13:10, is ever copied, and nothing recorded before 10:00
is touched. The price is the recording of 10:00 to 10:40 and of 13:10 to 14:01, when the switch was
on and no run had yet seen it.

**What remains**: a switch turned off *and on again between two runs* leaves no trace, since a
setting carries no time, and that stretch is copied like any other. With the face on screen there
is no such window (`onSettingsChanged()` comes at once); with only the service running it is at
most the 2 hours between its runs. The statement's sentence on the switch says "stops recording
from the next time the face runs" for that reason.

Recording only after the wearer turns it on (option E) is not in this design (§21).

### 17.4 Two processes, and properties that are saved late

Two facts shape how the switches are handled:

- **A property set by the app is saved when `AppBase.onStop()` is called**, not at the call
  **[doc: *Persisting Data*]**. `Application.Storage` is written at each `setValue()` **[doc]**.
  So what the face does to a property (turning *Record history* off on the watch, setting
  `clearHistory` back) may not be what the service reads for as long as the face is alive, and is
  lost if the face is stopped without `onStop()`. When and how a value set on the phone reaches
  each process is not documented: **[measure]** (§20).
- The service can run while the face is alive: when the face has not been updated for 10 minutes.

So **whatever the face does to a switch it also writes to storage at once**, and storage overrules
the property while the two may differ:

| | Written | Removed |
|---|---|---|
| `"w"` | By the face, when *Record history* is set on the watch: 1 for off, 2 for on, before the property. | By a fresh process (§16.4, step 2) that reads the property with that same value: it has been saved. By the face in `onSettingsChanged()`: a value from the phone is the later one and wins. |
| `"q"` | By whichever process carries out a clearing asked for through the property, after the clearing. | By a fresh process that reads `clearHistory` as not set: the reset has been saved. By the face in `onStop()`, where the reset is being saved. By the face in `onSettingsChanged()` when `clearHistory` arrives set although the face had it unset: that is a new request. |

At a fresh start of the face with `"w"` present and the property disagreeing, the face sets the
property to what `"w"` says and keeps `"w"`: the watch's setting was never saved.

**Stopped between two writes.** Every pair, and what the next run finds:

| Stopped between | Left behind | Next run | Cost |
|---|---|---|---|
| The floor `"k"` and `"q"` | Cleared; the property set, no `"q"`. | Clears again, with a later floor. | The minutes recorded in between. |
| `"q"` and the face's reset of the property (or the reset was never saved) | `"q"` present, the property set. | No clearing; the face sets the property back again. | Nothing. |
| The face's reset being saved and the removal of `"q"` (**the acknowledgement left behind**) | `"q"` present, the property not set. | The first fresh run, of the service or of the face, finds the property unset and deletes `"q"`. A clearing asked for on the phone after that is carried out. | Nothing. |
| `"w"` and the property, on the watch | `"w"` says what the wearer chose; the property the old value. | `"w"` overrules; the face sets the property again at its next start. | Nothing. |
| `"c"` and the removal of `"o"` | Both present, recording on. | Sets `"c"` again, later. | The minutes between the two runs. |

**What remains**, all of one kind, a change made on the phone that no run has yet seen:

- *Clear history* asked for again on the phone before any fresh run has removed a `"q"` left
  behind. It needs the face to have been stopped between two adjacent writes, and the second
  request to arrive before the face next starts or the service next runs, 2 hours at most. The
  request is then taken for the one already carried out, and the minutes since that clearing stay.
- *Record history* turned on from the phone while `"w"` still says off (the face was stopped
  without `onStop()` after an off on the watch, and has not run since): the face, at its next
  start, takes the watch's off for the truth. It errs on the side of not recording, and the menu
  shows `Off`.
- The off-and-on between two runs of §17.3.

## 18. Permissions

| Permission | For | Store text **[doc, read from a public store page]** |
|---|---|---|
| `SensorHistory` | Reading the system's heart-rate history (§16.4). Its acceptance at installation is the act of consent option C relies on (§21). | "Heart rate, barometer, temperature, and altitude history." |
| `UserProfile` | The wearer's maximum heart rate and zones (§9.2). Needed in every configuration: the default distribution range ends at the maximum. | "Your Garmin Connect™ fitness profile." |
| `Background` | The service of R11. Provisional (§21). | "Run in the background when inactive (may affect battery life)." |

- `Activity.getActivityInfo()` and `Application.Storage` need none **[doc]**.
- **Never declared**: `Communications`, `PushNotification`, `BluetoothLowEnergy`, `Ant`, `Sensor`,
  `Positioning`. `make check` reads the three manifests and fails on any permission outside the
  three above (`make check-manifests`, #86).
- The three manifests differ in the application id and the version only.
- The SDK's permission table leaves `SensorHistory` unmarked for watch faces while its tooling
  allows it; it is taken as allowed **[assumed]**, **[measure]** (§20, check A).

## 19. The development build

One build of the face for the owner to sideload, in place of a separate probe face (owner,
2026-12-02; issue #29). It never goes to the store. This section describes it **as built** (PR
#33); the procedure for the day of wear is `docs/measurements.md`.

- **Its own jungle, manifest and application id.** Built as `monkey.jungle;dev.jungle`, with
  `manifest-dev.xml`: a third application id, never used for a store build, so that it installs
  beside Lite or Premium and has its own storage; the name `Heartrate Time Dev`. Its code is in
  `dev/source`, on `dev.jungle`'s source path alone; where a shared file differs, the member is
  annotated `(:dev)` with a `(:store)` counterpart, and `dev.jungle` excludes `store`, `lite` and
  `premium`.
- **The face's class is `Face`, in `source/Face.mc`**, in every build; the development build's view
  is `DevView extends Face`, so a callback the face gains is inherited. The class is not called
  `View`: a class that extends an application class of that name overflows the stack in its
  initialiser (SDK 9.3.0, found while building this).
- **The edition switch.** `Edition.isPremium()` reads the boolean property `devPremium` in this
  build (off is Lite, the default), and is a constant in the Lite and Premium builds. The face
  shows `DEV Lite` or `DEV Premium` in its lower part while awake, clear of everything it draws in
  either layout (top at y 0.84 in the centre layout, 0.79 in the gauge layout); the always-on scene
  is untouched. The *About* page's *Edition* reads `Lite` or `Premium` as the switch selects, with no
  mark of its own (§15.4, #122).
- **The menu** (`DevMenu`) is the face's settings menu (§15.2, #18, #57), whose Premium rows are
  locked and marked Premium while the switch says Lite, with two rows of its own after its last, *About* (§15.4):
  *Edition* and *Measurements*. *Line sample* (#43), the full history walk and the 5,000-byte
  storage probe are gone (owner, 2026-12-04, #15): their questions are answered, and the build
  needed their memory for the recorder (§16.11). So, since #78, are the line's fit on the face
  (` · wide`), the two storage steps, the comparison of the two history calls and a walk's memory
  figures: the build needed their memory again (`docs/measurements.md`, *Memory*).
- **The store is Premium's in this build, whatever the switch says**: 29 pages and a week (#15).
  Switching to Lite changes what is drawn and offered, not what is kept, so that flipping the switch
  does not erase six days. Lite's retention is exercised by unit tests on the recorder instead (§22).
  Its service runs the recorder first and then measures.
- **The measurements page**: thirteen screens of plain text, numbered 1 to 16 of sixteen
  (screen 1 went with #95, for the memory, as did the summaries' screen 13 and the plot's line per
  update in the log, `DevPlot`; 13 is the history's shape since #107; 1 is the awake update times and
  16 is new since #79; 3, 4 and 6 went with #79, the owner's memory decision of 2026-12-08, and the
  page steps over their numbers). **Up and down, or a swipe, turn the screens; *select* opens the steps that run
  only on demand.**

  | # | Screen | Shows |
  |--:|---|---|
  | 1 | Awake ms | Since the last reset (#79): the awake updates, and the median, 95th percentile and longest of the whole update and of each part (the line, the plot's copy, its redraw, low / avg / high), with their seconds in all. Until #95, check A (answered on 2026-12-04; its faults and error lines are on screen 11). |
  | 2 | History SH | The last `SensorHistory` summary: samples, untimed and invalid ones, oldest and newest age, the median, largest and smallest interval, and time. |
  | 3, 4 | *(gone, #79)* | `ActivityMonitor`'s summary; the minutes per hour with an `onUpdate()`. |
  | 5 | Display | `onUpdate()` calls per display mode; the sleep, wake, show and hide callbacks. |
  | 6 | *(gone, #79)* | Check E: each low-power read of the current value against the history; the wake pairs. |
  | 7, 8 | Starts, mem; Saves | Starts and stops; memory; stores made and failed and their time; `onStorageChanged()` and `onBackgroundData()` calls. |
  | 9, 10 | Service, last; Service runs | The service's last run (stage reached, lateness, the current value and `SensorHistory`, memory, storage and property access) and its last five runs as the face saw them. |
  | 11 | Faults | The collectors' faults and the last error text (screen 1's until #95; the watchdog bracket here until #79). |
  | 12 | Waits | The updates the face waited through under the settings, by what decided (the history's depth here until #79). |
  | 13 | Shape, fills | The history's shape at the face's last start, return after ten minutes away or *Summary now* (#107): its newest runs of minutes with and without a value; the face's last three recorder runs that filled minutes behind the cursor, and the service's last run. Until #95, the last eight summaries' short lines. |
  | 14 | Recorder | The face's recorder (#15): runs, the last one's outcome, read, writes and memory, retention, the rebuilds of the plot data. |
  | 15 | Store | What the store holds (pages, minutes, floors and flags), and the service's last recorder run. |
  | 16 | Always-on ms | Since the last reset (#79): the always-on updates and the time since the reset; the whole update; the recorder in every update (the display off included); the face's recorder's runs. |

- **How the history is read there**, which the recorder takes over where it applies:
  - a scheduled summary walks **at most 360 samples** in one call, each call in an `onUpdate()` of
    its own;
  - **the depth was read without a walk** (until #79): an iterator with no period, asked only for
    `getOldestSampleTime()` and `getNewestSampleTime()` (359 minutes and an iterator of 1,840
    bytes in the simulator on `epix2pro47mm`; 2,879 minutes and 11,920 bytes on `venu3`);
  - **the full walk** (gone since #15) was resumable: it asked for the whole history, kept the
    iterator, and took **180 samples per update** (2,880 samples in 18 calls on the simulator's
    48-hour products, without a trip);
  - **on demand** (select): a summary now; a reset. (A `ByteArray` of 372 bytes and a lease, each
    written and read four times, went with #78; the watchdog step, which walked 360 samples 1, 2, 4, …
    times in one call, with #79.)
- **The service** (`DevService`, every 2 hours) runs the recorder, then measures: the current value
  and `SensorHistory` (and `ActivityMonitor` until #79) in the background process, its memory, whether it can read `Application.Storage` and a property, how late it ran,
  and the stage it reached, stored after every step.
- **The update times** (#79, `DevPerf`): every update of the face is timed, all of it and its parts
  (the face's own calls, overridden in `DevView` to time them, and the plot's own timing), into
  histograms of milliseconds (two buckets an octave to 192 ms, then the largest and the sum): a
  `ByteArray` of 304 bytes whatever the day's length (a count in two bytes, stopping at 65,535),
  stored as one value under a page with the half-hourly round, and logged every two hours (`HRT P`).
  Screens 1 and 16; the page still opens on screen 2.
- **Where the measurements are kept.** In `Application.Storage` under twelve keys that begin
  with `"x"` (`dev/source/DevKeys.mc`), which nothing of the recorder reads, sweeps or clears, and
  which a layout change leaves alone. None is a `ByteArray` but the update times' (#79, since the
  recorder's pages showed that one can be stored).
- Counters live in memory and are written on `onEnterSleep()`, `onHide()` and `onStop()`, and
  once after each summary (every half hour at least), never from `onUpdate()`.
- **Gone with #79** (the owner's memory decision of 2026-12-08, about 5.8 KB of code and data and
  some 0.6 KB of arrays): check E, the watchdog step, the history's depth, the minutes per hour and
  `ActivityMonitor`'s summary, in the face and in the service. They are #138's questions (#76's until 2026-12-15).
- **Nothing of it is in a store build**: `make check` (`tools/check-dev-leak.py`) checks the
  jungles and searches every Lite and Premium binary for the development build's strings.

Not built, and so still open in §20: a `Duration` as the period, the bytes per element, the
smallest memory a write needs, a torn write, the face writing a lease every second.

## 20. To measure on the watch

Nothing below has been done. On the owner's epix Pro (Gen 2) 47 mm (`epix2pro47mm`) with the
development build, unless the Connect IQ simulator is named. The procedures are in the notes; this
table says what each result decides here.

| | Question | Where | Decides |
|---|---|---|---|
| 1 | Do `SensorHistory.getHeartRateHistory`, `ActivityMonitor.getHeartRateHistory` and `Activity.getActivityInfo().currentHeartRate` work in a watch face, and in its background process? **"The call works" (the symbol is there and the call returns without an error) is recorded apart from "a value was available"**: the current value is validly `null` off the wrist. | `system-heart-rate.md`, check A; `recording.md`, M7 | R12, R11, §6.6, §18 |
| 2 | The system history's depth, its sample interval, whether there is ever more than one entry a minute, the share of invalid samples, whether an invalid minute is an entry or is skipped, and whether the two calls agree. `ActivityMonitor` samples may have a `null` `when`: count them, do not place them. | check B; M10 | R9, R10, R11; §16.4, step 4 |
| 3 | Whether a `Duration` period works on the watch. | check C | Nothing while the read is capped by a `Number`. |
| 4 | Distinct minutes with an `onUpdate()` per hour, in all, and between `onEnterSleep()` and `onExitSleep()`, with always-on on and off and through a night. | check D; M6 | Whether the face records with the display off, or only the service does. |
| 5 | Is the low-power current value live? Compare each low-power read with the history's sample of its own minute and with that of the **preceding** minute: a reading one minute stale matches the preceding minute's sample. | check E | §6.6's fallback order. |
| 6 | Instructions per call. **Done in the simulator for a history walk**: 170 to 190 a sample, 65,000 for 360, tripping between 630 and 720 samples on `fr255` and between 1,260 and 1,350 on `epix2pro47mm` (PR #33). Still to do, in the simulator on `fr255` and on the watch: the same walk on the watch (the page's watchdog step); the recorder's own loop; **a scan into the plot data** (the count per scanned minute); **a draw of each plot** into the buffer and directly, the gauge's 168 segments above all (both plots measured in the Connect IQ simulator, §16.8); a full `onUpdate()` awake. | check F; M9; `devices.md` §8.5 | §16.4's single read and the update's budget; `SCAN_MINUTES` (§16.7); buffer or direct draw (§16.8); whether `fr255` stays listed. |
| 7 | Memory: bytes per element of a `ByteArray` and of an `Array` of `Number`s; the transient cost of `setValue()` and `getValue()` of a 372 B value; used and free at rest and at the peak of a run, in the face and in the service; **what a `BufferedBitmap` of the screen's size and the checker bitmap take from the face's memory**. | M1, M4, M8 | §16.3's figures; §16.8. |
| 8 | **Whether a `ByteArray` can be stored and read back at all**, and the stored size of a 372 B page and of a `Number`. | M2 | §16.2's fallback to an `Array` of `Number`s; §16.3. |
| 9 | Time per `setValue()` and `getValue()` of 372 B and of a lease. | M3 | R2's write interval. |
| 10 | **Does one process see the other's write at once?** The face writes `"f"` every second and reads `"b"`; the service writes `"b"`, reads `"f"`, and each records what it read and when; and whether the face gets `onStorageChanged()` for each of the service's writes. | M11 | The leases of §16.4. |
| 11 | **Can a `setValue()` be torn?** Write a 372 B page in a loop, every byte the same counter, and force the watch off while it writes, 20 times; after each restart the page must be whole and of one value, or absent. A count of zero does not prove it cannot happen: the page's check stays. | M12 | Nothing is removed if it passes; a checksum is added if it fails in a way the two copies miss. |
| 12 | Whether the service can read `Application.Properties`; **when a property set by the face becomes visible to the service** (at the call, or only after `onStop()`); when one set on the phone reaches the face and the service, with the face running and not. | this document | R13; `"q"` and `"w"` (§17.4). |
| 13 | What survives: a restart of the watch (the store, and the system's history), another face for 10 minutes and back, a recorded activity of 20 minutes (is it in the history?), a sideload over the build, an uninstall through the store app. | steps 4, 5, 7; M5; `user-data.md`, check 3 | §16.5's table; R11; "or uninstall" in §17. |
| 14 | How the watch shortens a locked row's value that overruns with ` · Premium` (*Layout*'s two by the simulator's figures, `40 to max HR · Premium` on the fēnix 7X; *Distribution range*'s `Fixed, 40 to max HR · Premium` lost its mark off the epix's screen and was renamed, owner, 2026-12-05, #82) and a name too long (*Low/avg/high colours* on the fēnix 7X; §15.2, §15.3), and whether a confirmation can be pushed from the menu: open. The star's side, asked here before, was answered (#82): the star of an `IconMenuItem` could not stand at the row's right with the texts left-aligned at the normal size, either alignment seen on the watch and rejected; the star went (owner, 2026-12-05). (A `CustomMenu` from `getSettingsView()` opened, but looked wrong: #57.) | this document | §15.3, §17.2. |
| 15 | Whether `onHide()` or `onStop()` is called when the face is left, so that `"m"` is written and the lease released. | this document | How often a start has to rebuild (§16.7). |

Not the development build's:

| | Question | How |
|---|---|---|
| 16 | Always-on against the burn-in protector, with the face's real fonts and the checker bitmap. | The Connect IQ simulator's *File > View Screen Heat Map* over its 24 hours, on one device per AMOLED resolution; then on the wrist, always-on on, wrist down for 10 minutes at rest: it must not blank (`devices.md` §8.1). The scene is the same for every plot and layout since #67. |
| 17 | Whether the masked always-on scene reads well. | **The owner's eye**: at arm's length, indoors and in daylight, are the grey time and heart rate (90 px, #67) read at a glance through the checkerboard, and the heart and `AM`/`PM` with them? If not: a lighter grey. |
| 18 | The MIP look: Ember's four steps against black indoors and in daylight, the 21 px labels at 260 px (13 px there), a 3 px curve. | `devices.md` §8.6: the simulator on `fenix7`, then a MIP watch. |
| 19 | The layout at 260, 454 and 320 × 360. | The simulator, extended to those sizes, then the Connect IQ simulator. |
| 20 | The installation prompt's text, and whether accepting it is required. | A beta upload, not a sideload (`user-data.md`, check 1). |
| 21 | The upload form's question on collecting user data. | The developer dashboard (`user-data.md`, check 2). |
| 22 | What a store update does to the stored history. | A second beta version. |
| 23 | Whether `Gregorian.info` of a moment before a change of the clocks reads with that moment's offset (§16.8, the day across a change). | On the watch, the day before a change: the development build logs `Gregorian.info` of the next day's 00:00, 06:00 and 12:00 UTC; the hours must differ by the change across it. |

## 21. Provisional, awaiting the owner

The design is written to a choice in each case, so that the face can be built; the owner has not
made it. The product list was here until the owner chose option B260 (2026-12-04, #4; §3).

| | Designed to | Where | If the owner decides otherwise |
|---|---|---|---|
| **The consent step** | `design/user-data.md`'s option C (the statement opening the store description and in the README, a privacy page, the installation prompt as a deliberate part with `SensorHistory` declared, *Clear history*, retention capped at the longest period), **plus the *Record history* switch, on by default, that the simulator's menu now has: that note's option D.** Which history call the face uses follows from this choice. | §17, §18 | Option C alone: the switch, R13 and §17.3 go. Option E: the switch off by default, with a notice where the plot would be. |
| **A background service** | With it, every 2 hours. | R11, §16.9 | Without: no `Background` permission, the same recorder from the face only, and gaps after more than 6 hours off the face. |

### 21.1 The owner's open questions that this document answers by a call

`docs/considerations.md` lists these as open. The face cannot be built without an answer to each, so
the document gives one; **none has been confirmed by the owner.**

| Open question | Whose | The call here | Where |
|---|---|---|---|
| Which history call the face uses. | owner | `SensorHistory.getHeartRateHistory`, with its permission and so an installation prompt. | §16.4, §18 |
| Whether the 48-hour watches are listed although unmeasured. | owner | **Listed** (all ten are in the 69), and read as 6-hour watches: no read asks for more than 360 samples. | R10, §3 |
| Whether the hour plot is finer than one point a minute. | owner | No: one point a minute, the system's resolution. | R8, R9, §7.1 |
| Whether 0.1.0 ships with MIP. | owner | Yes: **confirmed** by the owner's choice of B260 (2026-12-04, #4). | §3 |
| On MIP: every theme in palette colours, and a light background. | owner | Every theme in palette colours; no light background. | §10.3 |
| A probe face before the design is fixed. | owner | Decided since: one development build (issue #29). | §19 |
| Bucket lengths. | owner | 15 minutes and an hour when drawn; minutes when stored. | R3 |
| Whether losing the history on a move from Lite to Premium is acceptable. | owner | It is lost; Premium starts with the system's 6 hours. | R4 |
| Whether Lite records a week although it shows 24 hours. | owner | No: 24 hours. | R4 |
| What each bucket stores for the distribution. | design | Nothing: minutes are stored (R1). | §16 |
| The retention policy. | design | §16.5. | R6 |
| How the face records if the history cannot be read in a watch face. | — | By sampling, into the same store. | R12 |

## 22. Calls made in this document

Every place where neither the simulator nor the owner's recorded decisions say, or where they
disagree, and what this document chose.

**The owner's decisions since the approval, and the simulator against the record**

The owner approved the mock in its sixth round (2026-12-02). Since then:

| Change to the simulator | The owner |
|---|---|
| Always-on through a checkerboard that swaps every minute, in place of the 3 px shift, which left pixels lit all day by the mock's own check. | **Seen and accepted, 2026-12-02.** |
| The always-on time filled in grey, not outlined. | **Asked for by the owner, 2026-12-02.** |
| Always-on without the plot's line: the time over the heart rate, 90 px, the suffixes 45 px in one column, a heart, `#A8A8A8`, centred, in every layout (#67). | **Picked by the owner from a mock, 2026-12-04** (round 2); the block anchored on its widest form and the suffixes placed by their ink decided by the owner the same day; `BPM` removed by the owner, 2026-12-06 (#91), so the suffix is `AM`/`PM` alone. The simulator draws it as built (`drawAlwaysOn`); the mock (`.dev/always-on-mock-round2.html`, its `draw()`) is the pick's record. |
| The watch's own 12 or 24 hours, in place of a setting. | Not yet seen. |
| A menu of thirteen rows (fourteen until *Interval names*, #75, then fifteen until the range arc's two went, #100) with *Record history* and *Clear history*; Lite's fixed settings marked Premium. | The dimming was decided on 2026-12-02, the star in place of the tag on 2026-12-03; the watch's own menu, with no dimming, on 2026-12-03 (#57); plain rows whose value reads ` · Premium` in place of the star on 2026-12-05 (#82); the row *Record history* is not yet confirmed (§21). |
| The fixed range's upper end rounded up to the next 10; a lone bucket drawn in the gauge's curve. | Not yet seen. |
| The line (#43): Saira Semi Condensed, the time at 52 px; `AM`/`PM` under the time and `BPM` under the heart rate, both right-aligned; the date above, right-aligned to the minutes; the vertical arrangement of both layouts (§5, §6). | **Decided by the owner, 2026-12-03,** from the mock of the line. `BPM` removed by the owner, 2026-12-06 (#91), awake and in always-on. |

| | Where | The record (`docs/considerations.md`) | The simulator | This document |
|---|---|---|---|---|
| 1 | Always-on (§14.2) | "The time as an outline"; "the scene moves every minute so that no pixel stays lit." | The time filled; no movement; a checkerboard. | The simulator, on the owner's two decisions above. The record's wording is to be brought up to it. |
| 2 | Zones distribution (§9.1) | Labels "`Z1` to `Z5`". | Six bands, the first labelled `<Z1`. | Six: minutes below zone 1 have to be counted somewhere. |
| 3 | The consent step (§17.3, §21) | Open; the note recommends option C, without a switch. | A *Record history* row, on by default. | The switch is designed, as provisional. |

**Recording, storage, retention** (§16.1 has the reasons)

| | Call |
|---|---|
| 4 | R1: minutes are stored, not buckets. This departs from `design/recording.md` as revised, which stores buckets with a mask of counted minutes, a sum and six band counts. Answers the open question on what a bucket stores. |
| 5 | R2: pages of 6 hours with the cursor in the page, and `from` and `upto` written twice as the page's integrity check, as the note writes its cursor twice. |
| 6 | R3: drawn buckets of 15 minutes and an hour, as the simulator, not 5 and 30 minutes. |
| 7 | R4: Lite keeps 24 hours, not a week; the history is lost on a move to Premium. |
| 8 | R5: one recorder and one schedule for the whole store. The face and the service take turns by the note's leases; the service gives way to a face lease younger than 10 minutes (the note has 35, for its 30-minute schedule). |
| 9 | R6: retention erases at every run, exactly at page boundaries too, and a sweep clears the store after an absence; the face cannot erase while another face is selected, and the statement must say so (§17.1). |
| 10 | R7: a minute is written once, and before the cursor only by a rescan, which raises `"t"` first (#104). |
| 11 | R8: the hour plot is drawn from the store, with a run a minute while it is selected; `design/recording.md` reads it from the system. |
| 12 | R9: one sample is one minute; if the history holds more entries than minutes, the read is repeated with the cap of 360. |
| 13 | R10: every watch is read as a 6-hour one, and the ten 48-hour watches stay listed (§21.1). |
| 14 | R11: the background interval is 2 hours; the service is best effort. |
| 15 | R12: if the history cannot be read in a watch face, the face samples the current value into the same store. |
| 16 | R13 and §17.3: *Record history* off stops the copying and keeps what is stored until it ages out; two floors, so that turning it on again erases nothing; the switch's last seen state is stored and both processes act on it; an off and on again between two runs is not seen. `design/user-data.md` has the face show what the system holds while it is off; here it shows only what it stored. |
| 17 | *Clear history* is one write, the keep floor, made before anything is deleted, so that it holds wherever it is stopped; the system's last 6 hours are not copied back, and the floors survive a layout change. Every erasure raises a stored count first (`"t"`), and what was worked out from the pages (`"m"`) is used only while it carries that count (§16.5, §16.7). At installation, by contrast, the last 6 hours *are* copied. The service carries out a clearing asked for on the phone and leaves a marker for the face (§17.2). |
| 18 | The recorder runs every 5 minutes in the face, so the open bucket can lag the simulator's by up to 5 minutes. |
| 19 | The plot data is kept in storage between runs of the face (`"m"`) and brought up to date by sliding and adding; a rebuild scans 300 minutes per update, budgeted on the history walk's cost in the simulator until the scan itself is measured, fixes its window, cursor and erasure count when it starts, holds the face's retention back while it runs, starts again if the service erases, and draws nothing of the plot meanwhile (§16.7). |
| 20 | A sample above 254 bpm is stored as 254; after the clock is set back, pages and bytes from the future are erased. |
| 21 | The range arc's adaptive ends come from a table of each page's lowest and highest value (`"r"`), each entry naming its page, Premium only (§16.7). |
| 21a | A floor is the first minute after the action, so the minute a clearing happens in is not recorded (§17.2). |
| 21b | What the face does to a switch is mirrored in storage at once (`"w"`, `"q"`), because properties are saved only at `onStop()`; storage overrules the property meanwhile, and the phone's later value overrules storage (§17.4). |
| 21c | A lease dated in the future counts as expired; a floor in the future stays (§16.4, §16.5). |
| 22 | The development build has its own application id and manifest, will keep Premium's week whatever its switch says once it has a recorder, and keeps its measurements under their own keys (§19). |
| 22a | An update's budget is 60,000 instructions, half of `fr255`'s watchdog; a read of more than 180 samples takes the update to itself, and a read is never repeated in the same call (`"d"`) (§16.4). |
| 23 | Retention is exercised by unit tests, not in the simulator, which has no store (§16.5); issue #5 asked for the mock. |

**The face**

| | Call |
|---|---|
| 24 | Geometry is in fractions of s = min(W, H) in a centred square, on rectangular screens too (§4). Not seen at any size but 416. |
| 25 | The day period when the clocks change: as many buckets as the local day has quarter hours, `00:00` and `24:00` at the ends, disks at local 06:00, 12:00 and 18:00 (§7.4). |
| 26 | The zone of a value uses Garmin's thresholds with the upper limit inclusive; the simulator uses 50 to 90 % of 185 with the lower limit inclusive. Without zones from the profile: a maximum of 190. The zones are read again once an hour (§9.2). |
| 27 | A zone band's colour is that of the middle of its limits (§9.3); the simulator has those middles as constants for 185, and 70 for `<Z1` where the rule gives 66.5. |
| 28 | The MIP colours of §10.3, Ember's four steps above all; no light background. |
| 29 | On MIP the curve has no fill (§10.3, §14.3). |
| 30 | The empty-history text is not drawn in always-on, and uses one font size in both layouts (§6.7, §14.2); the simulator draws it in always-on in the centre layout, at 15 px. With recording off it reads `recording is off`. |
| 31 | When the current heart rate is missing, the newest sample of the system's history stands in while it is under 3 minutes old (§6.6). |
| 32 | No seconds: the owner removed them, the setting, the drawing and the room kept for them on MIP, so that the line stays one line at a size that reads (owner, 2026-12-02, #43; §6). The simulator's *Seconds* switch is gone too. |
| 32a | The heart is as tall as the digits and its box its own width, 1.64 hs, 39 px at 416 in whole pixels (§6.2, #43); the heart is a polygon of sixteen pieces a curve (§6.6). |
| 32b | The always-on mask covers exactly the block's box, padded by 2 px, in every layout (§14.2, #67; before it, the whole screen in the gauge layout, #16). |
| 32c | The gauge's end labels and ruler are replaced by two centred bottom lines, `{start} to {end}` and `{lo} to {hi}`, each ` to ` centred on cx (owner, 2026-12-03, #16; the mock `spans`). At 24 px (#52), with the time alone at the ends in 12- and 24-hour time, the widest side's ink keeps at least the margin `make check-fonts` prints to the screen's edge on every family (§8.2); the face's development label moved from under the empty-history text to above the date, inside the gauge. |
| 32d | A bar in the centre at the scale's floor keeps 1 px; the simulator draws it 0 px high, so a bucket whose mean is a multiple of 10 and the period's lowest vanished (§8.1, #16). |
| 32e | The curve's fills are drawn before all its lines, so that no fill covers a line where segments meet; the simulator draws fill and line segment by segment (§8, #16). |
| 32f | The week's marks stand at local midnights strictly inside the window: a week that starts at local midnight has no mark at its start, as §8.1 says ("None at the ends"); the simulator's `tickFracs` marks it (#16). |
| 32g | The zone of a value follows §9.2 (upper limit inclusive) on the face, one bpm off the simulator's `zoneOf` at each boundary, as item 26 says (#16). |
| 32h | A distribution band with minutes keeps a 1 px bar however few they are, as a timeline bar at the scale's floor does (32d); the simulator draws it c / cmax of h high, which rounds to nothing for a minute in a day (§9.3, #17). |
| 32i | A centred band limit that would come within a pixel of the last one, measured in the axis font, is dropped, besides the design's count of boundaries; the simulator now does the same (§9.3, #17). |
| 32j | The fullest band's duration is rounded half up to tenths of an hour, so that it never reads `10.0h`; the simulator now does the same (§9.3, #17). |
| 32k | The labels under the plot's baseline stand 33 px under it, past the marks along the axis, where the mock's `y + h + 5 + L(14)` (26 at 1.5x) brings them into the quarter marks; the plot gives up their whole drop and descent, 16 px, rather than the mock's `L(14) − 14`, 7 (§5.1, §8.1, #52). |
| 32l | Low/avg/high's values are drawn a digit to a cell, so that an item's width follows its digit count and nothing moves as a digit changes (owner, mock 4: "digits never move or resize"); the simulator measures each value's own width. The symbol's middle bar stands 8 px above the baseline at 416, halfway between the others rounded down, where the simulator has 8.5 (§11, #48). |
| 32m | The gauge's bottom line (#75; the approved mock's `bottomLine`): the short name's number and unit are drawn as two texts 0.08 em apart, since the font's space is a quarter of an em and it has no thinner one; the heart is the line's outline (§6.6) at the mock's size, its unit half of 0.70 em, in a box of 1.64 units; every gap is rounded to whole pixels at the font's own em. The interval names and the bounds' en dash are glyphs of their own font, `BottomLine`, which low/avg/high's values share. The day's "now" disk stands over the current bucket's middle, as the mock has it, and is drawn in the last bucket too, where the white tick it replaced was not. |
| 33 | Every text on the face is a bitmap font: the time and the heart rate from Saira Semi Condensed (the owner's choice, #43), every label and low/avg/high's values from it too (#52, #48), as the simulator draws them; the menu is the watch's own, in the watch's fonts (#57; §15.3). |
| 33a | The fit's box and room are the mock's: the line's extent, from the digits' top to 4 px under the labels' baseline, against the round screen less 10 px or the gauge's inside (§6.2). |
| 34 | The date is in English, upper case (§6.5). |
| 35 | The checker is a tiled bitmap over the scene's box, as in Climber Time (§14.2). |
| 35a | Always-on keeps the face's fixed cells for its digits (§6.3) where the mock set each figure as one string, so nothing moves with the minutes; a narrow digit keeps a full cell, which makes the mock's sample, 10:08 and 172, 323 px wide where the mock drew 310 in ink. The block is centred on its widest form's glyph boxes (their advance widths) where the mock measured ink, which leaves that form's ink within a pixel or two of the centre; the shorter forms sit off it by the figures in §14.2 (*Place*). |
| 36 | Awake, the plot is drawn into a buffered bitmap when its data or a setting changes, and copied at each update; directly where no buffer can be had (§16.8). |

**Settings**

| | Call |
|---|---|
| 37 | The keys, types and defaults of §15.1, taken from the simulator's switches; on/off settings are booleans. |
| 38 | The on-watch menu is the watch's own `Menu2` in both editions (owner, #57), the simulator's screen a sketch of it; a locked row is a plain `MenuItem` whose value reads ` · Premium` (owner, 2026-12-05, #82) and does nothing when selected or tapped (§15.3). |
| 39 | Lite's phone settings list only Lite's five settings: the teaser marked Premium is on the watch only. |
| 40 | *Clear history* asks for confirmation on the watch, and is a self-resetting switch on the phone. |
| 41 | `UserProfile` is declared in every configuration, because the default distribution range needs the maximum heart rate (§18). |
