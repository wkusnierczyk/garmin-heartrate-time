# Heart-rate data a watch face can read from the system

Spike for #1. Input to the storage spike (#2, `design/recording.md`) and the retention policy (#5); the
product list is #4's (`design/devices.md`) and the permission wording #3's (`design/user-data.md`).

**Status: desk research, with the first measurements on the owner's watch added (2026-12-04).** The
sources are the Connect IQ SDK installed locally (9.3.0, the one `current-sdk.cfg` points to on
2026-12-02), the 94 device definitions installed beside it (those downloaded on this machine, not
every product Garmin lists), and Garmin's developer forum. The probe described below was built as the
development build's measurements page (#29, #33; procedure `docs/measurements.md`), and was worn for
about 42 hours on the owner's **epix Pro (Gen 2) 47 mm, firmware 28.08, Connect IQ 6.0.4**. Its figures
are in `design/measurements/2026-12-04.md` and are marked **[measured]** below, beside the question
each answers. **Checks A and B are answered, D and E in part; C and F are not measured**, nor the
activity, another face and the restart: see *Measured on the epix Pro, 2026-12-04*. The day of
2026-12-08 to 09 (`design/measurements/2026-12-09.md`) adds to D, off the wrist, and a restart in part.

Every figure carries one of these marks:

