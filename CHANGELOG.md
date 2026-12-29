# Changelog

Everything in Heartrate Time that a user could notice, newest first. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/); the project follows
[semantic versioning](https://semver.org/spec/v2.0.0.html). A section is a code release, tagged `vX.Y.Z`
and shared by both editions. Each edition's version is the one in its own manifest, `manifest.xml`
for Lite and `manifest-premium.xml` for Premium. The owner decides which editions get a new version in
a release -- both, one or neither -- and only those move to the release's version, so the versions can
differ.

Each section is headed `## X.Y.Z -- YYYY-MM-DD`, two hyphens and the date the tag is pushed.

Issue numbers in parentheses point at
[the tracker](https://github.com/wkusnierczyk/garmin-heartrate-time/issues), where the reasoning behind
each change is recorded in full.

## 0.1.3 -- 2026-12-29

Both editions, Lite 0.1.3 and Premium 0.1.3. Nothing changes on the watch.

### Added

* A performance page,
  [`docs/performance.md`](https://github.com/wkusnierczyk/garmin-heartrate-time/blob/main/docs/performance.md),
  with a note on [the face's site](https://wkusnierczyk.github.io/garmin-heartrate-time/): how long the face's
  updates take, measured over a day on one watch. (#79)

### Changed

* Unused measuring code left over from development is gone from both editions. (#126)

## 0.1.2 -- 2026-12-16

Both editions, Lite 0.1.2 and Premium 0.1.2.

### Added

* The About page names the edition, `Lite` or `Premium`, under the version and the build. (#122)

### Changed

* While the face is in use, the background service leaves the face's storage alone; before, it still
  wrote and removed its own turn marker there. This is a precaution against the stored minutes going
  back to an older version, which on one day on a test watch running the development build lost most
  of a morning. The cause is not known, and the problem has not shown again since. (#132)

## 0.1.1 -- 2026-12-07

The first store release of both editions, for the same 69 watches: Lite 0.1.1, free, and Premium
0.1.1, the paid edition. 0.1.0 was tagged but never published: a day on the wrist found the record
losing recorded activities, fixed below.

### Added

* Heartrate Time Premium, the paid edition: a separate app with its own settings and its own record,
  kept for 7 days. Everything in Lite, and three more periods (the last hour, minute by minute; the
  day since midnight, with a red dot marking the current quarter hour; the last week, hour by hour);
  the timeline in the centre as well as round the bezel; with 10 bpm bands, the distribution's range
  fixed or adapted to the period; four colour sets (Ember, Zones, Ice, Mono); the date above the line;
  the lowest, average and highest heart rate shown or hidden (hidden at first), their symbols coloured
  if wished; the period under the gauge named short or long (long on screens of 280 px or more).
  (#8, #13, #15, #16, #17, #18, #48, #75, #89)

### Removed

* *Range arc* and *Range arc ends* are gone from the settings, and Premium ships without them: the arc
  is not drawn yet, and they come back with it (#56). Lite's watch menu had listed them, marked
  Premium. (#100)

### Fixed

* Recorded activities stay in the record. The watch can fill an activity's heart rate into its
  history after the fact, when the face had already copied past those minutes, so they stayed blank.
  The face and its background service now read the last six hours again and fill every minute still
  empty, without changing a minute already recorded, and without undoing *Clear history* or a time
  with *Record history* off. (#104)

## 0.1.0 -- 2026-12-07

Tagged, not published: the store's first release is 0.1.1.

The first code release of Heartrate Time, the free Lite edition, for 69 watches: 54 AMOLED watches on
Connect IQ 5 or later and 15 round 64-colour MIP watches of 260 px or more. (#4, #42)

### Added

* The line: the time, a heart and the current heart rate, in Saira Semi Condensed, the time 52 px high
  on a 416 px screen, `AM` or `PM` under the time on a 12-hour watch. Every digit keeps one cell's
  width, so nothing shifts as the digits change. (#13, #14, #43, #91)
* The heart takes the colour of the heart rate, from dim amber at rest to red at a high heart rate; off
  the wrist the rate reads `--` and the heart turns grey. (#14)
* The face keeps its own record of the heart rate, one value a minute, copied from the watch's
  six-hour history while the face is shown and every two hours by a background service while it is
  not, and erases what is older than 24 hours. Nothing leaves the watch. *Record history* stops the
  recording and *Clear history* erases it. (#1, #2, #3, #5, #15)
* Two plots of the last 24 hours, one at a time: the timeline as a gauge round the bezel, as bars or a
  curve, open at the bottom, with the period and the scale under it; or the
  distribution in the centre, the time spent in each band, the bands 10 bpm wide from 40 bpm to the
  maximum heart rate, or the heart-rate zones. (#16, #17, #52, #75)
* With either plot, the lowest, average and highest heart rate of the last 24 hours. (#48)
* Always-on (AMOLED): only the time over the heart rate, larger, in grey, through a checkerboard that
  swaps every minute, so that no pixel stays lit two minutes running. On MIP watches the whole face
  stays on, redrawn once a minute with the wrist down. (#19, #67, #91)
* Settings on the watch and in the Connect IQ app: the plot, the timeline's theme, the distribution's
  bands, *Record history* and *Clear history*. The watch's menu also lists Premium's settings, marked
  Premium. (#18, #57, #82)
* An About page, the settings menu's last row, with the version, the build and the typeface's credit;
  select opens the font licence's full text. (#66)
* A launcher icon at each watch's own size, and the store cover: a heart of Ember bars. (#20)
