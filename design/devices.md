# Display-type policy and the product list

Spike for #4. Status: findings and a recommendation; **the policy is the owner's decision** (§9).
Surveyed 2026-12-02 against Connect IQ SDK 9.3.0 and the 94 device definitions downloaded on the
owner's Mac.

Every figure below is marked by where it comes from:

- **[def]** read from the device definitions in `~/Library/Application Support/Garmin/ConnectIQ/Devices/<id>/`
  (which file and key is said once, in §1);
- **[doc]** documented by Garmin, with the SDK page (paths relative to the SDK's `doc/`);
- **[assumed]** an inference or an estimate, not verified;
- **[measure]** must be measured, with the procedure in §8.

## 1. Sources, and what each can tell

| Fact | Source | Key | Note |
|---|---|---|---|
| Display type | `compiler.json` | `displayType` (`amoled`, `mip`, `lcd`) | [def] |
| Colour depth | `compiler.json` | `bitsPerPixel`; `pixelFormat` (`ARGB2222` on every 8 bpp MIP); `palette.colors` on 4 and 1 bpp | [def] |
| Shape | `simulator.json` | `display.shape` | [def] |
| Resolution | `compiler.json` | `resolution`; `deviceFamily` names the `resources-<family>` folder | [def] |
| Connect IQ version | `compiler.json` | `partNumbers[].connectIQVersion`, lowest of the part numbers | [def] |
| Watch-face and background memory | `compiler.json` | `appTypes[]` with `type` `watchFace` and `background`, `memoryLimit` | [def] |
| Launcher icon | `compiler.json` | `launcherIcon` | [def] |
| Heart-rate history the simulator models | `simulator.json` | `sensorHistory[]` with `type` `heartrate`: `size` samples at `interval` seconds | [def]; whether the watch holds the same is #1's question, [measure] |
| `SensorHistory.getHeartRateHistory` exists on the device | `<id>.api.debug.xml` | a `functionEntry` named `getHeartRateHistory` with parent `SensorHistory` | [def] |
| Always-on burn-in protection | `simulator.json` | `screenProtectionSupport` | [def] |
| Watchdog | `simulator.json` | `watchdogCount` | [def] |
| **Optical heart-rate sensor** | **not in the definitions** | | See below |

**The optical sensor is not a field of the definitions.** The nearest evidence is the heart-rate
entry of `sensorHistory`: the two watch definitions without one are `d2bravo` and `fr230` [def],
which were sold without a wrist sensor, while their siblings sold with one (`d2bravo_titanium`,
`fr235`) have the entry [def; that those two lack the sensor is product knowledge, not read here]. That every watch-face product with a heart-rate history entry has an optical sensor is
[assumed] from that pattern and from the products being wrist watches of the Elevate generations; the
authority is each product's specification page on garmin.com, and the
[compatible devices](https://developer.garmin.com/connect-iq/compatible-devices/) list. A chest strap
also feeds the history, so the face must in any case handle an empty one (#1).

**The API side is documented and agrees.** `SensorHistory.getHeartRateHistory` is "Since: API Level
2.1.0", needs the `SensorHistory` permission, and lists its supported devices [doc:
`Toybox/SensorHistory.html`]. That list has 116 products. The 76 downloaded watch-face products that
have both the call and a heart-rate history entry [def] are all in it, and no downloaded product is in
it without them: two sources, one answer, which is the bar `playbook/reference/devices.md` sets. The
other 40 are not downloaded (§7). The list is of product names, not ids: each id was matched through
the title of its page in the SDK's device reference (`docs/Device_Reference/<id>.html`), whose
wording is the list's, and not through the definition's `displayName`, which differs for some
products (`marq3`, `instinct3solar45mm`). The count is exact; the pairing rests on that page title.

**There is a second, older call, and this survey is scoped to the first.**
`ActivityMonitor.getHeartRateHistory` is "Since: API Level 1.2.1" and not deprecated, and its
documented device list is longer: 141 products against 116, including the 8-colour Forerunner 45,
Forerunner 55 and Garmin Swim 2 [doc: `Toybox/ActivityMonitor.html`]. In the definitions it exists
on 79 of the 81 watch-face products, every one but `d2bravo` and `fr230` [def, from
`api.debug.xml`]. Which call the face reads, and how deep the older one goes, is #1's question and
was not looked at here. For the product list it changes nothing in options A to C: of the 25
products it adds, 22 are not downloaded and so are in none of those options, and the 3 that are
downloaded (`fr45`, `fr235`, `d2bravo_titanium`) are Connect IQ 1.x with 48 to 64 kB for the face and
no background app type [def], so they are out on version and memory whichever call is used. The 22
do widen option D (§7).

**The downloaded set is not the catalog.** `sdkmanager-config.ini` knows 180 product ids; 94 are
downloaded [def]. That the 94 are the ones the sibling faces list plus a few old ones, and that the 86
others are mostly Connect IQ 4 and older hardware and Edge computers, is [assumed] from their names:
the versions of undownloaded products cannot be read locally. 68 of the 86 have a watch-face memory
limit in the SDK's device reference [doc] (§7).

## 2. The survey in one table

Watch-face products only (81 of the 94 definitions; the other 13 are Edge, eTrex and GPSMAP units with
no `watchFace` app type) [def]:

| Class | Products | Colours | Alpha blending | Heart-rate history and call | Face memory | Background memory |
|---|--:|---|---|---|--:|--:|
| AMOLED, 16 bpp | 54 | 65,536 | yes | all 54 | 128 kB | 64 kB |
| MIP, 8 bpp (`ARGB2222`) | 19 | 64 | no | all 19 | 128 kB | 64 kB |
| MIP, 1 bpp (Instinct 3 Solar, Instinct E) | 3 | 2 | no | all 3 | 64 kB | 32 kB |
| MIP, 4 bpp, Connect IQ 1.x (`d2bravo`, `d2bravo_titanium`, `fr230`, `fr235`, `fr45`) | 5 | 14 or 8 | no | none has the `SensorHistory` call; three have the `ActivityMonitor` one (§1) | 48 to 64 kB | none |

So **76 downloaded products can show a heart-rate history through `SensorHistory`**, in three display
classes. The counts below and the options of §5 are of these 76.

- **There is no 8-colour case among the candidates.** The only 8-colour definition downloaded is
  `fr45` (Connect IQ 1.4.5, no `SensorHistory` module, 48 kB for the face, no background app type)
  [def]. The two other 8-colour watches in the SDK's device reference, `fr55` and `garminswim2`, are
  not in the documented device list of the `SensorHistory` call [doc]. All three are in the
  `ActivityMonitor` call's list (§1), so an 8-colour face is possible in principle, only through
  that call and only in option D; `garminswim2` has 48 kB and no background type, `fr55` 96 kB and
  32 kB [doc: device reference]. For options A to C the MIP question is 64 colours, and 2 colours if
  the Instincts are wanted.
- **`minApiLevel` is set by the product list, not by the API.** The `SensorHistory` call needs 2.1.0
  and the `ActivityMonitor` one 1.2.1 [doc]; the lowest
  Connect IQ version among the 76 is 5.0.0 (`d2airx10`, `venu2`, `venu2plus`, `venu2s`, `venusq2`,
  `venusq2m`) [def]. The lowest among the MIP products is 5.2.0.
- **History depth in the simulator's model** [def]: 360 samples at 60 s (6 hours) on 66 products,
  2,880 at 60 s (48 hours) on 10 (`approachs50`, `d2airx10`, `venu2`, `venu2plus`, `venu2s`, `venu3`,
  `venu3s`, `venusq2`, `venusq2m`, `vivoactive5`). The owner's `epix2pro47mm` is in the 6-hour group.
  Neither covers a week, and the 6-hour group does not cover a day: this is input to #1 and #2, and
  the watch's real depth is [measure].
- **Watchdog** [def]: `watchdogCount` is 240,000 everywhere, except 120,000 on `fr255` and `fr255s`.
  The key has no documentation; that it counts the instructions one call may run is the reading of
  `playbook/reference/devices.md` [assumed].
- **Burn-in protection** [def]: `screenProtectionSupport` is true on all 54 AMOLED products and on no
  MIP product. All 54 have `System.getDisplayMode`, and no MIP product has it [def, from
  `api.debug.xml`], so `!(System has :getDisplayMode)` tells MIP from AMOLED at run time, as Climber
  Time does.
- **Per-second updates** [def]: `WatchFace.onPartialUpdate` exists on the 22 MIP products and on no
  AMOLED product.

## 3. AMOLED: what the always-on scene may draw

### 3.1 The rule

What is documented, in two pages that do not say quite the same:

- The guidelines, for AMOLED in general: with the wrist down and Always On enabled, the face "will
  only update every minute, and each update is limited to using 10% of the available pixels of the
  display. In addition, a burn-in prevention mechanism will further guide the use of the display on
  some devices" [doc: `docs/User_Experience_Guidelines/Watch_Faces.html`, *Always On (AMOLED)*]. The
  guidelines also expect a face for AMOLED to support always-on, since users can turn the wake
  gesture off [doc: the same guidelines page].
- The FAQ, on the protector: "if more than 10% of the screen pixels are on or any pixel is on for
  longer than 3 minutes, the system will shut off the screen", a pixel being on when it is any colour
  other than black. Further down it ties those figures to one product: "On the original Venu no more
  than 10% of the screen can be on, and no pixel can be on longer than 3 mins", and then "Since the
  Venu 2, the rule for always-on is to use less than 10% of the screen's luminance" [doc:
  `docs/Connect_IQ_FAQ/How_Do_I_Make_a_Watch_Face_for_AMOLED_Products.html`].
- No per-second update on AMOLED: `onPartialUpdate` is "no longer allowed" [doc: the FAQ page]. In
  always-on the current heart rate and the time are at best one minute old.

What is not documented, and how far it is known:

- **The original Venu is not a candidate** (not downloaded, below Connect IQ 5), so for every AMOLED
  product here the documented rule is the luminance one [assumed from the FAQ's "since the Venu 2";
  the page names no products].
- **Whether the 3-minute limit still applies** to products after the original Venu is not said. The
  siblings found that it does on one product: both limits were confirmed for Matrix Time on the epix
  Pro (Gen 2), where the protector blanks the screen rather than dimming it (Climber Time
  `design/DESIGN.md` §13.1). So the 3-minute limit is **measured on the epix Pro (Gen 2) and
  [assumed] for the other 53 AMOLED products**; `screenProtectionSupport` is true on all 54 [def],
  which says a protector exists, not what its limits are.
- This note designs to the strictest reading: 10 % of the pixels lit, counted as any non-black
  pixel, and no pixel lit 3 minutes. That satisfies the luminance rule as well.
  Their figures are theirs; the limits are the platform's.

### 3.2 What that leaves a plot

The budget on the reference screen: a 416 px round screen has about 135,900 visible pixels, so 10 % is
about 13,600; counted against the 416 x 416 square it would be 17,300. Which denominator the protector
uses is not documented: design to the smaller, and [measure]. The table applies the lit-pixel
reading of §3.1, the strictest; under the luminance rule dim colours would count for less.

Estimates for a plot area of 300 x 120 px on that screen [assumed dimensions; arithmetic only]:

| Plot in always-on | Lit pixels | Share of the round screen | Verdict |
|---|--:|--:|---|
| Filled bar plot, bars half the height on average | 18,000 | 13.2 % | Over the limit by itself |
| Heatmap filling the plot area | 36,000 | 26.5 % | Over |
| Heatmap as one strip 24 px high | 7,200 | 5.3 % | Within, before the time is added |
| The same strip, every other pixel black | 3,600 | 2.6 % | Within |
| Curve, 2 px | about 600 to 1,200 | 0.4 to 0.9 % | Within |
| Bars as outlines or as 1 px sticks every third column | about 3,000 to 6,000 | 2.2 to 4.4 % | Within |

The 3-minute limit (measured on the epix Pro (Gen 2), assumed elsewhere, §3.1) is the harder one for
a plot. **A plot is nearly static**: at 300 px wide, an hour
moves one column every 12 seconds, a day one column every 4.8 minutes, a week one every 34 minutes. A
resting heart rate draws the same row for hours. Whatever is drawn in always-on will hold some pixel
longer than 3 minutes unless the face moves it.

What works, in order of how much of the plot survives:

1. **Alternate a mask each minute**: a checkerboard over the whole always-on scene, the other half of
   the pixels the next minute, so no pixel is lit two minutes running. Climber Time does this for its
   time at full brightness. It halves the lit count as well. It needs 2 px strokes or thicker to stay
   legible.
2. **Reduce the plot to its outline**: the curve, or the bar tops, never filled areas.
3. **Shift the scene by a pixel or two each minute** as well as, not in place of, the mask: a jitter
   alone leaves the inside of thick shapes lit.
4. **Draw no plot in always-on**: the time and the current heart rate only. This is the fallback if
   the mock shows a masked plot is not worth looking at.

Which of these the face takes is a design decision for #8 and the mock; the mock should carry a
burn-in check over a simulated day, as Climber Time's simulator does, and the build is then checked
with the Connect IQ simulator's *File > View Screen Heat Map* [doc: same FAQ page], see §8.

## 4. MIP: the heatmap and the colour themes

### 4.1 64 colours

Every 8 bpp MIP product is `ARGB2222` [def]: each of red, green and blue takes one of four values,
`0x00`, `0x55`, `0xAA`, `0xFF`, 64 colours in all; the SDK's device reference prints the palette on
each product's page [doc: `docs/Device_Reference/<id>.html`]. No alpha blending [def]. Any other
colour is rounded by the device, and the rounding is not what one would pick: Climber Time's slate
rounded to navy `#000055` (its `DESIGN.md` §5.1).

So on MIP **the face picks palette colours itself** and never relies on rounding. What the palette
gives a heart-rate plot:

- **Five zone colours, exactly**: grey `#AAAAAA`, blue `#00AAFF`, green `#00AA00`, orange `#FFAA00`,
  red `#FF0000` are all palette colours. A bar plot or a curve coloured by zone loses nothing on MIP.
- **A heat ramp of ten steps** with rising brightness, all in the palette: `#000000`, `#550000`,
  `#AA0000`, `#FF0000`, `#FF5500`, `#FFAA00`, `#FFFF00`, `#FFFF55`, `#FFFFAA`, `#FFFFFF`. A
  single-hue ramp has only four steps (for example `#550000` to `#FF0000` and black).
- **So a heatmap works in about ten levels or fewer, and not as a smooth gradient.** A heart-rate
  heatmap is naturally banded (zones, or 10-bpm bands), so ten levels is enough for a timeline strip
  and for a time-by-band grid [assumed: a design judgement to confirm in the mock by quantizing it].
- More levels need dithering (two palette colours in a pixel pattern). It costs a draw call per pixel
  or a pre-built pattern, and the watchdog on `fr255` and `fr255s` is half the others': not for 0.1.0.
- **Dark backgrounds read dim on MIP**: the panel is reflective and always on
  (`playbook/reference/devices.md`). A theme with a black background and a dark-red low end will lose
  its low end in daylight [assumed]. On MIP the ramp should start above black, or the theme should
  offer a light background. This is a look-at-it question, [measure] in §8.
- Anti-aliasing: `Dc.setAntiAlias` exists on the 8 bpp MIP products [def]; how an anti-aliased curve
  rounds on 64 colours is [measure].

### 4.2 2 colours

The three 1 bpp products (Instinct 3 Solar 45 mm, Instinct E 40 and 45 mm) have a black and white
palette [def]. A curve and a bar plot work; a heatmap exists only as dither density, and the colour
themes do not exist. They also have a round sub-window cut into the screen (`subscreen` in
`simulator.json`, 52 or 62 px) [def], a 166 or 176 px semi-octagon, and **half the memory**: 64 kB for
the face and 32 kB for the background service [def].

### 4.3 MIP with the wrist down

MIP has no burn-in protector and no lit-pixel limit, so the low-power scene can be the whole face,
redrawn once a minute, as Climber Time does (its `DESIGN.md` §13.2). `onPartialUpdate` could refresh
the current heart rate each second within the partial-update budget [doc:
`docs/Connect_IQ_FAQ/How_Do_I_Get_My_Watch_Face_to_Update_Every_Second.html`]; not needed for 0.1.0.

## 5. The options

All counts are of downloaded definitions [def]. Launcher icons are square; the siblings keep one
`resources-icon-<size>` folder per size.

| | A. AMOLED only | B. AMOLED and 64-colour MIP | B260. B on screens of 260 px and more | C. Everything downloaded with a history |
|---|---|---|---|---|
| Products | 54 | 73 | 69 | 76 |
| Display classes | AMOLED | AMOLED, MIP 64 | AMOLED, MIP 64 | AMOLED, MIP 64, MIP 2 |
| Round resolutions | 360, 390, 416, 454, 466 | those and 218, 240, 260, 280 | those and 260, 280 | as B |
| Other shapes | rectangle 320x360, 448x486 | as A | as A | as A, and semi-octagon 166x166, 176x176 with a sub-window |
| Resolutions in all | 7 | 11 | 9 | 13 |
| `minApiLevel` | 5.0.0 | 5.0.0 | 5.0.0 | 5.0.0 |
| Smallest face memory | 128 kB | 128 kB | 128 kB | **64 kB** |
| Smallest background memory | 64 kB | 64 kB | 64 kB | **32 kB** |
| Lowest watchdog | 240,000 | 120,000 (`fr255`, `fr255s`) | 120,000 (`fr255`) | 120,000 |
| Launcher-icon sizes | 38, 40, 54, 56, 60, 61, 65, 70 | the same 8 (every MIP 64 product is 40) | the same 8 | those and 52, 62 |
| Always-on scene | needed (§3) | needed on AMOLED; whole face on MIP | as B | as B |
| Colour work | free | every theme also as palette colours (§4.1) | as B | and a 2-colour rendering of every plot |

A fifth option, **D, the older watches too**, is in §7: up to 40 more products, none downloaded, below
Connect IQ 5.

Product ids:

- **A (54)**: `approachs50`, `approachs7042mm`, `approachs7047mm`, `approachs7243mm`,
  `approachs7247mm`, `d2airx10`, `d2mach1`, `d2mach2`, `d2mach2pro`, `descentg2`, `descentmk343mm`,
  `descentmk351mm`, `epix2`, `epix2pro42mm`, `epix2pro47mm`, `epix2pro51mm`, `fenix843mm`,
  `fenix847mm`, `fenix8pro47mm`, `fenix943mm`, `fenix947mm`, `fenix9pro43mm`, `fenix9pro47mm`,
  `fenix9pro51mm`, `fenixe`, `fr165`, `fr165m`, `fr170`, `fr170m`, `fr265`, `fr265s`, `fr57042mm`,
  `fr57047mm`, `fr70`, `fr965`, `fr970`, `instinct3amoled45mm`, `instinct3amoled50mm`,
  `instinctcrossoveramoled`, `marq2`, `marq2aviator`, `marq3`, `venu2`, `venu2plus`, `venu2s`,
  `venu3`, `venu3s`, `venu441mm`, `venu445mm`, `venusq2`, `venusq2m`, `venux1`, `vivoactive5`,
  `vivoactive6`.
- **B adds (19)**: 280 px `enduro3`, `enduro4`, `fenix7x`, `fenix7xpro`, `fenix7xpronowifi`,
  `fenix8solar51mm`, `fenix9prosolar51mm`; 260 px `fenix7`, `fenix7pro`, `fenix7pronowifi`,
  `fenix8solar47mm`, `fenix9prosolar47mm`, `fr255`, `fr255m`, `fr955`; 240 px `fenix7s`, `fenix7spro`; 218 px `fr255s`, `fr255sm`.
- **B260** is B without `fenix7s`, `fenix7spro`, `fr255s`, `fr255sm`: the 69 products of Climber Time's
  manifest, id for id. They are in `design/production-products.txt`, one per line: until production
  builds start the manifests list `epix2pro47mm` alone (#38), and that file is the list they take back.
- **C adds (3)**: `instinct3solar45mm`, `instincte40mm`, `instincte45mm`.

Resolutions by product count, for weighing the layout work [def]: 390 px 19, 454 px 16, 416 px 13,
260 px 8, 280 px 7, 360 px 2, 320x360 2, 218 px 2, 240 px 2, 176 px 2, 466 px 1, 448x486 1, 166 px 1.

## 6. How the siblings decided

Their policies are theirs: each was decided for that face's design, and neither carries over.

| Face | Policy | Products | `minApiLevel` | Reason |
|---|---|--:|---|---|
| Matrix Time | AMOLED only | 51 | 5.0.0 | The digital rain is a multi-step colour ramp: wrong in 64 colours, meaningless in 2 (its `CLAUDE.md`). |
| Climber Time | Screens of 260 px and more, MIP included | 69 (54 AMOLED, 15 MIP) | 5.0.0 | Solid shapes in few colours; AMOLED only at first, then MIP added in 0.2.0 after the owner saw it sideloaded on a 280 px fenix 7X Solar. On MIP: no wall panel, whole face once a minute with the wrist down. Below Connect IQ 5 is out. (its `CLAUDE.md`, `design/DESIGN.md` §2, §13) |

Matrix Time's 51 are option A without `approachs7243mm`, `approachs7247mm` and `marq3`, which Climber
Time lists; both keep the same eight launcher-icon folders. Climber Time's history is the relevant
precedent in one respect only: it started AMOLED only and added MIP in a later release without
changing `minApiLevel` or the icon set, so A now does not close B later.

## 7. The older watches (option D)

The documented device list of `SensorHistory.getHeartRateHistory` has 40 products with no downloaded
definition [doc]. The list of `ActivityMonitor.getHeartRateHistory` has 25 more products (141
against 116), 22 of them not downloaded, among them Forerunner 55, Garmin Swim 2, fenix 5,
Forerunner 935 and vivoactive 3 [doc]; they are not tabulated here, and D would reach them only if #1
finds the older call good enough. Their specifications below are from the SDK's device reference pages [doc:
`docs/Device_Reference/<id>.html`], which give neither the display type nor the Connect IQ version;
both, and the heart-rate history depth, need the definitions downloaded. Climber Time's survey has
Venu, D2 Air, fenix 6, Enduro, Descent Mk2 and vivoactive 4 below Connect IQ 5 (its `CLAUDE.md`).

| Group | Ids | Screen | Colours | Face memory | Background memory |
|---|---|---|--:|--:|--:|
| Venu, D2 Air, Venu Mercedes-Benz | `venu`, `d2air`, `venud` | round 390 | 65,536 | 512 kB | 64 kB |
| Venu Sq | `venusq`, `venusqm` | rectangle 240x240 | 65,536 | 96 or 512 kB | 32 or 64 kB |
| vivoactive 4, Legacy series | `vivoactive4`, `vivoactive4s`, `legacyhero*`, `legacysaga*` | round 260, 218 | 64 | 512 kB | 64 kB |
| fenix 6 line, Enduro, Descent Mk2 | `fenix6`, `fenix6pro`, `fenix6s`, `fenix6spro`, `fenix6xpro`, `enduro`, `descentmk2`, `descentmk2s` | round 240, 260, 280 | 64 | 96 to 128 kB | 32 kB |
| fenix 5 Plus line, MARQ (first) | `fenix5plus`, `fenix5splus`, `fenix5xplus`, `marq*` (8) | round 240 | 64 | 96 kB | 32 kB |
| Forerunner 245, 745, 945 | `fr245`, `fr245m`, `fr745`, `fr945`, `fr945lte` | round 240 | 64 | 96 kB | 32 or 64 kB |
| Instinct 2 line, Descent G1 | `instinct2`, `instinct2s`, `instinct2x`, `instinctcrossover`, `descentg1` | semi-octagon 176x176, 163x156 | 2 | 64 kB | 32 kB |

D would lower `minApiLevel` below 5.0.0, bring the face budget to 96 kB (64 kB with the Instincts) and
the background budget to 32 kB, add the 240x240 rectangle and the 163x156 semi-octagon, and put most
of its products on 240 px. The memory figures matter more here than for the siblings, because this
face holds a recording in memory (#2). `monkeyc -e` refuses a manifest product whose definition is not
downloaded (`playbook/reference/devices.md`), so D starts with downloading 40 definitions, or up to
62 with the products only the `ActivityMonitor` call reaches.

## 8. To measure

On the owner's watch, the epix Pro (Gen 2) 47 mm (`epix2pro47mm`), unless said otherwise. None of this
can be done before there is a build; the first two can be approximated in the browser mock.

1. **Always-on scene against the burn-in protector.** In the simulator: run the face on
   `epix2pro47mm`, put it in low power mode (the simulator's *Settings* menu), then *File > View Screen Heat Map*, *Start*, and let
   the simulated 24 hours run; record the peak share of lit pixels and whether any pixel is flagged.
   Repeat for one device per AMOLED resolution. On the watch: turn Always On on, install the build,
   lower the wrist and leave the face for 10 minutes with a flat (resting) heart rate; it must not
   blank. Repeat for each plot period, the week above all, since it is the most static.
2. **The 10 % denominator and the luminance rule.** With a test scene of a known lit share between
   the round-screen and square-screen limits (for example 11 % of the round area, which is 8.6 % of
   the square), see whether the watch blanks. Then the same lit count in a dim colour, to see whether
   luminance or count decides.
3. **Heart-rate history depth** on the watch against the simulator's 360 samples at 60 s: this is
   #1's measurement; the product list only needs to know that the 6-hour and 48-hour groups of §2
   exist.
4. **Memory**: peak in the simulator's *File > View Memory* on a 128 kB product with every ring of
   #2's layout loaded and one archiving run, against the 128 kB face limit and the 64 kB background
   limit. The estimate it checks is in §9; the same measurement is M8 of `design/recording.md` (#2),
   and M1 there (bytes per element) is what the estimate rests on.
5. **Watchdog** (only if `fr255` or `fr255s` is listed): the heaviest first draw, the week plot with
   the history just read, in the simulator on `fr255`; it stops the app with a watchdog error if it
   trips.
6. **The MIP look** (only for B, B260 or C): build for `fenix7` (260 px) and `fr255s` (218 px) in the
   simulator and look at each theme; then sideload on a MIP watch (Climber Time used a fenix 7X
   Solar) and look indoors and in daylight at: the low end of the heat ramp against the background,
   the zone colours side by side, a 2 px anti-aliased curve, and the smallest text.

## 9. Recommendation and open decisions

**Recommended: B260, AMOLED and 64-colour MIP on screens of 260 px and more (69 products), with A as
the fallback for 0.1.0 if the mock does not hold up at 260 px.**

- **The design does not depend on what MIP lacks.** A timeline as a curve or bars is solid shapes in a
  few colours; the zone colours are palette colours; a banded heatmap fits the ten-step ramp. That is
  the opposite of Matrix Time's case, and by the playbook's criterion (what the design depends on)
  there is no capability reason to leave 64-colour MIP out.
- **MIP is where this face is least constrained.** The always-on limits of §3 take most of a plot
  away on AMOLED; a MIP watch shows the whole face all day.
- **It costs no API level, memory or icon size.** Same `minApiLevel` (5.0.0), same 128 kB and 64 kB
  memory, same eight launcher-icon sizes as A.
- **It does cost processing budget, and work.** `fr255` (260 px) is in B260 with a `watchdogCount` of
  120,000, half of every product in A (§5), so the heaviest first draw has to fit in half the budget
  or `fr255` is dropped: the check of §8.5 is a cost of this option. The rest of the cost is two
  more round resolutions (260, 280) in the layout, a palette rendering of every theme, and the look
  check of §8.6.
- **The recording fits every option but is tightest where memory halves.** #2's estimate
  (`design/recording.md`) for the ring layout it considered is about 8.1 kB for all three rings
  loaded as `ByteArray`s: 6.2 % of the 128 kB face heap of A, B and B260, and 12.4 % of the 64 kB of
  C's Instincts; held as Numbers the same data is about 32.1 kB, a quarter of 128 kB and nearly half
  of 64 kB. The layout that is implemented is a different one, and its figures are in
  `design/DESIGN.md`, §16.3: read the shares there before deciding on C or D by memory. Its
  background service runs in 64 kB on A, B and B260 and in 32 kB on the Instincts. Those shares
  exclude the face's code, fonts and buffers, and the per-element sizes are assumed there, so the
  comparison is an estimate against a limit [def], not a measurement: §8.4. On that estimate memory
  does not separate A, B and B260, and argues against C and D.
- **It is the list Climber Time already ships**, id for id: the resource families, icon folders and
  the CI device list can be taken from it.
- **218 and 240 px are left out for now** (4 products: `fr255s`, `fr255sm` at 218 px, `fenix7s`,
  `fenix7spro` at 240 px) for one reason, layout: time, current heart rate and a plot with readable
  axes are a lot for 218 px, and 240 px is the same question a little eased, with only two products
  to gain. Nothing else separates B from B260: the watchdog is the same 120,000 on `fr255`, which
  B260 keeps, as on `fr255s`. The cut at 260 px is also where Climber Time's list stops, which is a
  convenience, not a reason. The mock can reopen this: it is a layout question, not a capability
  one [assumed until the mock is seen at 218 and 240 px].
- **The 2-colour Instincts are left out** (3 products): half the memory in both the face and the
  background service for a face whose point is a recording, no colour themes, no heatmap, and a
  sub-window to design around.
- **The older watches (D) are left out**: none is downloaded, they lower `minApiLevel` and the memory
  budgets, and both siblings stop at Connect IQ 5.

The default `DEVICE` is `epix2pro47mm` and the reference resolution 416 x 416, as the owner wears it.
With B260 the mock should also be checked at 260 px (the smallest), 454 px (the largest common one)
and 320 x 360 (the narrow rectangle).

**Issue #4 stays open after this note is merged.** Its outcome is the policy recorded in
`design/DESIGN.md`; this note is the survey and a recommendation. The issue is done when the owner
has decided and the decision is written there.

Open, for the owner:

1. **The policy**: A (54), B260 (69, recommended), B (73), C (76), or D (§7).
2. If B260 or B: whether 0.1.0 ships MIP, or A ships first and MIP follows as Climber Time did. A now
   does not close B later (§6).
3. **The always-on scene on AMOLED**: a masked outline of the plot, or the time and the current heart
   rate only (§3.2). For the mock (#8).
4. **MIP themes**: whether every theme gets a palette rendering, or MIP gets a shorter theme list;
   and whether MIP gets a light-background theme (§4.1).
5. Whether the note's result moves into `design/DESIGN.md` when that file exists (#4's outcome names
   it), with this file kept as the survey behind it.

## 10. Every device definition

How this table was produced: a script in the worktree's scratchpad (not committed) read, for each of
the 94 folders under `~/Library/Application Support/Garmin/ConnectIQ/Devices/`, the keys named in §1
from `compiler.json`, `simulator.json` and `<id>.api.debug.xml`, on 2026-12-02 with SDK 9.3.0
current. Nothing in it is typed by hand. *CIQ* is the lowest and highest `connectIQVersion` of the
part numbers. *Face kB* and *Bg kB* are the `watchFace` and `background` memory limits; `-` means the
product has no such app type. *HR history* is the simulator's model (samples x interval), not a
measurement of the watch. *`SensorHistory` HR API* is whether `SensorHistory.getHeartRateHistory`
is in the device's API file. *Icon* is the launcher icon. An optical sensor is not in the definitions
(§1).

| Product id | Name | Display | bpp | Shape | Resolution | CIQ | Face kB | Bg kB | HR history (simulator.json) | `SensorHistory` HR API | Icon |
|---|---|---|--:|---|---|---|--:|--:|---|---|---|
| `approachs50` | Approach® S50 | amoled | 16 | round | 390x390 | 5.1.0 | 128 | 64 | 2880 x 60 s (48.0 h) | yes | 56x56 |
| `approachs7042mm` | Approach® S70 42mm | amoled | 16 | round | 390x390 | 5.1.0 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 60x60 |
| `approachs7047mm` | Approach® S70 47mm | amoled | 16 | round | 454x454 | 5.1.0 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 70x70 |
| `approachs7243mm` | Approach® S72 43mm | amoled | 16 | round | 416x416 | 6.0.3 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 60x60 |
| `approachs7247mm` | Approach® S72 47mm | amoled | 16 | round | 454x454 | 6.0.3 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 65x65 |
| `d2airx10` | D2™ Air X10 | amoled | 16 | round | 416x416 | 5.0.0 | 128 | 64 | 2880 x 60 s (48.0 h) | yes | 70x70 |
| `d2bravo` | D2™ Bravo | mip | 4 | round | 218x218 | 1.3.1-1.4.4 | 64 | - | none | no | 40x40 |
| `d2bravo_titanium` | D2™ Bravo Titanium | mip | 4 | round | 218x218 | 1.4.4 | 64 | - | 218 x 67 s (4.1 h) | no | 40x40 |
| `d2mach1` | D2™ Mach 1 | amoled | 16 | round | 416x416 | 5.2.0 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 60x60 |
| `d2mach2` | D2™ Mach 2 | amoled | 16 | round | 454x454 | 6.0.3 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 65x65 |
| `d2mach2pro` | D2™ Mach 2 Pro | amoled | 16 | round | 454x454 | 6.0.3 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 65x65 |
| `descentg2` | Descent™ G2 | amoled | 16 | round | 390x390 | 5.1.0 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 60x60 |
| `descentmk343mm` | Descent™ Mk3 43mm / Mk3i 43mm | amoled | 16 | round | 390x390 | 5.1.0 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 60x60 |
| `descentmk351mm` | Descent™ Mk3i 51mm | amoled | 16 | round | 454x454 | 5.1.0 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 60x60 |
| `edge1040` | Edge® 1040 / 1040 Solar | lcd | 16 | rectangle | 282x470 | 6.0.0 | - | 32 | none | no | 40x40 |
| `edge1050` | Edge® 1050 | lcd | 16 | rectangle | 480x800 | 6.0.3 | - | 32 | none | no | 68x68 |
| `edge1060` | Edge® 1060 | lcd | 16 | rectangle | 480x800 | 6.0.3 | - | 64 | none | no | 62x62 |
| `edge540` | Edge® 540 / 540 Solar | lcd | 16 | rectangle | 246x322 | 6.0.0 | - | 32 | none | no | 35x35 |
| `edge550` | Edge® 550 | lcd | 16 | rectangle | 420x600 | 6.0.3 | - | 32 | none | no | 56x56 |
| `edge840` | Edge® 840 / 840 Solar | lcd | 16 | rectangle | 246x322 | 6.0.0 | - | 32 | none | no | 35x35 |
| `edge850` | Edge® 850 | lcd | 16 | rectangle | 420x600 | 6.0.3 | - | 32 | none | no | 56x56 |
| `edgeexplore2` | Edge® Explore 2 | lcd | 16 | rectangle | 240x400 | 5.1.0 | - | 32 | none | no | 36x36 |
| `edgeexplore3` | Edge® Explore 3 | lcd | 16 | rectangle | 360x640 | 6.0.3 | - | 64 | none | no | 39x39 |
| `edgeexplore3plus` | Edge® Explore 3 Plus | lcd | 16 | rectangle | 360x640 | 6.0.3 | - | 64 | none | no | 39x39 |
| `edgemtb` | Edge® MTB | lcd | 16 | rectangle | 240x320 | 6.0.3 | - | 32 | none | no | 36x36 |
| `enduro3` | Enduro™ 3 | mip | 8 | round | 280x280 | 6.0.3 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 40x40 |
| `enduro4` | Enduro™ 4 | mip | 8 | round | 280x280 | 6.0.3 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 40x40 |
| `epix2` | epix™ (Gen 2) / quatix® 7 Sapphire | amoled | 16 | round | 416x416 | 5.2.0 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 60x60 |
| `epix2pro42mm` | epix™ Pro (Gen 2) 42mm | amoled | 16 | round | 390x390 | 5.2.0 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 60x60 |
| `epix2pro47mm` | epix™ Pro (Gen 2) 47mm / quatix® 7 Pro | amoled | 16 | round | 416x416 | 5.2.0 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 60x60 |
| `epix2pro51mm` | epix™ Pro (Gen 2) 51mm / D2™ Mach 1 Pro / tactix® 7 – AMOLED Edition | amoled | 16 | round | 454x454 | 5.2.0 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 60x60 |
| `etrextouch` | eTrex® Touch | lcd | 16 | rectangle | 240x400 | 5.1.1 | - | 32 | none | no | 38x33 |
| `fenix7` | fēnix® 7 / quatix® 7 | mip | 8 | round | 260x260 | 5.2.0 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 40x40 |
| `fenix7pro` | fēnix® 7 Pro | mip | 8 | round | 260x260 | 5.2.0 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 40x40 |
| `fenix7pronowifi` | fēnix® 7 Pro - Solar Edition (no Wi-Fi) | mip | 8 | round | 260x260 | 5.2.0 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 40x40 |
| `fenix7s` | fēnix® 7S | mip | 8 | round | 240x240 | 5.2.0 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 40x40 |
| `fenix7spro` | fēnix® 7S Pro | mip | 8 | round | 240x240 | 5.2.0 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 40x40 |
| `fenix7x` | fēnix® 7X / tactix® 7 / quatix® 7X Solar / Enduro™ 2 | mip | 8 | round | 280x280 | 5.2.0 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 40x40 |
| `fenix7xpro` | fēnix® 7X Pro | mip | 8 | round | 280x280 | 5.2.0 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 40x40 |
| `fenix7xpronowifi` | fēnix® 7X Pro - Solar Edition (no Wi-Fi) | mip | 8 | round | 280x280 | 5.2.0 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 40x40 |
| `fenix843mm` | fēnix® 8 43mm | amoled | 16 | round | 416x416 | 6.0.3 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 60x60 |
| `fenix847mm` | fēnix® 8 47mm / 51mm / tactix® 8 47mm / 51mm / quatix® 8 47mm / 51mm | amoled | 16 | round | 454x454 | 6.0.3 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 65x65 |
| `fenix8pro47mm` | fēnix® 8 Pro 47mm / 51mm / MicroLED / quatix® 8 Pro 47mm / 51mm | amoled | 16 | round | 454x454 | 6.0.3 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 65x65 |
| `fenix8solar47mm` | fēnix® 8 Solar 47mm | mip | 8 | round | 260x260 | 6.0.3 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 40x40 |
| `fenix8solar51mm` | fēnix® 8 Solar 51mm / tactix® 8 Solar 51mm | mip | 8 | round | 280x280 | 6.0.3 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 40x40 |
| `fenix943mm` | fēnix® 9 43mm | amoled | 16 | round | 416x416 | 6.0.3 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 60x60 |
| `fenix947mm` | fēnix® 9 47mm / 51mm | amoled | 16 | round | 454x454 | 6.0.3 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 65x65 |
| `fenix9pro43mm` | fēnix® 9 Pro 43mm | amoled | 16 | round | 416x416 | 6.0.3 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 60x60 |
| `fenix9pro47mm` | fēnix® 9 Pro 47mm | amoled | 16 | round | 454x454 | 6.0.3 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 65x65 |
| `fenix9pro51mm` | fēnix® 9 Pro 51mm | amoled | 16 | round | 466x466 | 6.0.3 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 65x65 |
| `fenix9prosolar47mm` | fēnix® 9 Pro Solar 47mm | mip | 8 | round | 260x260 | 6.0.3 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 40x40 |
| `fenix9prosolar51mm` | fēnix® 9 Pro Solar 51mm | mip | 8 | round | 280x280 | 6.0.3 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 40x40 |
| `fenixe` | fēnix® E | amoled | 16 | round | 416x416 | 6.0.3 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 60x60 |
| `fr165` | Forerunner® 165 | amoled | 16 | round | 390x390 | 5.2.0 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 54x54 |
| `fr165m` | Forerunner® 165 Music | amoled | 16 | round | 390x390 | 5.2.0 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 54x54 |
| `fr170` | Forerunner® 170 | amoled | 16 | round | 390x390 | 6.0.3 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 54x54 |
| `fr170m` | Forerunner® 170 Music | amoled | 16 | round | 390x390 | 6.0.3 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 54x54 |
| `fr230` | Forerunner® 230 | mip | 4 | semi-round | 215x180 | 1.3.1-1.4.4 | 64 | - | none | no | 40x40 |
| `fr235` | Forerunner® 235 | mip | 4 | semi-round | 215x180 | 1.3.1-1.4.5 | 64 | - | 215 x 67 s (4.0 h) | no | 40x40 |
| `fr255` | Forerunner® 255 | mip | 8 | round | 260x260 | 5.2.0 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 40x40 |
| `fr255m` | Forerunner® 255 Music | mip | 8 | round | 260x260 | 5.2.0 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 40x40 |
| `fr255s` | Forerunner® 255s | mip | 8 | round | 218x218 | 5.2.0 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 40x40 |
| `fr255sm` | Forerunner® 255s Music | mip | 8 | round | 218x218 | 5.2.0 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 40x40 |
| `fr265` | Forerunner® 265 | amoled | 16 | round | 416x416 | 5.2.0 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 60x60 |
| `fr265s` | Forerunner® 265s | amoled | 16 | round | 360x360 | 5.2.0 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 60x60 |
| `fr45` | Forerunner® 45 | mip | 4 | round | 208x208 | 1.4.5 | 48 | - | 215 x 67 s (4.0 h) | no | 65x65 |
| `fr57042mm` | Forerunner® 570 42mm | amoled | 16 | round | 390x390 | 6.0.3 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 54x54 |
| `fr57047mm` | Forerunner® 570 47mm | amoled | 16 | round | 454x454 | 6.0.3 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 65x65 |
| `fr70` | Forerunner® 70 | amoled | 16 | round | 390x390 | 6.0.3 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 54x54 |
| `fr955` | Forerunner® 955 / Solar | mip | 8 | round | 260x260 | 5.2.0 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 40x40 |
| `fr965` | Forerunner® 965 | amoled | 16 | round | 454x454 | 5.2.0 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 65x65 |
| `fr970` | Forerunner® 970 | amoled | 16 | round | 454x454 | 6.0.3 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 65x65 |
| `gpsmaph1` | GPSMAP® H1 / H1i Plus | lcd | 16 | rectangle | 282x470 | 5.0.0 | - | 32 | none | no | 32x32 |
| `instinct3amoled45mm` | Instinct® 3 AMOLED 45mm | amoled | 16 | round | 390x390 | 6.0.2 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 60x60 |
| `instinct3amoled50mm` | Instinct® 3 AMOLED 50mm | amoled | 16 | round | 416x416 | 6.0.2 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 60x60 |
| `instinct3solar45mm` | Instinct® 3 Solar / Solar Tactical 45mm / 50mm | mip | 1 | semi-octagon | 176x176 | 6.0.2 | 64 | 32 | 360 x 60 s (6.0 h) | yes | 62x62 |
| `instinctcrossoveramoled` | Instinct® Crossover AMOLED | amoled | 16 | round | 390x390 | 6.0.2 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 38x38 |
| `instincte40mm` | Instinct® E 40mm | mip | 1 | semi-octagon | 166x166 | 6.0.2 | 64 | 32 | 360 x 60 s (6.0 h) | yes | 52x52 |
| `instincte45mm` | Instinct® E 45mm | mip | 1 | semi-octagon | 176x176 | 6.0.2 | 64 | 32 | 360 x 60 s (6.0 h) | yes | 62x62 |
| `marq2` | MARQ® (Gen 2) Athlete / Adventurer / Captain / Golfer / Carbon Edition / Commander - Carbon Edition | amoled | 16 | round | 390x390 | 5.2.0 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 60x60 |
| `marq2aviator` | MARQ® (Gen 2) Aviator | amoled | 16 | round | 390x390 | 5.2.0 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 60x60 |
| `marq3` | MARQ® (Gen 3) Athlete / Adventurer / Aviator / Commander / Golfer / Diver | amoled | 16 | round | 454x454 | 6.0.3 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 65x65 |
| `venu2` | Venu® 2 | amoled | 16 | round | 416x416 | 5.0.0 | 128 | 64 | 2880 x 60 s (48.0 h) | yes | 70x70 |
| `venu2plus` | Venu® 2 Plus | amoled | 16 | round | 416x416 | 5.0.0 | 128 | 64 | 2880 x 60 s (48.0 h) | yes | 70x70 |
| `venu2s` | Venu® 2S | amoled | 16 | round | 360x360 | 5.0.0 | 128 | 64 | 2880 x 60 s (48.0 h) | yes | 61x61 |
| `venu3` | Venu® 3 | amoled | 16 | round | 454x454 | 5.2.0 | 128 | 64 | 2880 x 60 s (48.0 h) | yes | 70x70 |
| `venu3s` | Venu® 3S | amoled | 16 | round | 390x390 | 5.2.0 | 128 | 64 | 2880 x 60 s (48.0 h) | yes | 70x70 |
| `venu441mm` | Venu® 4 41mm | amoled | 16 | round | 390x390 | 6.0.3 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 54x54 |
| `venu445mm` | Venu® 4 45mm / D2™ Air X15 | amoled | 16 | round | 454x454 | 6.0.3 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 65x65 |
| `venusq2` | Venu® Sq 2 | amoled | 16 | rectangle | 320x360 | 5.0.0 | 128 | 64 | 2880 x 60 s (48.0 h) | yes | 40x40 |
| `venusq2m` | Venu® Sq 2 Music | amoled | 16 | rectangle | 320x360 | 5.0.0 | 128 | 64 | 2880 x 60 s (48.0 h) | yes | 40x40 |
| `venux1` | Venu® X1 | amoled | 16 | rectangle | 448x486 | 6.0.3 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 65x65 |
| `vivoactive5` | vívoactive® 5 | amoled | 16 | round | 390x390 | 5.2.0 | 128 | 64 | 2880 x 60 s (48.0 h) | yes | 56x56 |
| `vivoactive6` | vívoactive® 6 | amoled | 16 | round | 390x390 | 6.0.3 | 128 | 64 | 360 x 60 s (6.0 h) | yes | 54x54 |
