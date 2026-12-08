# Graphics

The face's images, and how each is made: the [store and README images](#store-and-readme-images)
and the [hero](#the-hero), captured from the face; and the [launcher icon and the store
covers](#launcher-icon-and-store-covers), drawn. All of them are generated, never edited by hand,
except the hero, which an image model composes.

## Store and README images

`make graphics` captures the store galleries, the README's screenshots and a draft hero for each
edition, on the epix Pro (Gen 2) 47 mm (`epix2pro47mm`), into
`store/lite/graphics/` and `store/premium/graphics/`. `make preview` captures the same frames at full
size onto a labelled contact sheet, `.dev/scratchpad/preview/contact-sheet.png`, for review; its
frames are also the inputs of the image model's hero (below).

| Image | Lite | Premium |
|:--|:--|:--|
| 1 | the timeline as the gauge | the timeline in the centre, with the date and low / avg / high |
| 2 | the timeline as the gauge, as the curve | the distribution by zones |
| 3 | the distribution in the centre, 10 bpm bands | always-on (the same in every layout) |
| 4 | always-on (the same in every layout) | |

The curve is Lite's too (the *Timeline theme* setting), so Lite's gallery shows the gauge both ways
(owner, 2026-12-06, #21). Since #67 always-on draws the same block, the time over the heart rate, in
every layout and both editions, so Lite's fourth image and Premium's third are the same picture.

Each edition's directory holds `<App>Capture.png`, the first frame's raw 416 x 416 screen;
`<App>1.png` and on (four for Lite, three for Premium), watch renders 200 px wide, for the store
gallery and the README; and
`<App>Hero-draft.png`, 1440 x 720, with its 900 x 450 `<App>Hero-draft-small.png`, which are not
committed (`.gitignore`): they change on every run, and kept beside the published hero they could be uploaded in its place. `<App>` is
`HeartrateTime` for Lite and `HeartrateTimePremium` for Premium. `<App>Cover.png`, the store cover,
is beside them but is not a capture: `make icons` draws it from the launcher icon
([below](#launcher-icon-and-store-covers)).

### The capture build

The simulator has no heart-rate history, so a capture of the face as it ships would show an empty
plot, at whatever time the clock says. Every image is therefore a build of its own, through
`graphics.jungle`, layered before the edition's jungle (which stays last):

```
monkeyc -f "monkey.jungle;graphics.jungle;lite.jungle" ...
```

The face reads the clock, the watch's 12 or 24 hours, whether it is asleep, the plot's input and the
current heart rate through `source/Now.mc`, whose definitions are annotated `(:live)`.
`graphics.jungle` excludes `(:live)` and adds `capture/`, whose `Now.mc` answers them from
`capture/Frame.mc` (Thursday 3 December 2026, 10:08, a 12-hour watch, a heart rate of 72) and feeds
the plot a fixed, plausible day of heart rate, `capture/Day.mc`, minute by minute, as the pages the
face's own `Rebuild` works the plot data out from: asleep from 23:00 to 06:40, a run with intervals at 07:00, a walk to work, a desk day
with a lunch walk and a meeting, a ride home at 17:40, and the watch off the wrist to charge from
20:40 to 21:10, which the plot shows as a gap. Always-on, which the simulator gives only through its
window, is forced through the sleep flag the face already reads. Everything drawn is the face's own
code in the real simulator; only these inputs are fixed, so the captures are deterministic. The
heart-rate zones are not among them: the zones distribution and the Zones colours take the
simulator's default user profile through `source/ZoneSource.mc`, as the face does on a watch, and stay
the same only because the tester image is pinned by digest. With that profile most of the day is under
zone 1, so Premium's zones frame shows one tall bar.

The gate is fail-closed both ways: `capture/` on any other build's path, or `(:live)` left in, stops
the build with a redefinition in `$.Now`. No edition's jungle excludes `(:live)`, and `capture/` is on
no other jungle's path, so nothing of it reaches Lite, Premium or the development build; `make
check-store` builds all three, and the capture builds of Lite and Premium too (`make check-capture`),
so a change to the face that breaks `capture/` fails CI rather than the next `make graphics`.

`tools/make-graphics.py` holds the inventory: the moment, the settings of each frame (written over
the edition's `properties.xml` defaults in a copy of the tree, never in the repository), the names
and the sizes. The day is described there too, as anchors joined by straight lines and roughened by
seeded noise; `tools/make-graphics.py --write-day` writes `capture/Day.mc` from it, and every run
stops if the file does not match.

### Running it

The captures run the simulator in a container under `Xvfb`, through
[`garmin-graphics-generator`](https://github.com/wkusnierczyk/garmin-graphics-generator) 0.8.1 or
newer, so they need Docker and nothing else: no desktop simulator and no screen-recording
permission. The container is CI's tester image, a private package (`docker login ghcr.io`); it is
amd64 only, and on an arm64 Mac it runs emulated (`PLATFORM=linux/amd64`, the default), a minute or
so per image. The simulator runs at UTC, so the face shows the moment's wall-clock time.

The generator is not on PyPI: `make install-garmin-graphics-generator` installs it from its tag, with
Pillow 11.3.0, in a virtual environment of its own (`~/.local/share/venvs/garmin-graphics-generator`,
`GRAPHICS_VENV`), whose Python the image and icon targets then run in (`GRAPHICS_PYTHON`, which
defaults to it when it exists, else to `python3`); `make check-garmin-graphics-generator` checks it. It needs `git`
and a Python 3 that can make a virtual environment with `pip`; pick one with
`GRAPHICS_VENV_PYTHON=/path/to/python3`. Pillow is pinned because `make check-icons` compares the
icons' and the covers' pixels, which only the Pillow they were drawn with reproduces.

Run `make graphics` again whenever what the face draws changes: nothing reports the images stale.
The hero draft's placement is random, so look at it and run it again if it is poor.

The site's landing page, [`docs/index.html`](index.html), shows copies of these images in
`docs/images/`: both editions' captures and their gallery renders, converted to lossless WebP with
`cwebp -lossless -z 9`. They are WebP and not PNG because the repository stores every `.png` with Git
LFS, and a GitHub Pages site built from a branch serves an LFS file's pointer, not the image.
`make graphics` does not write them: after it, convert the changed images again.
`docs/images/preview.jpg`, the link preview (`og:image`), is Lite's store cover as a JPEG
(`sips -s format jpeg -s formatOptions 90 store/lite/graphics/HeartrateTimeCover.png --out
docs/images/preview.jpg`): after `make icons` redraws the cover, convert it again.

## The hero

The store's hero is exactly 1440 x 720. `make graphics` writes only a draft, the frames scattered
flat on white, and never `<App>Hero.png` or `<App>Hero-small.png`, the names a published hero takes.

Each edition has its own hero. Lite's, `store/lite/graphics/HeartrateTimeHero.png`, with its
900 x 450 `HeartrateTimeHero-small.png` for the README, shows Lite's four screens only (#98, 2026-12-08).
Premium's, `store/premium/graphics/HeartrateTimePremiumHero.png` and `HeartrateTimePremiumHero-small.png`,
is the five-watch hero of 2026-12-06 (#21), with Premium's timeline in the centre, the date, as its fifth
watch.

Both were composed by an image model (Gemini), so that the frames read as real watches at different
angles, and adopted by the owner. The model does not copy every small text or plot exactly, and a model
edit that fixes one slip tends to bring another, or to recompose the whole image.

### Lite's hero (2026-12-08)

Its inputs, in this order, are `make preview`'s first four frames:

1. `frame-01-lite-the-timeline-as-the-gauge.png`
2. `frame-02-lite-the-timeline-as-the-gauge-curve.png`
3. `frame-03-lite-the-distribution-10-bpm.png`
4. `frame-04-lite-always-on.png`

and, fifth, a style reference, Premium's five-watch hero, from which the model takes only the sizes, the
angles and the light, never its count. The prompt is [`tools/hero-prompt-lite.txt`](../tools/hero-prompt-lite.txt):
four watches, left to right alternating back and front, images 1, 3, 4 and 2, so that the two gauges
stand apart.

Gemini drew the curve gauge (image 2) as two smooth arcs, not the frame's curve. Rather than ask the
model again, the frame's own screen was put on that watch: SIFT features of the watch render (bezel,
screws, case) matched to the model's watch, a RANSAC homography, and the display disc warped in through
a mask of radius 206 px, feathered, just inside the render's thin violet line at the display's edge
(208 px of the 416 px display). The other three screens are the model's and match their frames. Its
2000 x 1125 was trimmed to 2000 x 1000 (90 px off the top, 35 off the bottom) and scaled to the two
sizes; the master, the inputs and the script (`fill-screen.py`) are kept outside the repository
(`.dev/hero-inputs/2026-12-08-lite/`). Filling blank-screen layouts this way for every face is
`wkusnierczyk/garmin-watch-faces#55`.

### Premium's hero (2026-12-06)

Composed from the five full-size frames, Lite's four above and fifth
`frame-05-premium-the-timeline-in-the-centre-date-low-avg-high.png`, with the prompt in
[`tools/hero-prompt.txt`](../tools/hero-prompt.txt). Its layout is that of the day's first attempt, which
the owner liked (the screens facing the viewer, none turned outwards), given to the model as a sixth
image, a layout reference (`.dev/hero-inputs/2026-12-06-curve/layout-reference.jpeg`, outside the
repository), from which it takes only the arrangement, the sizes, the angles and the light. Gemini's
2912 x 1440 was trimmed by 16 px of white at each side to 2880 x 1440 and scaled down to the two sizes;
the master is kept outside the repository (`.dev/hero-candidates/2026-12-06-gemini.png`). The owner
accepted it with two slips: on the distribution the last band limit reads `180` where the face draws
`190`, and on the Premium timeline five small dots stand under the baseline where the face draws three.
It served both editions until Lite's own.

Compose a hero again whenever what its frames show changes: `make graphics` does not, and nothing
reports a hero stale.

## Launcher icon and store covers

A heart cut into the face's vertical bars, on black: each bar coloured from the face's Ember by its own
height, and some of them stopping short of the outline, so that the heart's top is ragged like a plot.
It is the owner's pick on #20, candidate F of the icon mock ("a chipped heart of bars", 2026-12-03),
drawn with the mock's numbers exactly by
[`tools/launcher_icon.py`](../tools/launcher_icon.py): seven bars show from 60 x 60 and five below,
so they stay apart at the small sizes. The mock lays out nine bars, or seven, across the box; the
outer two fall outside the heart and are clipped away. Its docstring says how the drawing matches
the mock's canvas (the Bezier heart, the probe for its top, the anti-aliasing).

The launcher icon's size is set per device, from 38 x 38 to 70 x 70 across the 69 products,
and not per screen, so each size is drawn on its own (never scaled from one image) into
`resources-icon-<size>/`, and `monkey.jungle` maps each product to its own; the fallback,
`resources/drawables/launcher_icon.png`, is the largest size. The sizes and the mapping come from the
products the manifests name and the SDK's device definitions: eight sizes for the 69 products, 38,
40, 54, 56, 60, 61, 65 and 70 px, and the fallback at 70 x 70. After a change to the products,
`make icons` is all it takes to draw every size they need and map every product.

The store covers, `store/lite/graphics/HeartrateTimeCover.png` and
`store/premium/graphics/HeartrateTimePremiumCover.png`, are the same drawing at the store's 500 x 500 on
black, at most 300 KB (owner, 2026-12-04, #20): Lite's as it is, and Premium's with the family's
Premium mark, Matrix Time's five-point gold star on a black disc in the top-right corner. The
launcher icons carry no star: Lite and Premium share them.

`make icons` regenerates all of it, the covers and this table included, after a change to the
products or the drawing, and `make check-icons` checks it with no SDK (in CI too): the mapping,
this table, the covers' size and weight, and every icon's and cover's pixels against the renderer.
It checks the sizes against the devices only where the SDK's device definitions are installed; in
CI, which has none, it checks each PNG against its directory's size. Both need
[`garmin-graphics-generator`](https://github.com/wkusnierczyk/garmin-graphics-generator) 0.8.1 or
newer for `GRAPHICS_PYTHON`, installed as in [Running it](#running-it), but neither Docker nor the
tester image.

Each supported product is mapped to the icon its device asks for:

| Product                 |    Icon |
| :---------------------- | ------: |
| approachs7047mm         | 70 x 70 |
| d2airx10                | 70 x 70 |
| venu2                   | 70 x 70 |
| venu2plus               | 70 x 70 |
| venu3                   | 70 x 70 |
| venu3s                  | 70 x 70 |
| approachs7247mm         | 65 x 65 |
| d2mach2                 | 65 x 65 |
| d2mach2pro              | 65 x 65 |
| fenix847mm              | 65 x 65 |
| fenix8pro47mm           | 65 x 65 |
| fenix947mm              | 65 x 65 |
| fenix9pro47mm           | 65 x 65 |
| fenix9pro51mm           | 65 x 65 |
| fr57047mm               | 65 x 65 |
| fr965                   | 65 x 65 |
| fr970                   | 65 x 65 |
| marq3                   | 65 x 65 |
| venu445mm               | 65 x 65 |
| venux1                  | 65 x 65 |
| venu2s                  | 61 x 61 |
| approachs7042mm         | 60 x 60 |
| approachs7243mm         | 60 x 60 |
| d2mach1                 | 60 x 60 |
| descentg2               | 60 x 60 |
| descentmk343mm          | 60 x 60 |
| descentmk351mm          | 60 x 60 |
| epix2                   | 60 x 60 |
| epix2pro42mm            | 60 x 60 |
| epix2pro47mm            | 60 x 60 |
| epix2pro51mm            | 60 x 60 |
| fenix843mm              | 60 x 60 |
| fenix943mm              | 60 x 60 |
| fenix9pro43mm           | 60 x 60 |
| fenixe                  | 60 x 60 |
| fr265                   | 60 x 60 |
| fr265s                  | 60 x 60 |
| instinct3amoled45mm     | 60 x 60 |
| instinct3amoled50mm     | 60 x 60 |
| marq2                   | 60 x 60 |
| marq2aviator            | 60 x 60 |
| approachs50             | 56 x 56 |
| vivoactive5             | 56 x 56 |
| fr165                   | 54 x 54 |
| fr165m                  | 54 x 54 |
| fr170                   | 54 x 54 |
| fr170m                  | 54 x 54 |
| fr57042mm               | 54 x 54 |
| fr70                    | 54 x 54 |
| venu441mm               | 54 x 54 |
| vivoactive6             | 54 x 54 |
| enduro3                 | 40 x 40 |
| enduro4                 | 40 x 40 |
| fenix7                  | 40 x 40 |
| fenix7pro               | 40 x 40 |
| fenix7pronowifi         | 40 x 40 |
| fenix7x                 | 40 x 40 |
| fenix7xpro              | 40 x 40 |
| fenix7xpronowifi        | 40 x 40 |
| fenix8solar47mm         | 40 x 40 |
| fenix8solar51mm         | 40 x 40 |
| fenix9prosolar47mm      | 40 x 40 |
| fenix9prosolar51mm      | 40 x 40 |
| fr255                   | 40 x 40 |
| fr255m                  | 40 x 40 |
| fr955                   | 40 x 40 |
| venusq2                 | 40 x 40 |
| venusq2m                | 40 x 40 |
| instinctcrossoveramoled | 38 x 38 |
