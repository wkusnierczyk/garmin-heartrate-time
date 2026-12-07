# Considerations and decisions

The running record of what shapes Heartrate Time: what was considered, what was found, what the owner
decided, and what is still open. The evidence is in the notes under `design/`; this page gives the
conclusions and points there. Once `design/DESIGN.md` exists (#6), settled decisions move into it and
this page keeps the reasoning.

Last updated 2026-12-02. **Nothing here has been measured on a watch or run in the simulator yet.**
Figures are from the Connect IQ SDK documentation (9.3.0), the device definitions installed locally and
developer-forum reports, and each note marks which is which.

## The idea

Watch faces that show the heart rate usually show its current value only. Heartrate Time shows the
time, the current heart rate, and a plot of the heart rate over a chosen period: the last hour, the
day since midnight, the last 24 hours or the week.

## Decided

| Decision | When |
|:--|:--|
| The face keeps its own recordings of the heart rate. | 2026-12-02 |
| The main plot is the **timeline** (heart rate as the period went by). The **distribution** (time spent per heart-rate band) is a second plot the user can choose. | 2026-12-02 |
| Lite first. Premium is not worked on until Lite is released. | 2026-12-02 |
| A browser mock first, no Monkey C. The face is implemented once the mock is settled (#7, #8). | 2026-12-02 |
| **No seconds**, in either edition: the line stays one line (time, heart, heart rate, `BPM`) at a size that reads on the wrist. On the epix Pro (Gen 2) 47 mm the line at 44 px was too small, and with the seconds a larger line no longer fits inside the gauge (#43). | 2026-12-02 |
| **The line, settled** after two trials on the wrist and a mock of the owner's idea (#43): Saira Semi Condensed, the time at 52 px at 416; `AM`/`PM` under the time, right-aligned to the minutes' right edge, and `BPM` under the heart rate, right-aligned to its right edge, both at half size and dim; the date above the time, right-aligned to the minutes' right edge. The line itself is the time, the heart and the heart rate, centred on what is drawn. Moving the labels under the line is what made room for the larger time: the widest line fits the screen and the gauge on every screen family (`design/DESIGN.md` §6.2). | 2026-12-03 |
| **Every text in Saira Semi Condensed**, chosen on the wrist after a trial in the development build (#52): the labels (`AM`/`PM`, `BPM`, the date, the gauge's bottom lines, the plots' scale, end labels, band limits and zone names, the empty-history text) in Medium; the plots' small texts at 21 px at 416, 1.5 times the former 14; the gauge's two bottom lines at 24 px. The last 24 hours' ends are the time alone, in 12- and 24-hour time. | 2026-12-03 |
| **The bitmaps drop the reserved name "Saira"** (#50): Saira Semi Condensed's SIL OFL reserves the name, and a conversion to another format is a Modified Version (OFL FAQ 2.2), so the bitmap fonts are named `HeartrateSemiCondensed`, in their file names and in each `.fnt`'s `face=` line; the TTFs and the licence keep theirs, and the docs credit Saira Semi Condensed. Nothing on the watch changes ([`fonts.md`](fonts.md#the-bitmaps-name)). | 2026-12-03 |
| **No `BPM` under the heart rate** (owner, 2026-12-06, #91): "it's obvious, and the text only adds visual noise." It goes from the line awake, in every layout, edition and setting, and from always-on, where it stood after the heart rate. Awake nothing else moves: `AM`/`PM` keeps its row under the time, which takes no width of the line, and the time, the heart, the heart rate, the date, the plot and low/avg/high keep their places. In always-on the block is centred on its widest form as before, which now ends at the figures' right edge, or at `AM`'s or `PM`'s end on a 12-hour watch: so it stands further right than with `BPM` (`design/DESIGN.md` §14.2). The `B` goes from both label fonts. | 2026-12-06 |

### The face, from the mocks

Decided by the owner over six rounds of the browser mock (2026-12-02).

| Element | Decision |
|:--|:--|
| Layouts | Two. **Plot in the centre** (the default): the date, then one line with the time, a heart and the current heart rate, the plot below, and the line of lowest, average and highest under it. **Plot as a gauge**: the date, the line and lowest, average, highest in the centre, and the timeline round the inside of the bezel. |
| The gauge | For the timeline only. It covers 270 degrees and is open at the bottom, so its start (lower left, oldest) and end (lower right, newest) are plain. Higher heart rates reach further towards the centre. The start and end times stand in the opening; a small ruler at the start carries the low and the high value. |
| The line | The time is one size in every setting and both layouts: Saira Semi Condensed at 52 px at 416 (owner, 2026-12-03, #43). The line is the time, the heart and the heart rate. In 12-hour time, AM or PM stands under the time, right-aligned to the minutes, half the height of the time, dim (owner, 2026-12-03, #43; before, AM/PM stood before the hour and `BPM` after the rate, on the line). Nothing stands under the heart rate: the `BPM` that stood there, right-aligned to it, went (owner, 2026-12-06, #91, decided above). No seconds (decided above). The heart stands on the baseline, as tall as the digits (owner, on the wrist, 2026-12-02, #43). The line is centred on what is drawn, the heart rate's digits as they are (owner, 2026-12-03, #43), and digits keep their place and size as they change: the line moves by half a cell only when the hour or the heart rate gains or loses a digit. No overrun of the screen or the gauge is acceptable (owner, 2026-12-03, #43), and none remains. |
| Date | Above the line and close to it, right-aligned to the minutes' right edge (owner, 2026-12-03, #43); in Saira Semi Condensed at 22 px at 416, as every text (owner, on the wrist, 2026-12-03, #52). |
| Timeline themes | Bars and curve, a user setting; bars is the default. |
| Timeline axes | A few ticks on each axis and little text. Vertical: the low and the high value only. Horizontal: the actual time at each end (the time alone for the last 24 hours, on a 12- or 24-hour watch, owner 2026-12-03, #52; dates for the week), no ticks at the ends, small disks between: at the quarter points, or at each midnight for the week. |
| Periods | Hour, day (since midnight), last 24 hours and week. |
| Distribution | Always bars, always in the centre. Vertical ticks with the lower and upper value; under the bars, the band limits at the boundaries (every so many bands as their width needs, #52), or `Z1` to `Z5` for zones. |
| Distribution bands | Bands of 10 bpm or the heart-rate zones, a user setting. |
| Distribution range | Fixed by default: from 40 bpm to the maximum heart rate the watch holds for the wearer. A setting switches to a range that adapts to the actual values. |
| Colours | Ember is the default: dim amber for low heart rates, through orange, to bright red for high ones. A setting offers the other sets: Garmin's zone colours as Garmin defines them (grey for zone 1 and below, blue, green, orange, red for zone 5), Ice and Mono. |
| Lowest, average, highest | Symbols, not words: three horizontal bars with one lit and two dim, then the value. A setting shows or hides the line; another colours the symbols (not the values) green, yellow and red. |
| Range arc | An optional arc in the centre layout, from a fixed low to a fixed high heart rate (40 to 190 by default, or 50 to 170, or adapted to the wearer's week): the period's span drawn bright, its average as a notch, the current heart rate as a disk. |
| Always-on | The time and the plot as a grey line, slightly thicker than in the first mock. The share of lit pixels is calculated. Since 2026-12-02 (owner) the time is filled, not outlined, and a checkerboard that swaps every minute replaces the movement; since 2026-12-03 (#43) AM or PM stands under the time, right-aligned to the minutes, as awake. Since 2026-12-04 (#67, the owner's pick from a mock): no plot line, in every layout; the time over the heart rate at 90 px, right-aligned to one edge, `AM`/`PM` and `BPM` at 45 px in one column after it, a heart before the heart rate, all in a lighter grey (`#A8A8A8`), centred on the screen. Since 2026-12-06 (#91): no `BPM`, so `AM`/`PM` alone after the time, and the block centred on what is left. |

### The editions

Decided by the owner, 2026-12-02. Lite is built and released first.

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
| Range arc | No. | Not yet: deferred to #56. Premium's first release, 0.1.1, ships without the arc, and without its two settings, which would change nothing (owner, 2026-12-07, #100); #56 brings it back as a setting. |

Lite keeps the whole settings menu, with the options it does not offer marked as Premium: the row
is a plain row like the others, and its value reads `Last 24 h · Premium` (owner, 2026-12-05, #82).
The menu is the watch's own, which cannot dim a row, so they are not dimmed; they do nothing when
selected (owner, 2026-12-03, #57). From 2026-12-03 to #82 the mark was an amber star at the right
of the row, no text; on the watch the system's row with an icon drew its texts against the star, or
with the star at the left put the texts after it larger than the other rows, and the watches' menu
fonts have no star character, so the star went. On the watch, *Distribution range*'s `Fixed, 40 to max HR · Premium` was
too long and its mark fell off the screen, so its values became `40 to max HR` and `Adaptive`, on the
watch and in the phone app alike (owner, 2026-12-05, #82).

## Considerations

### What the system already holds

*Evidence: `design/system-heart-rate.md` (#1).*

- The watch keeps a short heart-rate history of its own. The device definitions model **6 hours at one
  sample a minute** on the epix Pro and most watches, and 48 hours on ten (the Venu 2 and Venu 3
  families and a few others). No device covers a week.
- On a 6-hour watch the system alone serves the **hour**. The **day** is covered only until 06:00,
  and the **last 24 hours** and the **week** not at all. So the face's own recording is necessary,
  and the system history becomes the source it copies from.
- The documentation says the history goes back only to the last power cycle, so a restart probably
  empties it.
- The SDK's own pages disagree on whether a watch face may read this history through the newer call
  (`SensorHistory`): one table allows it, another leaves it blank, the build tooling allows it. For
  the **current value** it is the other way round: the module table does not tick its module for watch
  faces, while forum threads show faces using it. Both are taken as usable, and both are the first
  things to confirm on the watch.
- The sample interval may be two minutes rather than one on a real watch (one forum author, four
  posts, no device named).
- The acknowledged defects in the 48-hour history are reports from the Venu 2 and Venu 2 Plus (one
  carries a second-hand mention of the epix (Gen 2), a 6-hour watch). Nothing was found either way
  about the other 48-hour watches, and reading 2,880 samples in one call is at the edge of the
  execution limit. The design treats every watch as a 6-hour one.

### Storage use

*Evidence: `design/recording.md` (#2).*

The values are small, and a week of them is small too, provided they are kept as packed bytes.

| Ring | Bucket | Buckets | Per bucket | Stored |
|:--|:--|--:|:--|--:|
| Hour | 1 minute | 60 | 1 byte, the value | 60 B |
| Day and last 24 hours | 5 minutes | 288 | 10 bytes: lowest, mean, highest, count, six band counts | 2,880 B |
| Week | 30 minutes | 336 | 10 bytes | 3,360 B |

- All three together are about **6.3 KB**. The limit is 32 KB per stored value, and the device
  definitions give 10 MB per app (not confirmed on a watch).
- Memory is the tighter budget. A face gets 128 KB on the epix Pro and most watches; 6.3 KB is about
  5 % of it. Unpacked into ordinary arrays of numbers the same data would take about 31.5 KB.
- A background run that handles one ring at a time peaks at about 3.8 KB, or 7.1 KB if a write needs
  a second copy: 6 to 11 % of the usual 64 KB background limit, before code.
- The per-element memory costs behind these figures are assumed, not documented.
- **The six band counts are an assumption that the bands decision above has overtaken.** Six counts
  fit the zones. Bands of 10 bpm over a range like 40 to 190 are about 15 counts, and a setting that
  switches between the two makes counts stored under the other scheme useless. The note's remedy is a
  finer histogram per bucket, from which either scheme is summed: 40 bins cost about 13.4 KB for the
  week alone. What each bucket stores is open (see below), and the figures in this section move with
  it.
- The zones option reads the wearer's zones from the user profile, which is one more permission the
  store lists.

### How to record without storing twice

*Evidence: `design/recording.md` (#2).*

- The recommended recorder **copies the system's history into the face's rings**, both when the face
  is shown and from a background run every 2 to 3 hours. Sampling once a minute while the face is on
  screen is only the fallback: it is not known whether a face is updated at all on an AMOLED watch
  with the display off.
- If the watch confirms 6 hours at one sample a minute, the hour plot reads the system directly and
  needs no ring of its own.
- A run must survive being stopped at any point. Each ring carries its own position marker, and a
  run recomputes the buckets it touches from the system's samples instead of adding to running
  counts. This rests on two assumptions to check: that a storage write is all-or-nothing, and that
  the system returns the same samples when asked twice.
- A background run is allowed for faces, at least 5 minutes after the previous one, stopped after 30
  seconds at the latest, and only for the currently selected face. While another face is selected, nothing is recorded.
- The history probably cannot move from Lite to Premium, which are separate apps.

### Retention

*To be designed in #5.*

- Proposed: nothing is kept that no selectable period can show, so a week at most.
- In the recommended layout the rings discard by construction: a new bucket overwrites the oldest.
- Still to design: what happens on a restart, when the face is replaced and comes back, when the
  user erases the history, and how gaps are stored and drawn.

### User data

*Evidence: `design/user-data.md` (#3). Not legal advice.*

- Nothing leaves the watch: no network, no companion app, no analytics. The conclusions below hold
  only while that stays true, in Premium as well.
- Garmin's terms can be read two ways, and Garmin confirms neither. The developer agreement forbids
  retaining data received from Garmin "without the user's express consent"; whether that covers what
  the face itself holds on the watch is the open reading. The review guidelines ask, "where
  appropriate", to seek permission before collecting sensitive data. A notice is not consent.
- The store's upload form appears to ask "Does your app collect user data?", with a privacy-policy
  URL required on yes. That wording was read from a public store page; the form itself is behind the
  developer login and has not been seen.
- Under the GDPR, a record that stays on the wearer's own watch and never reaches the developer most
  likely leaves the developer outside its duties. The EU rule on storing data on a user's device
  probably does apply, and is met only if the user is told the face records.
- The note recommends: a statement opening the store description and in the README (what is
  recorded, that it stays on the watch, a week at most, how to erase it, not a medical device), a
  privacy page, the install prompt, and a *Clear history* setting. It stops short of a *Record
  history* switch and of opt-in recording, and gives its confidence that this suffices as medium.
- The install prompt exists only if the face declares a sensor permission, which depends on the
  history call chosen (open, below). Its text is about reading sensor data, not about keeping it, and
  has not been seen on a phone.
- **Decided** (owner, 2026-12-05, #21): the upload form's "Does your app collect user data?" is
  answered yes, with the privacy page, [Your data](privacy.md), as the privacy-policy URL; the contact
  route is the repository's issues. The store description opens with the statement's short form.

### Displays and devices

*Evidence: `design/devices.md` (#4).*

- 76 locally defined products can show a heart-rate history through the newer call: 54 AMOLED, 19
  MIP in 64 colours, 3 two-colour Instincts.
- Recommended: AMOLED plus 64-colour MIP from 260 px up, **69 products**, the same list as Climber
  Time. It costs no API level, memory or icon size over AMOLED only, but it halves the lowest
  execution budget (through the Forerunner 255) and adds the 260 and 280 px layouts.
- **Decided: the 69 products** (owner, 2026-12-04, #4), option B260. From #38 to #42 the manifests
  listed the epix Pro (Gen 2) 47 mm alone, so that the face was seen on the owner's watch first,
  sideloaded and through a store beta; #42 listed the 69 again. The MIP look is checked in the
  simulator and on the owner's fēnix 7X Solar (280 px) before the release.
- **Always-on on AMOLED** is the hard constraint on a plot. The documented limits are 10 % of the
  pixels lit and no pixel lit for longer than 3 minutes (stated for the original Venu; a luminance
  rule since the Venu 2; the 3-minute limit measured by Matrix Time on the epix Pro). By arithmetic
  on an assumed plot of 300 by 120 px, a filled bar plot breaks the first by itself. A plot is nearly
  static, so the lit pixels must change every minute.
- MIP has no smooth gradients: the 64-colour palette holds the zone colours and a ten-step heat ramp,
  so the Ember ramp would be drawn in steps there, and its dark-red low end may be lost on a MIP
  screen in daylight (assumed, to check by eye).

## Open

| Question | Whose | Where |
|:--|:--|:--|
| The product list: 69 products with MIP, AMOLED only, or wider. | owner | #4 |
| The consent step for recording: the recommended statement, privacy page, install prompt and *Clear history*; or a *Record history* switch on by default; or opt-in. | owner | #3 |
| Which history call the face uses: the newer one with its permission (and so an install prompt), or the older one with none. | owner | #1 |
| Whether the 48-hour watches are listed although unmeasured. | owner | #1 |
| Whether the hour plot is finer than one point a minute, which the system history cannot give. | owner | #1 |
| Whether 0.1.0 ships with MIP, or AMOLED first and MIP later. | owner | #4 |
| On MIP: every theme in palette colours or a shorter list, and a light background. | owner | #4 |
| Build a probe face and wear it for a day, before the design is fixed. | owner | #1 |
| A background service, with its permission, or recording only while the face is shown. | owner | #2 |
| Bucket lengths: 5 minutes for the day, 30 for the week. | owner | #2 |
| Whether losing the history on a move from Lite to Premium is acceptable. | owner | #2 |
| Whether Lite records a week although it shows 24 hours, so that Premium's week is not empty on an upgrade (if the history can move at all). | owner | #2, #5 |
| What each bucket stores for the distribution, now that bands are a setting: counts per scheme, or a finer histogram that serves both. | design | #2, #5 |
| The retention policy. | design | #5 |

## To measure on the watch

One probe build can serve most of what the notes ask for (the table is in
`design/system-heart-rate.md`):

- whether a face can read the system history and the current value, the history's real depth and
  sample interval;
- whether the face is updated with the display off, and how fresh the current value is then;
- whether the heart-rate calls work in a face's background run;
- what a restart, another face on screen and a recorded activity do to the history;
- the memory and time a read and a write cost.

Not the probe's:

- always-on (the lit share, and the longest any pixel stays lit) needs the face's real scene, in the
  simulator's burn-in view and on the wrist;
- the install prompt's text needs a beta upload, not a sideload;
- what a store update does to the stored history needs a second beta version.
