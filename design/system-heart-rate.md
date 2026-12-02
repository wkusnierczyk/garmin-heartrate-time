# Heart-rate data a watch face can read from the system

Spike for #1. Input to the storage spike (#2) and the retention policy (#5).

**Status: desk research only. Nothing here has been run, in the simulator or on a watch.** The sources
are the Connect IQ SDK installed locally (9.3.0, the one `current-sdk.cfg` points to on 2026-12-02), the
94 device definitions installed beside it, and Garmin's developer forum. Every figure carries one of
these marks:

| Mark | Meaning |
| --- | --- |
| **[doc]** | Documented by Garmin: the SDK page is named (paths are under the SDK's `doc/`). |
| **[def]** | Read from the device definitions (`Devices/<id>/simulator.json` or `compiler.json`). These configure the simulator; they are Garmin's data, but not a promise about the firmware. |
| **[sdk]** | Read from another SDK file (`bin/projectInfo.xml`). |
| **[report]** | A forum post by a developer or a Garmin employee. Not documentation; often old; linked. |
| **[assumed]** | My inference. Not checked. |
| **[measure]** | Only a watch can tell: see *Measuring on the epix Pro*. |

## Answer in short

- A watch face can read **the current heart rate** and **a short history** from the system. Both
  history calls (`SensorHistory.getHeartRateHistory` and `ActivityMonitor.getHeartRateHistory`) are
  documented as available to watch faces **[doc]**.
- The depth of the history is a property of the device, not of the call, and the API has no way to ask
  for it **[doc]**. The device definitions give it as a sample interval and a buffer size **[def]**:
  **6 hours** (360 samples, 60 s apart) on the owner's epix Pro 47 mm and on 66 of the 79 definitions
  that have a heart-rate history; **48 hours** (2880 samples, 60 s) on ten, the Venu 2 and Venu 3
  families among them; **about 4 hours** on three old ones.
- The owner's belief, "a few hours, device-dependent", **agrees with every source found, and is still
  unmeasured.** No source contradicts it; the definitions sharpen it to 6 h for the epix Pro.
- So, on the epix Pro, the system history alone can serve **the hour** and nothing longer:

| Period | System history alone, 6 h devices (epix Pro) | System history alone, 48 h devices | Verdict |
| --- | --- | --- | --- |
| Hour | Yes **[def]**, at one sample a minute: 60 points | Yes **[def]** | No own recording needed, unless a finer resolution than a minute is wanted |
| Day (since midnight) | Only until 06:00 | Yes **[def]** | Own recording needed |
| Last 24 hours | No: a quarter of it | Yes **[def]**, but see the Venu 2 defects below | Own recording needed |
| Week | No | No | Own recording needed |

  "Alone" also assumes the watch has not restarted: the history goes back only "up to the last power
  cycle" **[doc]**.
- What the system history is good for beyond the hour plot is **backfill**: after the face was off
  screen (another face, an app, an activity) or after the face itself restarted, up to 6 hours of
  one-minute samples can be read back instead of leaving a gap. Whether an activity leaves a hole in
  it is an open report, **[measure]**.

## The current value

`Activity.getActivityInfo().currentHeartRate`, a `Number` in beats per minute or `null`, API level
1.0.0 **[doc: `Toybox/Activity/Info.html`]**. No permission **[doc: no "Requires Permission" on
`Toybox/Activity.html`; `Activity` is not in the permission list of `bin/projectInfo.xml`]**.

**The documentation contradicts practice here.** The module table in
`docs/Connect_IQ_Basics/App_Types.html` does not tick `Toybox.Activity` for watch faces, and says a
module outside the list "will result in a Symbol Not Found error" **[doc]**. Against that, forum threads
show watch faces reading exactly this value, and it is the advice the forum's most active member gives
**[report]**: "I check that first, and if it's null, use the newest sample from
`ActivityMonitor.getHeartRateHistory`"
([How to get current heart rate on watch faces](https://forums.garmin.com/developer/connect-iq/f/discussion/5977/how-to-get-current-hearth-rate-on-watch-faces));
a Venu 2 watch face reading it in
[Stress and heart rate in low power mode](https://forums.garmin.com/developer/connect-iq/f/discussion/286382/stress-and-heart-rate-in-low-power-mode).
I take it that it works **[assumed]**, and it is the first thing to confirm on the watch **[measure]**.

It is `null`:

- when the watch is not worn **[report, thread 5977]**;
- in the simulator until heart-rate data is simulated or a FIT file is played back **[report, 5977]**;
- on some older devices with a different optical sensor (fēnix 5X, D2 Charlie, Descent Mk1 are named)
  **[report, from a search summary; the thread was not read]**.

**Freshness.** How often the face can *read* it is documented; how often the *value changes* is not.

| State | Reads | Source |
| --- | --- | --- |
| High power (about ten seconds after a wrist gesture or on returning to the face) | `onUpdate()` every second | **[doc: `Toybox/WatchUi/WatchFace.html`]** |
| Low power | `onUpdate()` at the top of every minute | **[doc, same page]** |
| Low power, where partial updates exist | `onPartialUpdate()` in the other 59 seconds, inside the power budget | **[doc, same page]** |
| Low power on AMOLED (the epix Pro) | "With the AMOLED devices, `onPartialUpdate()` isn't used": once a minute only | **[report, thread 286382]**, **[measure]** |

Whether the value read at the top of a low-power minute is a live reading or an older one is
**[measure]**. On newer optical sensors the value is said to change every second **[report:
[24/7 heart rate misses readings](https://forums.garmin.com/developer/connect-iq/f/discussion/6674/bug-24-7-heart-rate-misses-readings-while-recording-an-activity)]**.

Two fallbacks when it is `null` or the symbol is missing:

- the newest sample of the history (at most a minute or two old, and itself invalid off the wrist);
- the system's heart-rate complication, `Complications.COMPLICATION_TYPE_HEART_RATE`, "a non-negative
  Number in beats per minute or null", API level 4.2.0, permission `ComplicationSubscriber`, and only
  watch faces can subscribe **[doc: `Toybox/Complications.html`, `docs/Core_Topics/Complications.html`]**.
  Its update cadence is not documented **[measure]**.

## The history

Two calls return the same kind of data. Both say: "Get the heart rate history for the given period, up
to the last power cycle. This function always returns the most recent heart rate samples. The time
between each sample in the iterator may be device dependent." **[doc]**

| | `SensorHistory.getHeartRateHistory(options)` | `ActivityMonitor.getHeartRateHistory(period, newestFirst)` |
| --- | --- | --- |
| Page **[doc]** | `Toybox/SensorHistory.html` | `Toybox/ActivityMonitor.html` |
| Minimum API level **[doc]** | 2.1.0 | 1.2.1 (iterator, sample and `INVALID_HR_SAMPLE`: 1.2.2) |
| Available to watch faces **[doc: `App_Types.html` table]** | Yes | Yes |
| Manifest permission | `SensorHistory` **[doc: "Requires Permission"]**, allowed for `watchface` with no dependency **[sdk: `permissionMap appType="watchface"`]** | None **[doc: no "Requires Permission"; sdk: no such permission exists]**. The `App_Types.html` table stars the module as needing one; no permission by that name exists, so I read the star as a documentation slip **[assumed]** |
| Period | `:period`: `null` or absent = all there is; a `Time.Duration` = that long back; a `Number` = the last N entries **[doc]** | The same three, as the first argument **[doc]** |
| Order | `:order`: `ORDER_NEWEST_FIRST` (0, the default) or `ORDER_OLDEST_FIRST` (1) **[doc]** | `newestFirst`: `true` or `false`, required **[doc]** |
| Sample | `SensorSample`: `data` (`Number`, `Float` or `null`), `when` (`Time.Moment`) **[doc]** | `HeartRateSample`: `heartRate` (`Number` or `null`), `when` (`Moment` or `null`) **[doc]** |
| Invalid sample | `data` is `null` **[report]** | `heartRate == ActivityMonitor.INVALID_HR_SAMPLE` (255) **[doc]** |
| Iterator | `next()`, `getMin()`, `getMax()`, `getOldestSampleTime()`, `getNewestSampleTime()` **[doc]** | `next()`, `getMin()`, `getMax()` **[doc]** |

Notes on the table:

- **The two are said to be the same data.** "The only difference seen between `ActivityMonitor` and
  `SensorHistory` heart rate history is the value for a bad heart rate (taking the watch off). In one
  case it's null, the other 255" **[report, from a search summary]**. Whether they return the same
  samples on the epix Pro is **[measure]**.
- **The declared type of `:period` for heart rate has no `Null`** (`{ :period as Lang.Number or
  Time.Duration, :order as SensorHistory.Order or Null } or Null`), unlike the other sensors on the same
  page, although the text allows `null` **[doc]**. Under the type checker, leave the key out instead of
  passing `null` **[assumed]**.
- **`getMin()` and `getMax()` are not safe to plot from.** A developer got 255 from both after a night
  **[report: [Reading min and max HR from a watch face](https://forums.garmin.com/developer/connect-iq/f/discussion/7094/reading-min-and-max-hr-from-a-watch-face)]**:
  on the `ActivityMonitor` iterator the invalid marker is a number and takes part in the maximum.
  Compute the range while iterating.
- **Prefer a `Number` or no period, and filter on `when`.** A `Duration` is documented, but the same
  thread reports `Time.Duration(14400)` giving nothing useful, and in the simulator a `Duration`
  returns fewer and fewer samples the longer the simulator has been open **[report:
  [How to simulate `getHeartRateHistory` data](https://forums.garmin.com/developer/connect-iq/f/discussion/379770/how-to-simulate-sensorhistory-getheartratehistory-data)]**.
  Behaviour of a `Duration` on the watch: **[measure]**.
- **The depth cannot be queried.** There is no capacity call **[doc: by absence]**. The only way is to
  ask for everything and look: count the samples, and compare `getOldestSampleTime()` with
  `getNewestSampleTime()`. The documentation promises nothing: "There are no guarantees on the sample
  interval or that the requested range will be available" **[doc: `docs/Core_Topics/Quantifying_the_User.html`]**.
- **No synced data.** "Get the user's heart rate samples as recorded over the previous hours on the
  device. This does not have access to synced data" **[doc, same page]**: what Garmin Connect holds for
  the week is out of reach.

### Depth and interval per device

Each device's `simulator.json` has a `sensorHistory` list; its `heartrate` entry gives `interval`
(seconds) and `size` (samples) **[def]**. Read from all 94 installed definitions with a script; the
product list of this face is not decided, so this is every definition, not a product list.

| Interval × size | Depth | Definitions | Which |
| --- | --- | --- | --- |
| 60 s × 360 | **6 h** | 66 | **epix Pro (Gen 2) 42/47/51 mm**, epix (Gen 2), fēnix 7 / 7 Pro / 8 / 9 / E, Enduro 3 / 4, Forerunner 165 / 170 / 255 / 265 / 570 / 70 / 955 / 965 / 970, Instinct 3 / E / Crossover AMOLED, MARQ 2 / 3, Venu 4, Venu X1, vívoactive 6, Approach S70 / S72, D2 Mach 1 / 2, Descent G2 / Mk3 |
| 60 s × 2880 | **48 h** | 10 | Venu 2 / 2S / 2 Plus, Venu 3 / 3S, Venu Sq 2 / Sq 2 Music, vívoactive 5, D2 Air X10, Approach S50 |
| 67 s × 215 or 218 | **about 4 h** | 3 | Forerunner 45, Forerunner 235, D2 Bravo Titanium |
| none | — | 15 | Edge, eTrex, GPSMAP (no watch-face type), Forerunner 230, D2 Bravo |

Read this table with care:

- It is what the **simulator** is configured with. Whether the firmware of the epix Pro really keeps 360
  one-minute samples is **[measure]**.
- Two things in the forum agree with it: a bug report counts **2880 samples** in the history of a real
  Venu 2, "typically 60 seconds apart" **[report:
  [Venu 2 Plus: heart rate history has wrong `when` value](https://forums.garmin.com/developer/connect-iq/i/bug-reports/venu2-plus---heart-rate-history-has-wrong-when-value), 2022-01-07]**;
  and the old devices' "about 4 hours" is what the old threads say: "it seemed common that the max range
  of `getHeartRateHistory` was about 4 hours", 148 samples about 94 seconds apart on a vívoactive HR,
  the count following the width of the screen **[report, thread 7094 and
  [Heart rate sample frequency for history](https://forums.garmin.com/developer/connect-iq/f/discussion/4202/heart-rate-sample-frequency-for-history)]**.
- One thing in the forum disagrees: "samples are only saved about every two minutes" on a real device,
  said without naming one, about two years ago **[report:
  [The interplay of activities and `getHeartRateHistory`](https://forums.garmin.com/developer/connect-iq/f/discussion/382099/the-interplay-of-activities-and-gethearratehistory)]**.
  If that holds on the epix Pro, 360 samples would be 12 hours, or the buffer would be 180 samples.
  **[measure]**
- A deeper history is not better served. The Venu 2 family, the only one with 48 hours, has three
  reports marked "Acknowledged" by Garmin with no fix posted: the iterator returning only `null`
  samples in watch faces
  ([2021-12-11](https://forums.garmin.com/developer/connect-iq/i/bug-reports/the-heart-rate-history-iterator-never-returns-valid-data-on-the-venu2),
  [2022-01-10](https://forums.garmin.com/developer/connect-iq/i/bug-reports/getheartratehistory-venu-2)),
  and the timestamps being wrong, the newest sample about 40 hours old (the 2022-01-07 report above)
  **[report]**. The first of them carries one second-hand mention of the epix (Gen 2). Their state in
  2026 is unknown. The face must not depend on the 48 hours.

### Gaps and invalid samples

- Off the wrist: invalid samples (`null` or 255) **[report, threads 5977 and 7094]**. Whether the buffer
  holds an invalid entry per minute or skips the minute is **[measure]**; iterate on `when`, never on
  the index.
- **During a recorded activity: possibly a hole.** A developer's watch face, which counted time in
  heart-rate zones from the history, got nothing for a treadmill session **[report, thread 382099; no
  device named, and the cause was not established]**. This matters for #2: if the history has no
  samples for an activity, backfill cannot cover exactly the time the face is off screen. **[measure]**
- After a restart of the watch: empty, by the wording "up to the last power cycle" **[doc]**.
  **[measure]**, since the retention policy (#5) depends on it.
- The newest sample is not "now": up to one interval old **[assumed]**. A half-hour lag was reported and
  then withdrawn as a simulator fault **[report:
  [SensorHistory data missing most recent half hour](https://forums.garmin.com/developer/connect-iq/f/discussion/318666/sensorhistory-data-missing-most-recent-half-hour)]**.

### Cost of reading it

Nothing here is measured; the limits are **[def]**, the estimates **[assumed]**.

- **Limits on the epix Pro 47 mm** **[def]**: watch-face memory 131,072 bytes and background memory
  65,536 bytes (`compiler.json`, `appTypes`); `watchdogCount` 240,000 (`simulator.json`), the
  instructions one call may run. The smallest watch-face memory among definitions with a heart-rate
  history and API level 5 or later is 65,536 bytes (Instinct 3 Solar, Instinct E), with 240,000 for the
  watchdog as well.
- **Time.** The iterator is walked one `next()` at a time, each returning a new sample object. A loop
  that reads a sample, checks it and puts it in a bucket is some tens of instructions **[assumed]**: of
  the order of 10,000 to 20,000 for 360 samples, well inside 240,000; of the order of 100,000 or more
  for 2880. That larger case has tripped the watchdog in the field: an app charting the heart-rate
  history failed with "Watchdog Tripped Error - Code Executed Too Long" on the Venu 2 only, its author
  naming the 2880 samples as the cause, and Garmin answered that a larger history does not earn a
  longer watchdog **[report:
  [Venu 2: less time until watchdog fires](https://forums.garmin.com/developer/connect-iq/i/bug-reports/venu-2---less-time-until-watchdog-fires), 2023-01-15]**.
- **Memory.** Samples are transient if nothing keeps them. Kept as one byte each in a `ByteArray`, 360
  samples are 360 bytes plus the object, 2880 are under 3 KB **[assumed]**; an `Array` of `Number`
  costs several times that **[assumed]**. The transient cost of one `SensorSample` with its `Moment` is
  **[measure]**.
- **So read it incrementally** **[assumed, to confirm with the figures above]**: the whole history once,
  when the face starts or comes back on screen, capped by a sample count (`:period => N`) so that a
  48-hour device cannot run away; after that only the newest few samples, once a minute, keeping those
  whose `when` is later than the last one held. Never the whole history in every `onUpdate()`, and
  never in `onPartialUpdate()`.

## Permissions and what the user sees

For Lite 0.1.0 as scoped here, the manifest needs:

| Permission | For | Needed |
| --- | --- | --- |
| `SensorHistory` | `SensorHistory.getHeartRateHistory` **[doc]** | Only if that call is used; `ActivityMonitor.getHeartRateHistory` needs none **[doc]** |
| `ComplicationSubscriber` | The heart-rate complication **[doc]** | Only if the fallback is used |
| `Background` | A background service, if #2 decides on one **[doc]** | #2's decision |

`Sensor` is not an option: `Toybox.Sensor` is not available to watch faces at all **[doc: `App_Types.html`
table]**, although `projectInfo.xml` lists the permission for `watchface` as depending on `Background`
**[sdk]**; whether a watch face's background process may use it is not something this spike settled.

Permissions are "requested from the user at the time of installation" **[doc:
`docs/Core_Topics/Manifest_and_Permissions.html`]**. The SDK's own description of `SensorHistory` is
"Permission to access historical sensor data" **[sdk]**. **The exact text the store and Connect IQ app
show was not verified**: look at the listing of any published face that uses it, before #3 (the
user-data statement) is written.

## What the simulator provides

- The history in the simulator is canned: "It's canned data in the sim. It doesn't change when the sim
  is running", timestamps included, and relative to when the simulator started **[report, thread
  379770]**. Presumably it is sized by the `sensorHistory` entry above **[assumed]**.
- `currentHeartRate` is `null` until data is simulated or a FIT file is played **[report, thread 5977]**.
- Reported simulator-only faults: the newest half hour missing (thread 318666); `next()` returning
  `null` at random while `getMin()` and `getMax()` gave values (thread 379770) **[report]**.
- So the simulator is good for the code paths (empty history, `null` values, the `has` checks, the
  drawing) and for nothing in this note marked **[measure]**: "testing must be done on a real device"
  **[report, thread 382099]**.

## Measuring on the epix Pro

Device: the owner's epix Pro (Gen 2) 47 mm, `epix2pro47mm`. Record its firmware version and Connect IQ
version (*Settings › System › About*) with the results.

A test watch face, sideloaded, visibly different from anything else on the watch (a plain screen titled
`HR PROBE`), with `SensorHistory` and `ComplicationSubscriber` in its manifest. `System.println` on a
sideload goes to `GARMIN/Apps/LOGS/<PRG name>.TXT`, which must be created by hand **[doc:
`docs/Core_Topics/Debugging.html`]** and rotates at about 5 KB (family playbook, `reference/testing.md`).
So the probe **keeps its results in `Application.Storage` and draws them on the woken screen**, and logs
only the one-line summaries below; one line per frame would not survive.

### What the probe does

**A. Once at start, and again on a tap (screen page 1).** Guarded by `has`, logging each answer:
`Toybox has :SensorHistory`, `SensorHistory has :getHeartRateHistory`,
`ActivityMonitor has :getHeartRateHistory`, `Toybox has :Activity`, `Activity has :getActivityInfo`,
`info has :currentHeartRate`, `Toybox has :Complications`.

**B. A history summary, for each of the two calls, on start and then every 30 minutes (page 2).** Ask
for everything, oldest first, and walk it once, timing the walk with `System.getTimer()` and reading
`System.getSystemStats().usedMemory` before, at the end of the walk, and after dropping the iterator.
One line each:

```
H <S|A> <hh:mm> n=<count> old=<age of oldest, min> new=<age of newest, s> d=<min>/<median>/<max gap, s>
  inv=<invalid count> gaps=<count of gaps over 150 s> maxgap=<s> lo=<min bpm> hi=<max bpm>
  itMin=<getMin()> itMax=<getMax()> t=<ms> mem=<bytes before>/<during>/<after>
```

`S` is `SensorHistory`, `A` is `ActivityMonitor`. The answer to "how far back" is `old`; to "what
interval", `d`; `n` must stop growing at the buffer size.

**C. The options, once at start (page 3).** The count and the span returned for: `:period => 10`;
`:period => 100000`; `:period => new Time.Duration(3600)`; `:period => new Time.Duration(86400)`; both
orders, checking that the first sample of one is the last of the other.

**D. The current value, every `onUpdate()` (page 4, counters only).** In `Application.Storage`, kept
apart for high power and low power (set in `onExitSleep()` and `onEnterSleep()`): updates seen; updates
where `currentHeartRate` was `null`; updates where it differed from the previous read; the same three
for the complication's value; the largest difference between `currentHeartRate` and the newest history
sample. Logged once every 30 minutes as one line:

```
C <hh:mm> hi=<updates>/<null>/<changed> lo=<updates>/<null>/<changed> cx=<updates>/<null>/<changed> dmax=<bpm>
```

`lo` answers the low-power question: `updates` should be one a minute, and `changed` near `updates` if
the value is live.

### What the owner does

Each step ends with a tap on the probe and a photo of pages 2 and 4 (or the log pulled over USB: note
that connecting the cable stops the face).

1. **Baseline.** Wear the watch with the probe as the face for at least **7 hours** without restarting
   it. Expected if the definitions hold: `n` reaches 360 and stays, `old` about 360 min, `d` about
   `60/60/60`.
2. **High power.** Keep the screen awake for a minute by wrist gestures, then leave it for ten minutes:
   compare `hi` and `lo` in the next `C` line.
3. **Off the wrist.** Take the watch off for 15 minutes, put it back, tap: `inv`, `gaps`, and whether
   `currentHeartRate` went `null` (page 4).
4. **Another face.** Switch to a system watch face for 30 minutes, switch back, tap: is the half hour
   in the history (`gaps`, `maxgap`)? This is the backfill case.
5. **An activity.** Record a 20-minute activity (a walk), save it, return to the probe, tap: is the
   activity in the history, at what interval, or is it a 20-minute gap?
6. **Overnight.** Sleep with it and tap in the morning: `inv` and `gaps` over the night.
7. **Restart.** Power the watch off and on, tap at once: `n` and `old` (expected: near empty).
8. **Cost.** From any `H` line after step 1: `t` and `mem` for a full walk.

Not covered by this probe, because it is #2's: whether a background `ServiceDelegate` may call either
history function and what it costs within 65,536 bytes. One line from a temporal event (the same `has`
checks and `n`) would settle it; worth adding when the probe is built.

A second device with a 48-hour definition (a Venu 3 or a vívoactive 5) would be worth one run of steps
1 and 8, if one can be borrowed: it is where the watchdog and the Venu 2 defects apply.

## Recommendation

1. **Design for a 6-hour, one-minute system history, and treat even that as unconfirmed** until step 1
   of the measurement is done. Of the four periods, only the hour can come from the system alone; day,
   last 24 hours and week need the face's own recording (#2) on the epix Pro and on four fifths of the
   devices.
2. **Use the system history for the hour plot and for backfill, not as the store.** At start and on
   returning to the screen, read back what the system has and fill the face's own record for the
   minutes it missed, up to the depth found; do not store the same minutes twice. The resolution to
   keep is the system's, one sample a minute, so that both sources line up.
3. **Use `SensorHistory.getHeartRateHistory`** as the history call: it has the oldest and newest sample
   times, an explicit order constant and a `null` for invalid samples, and its permission is allowed
   for watch faces. Keep `ActivityMonitor.getHeartRateHistory` as the comparison in the probe; if they
   prove identical on the watch, the choice comes down to whether the owner wants the face to ask for
   no permission at all.
4. **Current value: `Activity.getActivityInfo().currentHeartRate`, guarded by `has` and a `null`
   check**, then the newest history sample. Decide on the complication after the probe shows whether
   it is fresher in low power.
5. **Read incrementally, always with a sample cap, always by `when`**, computing the range while
   iterating; never trust `getMin()`, `getMax()`, the index, or a `Duration`.
6. **Do not build on the 48-hour devices' depth.** Treat every device as a 6-hour one until a 48-hour
   device has been measured.

## Open decisions for the owner

1. **Build the probe now, or at the first Monkey C build?** The project is mock-first with no Monkey C
   yet; but #2 and #5 rest on figures only the probe gives (the depth, the activity gap, the restart).
   A probe is a throwaway build, not the face.
2. **Hour plot: one point a minute, or finer?** The system gives 60 points for the hour, on a plot that
   could be 300 or more pixels wide on the epix Pro. Finer than a minute means the face recording the
   current value itself, and in low power it is only woken once a minute anyway.
3. **Which history call, and so which permission the user is asked for** (recommendation 3): `SensorHistory`
   with its permission, or `ActivityMonitor` with none.
4. **What the face shows when the history is short**: after a restart of the watch, or in the first
   hours after installing, the day and the week are mostly empty whatever is decided in #2.
5. **Product list.** The depth splits the devices into 6-hour, 48-hour and 4-hour groups, and the Venu 2
   family has open defects. Does 0.1.0 list only devices of the 6-hour group that the owner can measure,
   or all of them on the strength of the definitions?

## What could not be verified

- Everything marked **[measure]**: nothing was run.
- That a watch face may use `Toybox.Activity` at all, against the `App_Types.html` table.
- The text the store shows for the `SensorHistory` permission.
- The current state of the Venu 2 history defects (the reports are from 2021 to 2023).
- Forum dates: the forum shows only relative ages ("over 2 years ago") except where a date is given
  above; three statements come from search summaries of threads that were not opened, and are marked.
- The forum threads were read through a summarising fetch, not in a browser: the quotations are as the
  fetch returned them and should be checked against the thread before being repeated elsewhere.
