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
| 2 | the distribution in the centre, 10 bpm bands | the distribution by zones |
| 3 | always-on, the gauge | always-on, the centre |

Each edition's directory holds `<App>Capture.png`, the first frame's raw 416 x 416 screen;
`<App>1.png` to `<App>3.png`, watch renders 200 px wide, for the store gallery and the README; and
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

## The hero

The store's hero is exactly 1440 x 720. `make graphics` writes only a draft, the frames scattered
flat on white, and never `<App>Hero.png` or `<App>Hero-small.png`, the names a published hero takes.

The published hero, `store/lite/graphics/HeartrateTimeHero.png`, with its 900 x 450
`HeartrateTimeHero-small.png` for the README, was composed by an image model (Gemini, 2026-12-03) from
the five full-size frames below, with the prompt in [`tools/hero-prompt.txt`](../tools/hero-prompt.txt),
so that they read as real watches at different angles, and adopted by the owner. Gemini's 2912 x 1440
was trimmed by 16 px of white at each side to 2880 x 1440 and scaled down to the two sizes; the 2880 x
1440 master is kept outside the repository (`.dev/hero-candidates/2026-12-03-gemini.png`).

It shows Lite's and Premium's screens, and serves both editions for now: Premium's copies,
`store/premium/graphics/HeartrateTimePremiumHero.png` and `HeartrateTimePremiumHero-small.png`, are
the same image. A Lite-only hero, from Lite's three frames (inputs 1 to 3, with the prompt's count and
its two Premium screens taken out), is to follow.

Its inputs, in this order, are `make preview`'s first five frames:

1. `frame-01-lite-the-timeline-as-the-gauge.png`
2. `frame-02-lite-the-distribution-10-bpm.png`
3. `frame-03-lite-always-on.png`
4. `frame-04-premium-the-timeline-in-the-centre-date-low-avg-high.png`
5. `frame-05-premium-the-distribution-by-zones.png`

Compose it again whenever what the five frames show changes: `make graphics` does not, and nothing
reports the hero stale.

## Launcher icon and store covers

A heart cut into the face's vertical bars, on black: each bar coloured from the face's Ember by its own
height, and some of them stopping short of the outline, so that the heart's top is ragged like a plot.
It is the owner's pick on #20, candidate F of the icon mock ("a chipped heart of bars", 2026-12-03),
drawn with the mock's numbers exactly by
[`tools/launcher_icon.py`](../tools/launcher_icon.py): seven bars show from 60 x 60 and five below,
so they stay apart at the small sizes. The mock lays out nine bars, or seven, across the box; the
outer two fall outside the heart and are clipped away. Its docstring says how the drawing matches
the mock's canvas (the Bezier heart, the probe for its top, the anti-aliasing).

The launcher icon's size is set per device, from 38 x 38 to 70 x 70 across the production products,
and not per screen, so each size is drawn on its own (never scaled from one image) into
`resources-icon-<size>/`, and `monkey.jungle` maps each product to its own; the fallback,
`resources/drawables/launcher_icon.png`, is the largest size. The sizes and the mapping come from the
products the manifests name and the SDK's device definitions: until production builds start the
manifests name the epix Pro (Gen 2) 47 mm alone, so there is one icon, 60 x 60. When the production
list returns (#42), `make icons` is all it takes to draw every size it needs and map every product.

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

| Product      |    Icon |
| :----------- | ------: |
| epix2pro47mm | 60 x 60 |
