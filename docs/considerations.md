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

### The face, from the first mock

| Element | Decision |
|:--|:--|
| Layout | The time, a heart and the current heart rate on one line; the plot in the centre; the line of lowest, average and highest below it. |
| Plot themes | Bars and curve, a user setting; bars is the default. The curve is drawn thicker than in the first mock. |
| Periods | Hour, day (since midnight), last 24 hours and week are all kept; day and last 24 hours are both wanted. |
| Distribution bands | Bands of 10 bpm or the heart-rate zones, a user setting. |
| Colours | Ember (a ramp from dark red to pale yellow) is the default. A setting offers Garmin's standard zone colours: grey (zone 1), blue (zone 2), green (zone 3), orange (zone 4), red (zone 5). |
| Lowest, average, highest | Hidden by default, shown by a setting. Symbols, not words: three horizontal bars with one lit and two dim, then the value. |
| Gauge | The first mock's ring around the time is replaced by a gauge that does not go all the way round, so its start and end are plain. Its end values are fixed, with reasonable defaults; later it can adapt to the wearer's own range, and a setting can let the wearer choose the end values. |
| Always-on | The time and a grey curve, slightly thicker than in the first mock. The share of lit pixels is calculated, and which pixels are lit changes every minute. |

The second mock proposes 40 to 190 bpm as the gauge's default range, with 50 to 170 and an adaptive
range as alternatives; that proposal is not yet confirmed.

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
- The SDK's own pages disagree on whether a watch face may read this history: one table allows it,
  another leaves it blank, the build tooling allows it. It is taken as usable, to be confirmed on the
  watch first.
- The sample interval may be two minutes rather than one on a real watch (one forum author, four
  posts, no device named).
- The acknowledged defects in the 48-hour history are all reports from the Venu 2 and Venu 2 Plus.
  The design treats every watch as a 6-hour one.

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
- A background run is allowed for faces, at least 5 minutes apart and 30 seconds long, and only for
  the currently selected face. While another face is selected, nothing is recorded.
- The history probably cannot move from Lite to Premium, which are separate apps.

### Retention

*To be designed in #5.*

- Nothing is kept that no selectable period can show: a week at most.
- The rings discard by construction: a new bucket overwrites the oldest.
- Still to design: what happens on a restart, when the face is replaced and comes back, when the
  user erases the history, and how gaps are stored and drawn.

### User data

*Evidence: `design/user-data.md` (#3). Not legal advice.*

- Nothing leaves the watch: no network, no companion app, no analytics. The conclusions below hold
  only while that stays true, in Premium as well.
- Garmin's developer agreement forbids retaining data received from Garmin "without the user's express
  consent", and its review guidelines ask to seek permission before collecting sensitive data. The
  store's upload form asks "Does your app collect user data?" and requires a privacy-policy URL on yes.
- Under the GDPR, a record that stays on the wearer's own watch and never reaches the developer most
  likely leaves the developer outside its duties. The EU rule on storing data on a user's device
  probably does apply, and is met only if the user is told the face records.
- The note recommends: a statement opening the store description and in the README (what is
  recorded, that it stays on the watch, a week at most, how to erase it, not a medical device), a
  privacy page, the install prompt through the sensor permission the face declares anyway, and a
  *Clear history* setting. It stops short of opt-in recording.

### Displays and devices

*Evidence: `design/devices.md` (#4).*

- 76 locally defined products can show a heart-rate history through the newer call: 54 AMOLED, 19
  MIP in 64 colours, 3 two-colour Instincts.
- Recommended: AMOLED plus 64-colour MIP from 260 px up, **69 products**, the same list as Climber
  Time. It costs no API level, memory or icon size over AMOLED only, but it halves the lowest
  execution budget (through the Forerunner 255) and adds the 260 and 280 px layouts.
- **Always-on on AMOLED** is the hard constraint on a plot. The documented limits are 10 % of the
  pixels lit and no pixel lit for longer than 3 minutes (stated for the original Venu; a luminance
  rule since the Venu 2; the 3-minute limit measured by the sibling faces on the epix Pro). A filled
  bar plot breaks the first by itself, and a plot is nearly static, so the lit pixels must change
  every minute.
- MIP has no smooth gradients: the 64-colour palette holds the zone colours and a ten-step heat ramp,
  so the Ember ramp would be drawn in steps there.

## Open

| Question | Whose | Where |
|:--|:--|:--|
| The product list: 69 products with MIP, AMOLED only, or wider. | owner | #4 |
| The consent step for recording: the recommended statement, privacy page, install prompt and *Clear history*, or opt-in. | owner | #3 |
| Build a probe face and wear it for a day, before the design is fixed. | owner | #1 |
| A background service, with its permission, or recording only while the face is shown. | owner | #2 |
| Bucket lengths: 5 minutes for the day, 30 for the week. | owner | #2 |
| Whether losing the history on a move from Lite to Premium is acceptable. | owner | #2 |
| Whether zone limits can change, which makes stored band counts stale. | owner | #2 |
| The gauge: its default range, what it shows, and whether it is on by default. | owner | #7 |
| Which colour sets ship besides Ember and the zone colours. | owner | #7 |
| The retention policy. | design | #5 |

## To measure on the watch

One probe build can serve all four notes (the table is in `design/system-heart-rate.md`):

- whether a face can read the system history, its real depth and sample interval;
- whether the face is updated with the display off, and how fresh the current value is then;
- whether the heart-rate calls work in a face's background run;
- what a restart, another face on screen and a recorded activity do to the history;
- the memory and time a read and a write cost;
- always-on: the lit share and the longest any pixel stays lit, in the simulator's burn-in view and on
  the wrist.
