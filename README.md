# Heartrate Time

[![build](https://github.com/wkusnierczyk/garmin-heartrate-time/actions/workflows/build.yml/badge.svg)](https://github.com/wkusnierczyk/garmin-heartrate-time/actions/workflows/build.yml)

A Garmin Connect IQ watch face that shows your heart rate over time, not only its current value: the
time and date, the current heart rate, and a plot of the heart rate the face has recorded over the
last hour, the day, the last 24 hours or the week.

Status: in development, not released. The face draws its line, the timeline, the distribution and the
period's lowest, average and highest heart rate, and has its settings, on the watch and in the phone
app; the recording follows. The design record is [`design/DESIGN.md`](design/DESIGN.md).

## What the face shows so far

- **The line**: the time, a heart and the current heart rate, in Saira Semi Condensed, the time 52
  px high on a 416 px screen (the owner's choice on the wrist, #43). Under the heart rate, `BPM`, at
  half size and right-aligned to it. Every text on the face, the labels included, is Saira Semi
  Condensed (#52). The time follows the watch's own 12 or 24 hour setting; on a
  12-hour watch `AM` or `PM` stands under it, at half size, right-aligned to the minutes. Every digit
  has a cell of one width, so nothing moves while the digits tick. The line is centred on what it
  shows, so the whole line moves by half a digit's width when the heart rate passes between 99 and
  100 or becomes `--` (or comes back), and when the hour gains or loses a digit (9 to 10, 12 to 1 on
  a 12-hour watch). Its widest case fits inside the screen and inside the gauge on every screen size
  the face is made for.
- **The heart** takes the colour of the current heart rate: dim amber at 45 beats a minute and below,
  through orange, to bright red at 175 and above (four steps on a 64-colour screen).
- **No reading** (the watch off the wrist, the sensor off): `--` and a grey heart. For up to three
  minutes the newest value of the watch's own heart-rate history stands in first.
- **The date** above the line, as `WED 2 DEC`, right-aligned to the minutes: a Premium setting,
  *Date*, on by default. Lite does not show it. There are no seconds: the owner removed them to keep the line one line at a size that
  reads (#43).
- **The timeline**: the heart rate as the period went by, one bar (or one point of a curve) per bucket
  at the bucket's mean, coloured as the heart. Lite shows the last 24 hours in quarter hours; Premium
  also the last hour by the minute, the day since midnight and the week by the hour. Two themes, bars
  (the default) and a curve with a dim fill under it. The scale runs from the period's lowest to its
  highest value in tens, at least 40 apart; the times at the ends are the period's (the week's are
  dates), with marks between them. Where the history has nothing (the watch off the wrist, before it
  began) the plot has a gap, never a bridged line; with no history at all it reads `recording starts
  now`.
- **The distribution**: how long the heart rate spent in each band over the period, as bars, always in
  the centre layout, each bar as high as its share of the fullest band and coloured by the band's middle
  value. The bands are 10 bpm wide (the default) or the wearer's own heart-rate zones from the watch's
  user profile, labelled `<Z1` and `Z1` to `Z5`. The 10 bpm bands run from 40 to the wearer's maximum
  heart rate rounded up to the next 10 (40 to 190 for a maximum of 185); in Premium they can instead
  follow the period's own lowest and highest value (*Distribution range*, adaptive). A minute below the
  first band counts in it, one above the last in the last. The band limits stand under the boundaries,
  as far apart as their width needs (#52); on the left, the fullest band's time (`45m`, `2.5h`,
  `11h`) at the top and `0` at the bottom.
- **Lowest, average and highest**: the period's lowest heart rate, its average and its highest, each a
  small symbol of three stacked bars and the value after it, the lit bar (bottom, middle, top) saying
  which is which. Under the line inside the gauge, or under the plot in the centre layout; not in
  always-on, and not while the period has no reading. Lite always shows it, with the lit bar white.
  In Premium it is hidden by default (*Low/avg/high*), and a second setting colours the lit bars
  green, yellow and red (*Low/avg/high colours*), both on the watch and in the phone app. The values
  are drawn a digit to a cell, so they never shift as they change. They come from the same data as the plot, so until the
  face's own recording (#15) they cover only the six hours the watch's history holds.
- **Where the plot comes from, for now**: the watch's own heart-rate history, which holds about six
  hours, so the last six hours are drawn and the older buckets are gaps, and the distribution counts
  those six hours. The face's own recording, which covers the whole period, comes with #15 and
  replaces it.
- **Colours** (Premium): Ember, Garmin's zone colours (from the wearer's own zones), Ice and Mono; on a
  64-colour screen each in a few palette steps.
- Two layouts: the line near the top with the timeline under it, or the line in the middle with the
  timeline drawn as a gauge round the bezel, open at the bottom, higher values reaching further in.
  Under the gauge two centred lines give the period's ends and the scale, `10:45 AM to 10:45 AM` (on a
  24-hour watch `10:45 to 10:45`) and `40 to 160`, each `to` at the screen's
  centre. In Lite the wearer chooses the plot: the
  timeline, drawn as the gauge, or the distribution, drawn in the centre. In Premium the timeline's
  layout is a setting, *Layout*; the distribution is always in the centre.
- **Always-on** (AMOLED): the time in grey and the plot as a thin grey line (the timeline's curve, or
  the outline of the distribution's bars as one stepped line), through a
  checkerboard that swaps every minute, so that no pixel stays lit two minutes running. On a 12-hour
  watch `AM` or `PM` stands under the time, as awake.

## Settings

Every setting can be changed on the watch, in the face's own menu (on the epix Pro: hold the middle
left button on the face, *Watch Face*, *Customize*; the path varies between watches), and in the
Connect IQ phone app; the two change the same settings. In the menu each row is a setting with its
value under it: select steps a list to its next value and turns a switch on or off. The value shown
is the one the face draws by.

| Setting | Values | Default | Lite |
|:--|:--|:--|:--|
| Plot | Timeline, Distribution | Timeline | yes |
| Period | Hour, Day, Last 24 h, Week | Last 24 h | the last 24 hours |
| Timeline theme | Bars, Curve | Bars | yes |
| Distribution bands | 10 bpm, Zones | 10 bpm | yes |
| Distribution range | Fixed, 40 to max HR; Adaptive | Fixed | fixed |
| Low/avg/high | On, Off | Off | always on |
| Low/avg/high colours | On, Off | Off | off |
| Layout | Plot in the centre, Plot as a gauge | Plot in the centre | follows the plot |
| Colours | Ember, Zones, Ice, Mono | Ember | Ember |
| Range arc | On, Off | Off | off |
| Range arc ends | 40 to 190, 50 to 170, Adaptive | 40 to 190 | 40 to 190 |
| Date | On, Off | On | off |
| Record history | On, Off | On | yes |
| Clear history | asks *Clear history?* on the watch; a switch on the phone | | yes |

- **Lite** has the same menu: a setting it does not offer is dimmed, shows the value Lite uses, and
  carries an amber star at its right; selecting it does nothing. Lite's phone settings list its own
  five settings only.
- **Not working yet**: low / avg / high and its colours (#48), the range arc and its ends, and the two
  history rows: the face keeps no recording of its own until #15, so *Record history* has nothing to
  stop and *Clear history* nothing to erase. Their settings are stored, and take effect when those
  parts land.
- The 12 or 24 hour format is the watch's own setting, not the face's.

The interactive browser mock is [`design/heartrate-time-simulator.html`](design/heartrate-time-simulator.html):
one file with no build step, opened from disk in a browser, that draws the face from synthetic heart-rate
data with a switch for every setting. Its fonts come from Google Fonts, with a system fallback offline.

What was considered, what is decided and what is still open: [`docs/considerations.md`](docs/considerations.md).

Images and fonts are stored with [Git LFS](https://git-lfs.com): install it (`brew install git-lfs`,
then `git lfs install`) before cloning.

## Fonts

Every text on the face is a bitmap font, of one typeface, under the SIL Open Font License 1.1 and
unchanged from [google/fonts](https://github.com/google/fonts/tree/659809eda7ec80537c26fcc286990c183a71dab0)
at commit `659809eda7ec80537c26fcc286990c183a71dab0`, with its licence beside it:

- [Saira Semi Condensed](https://fonts.google.com/specimen/Saira+Semi+Condensed) for everything (the
  owner's choice on the wrist, #43 for the line, #52 for the labels): `SairaSemiCondensed-SemiBold.ttf`
  and `SairaSemiCondensed-Medium.ttf`, from
  [`ofl/sairasemicondensed`](https://github.com/google/fonts/tree/659809eda7ec80537c26fcc286990c183a71dab0/ofl/sairasemicondensed)
  ([`resources/fonts/OFL-SairaSemiCondensed.txt`](resources/fonts/OFL-SairaSemiCondensed.txt)). Its
  licence reserves the name "Saira"; whether these bitmap conversions may carry it is open (#50,
  [`docs/considerations.md`](docs/considerations.md)).

A watch draws a bitmap font at the one size it was made at, so every screen resolution has its own
set, in `resources-<shape>-<width>x<height>/fonts/`:

- **`Time`**, Saira Semi Condensed SemiBold: the time's digits and colon.
- **`Figures`**, Saira Semi Condensed Medium, at the time's size: the heart rate, and the dashes of a
  missing one.
- **`LineLabels`**, Saira Semi Condensed Medium, at half the time's size: `AM`, `PM` and `BPM`.
- **`Labels`**, Saira Semi Condensed Medium: the date.
- **`Axis`**, Saira Semi Condensed Medium, 21 px at 416: the plots' scale, the timeline's times at
  its ends, the distribution's band limits and zone names, the empty-history text, and the
  lowest, average and highest heart rate's values (#48).
- **`GaugeEnds`**, Saira Semi Condensed Medium, 24 px at 416: the gauge's two bottom lines.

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

`make fonts` regenerates all of it (`make install-ttf2bmp` and `make install-garmin-font-scaler`
install the two tools), and `make check-fonts`, which needs neither, checks the result against the
configuration. The table is generated by `garmin-font-scaler --table` into [`fonts.md`](fonts.md) and
copied here by `make fonts`; never edit it by hand.

<!-- fonts.md: start -->
|   Element   |            Font             | round<br/>416x416 | round<br/>260x260 | round<br/>280x280 | round<br/>360x360 | round<br/>390x390 | round<br/>454x454 | round<br/>466x466 | rectangle<br/>320x360 | rectangle<br/>448x486 |
| :---------- | :-------------------------- | ----------------: | ----------------: | ----------------: | ----------------: | ----------------: | ----------------: | ----------------: | --------------------: | --------------------: |
| Time        | SairaSemiCondensed semibold |                52 |                32 |                35 |                45 |                49 |                57 |                58 |                    40 |                    56 |
| Figures     | SairaSemiCondensed medium   |                52 |                32 |                35 |                45 |                49 |                57 |                58 |                    40 |                    56 |
| Line labels | SairaSemiCondensed medium   |                26 |                16 |                18 |                22 |                24 |                28 |                29 |                    20 |                    28 |
| Labels      | SairaSemiCondensed medium   |                22 |                14 |                15 |                19 |                21 |                24 |                25 |                    17 |                    24 |
| Axis        | SairaSemiCondensed medium   |                21 |                13 |                14 |                18 |                20 |                23 |                24 |                    16 |                    23 |
| Gauge ends  | SairaSemiCondensed medium   |                24 |                15 |                16 |                21 |                22 |                26 |                27 |                    18 |                    26 |
| Menu title  | SairaSemiCondensed medium   |                16 |                10 |                11 |                14 |                15 |                17 |                18 |                    12 |                    17 |
| Menu label  | SairaSemiCondensed medium   |                20 |                12 |                13 |                17 |                19 |                22 |                22 |                    15 |                    22 |
| Menu focus  | SairaSemiCondensed semibold |                24 |                15 |                16 |                21 |                22 |                26 |                27 |                    18 |                    26 |
| Menu value  | SairaSemiCondensed medium   |                14 |                 9 |                 9 |                12 |                13 |                15 |                16 |                    11 |                    15 |
<!-- fonts.md: end -->

`make check-fonts` also works out, from every resolution's bitmaps, the widest line a 12- or 24-hour
watch can draw and fails if it overruns the screen or the gauge anywhere (#43); the table is in
[`design/DESIGN.md`](design/DESIGN.md) §6.2. It does the same for the widest lowest, average and
highest (three three-digit values): inside the gauge or on the screen, and clear of what is above and
below it (§11).

The heart in the line is as tall as the digits, in a box of its own width: their cap height, which `make check-fonts` measures in
every bitmap of the time and the figures.

## Building

Requirements: macOS or Linux, the [Connect IQ SDK](https://developer.garmin.com/connect-iq/sdk/) with
the device definitions of the products in `manifest.xml`, a developer key, `make` and Python 3; for
`make sideload`, `libmtp` (`brew install libmtp`). The SDK is the one selected in the SDK manager: its
path is read from the manager's `current-sdk.cfg`, and no version is written down in this repository.
That default is the macOS one. On Linux, pass `CIQ_HOME=/path/to/ConnectIQ`, the SDK manager's
directory there (the one holding `current-sdk.cfg` and `Devices/`): the SDK follows from it, and
`make sideload` looks the watch up in its `Devices/`. `SDK_BIN=/path/to/sdk/bin` alone picks another
SDK, and is enough for everything but `make sideload`. The key is expected at
`../garmin-keys/developer_key`, beside the checkout; pass `DEV_KEY=/path/to/developer_key` otherwise.

```sh
make build      # the .prg for the epix Pro (Gen 2) 47 mm, the one product until production
make run        # build, start the simulator and load the face into it
make test       # the unit tests, in the simulator
make sideload   # build for the watch connected by USB and copy it over
make check      # the consistency checks, which need no SDK
make fonts      # regenerate the bitmap fonts (needs ttf2bmp and garmin-font-scaler)
make check-store  # build the three editions and check that the store ones hold nothing of the development build
make export EDITION=lite  # the store bundle of an edition, lite or premium
make beta       # the development build's bundle for its store beta, under the beta's own id
make help       # every target and variable
```

### Editions

One source tree builds three apps, each with its own manifest, application id and name. `EDITION`
picks one:

| `EDITION` | App | Output | What it is |
|:--|:--|:--|:--|
| `lite` | Heartrate Time | `HeartrateTime.prg` | the free edition |
| `premium` | Heartrate Time Premium | `HeartrateTimePremium.prg` | the paid edition |
| `dev` | Heartrate Time Dev | `HeartrateTimeDev.prg` | the development build, with a switch between Lite and Premium; no store listing, only a store beta (`make beta`) |

**`dev` is the default while the face is in development**: `make build` and `make sideload` build
the development build, and `make build EDITION=lite` or `EDITION=premium` a store edition. Each
edition has its own unit tests: `make test EDITION=lite`, and so on, one at a time. The default
becomes `lite` before the first release.

### The store bundle

`make export EDITION=lite` (or `EDITION=premium`) builds what the store takes: one signed `.iq` with a
build for every product in the edition's manifest, named by the manifest's version, as
`export/HeartrateTime-<version>.iq` or `export/HeartrateTimePremium-<version>.iq`. The development
build is not exported as an edition: `make export EDITION=dev`, and so a bare `make export` while
`dev` is the default, is refused; its one way to the store is its beta, below. An export of an
edition whose manifest, or any manifest here, carries the beta's id is refused too. A refused export
deletes nothing: the check comes before the previous bundle is removed, so that bundle stays where it
was, as when no SDK or key is found. An export is also the only build of every product, so it is where a product
without a device definition in the SDK manager shows.

The name carries only the manifest's version, so an export on a branch lands on the path of the
released bundle. To try one, write it elsewhere: `make export EDITION=lite EXPORT_DIR=.dev/scratchpad/export`.
An `.iq` is a 7-zip archive: `tar -xOf <bundle>.iq manifest.xml` on macOS (`bsdtar` on Linux) shows the
id, the version and the builds in it, one for each part number.

### The development build

The development build is the face with three additions, none of which is in a store build
(`make check-store` builds the three editions and fails if a Lite or Premium binary holds any of it):

- the face's settings menu with three rows of its own after *Clear history*: the **Edition** switch,
  which makes the build behave as Lite or as Premium (as Lite, Premium's rows are dimmed and starred,
  as in Lite itself), and the face shows `DEV Lite` or `DEV Premium` in its lower part, under
  everything else; **Measurements**, the page below; and **Line sample** (#43;
  [`docs/measurements.md`](docs/measurements.md)), which draws the widest line the watch can show in
  place of the time and heart rate, so that its fit can be judged at any hour;
- collectors that count, while the face is worn, what the design still has to measure on a watch:
  whether the heart-rate calls work in a watch face and in its background service, what the system's
  history holds, how often the face runs with the wrist down, what the storage costs;
- a **measurements page** that shows the figures on the watch.

[`docs/measurements.md`](docs/measurements.md) is the procedure for a day of wear: how to open the
page, what to do, and what to read off after each step.

### The store beta of the development build

A sideloaded face has no settings in the Connect IQ phone app; one installed from the store has. So
the development build also goes to the store as a **beta**, *Heartrate Time Dev (beta)*: one install
whose **Edition** switch shows both editions' settings, in the phone app as on the watch, with the
measurements page. The store editions get betas of their own when their production builds start.

A Connect IQ store beta is a separate app with its own application id, and a bundle uploaded under
another app's id publishes to that app at once. So the beta's id is in no manifest: it is `BETA_ID`
in the `Makefile`, the same for every upload, so that each upload updates the one beta app (as
Matrix Time keeps its Premium beta's). `make beta` builds the bundle:

```sh
make beta       # export/HeartrateTimeDev-<version>-beta.iq
```

[`tools/export-beta.sh`](tools/export-beta.sh) copies the tree (what git would commit), puts the beta
id into the copy's `manifest-dev.xml`, exports the development build there with `make export`'s flags,
for every product in `manifest-dev.xml` (69 until #38 narrows it), and checks the id inside the
finished bundle; the tracked manifests keep their ids throughout, even if the run is interrupted. A
copy rather than a jungle setting, because `monkeyc` will not let a second jungle set
`project.manifest` again, nor take `-m` together with `-f`. The bundle is then searched as
`make check-dev-leak` searches: under the beta id it must hold every string of the development build,
being that build, and its name must match its id. It is checked under `export/.stage/` and moved to
its upload path only once every check has passed, so an interrupted run leaves nothing there.

Uncommitted changes go into the beta too: `make beta` warns about them and lists them, but does not
refuse, since trying work in progress is what a beta is for. Its last lines name the commit the bundle
was built from, with `-dirty` after it when the tree had such changes, and the version to type; both
are also written beside the bundle, in `export/HeartrateTimeDev-<version>-beta.txt`.

Refused: a `BETA_ID` that any manifest carries, and `EDITION=lite` or `premium`. `make
check-manifests` fails a manifest that carries the beta id. `make check-dev-leak` holds each bundle's
name to its id, both ways: a name ending `-beta.iq` must carry the beta id, `HeartrateTime-<version>.iq`
Lite's and `HeartrateTimePremium-<version>.iq` Premium's, and any other name or id fails, so a bundle
copied or renamed to the wrong upload name is caught. Every tool reads a manifest's id through
[`tools/manifest_id.py`](tools/manifest_id.py) (the first `<iq:application`, its `id` in either quotes),
and ids are compared as a bundle writes them, lower case without hyphens; `make test-checks` (part of
`make check`) tests the parser and the names. `make beta` needs the developer key, so CI never builds
it: upload only a bundle built locally.

**The version.** What the store requires: at each upload a version string not used before for that
app, typed by hand. The store reads no version from the bundle and checks the string against nothing
(playbook, `reference/store.md`). Our convention: type exactly `manifest-dev.xml`'s `version`, so that
what is typed matches the bundle's name and the `.txt` beside it. So before each upload after the
first, raise `manifest-dev.xml`'s version (`make check-manifests` lets it differ from the editions')
through a small PR into `dev-0.1.0`, then `make beta` from that merged commit, rather than from a tree
with the change uncommitted, whose bundle would be recorded as `-dirty`.

The owner's steps. **None of steps 2 to 5 has been done yet**: they say what is expected, from the
family's betas and Garmin's documentation, and are to be confirmed at the first upload.

1. `make beta`, from the commit to try.
2. In the [developer dashboard](https://apps.garmin.com/developer/dashboard), upload a new app: the
   `.iq` from `export/`, marked as a **beta app** (as expected; confirm at the first upload). Name it
   *Heartrate Time Dev (beta)*, give it a cover, and type the version the `.txt` names. A beta app is
   expected to be visible to the developer's own account only (confirm at the first upload).
3. On the phone, in the Connect IQ app signed in with the developer account, find *Heartrate Time Dev
   (beta)* and install it on the epix Pro (Gen 2) 47 mm (as expected; confirm how the beta is found).
   Whether the store asks to accept the permission prompt at this point is the check of
   `design/user-data.md`'s procedure 1.
4. On the watch, select it as the watch face. It is expected to be listed as *Heartrate Time Dev*,
   the app's own name, not the listing's (confirm at the first install).
5. Its settings, as expected: in the Connect IQ app, the watch, *My Watch Faces*, *Heartrate Time
   Dev*, *Settings* (the menu names vary between versions of the app; confirm).

**Owner: please report what the dashboard and the phone app actually show** at each of steps 2 to 5
(the upload form's beta option, how the beta is found, its name on the watch, the settings path), so
that this section, `docs/measurements.md` and the family's playbook can be corrected.

Each later upload updates the same beta app: raise the version as above, `make beta` from that commit,
and upload the new bundle to the beta app with that version. **Delete the beta app when it has
served**, at the latest when the store editions get their own betas.

The beta and the sideloaded development build are **two apps on the watch**: the beta has its own id.
Remove the sideloaded one (or leave it unselected), so that the face worn is the one meant. Each
keeps its own measurements: the figures of one are not the other's.

### CI

Every push to `main` or a release branch (`dev-*`) and every pull request runs
[`.github/workflows/build.yml`](.github/workflows/build.yml): `make check` and `make help` on a bare
runner, then, in a container with the SDK and the device definitions, `make build` of the three
editions for one product per screen family (`tools/ci-devices.py`; one family until production),
`make check-store`, `make export` for Lite and for Premium, which builds every product in their manifests, with the
bundles searched for anything of the development build, and `make test` for each edition. `make beta`
is not in CI: it signs with the developer key, which CI never has. The container image is private, so a pull
request from a fork runs `make check` and `make help` only. CI signs with a throwaway key, never the
developer key.

**Until production builds start, the face is built for one product, the epix Pro (Gen 2) 47 mm
(`epix2pro47mm`)**, the owner's watch, where it is tried first by sideloading and through a store beta:
the three manifests list it alone, and `make build DEVICE=<another product>` is refused by the compiler
("not enabled in the application manifest file"). The production list, 69 products (AMOLED, and
64-colour MIP from 260 px), is kept in
[`design/production-products.txt`](design/production-products.txt), and the fonts are still generated
for its nine screen families. That list and the permissions the manifests ask for are provisional
until the design settles. The launcher icon is a placeholder.

Tracked in this repository, and in the family's umbrella as
[`wkusnierczyk/garmin-watch-faces#47`](https://github.com/wkusnierczyk/garmin-watch-faces/issues/47).

## Releases

A `v*` tag is a release of the repository: one tag, one draft GitHub release, one `CHANGELOG.md`
section. Each edition's version is the one in its manifest. Lite is the only edition released so far;
Premium joins [`tools/release-notes.py`](tools/release-notes.py) (`MANIFESTS`, `APPS`, `NAMES`) with
its first release, and the development build never does.

Every release goes through a release branch `dev-<version>`. Its last PR, `[DOCS] Release as X.Y.Z`,
sets the manifest's version and adds the `CHANGELOG.md` section, headed `## X.Y.Z -- YYYY-MM-DD` (two
hyphens, and the date the tag is pushed), and the store's *What's New*,
`store/lite/whats-new-<version>.txt`. Before tagging, check that the tag will be accepted:

```sh
make check-release VERSION=X.Y.Z
```

It refuses, naming everything that is missing, unless `manifest.xml` is not ahead of `X.Y.Z`,
`CHANGELOG.md` has a dated, non-empty section for it, and `store/lite/` has a non-empty
`description.txt` and, when `X.Y.Z` is the manifest's version, `whats-new-X.Y.Z.txt`; otherwise it
prints the release's notes. `make check` tests those refusals (`make test-release`). Then, once `main`
has been fast-forwarded to the release branch:

```sh
git switch main && git pull --ff-only
git log -1 --oneline                # the release PR's commit
make check-release VERSION=X.Y.Z    # and the CHANGELOG.md heading's date is today's
git tag -s vX.Y.Z -m X.Y.Z
git rev-parse 'vX.Y.Z^{commit}'     # that same commit
git push origin vX.Y.Z              # only now: the push starts the signed release
```

The checks come before the push, since one made after it prevents nothing.

The push runs [`.github/workflows/release.yml`](.github/workflows/release.yml):

| Job | What it does |
| :-- | :-- |
| `version check` | refuses a tag that is not on `main`, then runs the check above, with no SDK, and writes the notes |
| `signed bundle` | `make export` for each released edition in the CI image, signed with the developer key; the bundle's name is checked against the manifest's version, and the bundle is searched for anything of the development build |
| `draft release` | a **draft** release for the tag, with that `CHANGELOG.md` section as its notes and the bundle attached |

Nothing is uploaded to the store: publishing the draft and uploading the bundle are done by hand. The
store publishes on upload, and its version field is free text, so type the manifest's version exactly
and paste the *What's New*. The store texts in `store/` are plain text, since the store renders no
Markdown.

The developer key is a secret of the `release` environment, `DEVELOPER_KEY`: the DER key
(`developer_key`, not the PEM), base64-encoded. It is never a repository secret. The environment's
only deployment rule admits `v*` tags, with no branch rule beside it, so GitHub refuses the secret to
a job on any other ref, whatever workflow asks. Set up once, before the first tag, from the main
checkout or a worktree (the key is beside the main checkout):

```sh
gh api -X PUT repos/wkusnierczyk/garmin-heartrate-time/environments/release --input - <<'JSON'
{"deployment_branch_policy": {"protected_branches": false, "custom_branch_policies": true}}
JSON
gh api -X POST repos/wkusnierczyk/garmin-heartrate-time/environments/release/deployment-branch-policies --input - <<'JSON'
{"name": "v*", "type": "tag"}
JSON
key="$(dirname "$(git rev-parse --path-format=absolute --git-common-dir)")/../garmin-keys/developer_key"
base64 < "$key" | gh secret set DEVELOPER_KEY --env release
gh api repos/wkusnierczyk/garmin-heartrate-time/environments/release/deployment-branch-policies \
  --jq '.branch_policies[] | .type + " " + .name'   # exactly one line: tag v*
gh secret list --env release   # names DEVELOPER_KEY
gh secret list                 # stays empty
```

Who can push a `v*` tag can sign a release. The workflow's own check that the tag is on `main` guards
against a mistake, not against intent: it lives in the tagged commit's workflow file, which whoever
pushes the tag also writes. With one account able to push, that is enough. Two ways to harden it,
either or both, for the owner to choose, and at the latest before adding a collaborator:

- a **required reviewer** on the `release` environment (*Settings*, *Environments*, `release`): the
  `signed bundle` job then waits for an approval before it gets the key, at every release;
- a **tag ruleset** restricting who may create `v*` tags (*Settings*, *Rules*, *Rulesets*).