| Mark | Meaning |
| --- | --- |
| **[doc]** | Documented by Garmin: the SDK page is named (paths are under the SDK's `doc/`). |
| **[def]** | Read from the device definitions (`Devices/<id>/simulator.json` or `compiler.json`). These configure the simulator; they are Garmin's data, but not a promise about the firmware. |
| **[sdk]** | Read from another SDK file (`bin/projectInfo.xml`, `bin/api.mir`). |
| **[report]** | A forum post by a developer or a Garmin employee. Not documentation; linked, with the date of the post. |
| **[assumed]** | My inference. Not checked. |
| **[measure]** | Only a watch can tell: see *Measuring on the epix Pro*. Where it stays, it is still unmeasured. |
| **[measured]** | Measured on the owner's epix Pro (Gen 2) 47 mm, firmware 28.08, Connect IQ 6.0.4, on 2026-12-04 (or on 2026-12-08 to 09, where that day is named), with the development build; the screen or log line is named, and transcribed in `design/measurements/2026-12-04.md` (or `design/measurements/2026-12-09.md`). One watch, one firmware, about 42 hours: it says what this watch did, not what every product does. |

## Answer in short

- A watch face can read **the current heart rate** and **a short history** from the system. The SDK's
  own pages disagree on whether a watch face may use two of the three calls involved
  (`Toybox.Activity` for the current value, `Toybox.SensorHistory` for the history); the weight of the
  evidence says it may, and check A of the probe settles it. **On the epix Pro all three calls work in
  the watch face and in its background service, and give values [measured]**: check A below. See *Do
  the calls work in a watch face*.
- How deep the history goes is not documented, and the API has no way to ask **[doc]**. The device
  definitions give a sample interval and a buffer size per device **[def]**: **6 hours** (360 samples,
  60 s apart) on the owner's epix Pro 47 mm and on 66 of the 79 definitions that have a heart-rate
  history; **48 hours** (2880 samples, 60 s) on ten; **about 4 hours** on three old ones. That the depth
  belongs to the device is **[assumed]**. **On the epix Pro the history is 360 samples exactly 60 s
  apart, the oldest 359 minutes old, and the two calls agree on it [measured]**: check B.
- The owner's belief, "a few hours, device-dependent", **agrees with every source found, and is
  measured on the epix Pro: 6 hours.** The other products are not measured.
- So, on the epix Pro, the system history alone can serve **the hour** and nothing longer:

| Period | System history alone, 6 h devices (epix Pro) | System history alone, 48 h devices | Verdict |
| --- | --- | --- | --- |
| Hour | Yes **[def]**, **[measured]** on the epix Pro, at one sample a minute: 60 points | Yes **[def]** | No own recording needed, unless a finer resolution than a minute is wanted |
| Day (since midnight) | The last six hours of it: the whole day so far only while the time is before 06:00; later, the hours from midnight to six hours ago are missing | Yes **[def]** | Own recording needed |
| Last 24 hours | No: a quarter of it | Yes **[def]**, unmeasured, and see the Venu 2 reports below | Own recording needed |
| Week | No | No | Own recording needed |

  "Alone" also assumes the watch has not restarted: the history goes back only "up to the last power
  cycle" **[doc]**. On the epix Pro, one restart (2026-12-09) left the history whole **[measured]**
  (`design/measurements/2026-12-09.md`, *Still unmeasured*, step 8).
- What the system history is good for beyond the hour plot is **backfill**: after the face was off
  screen (another face, an app, an activity) or after the face itself restarted, up to 6 hours of
  one-minute samples can be read back instead of leaving a gap. `design/recording.md` builds the
  recorder on exactly this (archiving the system history into the face's own rings). Whether an
  activity leaves a hole in the history is an open report, **[measure]** (not run yet). **Through a
  night in sleep mode the face had an `onUpdate()` in only 5 minutes of the hours 23 to 05, while its
  background service read the full 6 hours at every run [measured]** (checks D and A below): backfill
  is what records the night. That the system stops drawing the face in sleep mode is the owner's
  reading of it **[assumed]**.

## Do the calls work in a watch face

Four SDK sources bear on it, and they do not agree:

| Source | `Toybox.Activity` | `Toybox.ActivityMonitor` | `Toybox.SensorHistory` |
| --- | --- | --- | --- |
| Module table, `docs/Connect_IQ_Basics/App_Types.html` **[doc]** | **not** ticked for Watch Face | ticked | ticked |
| Permission table, `docs/Core_Topics/Manifest_and_Permissions.html` **[doc]** | no permission exists | no permission exists | the `SensorHistory` permission has **no mark** under Watch Face |
| `bin/projectInfo.xml`, `permissionMap appType="watchface"` **[sdk]** | not applicable | not applicable | `SensorHistory` listed, with no dependency |
| `bin/api.mir`, the compiler's API description **[sdk]** | no `disableWatchFace` on the module, on `getActivityInfo` or on `currentHeartRate` | none on the module or on `getHeartRateHistory` | none on the module or on `getHeartRateHistory` |

- The module table says a module outside its list "will result in a Symbol Not Found error" **[doc]**.
- In `api.mir`, the modules a watch face cannot use carry `disableWatchFace = true`: `Toybox.Sensor`,
  `Toybox.Ant`, `Toybox.Communications`, `Toybox.Attention` and eleven other entries, which matches the
  module table for those. That the attribute means "barred from the watch-face process" is my reading
  of it, not something documented **[assumed]**. None of the three modules here has it, and neither
  history function has `disableBackground`.
- Practice agrees with `api.mir` **[report]**: watch faces read `currentHeartRate`
  ([thread 5977](https://forums.garmin.com/developer/connect-iq/f/discussion/5977/how-to-get-current-hearth-rate-on-watch-faces),
  [thread 286382](https://forums.garmin.com/developer/connect-iq/f/discussion/286382/stress-and-heart-rate-in-low-power-mode)),
  and a watch face that draws a graph from `SensorHistory.getHeartRateHistory` "works in all devices
  except Venu 2 series"
  ([bug report, January 2022](https://forums.garmin.com/developer/connect-iq/i/bug-reports/getheartratehistory-venu-2)).

So I take all three as usable in a watch face **[assumed]**, on the strength of `api.mir`,
`projectInfo.xml` and the reports, against one table each. **Check A of the probe is what settles it**,
and recommendation 3 (the choice of `SensorHistory`) rests on it. `design/recording.md` and
`design/user-data.md` found the same contradiction on `SensorHistory` and read it the same way.

**Settled on the epix Pro [measured]:** all three work in the watch face and in its background
process, with no failure in about 42 hours (screens 1 and 9; check A below). What the two tables
leave out does not hold on this watch.

## The current value

`Activity.getActivityInfo().currentHeartRate`, a `Number` in beats per minute or `null`, API level
1.0.0 **[doc: `Toybox/Activity/Info.html`]**. No permission **[doc: no "Requires Permission" on
`Toybox/Activity.html`; sdk: `Activity` is not in the permission list of `bin/projectInfo.xml`]**.

The advice of the forum's most active member, for watch faces **[report, thread 5977, 2017-09-26]**:
"On some devices. you can use Activity.Info.currentHeartRate. I check that first, and if it's null, use
the newest sample from ActivityMonitor.getHeartRateHistory." Note the opening: "on some devices". Which
devices lack it was not established here; the same author later wrote "on many (with the latest
sensor)" **[report:
[thread 6674](https://forums.garmin.com/developer/connect-iq/f/discussion/6674/bug-24-7-heart-rate-misses-readings-while-recording-an-activity), 2018-03-12]**.
On the epix Pro it is there and gives a value: 1,205 reads with a number and 22 `null` in about 42
hours **[measured]**, check A.

It is `null`:

- when the watch is not worn: "on a real device, it will be null if you're not wearing the watch, and
  the newest sample will be invalid for the same reason" **[report, thread 5977, 2017-12-27]**;
- in the simulator "unless you use simulation and simulate data or play back a .fit with HR data"
  **[report, same post]**.

**Freshness.** How often the face can *read* it is documented; how often the *value changes* is not.

| State | Reads | Source |
| --- | --- | --- |
| High power (about ten seconds after a wrist gesture or on returning to the face) | `onUpdate()` every second | **[doc: `Toybox/WatchUi/WatchFace.html`]** |
| Low power | `onUpdate()` at the top of every minute | **[doc, same page]** |
| Low power, where partial updates exist | `onPartialUpdate()` in the other 59 seconds, inside the power budget | **[doc, same page]** |
| Low power on the epix Pro | Once a minute only: the supported-devices list of `WatchFace.onPartialUpdate` (75 products) has no epix and no Venu **[doc, same page]**; "With the AMOLED devices, onPartialUpdate() isn't used" **[report, thread 286382, 2022-02-18]** | **[measured]**, check D: 60 minutes of 60 with an `onUpdate()`, nearly all of them asleep, in six hours worn by day (always-on display **[assumed]** on); 43 to 55 in five others, for reasons not known; through a night in sleep mode, 5 minutes in the hours 23 to 05. On 2026-12-09, always-on on (the owner): the always-on scene drawn about 41 times a minute by day, 16 to 57 by two-hour window, not once (`design/measurements/2026-12-09.md`, *4*). `onPartialUpdate()` was not counted |

Whether the value read at the top of a low-power minute is a live reading or an older one: check E.
**Measured**: a low-power read and the first value read awake within ten seconds after it differ by
1.2 bpm on average over 94 pairs **[measured]**. That this makes the low-power value live is the
reading `docs/measurements.md` gives it (*Reading screen 6*), not a measurement. The controlled rise
that would make the comparison with the history decisive (`docs/measurements.md`, step 4) was not
run. On newer optical sensors an app "can use
Activity.getActivityInfo().currentHeartrate, and see the HR every second" **[report, thread 6674]**.

`design/recording.md` raises a separate question that bounds all of this: whether `onUpdate()` runs at
all on an AMOLED watch while the display is off (its M6). If it does not, the current value is only
ever read while the wearer is looking.

Two fallbacks when it is `null` or the symbol is missing:

- the newest sample of the history (at most a minute or two old, and itself invalid off the wrist);
- the system's heart-rate complication, `Complications.COMPLICATION_TYPE_HEART_RATE`, "a non-negative
  Number in beats per minute or null", API level 4.2.0, permission `ComplicationSubscriber`, and only
  watch faces can subscribe **[doc: `Toybox/Complications.html`, `docs/Core_Topics/Complications.html`]**.
  The module page and `api.mir` give 4.2.0 for the module; the module table and the permission table
  give 4.1.0 **[doc]**; 4.2.0 is the safe reading. Its update cadence is not documented **[measure]**.

## The history

Two calls return the same kind of data. Both say: "Get the heart rate history for the given period, up
to the last power cycle. This function always returns the most recent heart rate samples. The time
between each sample in the iterator may be device dependent." **[doc]**

| | `SensorHistory.getHeartRateHistory(options)` | `ActivityMonitor.getHeartRateHistory(period, newestFirst)` |
| --- | --- | --- |
| Page **[doc]** | `Toybox/SensorHistory.html` | `Toybox/ActivityMonitor.html` |
| Minimum API level **[doc]** | 2.1.0 | 1.2.1 (iterator, sample and `INVALID_HR_SAMPLE`: 1.2.2) |
| Available to watch faces | Sources disagree; taken as yes (*Do the calls work in a watch face*) | Yes **[doc: `App_Types.html` table]**, **[sdk]** |
| Manifest permission | `SensorHistory` **[doc: "Requires Permission"]**; allowed for `watchface` in `projectInfo.xml` **[sdk]**, unmarked for Watch Face in the permission table **[doc]** | None **[doc: no "Requires Permission"; sdk: no such permission exists]**. The `App_Types.html` table stars the module as needing one; no permission by that name exists, so I read the star as a documentation slip **[assumed]** |
| Period | `:period`: `null` or absent = all there is; a `Time.Duration` = that long back; a `Number` = the last N entries **[doc]** | The same three, as the first argument **[doc]** |
| Order | `:order`: `ORDER_NEWEST_FIRST` (0, the default) or `ORDER_OLDEST_FIRST` (1) **[doc]** | `newestFirst`: `true` or `false`, required **[doc]** |
| Sample | `SensorSample`: `data` (`Number`, `Float` or `null`), `when` (`Time.Moment`) **[doc]** | `HeartRateSample`: `heartRate` (`Number` or `null`), `when` (`Moment` or `null`) **[doc]** |
| Invalid sample | `data` is `null` **[report]** | `heartRate == ActivityMonitor.INVALID_HR_SAMPLE` (255) **[doc]** |
| Iterator | `next()`, `getMin()`, `getMax()`, `getOldestSampleTime()`, `getNewestSampleTime()` **[doc]** | `next()`, `getMin()`, `getMax()` **[doc]** |

Notes on the table:

- **The two are said to be the same data** **[report]**: "the two (AM and SH versions) are basically the
  same but they show an invalid HR differently. In AM you see 255, in SH, a null"
  ([ActivityMonitor and SensorHistory vs. Sensor](https://forums.garmin.com/developer/connect-iq/f/showcase/167585/activitymonitor-and-sensorhistory-vs-sensor), 2019-07-13).
  A `null` sample among numbers is also visible in simulator output pasted in
  [thread 318666](https://forums.garmin.com/developer/connect-iq/f/discussion/318666/sensorhistory-data-missing-most-recent-half-hour).
  Whether the two calls return the same samples on the epix Pro: **they agree [measured]**, check B:
  over the stretch both walks cover, 360 samples, the same count, the same number of invalid samples
  and the same sum of values (screen 3, `S=A same`; log, `HRT S=A same over 360`; the comparison is of
  those three figures, `dev/source/HistoryWalk.mc`, not sample by sample), the same depth, interval
  and range, and no `ActivityMonitor` sample without a `when` (`nw0`).
- **The declared type of `:period` for heart rate has no `Null`** (`{ :period as Lang.Number or
  Time.Duration, :order as SensorHistory.Order or Null } or Null`), unlike the other sensors on the same
  page, although the text allows `null` **[doc]**. Under the type checker, leave the key out instead of
  passing `null` **[assumed]**.
- **Do not plot from `getMin()` and `getMax()`.** A developer calling them on the `ActivityMonitor`
  iterator of a fēnix 5X Plus reports: "after removing the watch for a few hours to sleep, both values
  were set to 255 ( yes, 255 -> invalid)" **[report:
  [Reading min and max HR from a watch face](https://forums.garmin.com/developer/connect-iq/f/discussion/7094/reading-min-and-max-hr-from-a-watch-face), 2018-07-13]**.
  That is the case where every sample is invalid. What they return when valid and invalid samples are
  mixed is not shown there; that the marker takes part in the maximum is my guess **[assumed]**, check B
  logs both. **On the epix Pro, with 8 invalid samples among 360, both iterators' `getMin()` and
  `getMax()` gave 47 and 102, the range computed from the valid samples: the marker did not take
  part [measured]** (screens 2 and 3, `47-102 it 47-102`). That says nothing of the all-invalid case
  of the report. Computing the range while iterating costs nothing and avoids the question.
- **A `Duration` period is documented and unverified on the watch.** In the simulator it misbehaves:
  the canned samples carry fixed times, so "you say you want the last 10 minutes of data, and the sim
  was running for an hour, you won't see any samples" **[report:
  [How to simulate `getHeartRateHistory` data](https://forums.garmin.com/developer/connect-iq/f/discussion/379770/how-to-simulate-sensorhistory-getheartratehistory-data), 2024-08-04]**.
  No report found says it fails on a device. (An earlier version of this note read thread 7094 as one;
  there, "no luck" with `Time.Duration(14400)` and with the screen width as a count means the minimum
  and maximum did not match the native widget's, not that the call returned nothing.) Check C settles
  it. Until then a `Number` is the safer period, because it is also what caps the work on a 48-hour
  device. **Still unmeasured**: the development build has no step for check C.
- **The depth cannot be queried.** There is no capacity call **[doc: by absence]**. The only way is to
  ask for everything and look: count the samples, and compare `getOldestSampleTime()` with
  `getNewestSampleTime()`. On the epix Pro that look, an iterator with no period, gives an oldest
  sample 359 minutes old and a newest 53 seconds old **[measured]** (screen 12, `dep ok val`, `old
  359m new 53s`): no deeper than the 360 samples. The documentation promises nothing: "There are no
  guarantees on the sample interval or that the requested range will be available" **[doc: `docs/Core_Topics/Quantifying_the_User.html`]**.
- **No synced data.** "Get the user's heart rate samples as recorded over the previous hours on the
  device. This does not have access to synced data" **[doc, same page]**: what Garmin Connect holds for
  the week is out of reach.

### Depth and interval per device

Each device's `simulator.json` has a `sensorHistory` list; its `heartrate` entry gives `interval`
(seconds) and `size` (samples) **[def]**. Read with a script from the 94 definitions installed on this
machine. That is not every product: `design/devices.md` counts 40 products in the documented device
list of the call that have no downloaded definition. The entry does not say which call it describes;
applying it to `ActivityMonitor.getHeartRateHistory` as well is **[assumed]**.

| Interval × size | Depth | Definitions | Which |
| --- | --- | --- | --- |
| 60 s × 360 | **6 h** | 66 | **epix Pro (Gen 2) 42/47/51 mm**, epix (Gen 2), fēnix 7 / 7 Pro / 8 / 9 / E, Enduro 3 / 4, Forerunner 165 / 170 / 255 / 265 / 570 / 70 / 955 / 965 / 970, Instinct 3 / E / Crossover AMOLED, MARQ 2 / 3, Venu 4, Venu X1, vívoactive 6, Approach S70 / S72, D2 Mach 1 / 2, Descent G2 / Mk3 |
| 60 s × 2880 | **48 h** | 10 | Venu 2 / 2S / 2 Plus, Venu 3 / 3S, Venu Sq 2 / Sq 2 Music, vívoactive 5, D2 Air X10, Approach S50 |
| 67 s × 215 or 218 | **about 4 h** | 3 | Forerunner 45, Forerunner 235, D2 Bravo Titanium (Connect IQ 1.x: no `SensorHistory` module, only the `ActivityMonitor` call) |
| none | — | 15 | Edge, eTrex, GPSMAP (no watch-face type), Forerunner 230, D2 Bravo |

`design/devices.md` recommends a product list (its option B260, 69 products, API level 5.0.0 and
later) that leaves the three old definitions out and keeps all ten 48-hour ones, which are AMOLED.

Read this table with care:

- It is what the **simulator** is configured with. Whether the firmware of the epix Pro really keeps 360
  one-minute samples: **it does [measured]**. Both calls return 360 samples, the oldest 359 minutes
  old, every interval 60 s (smallest, median and largest), none over 150 s and none under 45 s
  (screens 2 and 3: `n360`, `old 359m`, `med 60 max 60`, `min 60 g0 s0`). Every summary on screen 13
  and in the log has 360 samples, the oldest 359 or 360 minutes old (`S 10:00 360 360m`), and the
  log's all have `d=60/60/60`. The other 65 definitions of the row, and the 48-hour and 4-hour
  rows, are not measured.
- Two things in the forum agree with it. A bug report pastes the history of a real Venu 2: its summary
  line reads `2880 date null:0 invalid:2833 hr null:0 hr not null:47`, and the pasted timestamps step
  by 60 (`1635339360`, `1635339420`, `1635339480`, …), so 2880 entries a minute apart, of which 2,833
  were invalid **[report:
  [venu2(plus): heart rate history has wrong when value](https://forums.garmin.com/developer/connect-iq/i/bug-reports/venu2-plus---heart-rate-history-has-wrong-when-value), 2022-01-07; the spacing is read from the data, not stated in the report]**.
  And the old devices' "about 4 hours" is what the old threads say: "it seemed common that the max
  range of getHeartRateHistory was about 4 hours", "with a vahr, it was 148 samples, each 94 seconds
  apart", the count following the width of the screen **[report, thread 7094, 2018-07-13;
  [Heart rate sample frequency for history](https://forums.garmin.com/developer/connect-iq/f/discussion/4202/heart-rate-sample-frequency-for-history), 2016-12-05]**.
- One voice in the forum disagrees with the 60 seconds, in four threads over six years, never naming a
  device **[report, all by the same author]**: "a watch with SensorHistory, that saves a sample every
  couple minutes" (thread 6674, 2018-03-12); "they both only update every couple minutes" (thread
  167585, 2019-07-13); "On a real device, getHeartRateHistor is only saved every couple minutes"
  (thread 379770, 2024-08-04); "samples are only saved about every two minutes"
  ([The interplay of activities and `getHeartRateHistory`](https://forums.garmin.com/developer/connect-iq/f/discussion/382099/the-interplay-of-activities-and-gethearratehistory), 2024-08-28).
  If that holds on the epix Pro, 360 samples would be 12 hours, or the buffer would be 180 samples.
  **It does not hold on the epix Pro [measured]**: a sample every 60 s, the bullet above.
- **The 48 hours are unmeasured, and the two oldest of the ten devices have open defect reports.** For
  the Venu 2 and Venu 2 Plus **[report]**: the iterator returning only `null` in watch faces ("On the
  Venu2 min, max and sample are always NULL",
  [2021-12-11](https://forums.garmin.com/developer/connect-iq/i/bug-reports/the-heart-rate-history-iterator-never-returns-valid-data-on-the-venu2);
  the January 2022 report cited above), and the timestamps being wrong, the newest sample about 40
  hours old (the 2022-01-07 report). Garmin set all three to "Acknowledged" on 2025-02-20; no fix is
  posted in them, and their state in 2026 is unknown. The first carries one second-hand mention of the
  epix (Gen 2), a 6-hour device ("Possibly the same issue on the Epix2 as a user of my watch faces who
  owns an Epix2 has reported the issue", 2022-02-27), with nothing after it. **Nothing was found, good
  or bad, about the history on the Venu 3, the vívoactive 5 or the other 48-hour devices.**

### Gaps and invalid samples

- Off the wrist: invalid samples (`null` or 255) **[report, threads 5977 and 7094]**. Whether the buffer
  holds an invalid entry per minute or skips the minute: **an entry [measured]**, for the invalid
  samples seen: 8 of 360 were invalid at 10:27 (4 at 10:00, 9 at 10:42) while the 360 still spanned 359
  minutes with no interval other than 60 s (screens 2, 3 and 13; log `i9`). Where they came from is
  **unknown**: the watch lay on a table while the 10:27 photographs were taken, and the count grew
  from 4 to 8 to 9 around then, but which minutes were invalid is not recorded. **On 2026-12-09
  [measured]** every invalid entry the log could place was the watch off the wrist on the cable: about
  ten minutes on it read as ten entries without a value (`-10`), the 360 entries still over 359
  minutes, every interval 60 s; the page's photo sessions added none
  (`design/measurements/2026-12-09.md`, *3*). So off the wrist is the likely source of 2026-12-04's
  too **[assumed]**. Place samples by `when`, never by the index.
- A sample of the `ActivityMonitor` call may come without a time: `HeartRateSample.when` is declared
  `Moment or Null` **[doc]**, where `SensorSample.when` is a `Moment`. A sample with no `when` cannot be
  placed on a timeline: the face skips it, and the probe counts such samples (check B). Whether any
  occur on the watch: **none in any summary [measured]** (screen 3 and log, `nw0`), which removes the
  reason to prefer the `SensorHistory` call on this count, on this watch.
- **During a recorded activity: possibly a hole.** A developer's watch face, which counted time in
  heart-rate zones from the history, reports: "After saving that and returning to my watch face, none
  of the HRs from that session were processed in the history of the watch face" **[report, thread
  382099, 2024-08-28; "a real device", not named; the cause was not established, and a fault in the
  face's own bookkeeping was one of the poster's hypotheses]**. This matters for #2: if the history has
  no samples for an activity, backfill cannot cover exactly the time the face is off screen.
  **[measure]**, step 5; **not run yet** (`docs/measurements.md`, step 6).
- After a restart of the watch: empty, by the wording "up to the last power cycle" **[doc]**.
  **Not on the epix Pro, once [measured]**: right after the owner's restart of 2026-12-09 at about
  22:45 the history had 360 entries over 359 minutes, every interval 60 s, none missing (log `HRT S
  22:45 360 359m ... gaps=0`; `design/measurements/2026-12-09.md`, *Still unmeasured*, step 8). One
  restart on one watch: step 8 (`docs/measurements.md`) is still to run, photographed, before the
  retention policy (#5) rests on it.
- The newest sample is not "now": up to one interval old **[assumed]**, and **7 to 56 seconds old in
  every reading [measured]** (screens 2, 3 and 12, `new 52s`, `new 53s`; log, `new=7s` to `new=56s`). A
  half-hour lag was reported and then put down to the simulator by the same poster: "Seems to be an
  issue with just the simulator. Works fine on a real device" **[report, thread 318666, 2022-12-22]**.

### Cost of reading it

The limits are **[def]**. What was measured on the epix Pro is at the end of this section; the
watchdog headroom (check F) is not.

| Definition | Watch-face memory | Background memory | `watchdogCount` |
| --- | --- | --- | --- |
| `epix2pro47mm` | 131,072 B | 65,536 B | 240,000 |
| `fr255`, `fr255s` (6 h; in `design/devices.md`'s B260 list: `fr255`) | 131,072 B | 65,536 B | **120,000**, the lowest of the 6-hour group |
| `instinct3solar45mm`, `instincte40mm`, `instincte45mm` (6 h) | **65,536 B**, the lowest of the 6-hour group | 32,768 B | 240,000 |
| The ten 48-hour definitions | 131,072 B | 65,536 B | 240,000 |
| `fr45`, `fr235`, `d2bravo_titanium` (4 h) | 49,152 or 65,536 B | none | 80,000 |

`watchdogCount` is the number of instructions one call may run (family playbook,
`reference/devices.md`); Garmin's wording is that the watchdog "is related to the VM instruction
execution" **[report, the watchdog bug report below, 2023-11-15]**.

- **Work per sample is unknown, and the one data point is not reassuring.** An app that walked the
  whole heart-rate history to draw a line chart failed with "Watchdog Tripped Error - Code Executed
  Too Long" on a Venu 2 and nowhere else; its author put it down to "the historization is longer on
  the venu device (eg 2880 samples for heart rate)", and Garmin's reply was that "just because the
  device has a higher storage doesn't warrant the need for a higher watchdog timeout" **[report:
  [venu 2: less time until watchdog fires?](https://forums.garmin.com/developer/connect-iq/i/bug-reports/venu-2---less-time-until-watchdog-fires), error log dated 2023-01-15, discussion April to November 2023]**.
  With the Venu 2's 240,000 **[def]**, a trip within 2880 samples means that app spent **more than
  about 83 counts per sample**, drawing included. A loop that only reads, checks and stores is lighter
  than one that also draws, but by how much is not known, and how many counts a `next()` costs is not
  documented. An earlier version of this note guessed "some tens of instructions"; that guess had no
  basis and is withdrawn.
- **What that bound implies** **[assumed]**: at 83 counts a sample, 360 samples are about 30,000, an
  eighth of the epix Pro's budget and a quarter of the `fr255`'s; 2880 samples are the whole budget.
  So a full read of a 6-hour history in one call is plausible but unproven, a full read of a 48-hour
  history in one call is not safe, and the read must be capped by a sample count in any case.
  **[measure]**, check F.
- **Memory.** Each `next()` returns a new sample object, which is freed once nothing refers to it, so
  walking the history costs about one sample at a time, plus the iterator **[assumed]**; the size of
  those two is **[measure]**, check B, **measured below**: the walk's peak is a few hundred bytes over
  the iterator's own. What the face *keeps* is its own choice: one byte a sample in a
  `ByteArray` is 360 bytes for 6 hours **[assumed]**; `design/recording.md` works this out (its
  *Memory* section and M1).
- **So read it incrementally** **[assumed, to confirm with check F]**: the whole history once, when the
  face starts or comes back on screen, capped by a sample count (`:period => N`); after that only the
  newest few samples, once a minute, keeping those whose `when` is later than the last one held. Never
  the whole history in every `onUpdate()`, and never in `onPartialUpdate()`.
- **Measured on the epix Pro [measured]**, with the development build's walk, which does more per
  sample than a recorder would (`docs/measurements.md`, *What a walk costs*):
  - a walk of 360 samples in one call: **329 to 353 ms** of wall time (`SensorHistory` 329 to 348,
    `ActivityMonitor` 351 to 353; screens 2 and 3, the log's summaries); 180 samples, 125 to 137 ms
    (the log's `walked 180`);
  - memory, against `usedMemory` before the call: the iterator **+1,840 B** (`SensorHistory`) and
    +1,648 B (`ActivityMonitor`), the peak of the walk +2,064 and +1,872 B, after it +328 and +224 B
    (screens 2 and 3, `m`); an iterator over the whole history with no walk, +1,840 B (screen 12);
  - no watchdog trip in about 42 hours of 360-sample walks in the face, nor in the background service,
    which walked both calls, 720 samples, in one run (screen 10). That is a floor; the ceiling, check
    F, is not measured.

## Permissions and what the user sees

| Permission | For | Needed |
| --- | --- | --- |
| `SensorHistory` | `SensorHistory.getHeartRateHistory` **[doc]** | Only if that call is used; `ActivityMonitor.getHeartRateHistory` needs none **[doc]** |
| `ComplicationSubscriber` | The heart-rate complication **[doc]** | Only if the fallback is used |
| `Background` | A background service **[doc]** | `design/recording.md` recommends one (a sweep every few hours) |

`Sensor` is not an option for the face itself: `Toybox.Sensor` is barred from watch faces **[doc:
`App_Types.html` table; sdk: `disableWatchFace` in `api.mir`]**. `projectInfo.xml` lists the permission
for `watchface` as depending on `Background` **[sdk]**, and the forum says "You can use Sensor in a WF
but only in a background process which runs once ever 5 minutes at most" **[report, thread 167585]**;
that is #2's ground (`design/recording.md`, *In the background*).

Permissions are "requested from the user at the time of installation" **[doc:
`docs/Core_Topics/Manifest_and_Permissions.html`]**. The SDK's own description of `SensorHistory` is
"Permission to access historical sensor data" **[sdk]**. The exact text the store and the Connect IQ
app show was not verified here; `design/user-data.md` takes it up (*What the user is shown on install*,
and its owner's check 1, a beta upload that declares the permissions).

## What the simulator provides

- The history in the simulator is canned: "In the sim this data is canned. You don't have any way to
  change it", and "It's canned data in the sim. It doesn't change when the sim is running", timestamps
  included **[report, thread 379770, 2024-08-04]**. Presumably it is sized by the `sensorHistory` entry
  above **[assumed]**.
- `currentHeartRate` is `null` until data is simulated or a FIT file is played **[report, thread 5977]**.
- Reported simulator-only faults **[report]**: the newest half hour missing (thread 318666); "using
  next() gives null results at random even though getMax and getMin are returning valid numbers"
  (thread 379770).
- So the simulator is good for the code paths (empty history, `null` values, the `has` checks, the
  drawing) and for nothing in this note marked **[measure]**: "In the sim, this is canned data so you
  do want to test on a real device" **[report, thread 382099]**. One exception: the watchdog. The
  simulator applies each device's `watchdogCount` **[assumed; `design/recording.md` M9 and
  `design/devices.md` §8.5 plan on it]**, so check F can be run there on `fr255s` first.

## Measuring on the epix Pro

Device: the owner's epix Pro (Gen 2) 47 mm, `epix2pro47mm`. Record its firmware version and Connect IQ
version (*Settings › System › About*) with the results.

**As it was done.** The probe below was not built as a separate face: the development build carries
it, as a measurements page of thirteen screens (#29, #33), and `docs/measurements.md` is its
procedure, with its own step numbers. The first results are from **2026-12-04, the epix Pro (Gen 2)
47 mm, firmware 28.08, Connect IQ 6.0.4** (read from the crash log, not from *About*), about 42 hours
of wear; the screens and the log lines are in `design/measurements/2026-12-04.md`. Each check below
ends with what was measured, and *Measured on the epix Pro, 2026-12-04* sums up.

A test watch face, sideloaded, visibly different from anything else on the watch (a plain screen titled
`HR PROBE`), with `SensorHistory`, `ComplicationSubscriber` and `Background` in its manifest.

How the probe reports, given what a watch face can and cannot do:

- **No tap.** `WatchFaceDelegate.onTap` is API level 5.1.0 and "Only available in WatchFace config
  mode"; `onPress` (touch and hold) is 4.2.0 **[doc: `Toybox/WatchUi/WatchFaceDelegate.html`]**. The
  probe needs neither: it shows one page of results at a time and moves to the next page on every
  `onExitSleep()`, so each wrist raise turns the page.
- **Results live in memory and are written to `Application.Storage` only in `onEnterSleep()` and
  `onHide()`**, never from `onUpdate()`: a write every second in high power would disturb what is
  being measured. On start the probe loads them back, so a restart of the face loses at most the
  current awake period.
- **The log is for a few summary lines.** `System.println` on a sideload goes to
  `GARMIN/Apps/LOGS/<PRG name>.TXT`, which must be created by hand **[doc:
  `docs/Core_Topics/Debugging.html`]** and rotates at about 5 KB (family playbook,
  `reference/testing.md`). Connecting the cable is said there to stop the face, so photograph the pages
  before plugging in.

### What the probe does

**A. Do the calls exist (page 1).** Once at start, each answer shown and logged: `Toybox has
:SensorHistory`, `SensorHistory has :getHeartRateHistory`, `ActivityMonitor has :getHeartRateHistory`,
`Toybox has :Activity`, `Activity has :getActivityInfo`, `info has :currentHeartRate`, `Toybox has
:Complications`. Then, for each of the three calls, two answers kept apart: **did the call work** (it
returned without an exception, and `getActivityInfo()` or the iterator was not `null`), and **was a
value there** (`currentHeartRate`, or the newest sample, was a number). Only the first is the check
that settles *Do the calls work in a watch face*: `currentHeartRate` is validly `null` off the wrist
or with no reading yet, so a `null` value with a working call is a pass, shown as `ok, no value`. Page
1 also counts, over the whole run, the reads that gave a number and those that gave `null`. If the face
shows `IQ!`
instead of page 1, the crash log (`CIQ_LOG.YAML` in `/GARMIN/APPS/LOGS` **[doc:
`docs/Core_Topics/Debugging.html`]**) should name the failure.

> **Measured, 2026-12-04 [measured]. Answered.** In the face, every call worked every time: `cur`
> 1,205 reads with a value and 22 without, `SH` 75 and 39, `AM` 74 and 39, **no failure** (`f0`), no
> collector fault, no error (screen 1, until #95). In the background service's last run, at 09:14, all three
> calls gave a value and both histories 360 samples (screen 9); screen 10 shows only the sample
> counts of the last five runs, that one included: 360 from each history call in every one.
> The `has` checks are not shown one by one: the build ends a call with `no sym` where a symbol is
> missing (`docs/measurements.md`, screen 1 until #95), and none did. The crash log has `ConnectIQ-Version: 6.0.4`
> and `Firmware-Version: '28.08'`. Not measured: `Toybox has :Complications`, which the development
> build does not check; it matters only for the fallback.

**B. A history summary, for each of the two calls (page 2).** On start, on `onShow()`, and at the first
`onUpdate()` of every half hour. Ask for everything, oldest first, and walk it once, keeping no sample:
only running figures. One line each:

```
H <S|A> <hh:mm> n=<count> nw=<samples with no when> old=<age of oldest, min> new=<age of newest, s>
  d=<min>/<mode>/<max gap, s>
  inv=<invalid count> gaps=<count of gaps over 150 s> maxgap=<s> at=<hh:mm of the longest gap>
  lo=<min bpm> hi=<max bpm> itMin=<getMin()> itMax=<getMax()>
  m0=<bytes> mIt=<bytes> mPeak=<bytes> ms=<wall time>
```

`S` is `SensorHistory`, `A` is `ActivityMonitor`. The answer to "how far back" is `old`; to "what
interval", `d`; `n` must stop growing at the buffer size; `S` and `A` agreeing on `n`, `old` and `d` is
the answer to "the same buffer". `nw` counts the samples whose `when` is `null`, which the
`ActivityMonitor` sample type allows: `old`, `new`, `d`, `gaps`, `maxgap` and `at` are computed over
the timestamped samples only, and are shown as `-` for a call whose samples all lack a time, in which
case those figures come from `S` alone. `d` uses the mode, kept in a small table of gap lengths, so no array
of samples is needed. Memory, by `System.getSystemStats().usedMemory`: `m0` before the call, `mIt` just
after the iterator is returned (the iterator's own cost is `mIt − m0`), `mPeak` the highest value seen
when read after every sixteenth `next()` (the cost of walking is `mPeak − m0`). `ms` is wall time from
`System.getTimer()`: useful against the once-a-minute update, and **no measure of the watchdog**, which
counts instructions (check F).

> **Measured, 2026-12-04 [measured]. Answered.** Both calls, at 10:27 (screens 2 and 3): `n360`,
> `nw0`, `inv8`; the oldest sample 359 minutes old, the newest 52 and 53 s; intervals smallest,
> median and largest all 60 s, none over 150 s (`g0`), none under 45 s (`s0`): never more than one
> entry a minute; 47 to 102 bpm computed, and `getMin()`-`getMax()` 47-102 on both iterators; memory
> +1,840 / +2,064 / +328 B (`S`) and +1,648 / +1,872 / +224 B (`A`) for the iterator, the walk's
> peak and after; 330 and 352 ms. The two compared over the stretch both cover: `S=A same`. The
> depth with no limit, from an iterator's oldest and newest sample: 359 minutes (screen 12). Every
> summary on screen 13 (10:00, and 10:27 three times) and in the log (10:42, four times,
> `d=60/60/60`) has 360 samples; the oldest is 359 minutes old in all but `S 10:00 360 360m`, and the
> invalid count is 4 at 10:00, 8 at 10:27 and 9 at 10:42. So: **6 hours, one sample a minute, an invalid minute held as
> an entry, the two calls alike**, on this watch and firmware.

**C. The options, once at start (page 3).** The count and the span returned for: `:period => 10`;
`:period => 100000`; `:period => new Time.Duration(3600)`; `:period => new Time.Duration(86400)`; both
orders, checking that the first sample of one is the last of the other. A `Duration` of an hour
returning about 60 samples spanning about an hour is the pass.

> **Measured, 2026-12-04: in part. Not answered.** What the development build's own reads show
> **[measured]**: a `Number` period of 360 returns 360 samples oldest first (the summaries, screens 2
> and 3) and newest first (the service, screens 9 and 10), and no period at all returns the whole
> history (screen 12). **Not measured**: a `Duration`, the periods 10 and 100000, and whether one
> order's first sample is the other's last. The development build has no step for them
> (`docs/measurements.md`, *What this cannot measure*). Nothing depends on it while every read is
> capped by a `Number` (`design/DESIGN.md`, §16.4, step 4).

**D. How often the face runs (page 4).** Counted in memory, apart for high power and low power (the
state set in `onExitSleep()` and `onEnterSleep()`): `onUpdate()` calls, `onPartialUpdate()` calls, and
`onUpdate()` calls per clock hour in a 24-entry table. The last is the same counter as
`design/recording.md`'s M6.

> **Measured, 2026-12-04 [measured]. In part: a day with the display in low power, and a night in
> sleep mode.** Distinct minutes with an `onUpdate()` per clock hour, and after the slash those
> between `onEnterSleep()` and `onExitSleep()` (screen 4, the 24 hours to 10:27): **60/60** in six
> hours worn by day (06, 07, 09, 18, 20, 21): in those hours the face was updated every minute, nearly
> all of them asleep. Five other daytime hours had fewer, for reasons not recorded: 55/55 at 08, 49/48
> at 11, 50/50 at 12, 46/45 at 17, 43/43 at 19. Always-on display by day is **[assumed]** on: the
> owner did not state it with the figures, and the procedure asks for it (on 2026-12-09 it was on, the
> owner, and the face drew its always-on scene about 41 times a minute by day:
> `design/measurements/2026-12-09.md`, *4*). Through the night, worn in
> sleep mode from about 22:10 to 06:00 (do not disturb, no lighting on a gesture): **no minute in the
> hours 23 and 01 to 05, 5 at 00 (1 of them asleep)** and 10 at 22 (1 asleep). What the 5 minutes at
> 00 were is **unknown**; that the system stops drawing the face in sleep mode is the owner's
> reading **[assumed]**, not a figure. 13:00 to 16:59 (6, 2, 22, 0) the watch was on its cable, which
> stops the face. In all (screen 5): 52,830 `onUpdate()` calls, 43,881 asleep; by
> `System.getDisplayMode()`, 9,745 high power, 43,076 low power, and **9 with the display off**, at
> times not recorded; 758 calls not asleep while the display was not in high power; 591
> `onEnterSleep()`, 554 `onExitSleep()`, 191 `onShow()`, 183 `onHide()` (every show and hide,
> the measurements page's included). **Not measured**: always-on display off (`docs/measurements.md`, the optional repeat of
> step 7), and `onPartialUpdate()`, which the build does not count (the epix is not in its
> documented device list **[doc]**).

**E. Is the low-power value live (page 5).** Counting how often the value changes cannot tell: a value
up to a minute old also differs from the one before, and a steady pulse does not change when live. So
the probe compares each low-power read with independent readings of the same moment:

- *Against the history.* At every low-power `onUpdate()` it stores the time and `currentHeartRate` in a
  ring of the last 30. At the next history summary it pairs each with the `SensorHistory` sample whose
  `when` is nearest (that call's samples always carry a time), and shows the pairs (`hh:mm lo=<bpm>
  hist=<bpm>`) with three totals: the mean absolute difference when pairing each read with the sample
  of **the minute before**, of **its own minute**, and of the minute after. During a rise or a fall, a
  live value matches its own minute best; a value one minute stale matches the minute before. The
  minute after is a control, not a test of staleness: if it fits best, it is the history that lags the
  live value, and the wake comparison below decides.
- *Against a wake.* Whenever `onExitSleep()` comes within 10 seconds after a low-power read, it stores
  the pair: the low-power value, the first high-power value, the seconds between. Shown as the last
  ten pairs. Two readings a few seconds apart should agree within a few beats if both are live.
- The same two comparisons for the complication's value.

Both need the heart rate to be changing: step 2.

> **Measured, 2026-12-04 [measured]. In part: the wake pairs, and a reading of them; the controlled
> rise not run.** The
> development build pairs each low-power read with the history's samples two before, one before, the
> nearest (` 0`) and one after (`docs/measurements.md`, *Reading screen 6*). Over about 42 hours of
> ordinary wear (screen 6): 1,124 low-power reads with a value, 6 without; mean differences
> **6.2, 5.7, 4.8 and 2.8 bpm** for `-2`, `-1`, ` 0` and `+1` (1,102 to 1,121 pairs), exact matches
> 75, 80, 96 and 183. The reads lie about half a second from their sample ` 0` on average (log, `off=608`
> over 1,125 pairs). The smallest difference is on `+1`. The wake pairs: **94 pairs, a mean
> difference of 1.2 bpm** between the low-power value and the first value read awake within ten
> seconds after it. Those are the figures. **The reading**, by *Reading screen 6* and not itself
> measured: `+1` smallest means the history lags the read, so the wake pairs decide, and a small wake
> difference means the low-power value is live; so the low-power value is taken as live, and the
> history as about a minute behind it **[assumed]**. The four
> lines differ, so the heart rate did vary enough to tell; the controlled rise (`docs/measurements.md`,
> step 4) would confirm the history comparison and was not run. **Not measured**: the complication's
> value, which the build does not read.

**F. Headroom under the watchdog (a separate build, `HR PROBE W`, run last).** The watchdog cannot be
read, only tripped. Each `onShow()` of this build reads `k` from `Application.Storage` (1 at first),
stores `k × 2` as "attempting", then in **one call** walks the whole history `k × 2` times, with the
loop body the face would use (read, check, store a byte), and on return stores `k × 2` as "passed" and
shows it. A trip ends the app with `IQ!`; the stored "attempting" without a matching "passed" is the
first count that failed. The result is a bracket: between "passed" and "attempting" walks of `n`
samples fit in one call, so between `passed × n` and `attempting × n` samples. Leave the face and come
back to take the next step. In the simulator first, on `fr255s` (120,000) and `epix2pro47mm`, where a
trip only stops the simulated app.

> **Measured, 2026-12-04: not run. Not answered.** The development build's *Watchdog step*
> (`docs/measurements.md`, step 9) is this check; screen 11 reads `wd try 0 ok 0 n0`, `wd @never`.
> In the simulator (#33) a walk costs 170 to 190 instructions a sample and trips between 1,260 and
> 1,350 samples on `epix2pro47mm`, so the step was expected to pass 2 walks of 360 and trip at 4.
> Since #78 the walk is cheaper (no memory readings, no head kept for the comparison of the two
> calls): in the simulator the step passes 4 walks and trips at 8 (`docs/measurements.md`, *What a
> walk costs*). What the watch shows so far is only a floor
> **[measured]**: no trip in about 42 hours of 360-sample walks in the face, and the service walking
> both calls, 720 samples, in one run.

### What the owner does

Each step ends by raising the wrist until the pages named have come round, and photographing them.

1. **Baseline.** Wear the watch with the probe as the face for at least **7 hours** without restarting
   it. Pages 1, 2, 3. Expected if the definitions hold: every line of page 1 true; `n` reaches 360 and
   stays; `old` about 360 min; `d` about `60/60/60`; `S` and `A` alike.
2. **A changing heart rate, wrist down.** Sit for five minutes. Then, without looking at the watch,
   climb stairs or walk briskly for four minutes, and sit again for five; glance at the watch once in
   the middle of the climb and once a minute after sitting down. Wait for the next half hour, then
   page 5. This is what makes check E decisive: a rise of 30 beats or more across consecutive minutes.
3. **Off the wrist.** Take the watch off for 15 minutes, put it back. Page 2: `inv`, `gaps`; page 5:
   whether `currentHeartRate` went `null`.
4. **Another face.** Switch to a system watch face for 30 minutes, switch back. Page 2: is the half
   hour in the history (`gaps`, `maxgap`, `at`)? This is the backfill case.
5. **An activity.** Record a 20-minute activity (a walk), save it, return to the probe. Page 2: is the
   activity in the history, at what interval, or is it a 20-minute gap at that time?
6. **Overnight.** Sleep with it. Page 2 in the morning: `inv` and `gaps` over the night; page 4: the
   updates per hour through the night.
7. **Restart.** Power the watch off and on. Page 2 at once: `n` and `old` (expected: near empty).
8. **Cost.** From any page 2 after step 1: `mIt − m0`, `mPeak − m0` and `ms` for a full walk. Then
   install `HR PROBE W` and run check F until it trips.

### One build with the other spikes' measurements

The sibling notes ask for measurements that need the same throwaway face and, in part, the same owner
actions. Built as one probe, they cost one sideload and one day:

| This note | Shares with | How |
| --- | --- | --- |
| Check B (depth, interval) | `design/recording.md` M10; `design/devices.md` §8.3 | The same figure: M10 and §8.3 are this check, done once |
| Check A (do the calls exist), in the face | `design/recording.md` M7 (the background service) | The same `has` checks and one history count, run again from `onTemporalEvent`; M7's result goes on a page of this probe |
| Check D (updates per hour) | `design/recording.md` M6 | One counter serves both |
| Check B memory, check F | `design/recording.md` M1 (bytes per element), M9 (work per call); `design/devices.md` §8.5 (watchdog on `fr255`) | M1's allocations are a page of their own; M9 and §8.5 are check F run with the archiving routine and in the simulator |
| Step 4 (another face), step 7 (restart) | `design/recording.md` M5 (what survives); `design/user-data.md` check 3 (uninstall, update, switching faces) | The owner switches face and restarts once; the probe shows both the history summary and M5's stored counter afterwards |
| Step 5 (an activity) | `design/recording.md` M7 (its day includes a recorded activity) | One activity; make it an hour if M7 runs the same day |
| The probe's manifest | `design/user-data.md` check 1 (the install-time permission prompt) | Check 1 needs a beta upload of a face declaring `SensorHistory` and `Background`: the probe can be that upload |

Not shareable: `design/recording.md` M2 to M4 (storage size and write timing) fit the same build but
need no owner action beyond installing it; M8 is the implementation's; `design/devices.md` §8.1, §8.2
and §8.6 need the face's real scene, not a probe.

A second device with a 48-hour definition (a Venu 3 or a vívoactive 5) would be worth one run of steps
1 and 8, if one can be borrowed: nothing was found about the history on those, and check F matters
most there.

## Measured on the epix Pro, 2026-12-04

epix Pro (Gen 2) 47 mm, firmware 28.08, Connect IQ 6.0.4; the development build, about 42 hours from
2026-12-02 16:15 to 2026-12-04 10:27, then the storage steps. Figures and their screens:
`design/measurements/2026-12-04.md`. "Step" below is `docs/measurements.md`'s.

| Check | State | The answer on this watch | Still to run |
|---|---|---|---|
| A. Do the calls work | **Answered** | All three work in the face and in the background service, and give values; no failure (screens 1, 9, 10) | Nothing for the decision. `Toybox has :Complications` is not checked by the build |
| B. The history | **Answered** | 360 samples, 60 s apart, the oldest 359 minutes old: 6 hours; never more than one a minute; invalid minutes are entries; `SensorHistory` and `ActivityMonitor` agree; no sample without a `when`; iterator +1.8 KB, walk 330 to 353 ms (screens 2, 3, 12, 13; log) | Nothing for the decision |
| C. The period options | **Not answered** | A `Number` period of 360 and no period work, in both orders; a `Duration` is not tried | A step the build does not have. Nothing depends on it while reads are capped by a `Number` |
| D. How often the face runs | **In part**: a day (always-on **[assumed]** on) and a night in sleep mode; on 2026-12-09 a day with always-on on (the owner) | Every minute in six daytime hours, 43 to 55 in five others; in the night's hours 23 to 05, 5 minutes, all at 00; 9 updates with the display off (screens 4, 5). 2026-12-09: the always-on scene about 41 times a minute by day; an update at least every five minutes the face was on screen; inside the sleep schedule up to 113 minutes without one (`design/measurements/2026-12-09.md`) | What the 5 minutes at 00 were (a log line an hour through the night, the owner); minutes per hour again. Always-on off: the optional repeat of step 7. `onPartialUpdate()` is not counted |
| E. Is the low-power value live | **In part** | Measured: 94 wake pairs within 1.2 bpm; `+1` the smallest history difference (screen 6). Read by *Reading screen 6* **[assumed]**: the value is live, the history about a minute behind | Step 4, the controlled rise, to confirm the history comparison. The complication is not read by the build |
| F. Watchdog headroom | **Not answered** | Only a floor: 360 samples a call in the face, 720 in one service run, no trip | Step 9, the *Watchdog step*, until the face stops with `IQ!`; then screen 11 |
| Another face (the note's step 4) | Not run | | Step 5 |
| An activity (the note's step 5) | Not run | | Step 6 |
| Off the wrist (the note's step 3) | **Answered on 2026-12-09**, on the cable | An entry without a value a minute, none missing (`design/measurements/2026-12-09.md`, *3*) | Off the wrist without the cable, if it matters |
| A restart (the note's step 7) | **In part, 2026-12-09** (the owner's restart for #132, log only) | The history came through whole; the face's figures and registration too; no `onStop()` recorded | Step 8, photographed |

So #1's question, which periods the system history covers alone, is answered for the epix Pro: the
hour, and nothing longer (*Answer in short*). Checks C and F are open, D and E answered in part, and
the backfill cases (another face, an activity, a restart) are unmeasured.

## Recommendation

1. **Design for a 6-hour, one-minute system history, and treat even that as unconfirmed** until step 1
   of the measurement is done. Of the four periods, only the hour can come from the system alone; day,
   last 24 hours and week need the face's own recording (#2) on the epix Pro and on four fifths of the
   definitions. *Measured 2026-12-04: confirmed on the epix Pro (check B).*
2. **Use the system history for the hour plot and for backfill, not as the store.** At start and on
   returning to the screen, read back what the system has and fill the face's own record for the
   minutes it missed, up to the depth found. The resolution to keep is the system's, one sample a
   minute, so that both sources line up. `design/recording.md` reaches the same design from the storage
   side, and keeps the 6-hour overlap rather than stitching two sources.
3. **Use `SensorHistory.getHeartRateHistory`, if check A passes.** It has the oldest and newest sample
   times, an explicit order constant and a `null` for invalid samples. Against it: it asks the user for
   a permission, the permission table does not list it for watch faces, and the three Connect IQ 1.x
   definitions have only the `ActivityMonitor` call (they are outside `design/devices.md`'s recommended
   list). Keep `ActivityMonitor.getHeartRateHistory` as the comparison in the probe; if the two prove
   identical on the watch, the choice comes down to whether the owner wants the face to ask for no
   permission for the history. *Measured 2026-12-04: check A passed, and the two agree on the epix Pro
   in count, invalid samples and sum, with no `ActivityMonitor` sample lacking a `when` (check B); so
   the choice is the owner's, on the permission.*
4. **Current value: `Activity.getActivityInfo().currentHeartRate`, guarded by `has` and a `null`
   check**, then the newest history sample. Decide on the complication after check E shows whether it
   is fresher in low power. *Measured 2026-12-04: the low-power value agrees with the value read
   awake seconds later within 1.2 bpm, which reads as live (check E; the reading is assumed); the
   complication was not measured.*
5. **Read incrementally, always with a sample cap, always by `when`**, computing the range while
   iterating; do not rely on `getMin()`, `getMax()` or the index, and use a `Duration` period only once
   check C has shown it to work on the watch.
6. **Do not build on the 48-hour depth for 0.1.0.** It is unmeasured on every device that has it, the
   two with reports have defects, and a full read of 2880 samples is at the edge of the watchdog.
   Treat every device as a 6-hour one; the cap of recommendation 5 makes that the default behaviour.

## Open decisions for the owner

1. **Build the probe now, or at the first Monkey C build?** The project is mock-first with no Monkey C
   yet; but #2 and #5 rest on figures only the probe gives (the depth, the activity gap, the restart),
   and `design/recording.md` asks for its M1, M6, M7 and M10 before the design is fixed. A probe is a
   throwaway build, not the face, and one build serves all three notes (the table above). **#1 stays
   open until it has run.** *Decided since: the development build carries it (#29); it ran on
   2026-12-04, and checks C and F, the activity, another face and the restart are still to run.*
2. **Hour plot: one point a minute, or finer?** The system gives 60 points for the hour, on a plot that
   could be 300 or more pixels wide on the epix Pro. Finer than a minute means the face recording the
   current value itself, and in low power it is only woken once a minute anyway.
3. **Which history call, and so which permission the user is asked for** (recommendation 3): `SensorHistory`
   with its permission, or `ActivityMonitor` with none. `design/user-data.md` weighs what the permission
   prompt means for the user-data statement.
4. **What the face shows when the history is short**: after a restart of the watch, or in the first
   hours after installing, the day and the week are mostly empty whatever is decided in #2.
5. **Do the 48-hour devices get listed unmeasured?** `design/devices.md` decides the product list on
   display and memory, and all ten are in its recommended list. This note's contribution: none of them
   has been measured, two have open defect reports on the history, and with recommendation 6 they would
   behave as 6-hour devices. Listing them on that footing, or holding them until one is measured, is
   the owner's call.

## What could not be verified

- Everything still marked **[measure]**: see *Measured on the epix Pro, 2026-12-04* for what was run.
- That a watch face may use `Toybox.Activity` and `Toybox.SensorHistory`, each against one SDK table:
  **verified on the epix Pro** (check A), not on other products.
- Which devices lack `currentHeartRate`. An earlier version of this note named three (fēnix 5X, D2
  Charlie, Descent Mk1) from a search summary; no thread saying so could be found, and the names are
  dropped.
- The text the store shows for the `SensorHistory` permission (`design/user-data.md`, check 1).
- The current state of the Venu 2 defects: the reports are from 2021 to 2023, their status was last set
  on 2025-02-20.
- That connecting the cable stops the face (from the family playbook, not checked here), and that the
  simulator enforces `watchdogCount`. The owner reports the first on the epix Pro (2026-12-04: the
  afternoon on the cable, and 64 starts in 42 hours, screen 7).
- Every quotation above was checked against the thread's page as downloaded on 2026-12-02, and the
  dates are the posts' own timestamps from those pages. The forum's search summaries were not relied
  on for anything that remains.
