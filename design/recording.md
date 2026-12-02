# Keeping the face's own recordings: storage options and the storage estimate

Outcome of the spike #2. Input to the retention policy (#5); it does not set that policy.

**Nothing here was built or run.** Every figure is marked:

- **documented**: stated by the Connect IQ SDK documentation (page named; paths are relative to the
  SDK's `doc/` folder). SDK read: 9.3.0, the one `current-sdk.cfg` pointed at on 2026-12-02.
- **definitions**: read from the device definitions in
  `~/Library/Application Support/Garmin/ConnectIQ/Devices/<id>/` (`compiler.json`, `simulator.json`),
  or from the SDK's machine-readable API description, `bin/api.mir`. 94 definitions were installed, 81
  of them watches; a device not installed locally was not surveyed.
- **assumed**: not stated by Garmin anywhere I found. Mostly long-standing developer-forum knowledge.
  Every assumption has a measurement in [What must be measured](#what-must-be-measured).

## Summary

- **Storage space is not the constraint.** A week of history at the resolution a plot can show is
  about **6 KB**, against a documented 32 KB per value and a per-app capacity the device definitions
  put at 10 MB. What constrains the layout is memory while loaded, the cost of rewriting a value on
  every change, and the work one call may do.
- **Store bytes, not Numbers.** A `ByteArray` costs about 1 byte per element in memory; an `Array` of
  Numbers about 5 (assumed, to be measured). The whole recommended layout loaded as `ByteArray`s is
  about 5% of a 128 KB watch-face heap; the same data as one Number per field would be about 25%.
- **Store at the plot's resolution**, in three rings: minutes for the hour, 5-minute buckets for the
  day and the last 24 hours, 30-minute buckets for the week. A plot about 300 px wide cannot show more.
- **Record by archiving the system's history, not by sampling.** The device definitions say the system
  keeps 6 hours of heart rate at one sample a minute on most watches. If #1 confirms that on the
  watch, the face (and a rare background run) folds the system's samples into its rings before the
  system forgets them. That also covers the time the face is not on screen, which sampling in
  `onUpdate` cannot.
- **A watch face may run a background service**, at most every 5 minutes, in 64 KB (32 KB on the
  Instinct 3 Solar and Instinct E), and only while it is the selected face.

## Where a watch face can persist data

### `Application.Storage`

| Property | Value | Basis |
|---|---|---|
| What it is | Key-value store on the device's file system, private to the app, written on every `setValue()` | documented (`docs/Core_Topics/Persisting_Data.html`) |
| Available | API 2.4.0; from a background process since API 3.2.0 | documented (`Toybox/Application/Storage.html`) |
| Value types | Number, Float, Long, Double, String, Boolean, Char, **ByteArray**, Array and Dictionary of those, null | documented (`Storage.ValueType`) |
| Limit per value | **32 KB**; whether that is the payload or its serialised form is not said | documented (`Storage.setValue()`) |
| Limit per app | "can vary between devices"; no figure in the documentation | documented |
| Limit per app, figure | `appStorageCapacity` = **10,485,760 bytes** in the `simulator.json` of all 89 definitions that carry the key (the five without it are CIQ 1.x devices) | definitions; that the watch enforces the same figure is **assumed** |
| On overflow | `Lang.StorageFullException`, and the value is not saved | documented |
| Limit on number of keys | none stated | not documented |

`compiler.json` has no storage key at all: the per-app figure comes from `simulator.json` only.

**Write cost.** `setValue()` replaces the whole value: there is no partial update (documented by the
API having none). So the cost of a change is the size of the value it sits in, not the size of the
change, and a value that changes every minute should be small. The time one write takes, and whether
the serialiser needs a second copy of the value in memory while it runs, are **not documented**:
measure (M3, M4).

### `Application.Properties`

Not a place for recordings. Properties are the settings: every key must be declared in
`resources/properties/properties.xml` (an undeclared key throws `InvalidKeyException`), the value
types have no `ByteArray`, they are written to disk at `AppBase.onStop()` rather than at the call, and
they are what Garmin Connect reads and writes as the app's settings (documented,
`Toybox/Application/Properties.html`, `docs/Core_Topics/Persisting_Data.html`). Use it for settings
only, as in the other faces.

### What survives

| Event | `Application.Storage` | Basis |
|---|---|---|
| The face restarting (leaving it and coming back, a watch restart) | kept: it is "data written to disk so it may persist across executions" | documented |
| Another face selected, then this one again | kept, as it is an execution ending and starting | documented in general; **assumed** for this case, M5 |
| An update of the face from the store | kept | **assumed** (forum knowledge; nothing in the SDK documentation), M5 |
| The face uninstalled | deleted | **assumed** |
| Lite replaced by Premium | not carried over: storage belongs to the app, and the editions are different apps | **assumed** |

Two consequences for the design, whatever the measurements say:

- The layout carries a **version** in a key of its own, so that an update which changes the layout can
  convert or clear what it finds.
- While another face is selected nothing records (see below), so coming back always starts with a gap.

## When a watch face can record

### While it is shown: `onUpdate`

- In low power `onUpdate` runs **once a minute**; after a wrist raise, once a second until
  `onEnterSleep()` (documented, `docs/Connect_IQ_Basics/App_Types.html`, *Watch Face Sleep*).
- So one sample a minute is the finest a face can record by itself, and the finest bucket worth
  storing is one minute.
- **Not known:** whether `onUpdate` runs at all on an AMOLED watch while the display is off (always-on
  display disabled, sleep mode, battery saver). If it does not, sampling in `onUpdate` records only the
  minutes the wearer looked at the watch. **Assumed to be the case until measured** (M6), which is the
  main reason not to rely on sampling.
- The face does not run while a widget, an app or an activity is on screen.

### In the background: `System.ServiceDelegate` on a temporal event

| Question | Answer | Basis |
|---|---|---|
| Allowed for a watch face? | Yes: the `Background` permission lists Watch Face | documented (`docs/Core_Topics/Manifest_and_Permissions.html`); `Toybox.Background` carries no `disableWatchFace` in `api.mir` (definitions) |
| When does it run for a face? | Only for the **currently selected** face | documented (`docs/Connect_IQ_FAQ/How_Do_I_Create_a_Connect_IQ_Background_Service.html`) |
| Minimum interval | **5 minutes** since the last temporal event; one registration at a time; a `Duration` repeats | documented (`Background.registerForTemporalEvent()`) |
| Run time | Terminated after **30 seconds**; may be stopped at any time to free memory | documented (`docs/Core_Topics/Backgrounding.html`) |
| Runs during an activity? | "allowed to run at any time, including while the user is in an activity" | documented (same page); M7 |
| Memory | **65,536 bytes** on 73 of the 76 watches with a background type; **32,768** on `instinct3solar45mm`, `instincte40mm`, `instincte45mm` | definitions (`compiler.json`, `appTypes[type=background].memoryLimit`) |
| What counts against that memory | The code annotated `(:background)` and its data | documented (`Backgrounding.html`, *Application Scope*) |
| Heart-rate calls it may make | `SensorHistory.getHeartRateHistory()`, `ActivityMonitor.getHeartRateHistory()` and `Activity.getActivityInfo()` carry no `disableBackground`; `Toybox.Sensor` is allowed in the background but not in a watch face | definitions (`api.mir`); that they return data in a face's background process is **assumed**, M7 |
| Writing storage | `Storage.setValue()` works from the background since API 3.2.0, and the foreground, if running, gets `AppBase.onStorageChanged()` | documented (`Persisting_Data.html`, `AppBase.onStorageChanged()`) |
| Handing data over instead | `Background.exit(data)`: about **8 KB** at most (`ExitDataSizeLimitException`); delivered to `AppBase.onBackgroundData()` at once if the face runs, else when it next starts; **only the last payload is kept** unless the service merges with `Background.getBackgroundData()`; the types listed do not include `ByteArray` | documented (`Toybox/Background.html`) |

Every watch the family's reference face lists is at API 5.0 or later (definitions), so the background
can write `Application.Storage` directly. That is simpler than `Background.exit()`, which would force
the recordings into Arrays of Numbers and an accumulate-until-delivered protocol.

### Backfilling from the system's history

A minimal check only; the depth and behaviour on the watch are the subject of #1
(`design/system-heart-rate.md`, branch `1-spike-system-heart-rate`, not yet present when this was
written).

- `SensorHistory.getHeartRateHistory({:period, :order})` returns "the most recent heart rate samples",
  "up to the last power cycle", at an interval that "may be device dependent"; `:period` may be a
  `Duration` or a number of entries (documented, `Toybox/SensorHistory.html`). Each sample has a time
  (`when`) and a value, so samples can be placed in buckets after the fact.
- `simulator.json` has a `sensorHistory` entry of type `heartrate` per device (definitions):

  | Interval | Samples | Depth | Watches |
  |---|---|---|---|
  | 60 s | 360 | **6 h** | 66: `epix2pro47mm` and every other watch not named below |
  | 60 s | 2880 | **48 h** | 10: Venu 2 / 2 Plus / 2S / 3 / 3S / Sq 2 / Sq 2 Music, vívoactive 5, Approach S50, D2 Air X10 |
  | 67 s | 215 to 218 | 4 h | 3 CIQ 1.x watches (two more CIQ 1.x watches have no entry) |

  That the watch holds what its simulator definition says is **assumed**: #1 measures it.
- The documentation contradicts itself on whether a watch face may call it: the module table in
  `docs/Connect_IQ_Basics/App_Types.html` ticks `Toybox.SensorHistory` for Watch Face, the permission
  table in `docs/Core_Topics/Manifest_and_Permissions.html` leaves Watch Face blank for the
  `SensorHistory` permission, and `api.mir` has no `disableWatchFace` on the module. The same module
  table leaves `Toybox.Activity` blank for Watch Face although faces read
  `Activity.getActivityInfo().currentHeartRate`. #1 settles both on the watch.

**So gaps can be backfilled, up to the system's depth.** If the 6 hours at one sample a minute hold on
the watch:

- The hour plot needs **no recording of its own**: the last 60 samples of the system history are the
  plot.
- A gap shorter than 6 hours (an activity, a widget, the display off) is filled completely the next
  time anything of the face runs.
- The day, the last 24 hours and the week need the face's own recording everywhere except, for the
  first two, on the ten 48-hour watches.
- The overlap (the last 6 hours exist both in the system and in the face's buckets) is about 0.7 KB.
  Leaving it out would mean stitching two sources in every plot; not worth it.

## Memory

### Limits by app type

Read from `compiler.json`, `appTypes[].memoryLimit`, for the 81 installed watch definitions:

| Watch face | Background | Watches | Which |
|---|---|---|---|
| **131,072** | 65,536 | 73 | every AMOLED watch, and the MIP fēnix 7 / 8 Solar / 9 Pro Solar, Enduro 3 / 4, Forerunner 255 / 955 |
| **65,536** | 32,768 | 3 | `instinct3solar45mm`, `instincte40mm`, `instincte45mm` (MIP, 166 to 176 px) |
| 65,536 or 49,152 | none | 5 | CIQ 1.x (`fr230`, `fr235`, `fr45`, `d2bravo`, `d2bravo_titanium`): no `Application.Storage`, out of the question |

So the smallest likely device has **64 KB** for the face and **32 KB** for the background, if the
display policy (#4) admits the MIP Instincts; otherwise every candidate has **128 KB** and **64 KB**.
The largest has the same 128 KB: no watch gives a face more. The owner's `epix2pro47mm` is 131,072 /
65,536. The limit covers the face's code, resources and data together.

### Cost per element (assumed)

Garmin documents no object sizes. `docs/Monkey_C/Objects_and_Memory.html` says only that each object
takes a memory handle and that the heap limit is per device. The figures below are what developers
report from the simulator's memory viewer; they are the basis of the "in memory" column and must be
measured (M1):

| Container | In memory | Basis |
|---|---|---|
| `ByteArray` of n | about 15 + **1**·n bytes | assumed |
| `Array` of n Numbers (or Floats, Booleans, nulls) | about 15 + **5**·n bytes: a type tag and a 32-bit value per element | assumed |
| `Array` of n objects (Arrays, Longs, Strings) | 5·n for the references plus each object's own allocation | assumed |
| `Dictionary` | more per entry than an Array, plus keys | assumed |

In storage the serialised size is **assumed** to follow the same pattern (5 bytes per Number, 1 per
byte of a `ByteArray`, plus the key and a small header). The "stored" column below is the payload;
measure the file (M2).

One more assumed cost: `getValue()` returns a copy, and `setValue()` may build the serialised form in
memory before writing, so changing a stored value can briefly cost twice its size (M4).

## The storage estimate

### What a plot can show

The plot is at most about 300 px wide on a 416 px screen (given), and narrower on smaller ones. A
bucket narrower than a pixel is wasted, and a face gets at most one sample a minute:

| Period | Minutes | Minutes per pixel at 300 px | Bucket | Samples | Pixels per sample |
|---|---|---|---|---|---|
| Last hour | 60 | 0.2 | **1 min** (the finest there is) | 60 | 5 |
| Day (since midnight) and last 24 hours | 1,440 | 4.8 | **5 min** | 288 | 1.04 |
| Week | 10,080 | 33.6 | **30 min** | 336 | 0.89 |

The day and the last 24 hours are two windows on the same 24 hours of buckets, so they share a ring.
On a smaller screen the face draws every other bucket or merges neighbours when drawing; the stored
resolution stays the same on every device.

### Bytes per sample

Heart rate fits a byte (0 to 255 bpm; 0 can mean "no sample").

| Encoding | Per bucket | Notes |
|---|---|---|
| Raw value per minute | 1 B | Exact; the distribution can be derived from it for any band limits |
| Min, mean, max | 3 B | Enough for a timeline; **cannot** give the distribution |
| Min, mean, max, n | 4 B | n = minutes with a sample in the bucket: marks gaps (n = 0), and weights the mean when buckets merge. Also exactly one 32-bit Number |
| Minutes per heart-rate band, B bands | B × 1 B | A count is at most the bucket length (5 or 30), so a byte each. B = 6 below (under zone 1, and five zones): **assumed**, the bands are a design decision |
| The same, bit-packed | 18 bits (5 min, 3 bits a band), 30 bits (30 min, 5 bits a band) | Saves 3 B a bucket; not worth the code |
| Histogram by 5 bpm, 40 bins | 40 B | Survives a change of band limits; 7 times the band counts |

### The table

"Stored" is the payload. "ByteArray" and "Array of Numbers" are the size loaded (assumed costs above);
for the Array, one Number per field, except the row marked packed. Shares are of the watch-face limit.

| Period | Bucket | Samples | Encoding | Stored | ByteArray | Array of Numbers | Of 131,072 (ByteArray) | Of 65,536 (ByteArray) |
|---|---|---|---|---|---|---|---|---|
| Hour | 1 min | 60 | raw, 1 B | 60 B | 75 B | 315 B | 0.06% | 0.11% |
| Day / 24 h | 5 min | 288 | min, mean, max, n: 4 B | 1,152 B | 1,167 B | 5,775 B (1,455 B packed, one Number a bucket) | 0.9% | 1.8% |
| Day / 24 h | 5 min | 288 | 6 band counts: 6 B | 1,728 B | 1,743 B | 8,655 B | 1.3% | 2.7% |
| **Day / 24 h** | 5 min | 288 | **both: 10 B** | **2,880 B** | 2,895 B | 14,415 B | 2.2% | 4.4% |
| Week | 30 min | 336 | min, mean, max, n: 4 B | 1,344 B | 1,359 B | 6,735 B (1,695 B packed) | 1.0% | 2.1% |
| Week | 30 min | 336 | 6 band counts: 6 B | 2,016 B | 2,031 B | 10,095 B | 1.5% | 3.1% |
| **Week** | 30 min | 336 | **both: 10 B** | **3,360 B** | 3,375 B | 16,815 B | 2.6% | 5.1% |
| **All three rings** | | 684 | | **6,300 B** | **6,345 B** | 31,545 B | **4.8%** | **9.7%** |
| *For comparison:* day, raw | 1 min | 1,440 | raw, 1 B | 1,440 B | 1,455 B | 7,215 B | 1.1% | 2.2% |
| *For comparison:* week, raw | 1 min | 10,080 | raw, 1 B | 10,080 B | 10,095 B | 50,415 B | 7.7% | 15.4% |
| *For comparison:* week, 40-bin histogram | 30 min | 336 | 40 B | 13,440 B | 13,455 B | 67,215 B | 10.3% | 20.5% |

Against the storage limits: all three rings are **0.06%** of the 10 MB per-app capacity (definitions),
and the largest single value, 3,360 B, is about a tenth of the 32 KB per-value limit (documented).
Even a raw week (10 KB) would fit in one value.

What the table says:

- Storage never binds. Neither does memory, **provided the data stays in `ByteArray`s**: unpacked into
  Numbers, the three rings are 31.5 KB, nearly half of a 64 KB face and a quarter of a 128 KB one.
- The background never needs more than it touches: an archiving run changes at most 72 day buckets
  and 12 week buckets (6 hours).
- A raw week is affordable in bytes but not in work: every draw would aggregate 10,080 values into 336
  columns. Bucketing when recording is cheaper than bucketing when drawing.
- The share figures exclude the face's code, fonts and drawing buffers, which are unknown until it
  exists. Measure peak memory with the rings loaded (M8).

## Recommended layout

Input to #5. The rings below fix what *can* be kept; how long it *is* kept, when it is cleared and how
gaps are drawn are #5's.

**Three rings, each one `ByteArray` under its own storage key, plus a small state value.**

| Key | Content | Slots × bytes | Stored | Rewritten |
|---|---|---|---|---|
| `v` | Layout version (Number) | | a few bytes | on a layout change |
| `s` | State: time of the last sample folded in (the cursor), and the running sums of the open 5-minute and 30-minute buckets | | under 100 B | whenever samples are folded in |
| `h` | Minutes, last hour: bpm, 0 for none. **Only if #1 finds the system history cannot serve the hour plot** | 60 × 1 | 60 B | every minute, while shown |
| `d` | 5-minute buckets, last 24 h: min, mean, max, n, then 6 band counts | 288 × 10 | 2,880 B | when a 5-minute bucket closes |
| `w` | 30-minute buckets, last 7 days: the same record | 336 × 10 | 3,360 B | when a 30-minute bucket closes |

Properties of this layout:

- **A ring retains by construction.** The slot of a bucket is its index since the epoch modulo the ring
  length (`(epochSeconds / bucketSeconds) % slots`); advancing over a slot clears it. Nothing older
  than the ring's span can exist, and a gap is simply slots with n = 0. #5 decides whether more than
  that is needed.
- **Buckets are aligned to UTC**, so a change of time zone or daylight saving moves nothing. Local
  midnight, for the day plot, is found when drawing. Every time zone offset is a multiple of 15
  minutes, so midnight always falls on a 5-minute bucket boundary; it can fall inside a 30-minute week
  bucket (offsets of :45), which a week plot does not show.
- **Each sample is folded into both `d` and `w` directly**, not `d` merged into `w` later, so the week
  does not depend on the day ring being complete, and the mean needs no weighting.
- **The timeline and the distribution share a record.** The alternative, a key each, halves what a
  timeline-only face loads (1.2 KB instead of 2.9 KB) and doubles the writes. At these sizes one key
  per ring is simpler.
- **Band counts are tied to the band limits in force when recorded.** If the limits can change (a
  setting, or the user's zones changing in the profile), the stored counts go stale: #5 or the design
  must say whether they are cleared, kept as they are, or replaced by the 40-bin histogram (13 KB a
  week, still affordable on 128 KB).
- **Only the selected period's ring needs loading** in the face: 3.4 KB at most, with `s`.
- **Write load** (assumed serialised sizes): `d` 288 times a day, `w` 48 times, `s` with each, about
  1 MB written a day if the face were on screen all day. Whether that matters for the flash is
  unknown; M3 measures the time per write.

**The recorder, in order of preference:**

1. **Archive the system history** (if #1 confirms it on the watch). One routine, shared by the face
   and the background service: read the system's samples newer than the cursor in `s`, oldest first,
   fold each into `d` and `w`, write, move the cursor. It is idempotent, so it does not matter which
   process runs it or how often, and two runs racing produce the same result. The face runs it when
   it starts and when a 5-minute bucket closes. A read is capped (`:period` as a `Duration` since the
   cursor, at most the ring's span) so that a 48-hour watch does not hand over 2,880 samples in one
   call.
2. **A background temporal event as a sweeper**, not a sampler: registered with a `Duration` well
   under the system's depth (for 6 hours, every 2 to 3 hours), it runs the same routine so that no
   stretch off the face outlasts the system's memory. It writes `Application.Storage` itself and exits
   with `Background.exit(null)`. Every 5 minutes is possible but buys nothing over this, and costs
   battery.
3. **Sample in `onUpdate`** (`Activity.getActivityInfo().currentHeartRate`, once a minute) only as the
   fallback if the system history proves unusable in a face, and for the live figure. It then records
   only while the face is drawn, and the background service, at one sample per 5 minutes at best,
   fills the rest coarsely.

What the face then reads from the system instead of storing: the **last hour** entirely (no `h`), and
everything since its last run, up to the system's depth.

## What must be measured

On the owner's watch (`epix2pro47mm`) unless the simulator is named. A throwaway watch face is enough
for all of it; it draws its results on screen, and can also write them with `System.println` (on the
watch that needs an empty `GARMIN/APPS/LOGS/<prg name>.TXT` created over USB first).

| # | Question | Procedure |
|---|---|---|
| M1 | Bytes per element in memory | Read `System.getSystemStats().usedMemory` before and after allocating `new [1000]b`, then an `Array` of 1,000 Numbers, then of 1,000 nulls; divide the difference by 1,000 and note the remainder as the header. Repeat with 100 to separate header from slope. In the simulator first (also *View > Memory*), then on the watch |
| M2 | Bytes per element in storage; the per-value limit | `Storage.setValue` a `ByteArray` of 3,360 and an `Array` of 3,360 Numbers under separate keys; compare the size of the app's storage file before and after (simulator: its `GARMIN/APPS/DATA` folder, location to be confirmed; watch: the same folder over USB, if the firmware exposes it). Then store `ByteArray`s of 32,000, 32,768 and 33,000 bytes and note which throw |
| M3 | Time per write and read | `System.getTimer()` around 100 `setValue` and 100 `getValue` calls for values of 75 B, 2,880 B and 3,360 B. On the watch: the simulator's file system says nothing about flash |
| M4 | Transient memory of a write | `System.getSystemStats().freeMemory` logged immediately before `setValue` of a 3,360 B value, with *View > Memory* peak in the simulator; then the same call with only 4 KB free (fill the heap first) to see whether it throws |
| M5 | What survives | Write a counter and a timestamp; then, checking each time: restart the watch; select another face for 10 minutes and come back; side-load a rebuilt PRG with a higher version over it; uninstall and reinstall. A store update can only be checked with a beta listing: do it at the first beta upload |
| M6 | Does `onUpdate` run with the display off? | Count `onUpdate` calls per hour into a 24-byte array in storage. Wear overnight with always-on display off and sleep mode on, then a day with always-on display on. 60 an hour means it runs; a handful means it runs only when looked at |
| M7 | The background service of a face | Register a 5-minute temporal event. In `onTemporalEvent` append to storage: the time, `System.getSystemStats().freeMemory`, whether `Activity.getActivityInfo().currentHeartRate` is non-null, and the number of samples and the newest sample's time from `SensorHistory.getHeartRateHistory`. Leave it for a day that includes the display off, a recorded activity of an hour, a widget left open, and an hour on another face. Read which runs happened, and whether the face got `onStorageChanged` |
| M8 | Peak memory with the rings loaded | Simulator, *View > Memory*, on `epix2pro47mm` and on the smallest device the display policy (#4) admits, with all three rings loaded and one archiving run of 360 samples. Belongs to the implementation, listed here so it is not forgotten |
| M9 | Work per call | The archiving routine over 360 samples in one call, in the simulator on `fr255s` (`watchdogCount` 120,000 in its `simulator.json`, against 240,000 elsewhere) and on the watch, with the profiler (`docs/Core_Topics/Profiling.html`). If it trips the watchdog, cap the samples per call and continue on the next update |
| M10 | System history depth and interval | #1's, repeated here because the recorder rests on it: with `:period` null, count the samples and take the spacing of their `when` |

## Recommendation

1. Keep the recordings in `Application.Storage` as three `ByteArray` rings (`h` only if needed, `d`,
   `w`) with 10-byte records, a state value and a layout version: about 6.3 KB stored, under 10% of
   the smallest watch-face heap when all loaded and under 6% of it for any one period.
2. Record by archiving the system's heart-rate history into the rings, from the face and from a
   background sweep every few hours; sample in `onUpdate` only if #1 rules the history out.
3. Run M1, M6, M7 and M10 before the design is fixed: they can each change it (M1 the memory column,
   M6 and M10 the recorder, M7 whether the sweeper exists). The others confirm.

## Open decisions for the owner

1. **The bands.** How many, and whether their limits are fixed, a setting, or the user's zones. Six
   are assumed here. If the limits can change, choose between clearing the counts, living with stale
   ones, and the 40-bin histogram (13 KB a week).
2. **A background service at all.** It adds the `Background` permission (the store shows it at
   install; see #3), a second process to test, and some battery. Without it, any stretch off the face
   longer than the system's depth (6 hours on most watches) is a gap. Worth it?
3. **The day and the last 24 hours on one ring** at 5 minutes, and the week at 30. A week at 15 minutes
   (672 buckets, 6.7 KB) would allow a sharper plot than the screen can show today; say if wanted.
4. **Lite to Premium.** The history most likely cannot move between editions. Acceptable, or is it a
   reason to look for a way?
5. **The MIP Instincts** (64 KB face, 32 KB background) are the only watches where memory is half.
   The layout fits, but they are the tight case for the code: #4 decides whether they are targets.
