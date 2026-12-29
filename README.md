# Heartrate Time

![SOURCE](.github/badges/source.svg)
[![license](https://img.shields.io/badge/license-MIT-blue)](LICENSE)
[![Garmin build](https://img.shields.io/github/actions/workflow/status/wkusnierczyk/garmin-heartrate-time/build.yml?branch=main&label=Garmin%20build&logo=github)](https://github.com/wkusnierczyk/garmin-heartrate-time/actions/workflows/build.yml)
[![GitHub release](https://img.shields.io/github/v/release/wkusnierczyk/garmin-heartrate-time?label=GitHub%20release&logo=github&color=orange)](https://github.com/wkusnierczyk/garmin-heartrate-time/releases/latest)<br/>
![LITE](.github/badges/lite.svg)
[![Connect IQ Lite](https://img.shields.io/badge/dynamic/regex?url=https%3A%2F%2Fapps.garmin.com%2Fapi%2FappsLibraryExternalServices%2Fapi%2Fasw%2Fapps%2F9fe6c212-044a-4535-abd4-cc93d48cd4d3&search=%22latestExternalVersion%22%3A%22v%3F%28%5B0-9.%5D%2B%29&replace=v%241&label=Connect%20IQ%20Lite&logo=data%3Aimage%2Fsvg%2Bxml%3Bbase64%2CPHN2ZyB4bWxucz0iaHR0cDovL3d3dy53My5vcmcvMjAwMC9zdmciIHZpZXdCb3g9IjAgMCAxNiAxNiI%2BPHBhdGggZD0iTTggMS41IDE1IDE0LjVIMXoiIGZpbGw9IiNjMGMwYzAiIHN0cm9rZT0iI2MwYzBjMCIgc3Ryb2tlLXdpZHRoPSIxIiBzdHJva2UtbGluZWpvaW49InJvdW5kIi8%2BPC9zdmc%2B&color=007CC3)](https://apps.garmin.com/apps/9fe6c212-044a-4535-abd4-cc93d48cd4d3)
[![Lite downloads](https://img.shields.io/badge/dynamic/json?url=https%3A%2F%2Fapps.garmin.com%2Fapi%2FappsLibraryExternalServices%2Fapi%2Fasw%2Fapps%2F9fe6c212-044a-4535-abd4-cc93d48cd4d3&query=%24.downloadCount&label=Lite%20downloads&suffix=%2B&logo=data%3Aimage%2Fsvg%2Bxml%3Bbase64%2CPHN2ZyB4bWxucz0iaHR0cDovL3d3dy53My5vcmcvMjAwMC9zdmciIHZpZXdCb3g9IjAgMCAxNiAxNiI%2BPHBhdGggZD0iTTggMS41IDE1IDE0LjVIMXoiIGZpbGw9IiNjMGMwYzAiIHN0cm9rZT0iI2MwYzBjMCIgc3Ryb2tlLXdpZHRoPSIxIiBzdHJva2UtbGluZWpvaW49InJvdW5kIi8%2BPC9zdmc%2B&color=007CC3)](https://apps.garmin.com/apps/9fe6c212-044a-4535-abd4-cc93d48cd4d3)<br/>
![PREMIUM](.github/badges/premium.svg)
[![Connect IQ Premium](https://img.shields.io/badge/dynamic/regex?url=https%3A%2F%2Fapps.garmin.com%2Fapi%2FappsLibraryExternalServices%2Fapi%2Fasw%2Fapps%2F0b696a8a-b05a-4198-8afb-81236382fd64&search=%22latestExternalVersion%22%3A%22v%3F%28%5B0-9.%5D%2B%29&replace=v%241&label=Connect%20IQ%20Premium&logo=data%3Aimage%2Fsvg%2Bxml%3Bbase64%2CPHN2ZyB4bWxucz0iaHR0cDovL3d3dy53My5vcmcvMjAwMC9zdmciIHZpZXdCb3g9IjAgMCAxNiAxNiI%2BPHBhdGggZD0iTTggMS41IDE1IDE0LjVIMXoiIGZpbGw9IiNjMGMwYzAiIHN0cm9rZT0iI2MwYzBjMCIgc3Ryb2tlLXdpZHRoPSIxIiBzdHJva2UtbGluZWpvaW49InJvdW5kIi8%2BPC9zdmc%2B&color=007CC3)](https://apps.garmin.com/apps/0b696a8a-b05a-4198-8afb-81236382fd64)
[![Premium downloads](https://img.shields.io/badge/dynamic/json?url=https%3A%2F%2Fapps.garmin.com%2Fapi%2FappsLibraryExternalServices%2Fapi%2Fasw%2Fapps%2F0b696a8a-b05a-4198-8afb-81236382fd64&query=%24.downloadCount&label=Premium%20downloads&suffix=%2B&logo=data%3Aimage%2Fsvg%2Bxml%3Bbase64%2CPHN2ZyB4bWxucz0iaHR0cDovL3d3dy53My5vcmcvMjAwMC9zdmciIHZpZXdCb3g9IjAgMCAxNiAxNiI%2BPHBhdGggZD0iTTggMS41IDE1IDE0LjVIMXoiIGZpbGw9IiNjMGMwYzAiIHN0cm9rZT0iI2MwYzBjMCIgc3Ryb2tlLXdpZHRoPSIxIiBzdHJva2UtbGluZWpvaW49InJvdW5kIi8%2BPC9zdmc%2B&color=007CC3)](https://apps.garmin.com/apps/0b696a8a-b05a-4198-8afb-81236382fd64)

A Garmin Connect IQ watch face that shows your heart rate over time, not only its current value: the
time, the current heart rate, and a plot of the heart rate over the last hour, the day, the last 24
hours or the week.

See it on [the face's site](https://wkusnierczyk.github.io/garmin-heartrate-time/), and get it from the
Connect IQ store in two editions: the free
[Lite](https://apps.garmin.com/apps/9fe6c212-044a-4535-abd4-cc93d48cd4d3) and the paid
[Premium](https://apps.garmin.com/apps/0b696a8a-b05a-4198-8afb-81236382fd64), both since 0.1.1,
their first store release (see [Installation](#installation)). What changes between releases is in
[`CHANGELOG.md`](CHANGELOG.md).

![Heartrate Time Lite on four watches: the last 24 hours as a gauge round the bezel in bars, the distribution in 10 bpm bands, always-on, and the gauge as a curve](store/lite/graphics/HeartrateTimeHero-small.png)

> **Note**  
> Heartrate Time is part of a [collection of unconventional Garmin watch faces](https://github.com/wkusnierczyk/garmin-watch-faces), where it is tracked as [`wkusnierczyk/garmin-watch-faces#47`](https://github.com/wkusnierczyk/garmin-watch-faces/issues/47). It has been developed for fun, as a proof of concept, and as a learning experience.
> It is shared _as is_ as an open source project, with no commitment to long term maintenance and further feature development.
>
> Please use [issues](https://github.com/wkusnierczyk/garmin-heartrate-time/issues) to provide bug reports, feature requests or any other comments.
>
> All feedback is wholeheartedly welcome.

## Contents

* [Heart rate over time](#heart-rate-over-time)
* [Editions](#editions)
* [Features](#features)
* [Settings](#settings)
* [Devices](#devices)
* [Installation](#installation)
* [Fonts](#fonts)
* [Build, test, deploy](#build-test-deploy)
* [Licence](#licence)
* [More](#more)

## Heart rate over time

A watch shows the heart rate now; Heartrate Time also shows how it went. Under one line with the time,
a heart and the current heart rate, the face plots the heart rate of a period in one of two ways:

* the **timeline**: the heart rate as the period went by, one bar (or one point of a curve) per bucket
  at the bucket's mean, with a gap wherever there is no reading, never a bridged line;
* the **distribution**: how long the heart rate spent in each band over the period, the bands 10 bpm
  wide or the wearer's own heart-rate zones.

| Period | Window | Bucket | Edition |
|:--|:--|:--|:--|
| Hour | the last 60 minutes | 1 minute | Premium |
| Day | since midnight | 15 minutes | Premium |
| Last 24 hours | the last 96 quarter hours | 15 minutes | Lite, Premium |
| Week | the last 168 hours | 1 hour | Premium |

Under the plot, or under the line, stand the period's **lowest, average and highest** heart rate.

**Where the data comes from.** The face keeps its own recording, one value a minute, copied from the
watch's own heart-rate history, which holds only the last six hours, before the watch forgets it:
while the face is shown, and every two hours from a background service while it is not (in sleep
mode the watch does not draw the face at all, so the service is what records the night). What is
older than the edition's longest period, 24 hours in Lite and a week in Premium, is erased, but only
while this is the selected face. After installing, the plot starts with the six hours the watch
holds. Nothing leaves the watch: no network, no companion app, no analytics. *Clear history* erases
the record and *Record history* stops it. What is recorded, for how long, and why the store lists
each permission: [Your data](docs/privacy.md).

## Editions

Heartrate Time comes in two editions, built from one source tree as two store apps:

* **Heartrate Time**, Lite, is free.
* **Heartrate Time Premium** is paid.

| | Lite | Premium |
|:--|:--|:--|
| Plot | the timeline, drawn as a gauge round the bezel, or the distribution, in the centre | the timeline in the centre or as the gauge, or the distribution |
| Period | the last 24 hours | hour, day, last 24 hours, week |
| Timeline theme | bars or curve | bars or curve |
| Distribution bands | 10 bpm or zones | 10 bpm or zones |
| Distribution range | fixed, 40 bpm to the maximum heart rate | fixed or adaptive |
| Lowest, average, highest | always shown | shown or hidden, coloured or not |
| Colours | Ember | Ember, Zones, Ice, Mono |
| Date | no | a setting |
| The gauge's interval names | short: `24h`, its only period | short or long: `1h`, `1 hour`; `24h`, `24 hours` |

Lite keeps Premium's whole settings menu, with the options it does not offer marked Premium
([Settings](#settings)). Both editions' first release is 0.1.1 (0.1.0 was tagged, never
published). The decisions behind the editions are in
[`docs/considerations.md`](docs/considerations.md), *The editions*.

## Features

<img src="store/lite/graphics/HeartrateTime1.png" align="right" width="200" alt="Heartrate Time at 10:08 AM, the last 24 hours as a gauge round the bezel, with the lowest, average and highest heart rate">
<img src="store/premium/graphics/HeartrateTimePremium1.png" align="right" width="200" alt="Heartrate Time Premium at 10:08 AM, the date above the line and the last 24 hours as bars in the centre, with the lowest, average and highest heart rate">

* **The line**: the time, a heart and the current heart rate, in Saira Semi Condensed, the time 52 px
  high on a 416 px screen. `AM` or `PM` under the time on a 12-hour watch; no unit under the heart rate.
  Every digit has a cell of one width, so nothing shifts while the digits tick.
* **The heart** takes the colour of the current heart rate in the colour set, Ember by default: from
  dim amber at 45 bpm to bright red at 175. With no reading (the watch off the wrist) the rate reads
  `--` and the heart turns grey.
* **The date** above the line, as `WED 2 DEC` (Premium).
* **The timeline**, as bars (the default) or a curve with a dim fill, on a scale from the period's
  lowest to its highest value, the period's times at its ends; with no history at all it reads
  `recording starts now`. In the day period (Premium) a small red dot over the current quarter hour
  marks now.
* **The distribution**, as bars, one per band, each as high as its share of the fullest band, with
  the band limits under the boundaries and the fullest band's time at the top.
* **Lowest, average and highest**, each a small symbol of three stacked bars and the value after it.
* **Two layouts**: the line near the top with the plot under it, or the line in the middle with the
  timeline drawn as a gauge round the bezel, open at the bottom, higher values reaching further in,
  and one line under it: the period, a heart and the scale's bounds, as `24h ♥ 40–160`.
* **Colours** (Premium): Ember, Garmin's zone colours, Ice and Mono.
* **Always-on** (AMOLED): the time over the heart rate, large, in grey, standing still, in every layout,
  through a checkerboard that swaps every minute, so that no pixel stays lit two minutes running.

Every element in detail, with the rules for each: [The face in detail](docs/features.md).

## Settings

Every setting can be changed on the watch, in the watch's own settings menu for the face (on the
epix Pro (Gen 2): hold the middle left button on the face, *Watch Face*, *Customize*; the path varies
between watches). Each row is a setting with its value under it, a switch reading plain `On` or `Off`.
A face installed from the store also has its settings in the Connect IQ phone app, the same settings
as on the watch; a sideloaded face has none there.

| Setting | Values | Default | Lite |
|:--|:--|:--|:--|
| Plot | Timeline, Distribution | Timeline | yes |
| Period | Hour, Day, Last 24 h, Week | Last 24 h | the last 24 hours |
| Timeline theme | Bars, Curve | Bars | yes |
| Distribution bands | 10 bpm, Zones | 10 bpm | yes |
| Distribution range | 40 to max HR; Adaptive | 40 to max HR | 40 to max HR |
| Low/avg/high | On, Off | Off | always on |
| Low/avg/high colours | On, Off | Off | off |
| Layout | Plot in the centre, Plot as a gauge | Plot in the centre | follows the plot |
| Interval names | Short (`1h`, `1d`, `24h`, `1w`), Long (`1 hour`, `1 day`, `24 hours`, `1 week`) | Short | short |
| Colours | Ember, Zones, Ice, Mono | Ember | Ember |
| Date | On, Off | On | off |
| Record history | On, Off | On | yes |
| Clear history | asks *Clear history?* on the watch; a switch in the phone app | | yes |
| About | on the watch only: a page with the version, the build, the edition and the font's credit, and the font's licence in full | | yes |

* **Lite** has the same menu: a setting it does not offer is a row like the others, not dimmed (the
  watch's menu cannot dim a row), with the value Lite uses under its name followed by `· Premium`
  (`Last 24 h · Premium`), and selecting it does nothing. The watch shortens a name or value too long
  for its row; which ones may be cut is in [`design/DESIGN.md`](design/DESIGN.md) §15.2 and §15.3. In the
  phone app Lite lists its own five settings only.
* **Interval names** name the period in the line under the gauge, so it has an effect in the gauge
  layout only, and on larger screens only: from 280 px. On the 260 px watches (the fēnix 7, 7 Pro, 8
  Solar 47 mm and 9 Pro Solar 47 mm, the Forerunner 255, 255 Music and 955) the names are always
  short, since the long ones would reach the screen's edge.
* **Record history** off stops the copying, in the face and in the service; what is stored stays and
  ages out, and once nothing is left the plot reads `recording is off`. **Clear history** ends the
  recording at once and for good: nothing from before it is drawn or copied again, the watch's own
  six hours included, and the plot reads `recording starts now`; the stored pages themselves are
  deleted at the face's next run.
* **About**, the menu's last row (*Credits* under it), is no setting: it opens a page with the version
  installed on the watch, the build (the commit it was made from), the edition (*Lite* or *Premium*)
  and the credit of the typeface: its copyright notice, and the licence's name and where to read it.
  Up and down, or a swipe, scroll it a line at a time; back returns to the menu. Its last line, *Select: full text*, says how to reach the licence's full text: select (or a
  tap) opens it as a page of its own, where up and down turn a page at a time and a bar at the right
  edge says where you are; back returns to the About page. It is on the watch only, in both editions.
* The 12 or 24 hour format is the watch's own setting, not the face's.

## Devices

Heartrate Time is built for **69 products**, listed in [`manifest.xml`](manifest.xml): 54 AMOLED
watches on Connect IQ 5 or later, and the 15 64-colour MIP watches with a round screen of 260 px or
more (the fēnix 7, 7 Pro, 7X and 7X Pro, the fēnix 8 Solar and 9 Pro Solar, the Enduro 3 and 4, and
the Forerunner 255, 255 Music and 955). That is nine screen families: round 260, 280, 360, 390, 416,
454 and 466 px, and the rectangles of the Venu Sq 2 (320x360) and the Venu X1 (448x486). On a MIP
watch the face asks only for the screen's own 64 colours, so a colour ramp becomes steps, and with the
wrist down the whole face stays on, redrawn once a minute.
The face was designed and tried on an epix Pro (Gen 2) 47 mm; the other screens are built and checked
by arithmetic and in CI, not yet seen on the wrist. The reasoning is in
[`design/devices.md`](design/devices.md), and the build side in
[Development](docs/development.md#devices).

## Installation

Install Heartrate Time from the
[Connect IQ store](https://apps.garmin.com/apps/9fe6c212-044a-4535-abd4-cc93d48cd4d3), for example
through the Connect IQ app on the phone. Heartrate Time Premium is a
[separate app](https://apps.garmin.com/apps/0b696a8a-b05a-4198-8afb-81236382fd64) in the store; it
installs alongside Lite and takes nothing over from it. The store publishes a
version only after its review, which takes some days. To try a build from a checkout, or the development build, **sideload** it, with the
watch connected by USB:
`make sideload` ([Development](docs/development.md)), which also creates the development build's
device log on the watch ([The device log](docs/measurements.md#the-device-log)). A sideloaded face
has its settings on the watch only.

The development build is the face with a switch between Lite and Premium (*Edition* on the watch) and a
page of measurements; [`docs/measurements.md`](docs/measurements.md) is the procedure for a day of wear
with it.

## Fonts

The Heartrate Time watch face draws every text in one custom typeface (the settings menu is the
watch's own, in the watch's fonts):

* [Saira Semi Condensed](https://fonts.google.com/specimen/Saira+Semi+Condensed), SemiBold for the
  time and always-on, Medium for everything else, under the SIL Open Font License 1.1
  ([`resources/fonts/OFL-SairaSemiCondensed.txt`](resources/fonts/OFL-SairaSemiCondensed.txt)). The
  licence reserves the name "Saira", so the face's bitmap conversions of it are named Heartrate Semi
  Condensed ([The bitmaps' name](docs/fonts.md#the-bitmaps-name)). The credit, with the font's
  copyright notice, is also on the watch: the settings menu's *About* page, and from it the licence's
  full text, so that the build itself carries the notice and the licence, as the licence's condition 2
  asks of every copy.

> The development of Garmin watch faces motivated the implementation of two useful tools:
> * A TTF to FNT+PNG converter ([`ttf2bmp`](https://github.com/wkusnierczyk/ttf2bmp)).  
> Garmin watches use non-scalable fixed-size bitmap fonts, and cannot handle variable size True Type fonts directly.
> * A font scaler automation tool ([`garmin-font-scaler`](https://github.com/wkusnierczyk/garmin-font-scaler)).  
> Garmin watches come in a variety of shapes and resolutions, and bitmap fonts need to be scaled for each device proportionally to its resolution.

The font development proceeded as follows:

* The typeface was taken from [google/fonts](https://github.com/google/fonts) as True Type (`.ttf`)
  fonts, unchanged.
* The fonts were converted to bitmaps as `.fnt` and `.png` pairs using
  [`ttf2bmp`](https://github.com/wkusnierczyk/ttf2bmp).
* The font sizes were established on the wrist, on an epix Pro (Gen 2) 47 mm, with its 416x416 screen.
* The fonts were then scaled proportionally to the other screen sizes with
  [`garmin-font-scaler`](https://github.com/wkusnierczyk/garmin-font-scaler).

Every font, its size on every screen, and how `make fonts` makes them and `make check-fonts` checks
them: [Fonts](docs/fonts.md).

## Build, test, deploy

To build the face you need macOS or Linux, the
[Garmin Connect IQ SDK](https://developer.garmin.com/connect-iq/sdk/) with the device definitions, a
developer key, `make` and Python 3, and [Git LFS](https://git-lfs.com) before cloning, since images and
fonts are stored with it.

```sh
make build      # the development build for the epix Pro (Gen 2) 47 mm
make build EDITION=lite   # ... or a store edition, lite or premium
make run        # build, start the simulator and load the face into it
make test       # the unit tests, in the simulator
make sideload   # build for the watch connected by USB, as a release build (-r), and copy it over, with its device log
make check      # the consistency checks, which need no SDK
make help       # every target and variable
```

One source tree builds three apps: Lite, Premium, and the **development build**, the default for
`make`, which adds a switch between Lite and Premium and a page of measurements, and is never in a
store build. What the builds need, the editions, the store bundle, CI and the releases are in
[Development](docs/development.md); the store and README images, the hero, the store covers and the
launcher icon in [Graphics](docs/graphics.md).

## Licence

The code is under the [MIT License](LICENSE). The typeface, Saira Semi Condensed, is under the
[SIL Open Font License 1.1](resources/fonts/OFL-SairaSemiCondensed.txt), its TTFs taken unchanged
from google/fonts ([Fonts](docs/fonts.md)). The bitmap fonts made from them (the `.fnt` and `.png`
pairs) are a Modified Version of the font, distributed under the same licence and, since the licence
reserves the name "Saira", named `HeartrateSemiCondensed` instead; the design is Saira Semi
Condensed's, by The Saira Project Authors ([The bitmaps' name](docs/fonts.md#the-bitmaps-name)).

## More

* [Your data](docs/privacy.md): what the face records, where it stays, for how long, and how to
  erase it.
* [The face in detail](docs/features.md): every element, the plots, the layouts and always-on.
* [Fonts](docs/fonts.md): the typeface, its licence, and every font's size on every screen.
* [Development](docs/development.md): build, editions, the store bundle, the development build, CI,
  devices and releases.
* [Performance](docs/performance.md): the time the face takes, measured on the watch over a day with
  the development build.
* [Measuring on the watch](docs/measurements.md): the day of wear with the development build.
* [Considerations and decisions](docs/considerations.md): what was considered, decided and still open.
* [Design](design/DESIGN.md), with its behavioural reference, the
  [browser simulator](design/heartrate-time-simulator.html) (open it in a browser).
* [Changelog](CHANGELOG.md).
