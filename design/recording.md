# Keeping the face's own recordings: storage options and the storage estimate

Outcome of the spike #2. Input to the retention policy (#5); it does not set that policy.

**Status: this note is the research behind the design, not the layout to implement.** The layout
that is implemented is in `design/DESIGN.md`, §16 (*Recording, storage and retention*): one byte per
minute in 6-hour pages, with the buckets worked out when drawing. It takes from this note the limits
and costs found here, the writer protocol with its leases, and the measurements. The ring layout
recommended below (`h`, `d`, `w`, with buckets, masks and cursors) is kept as the alternative that
was considered, with its figures and with its
[known limits](#known-limits-of-the-ring-layout); where the two differ, `design/DESIGN.md` holds.

**Nothing here was built or run** as this note's design; the development build (#29, #33) ran part of
its measurements on the owner's epix Pro (Gen 2) 47 mm, firmware 28.08, Connect IQ 6.0.4, on
2026-12-04. Those results are marked **measured** where they answer a question, and listed by M
number in [Measured on the watch, 2026-12-04](#measured-on-the-watch-2026-12-04); the screens and log
lines are in `design/measurements/2026-12-04.md`. Every other figure is marked:

- **documented**: stated by the Connect IQ SDK documentation (page named; paths are relative to the
  SDK's `doc/` folder). SDK read: 9.3.0, the one `current-sdk.cfg` pointed at on 2026-12-02.
- **definitions**: read from the device definitions in
  `~/Library/Application Support/Garmin/ConnectIQ/Devices/<id>/` (`compiler.json`, `simulator.json`),
  or from the SDK's machine-readable descriptions, `bin/api.mir` (the API, with the app types each
  symbol is disabled for) and `bin/projectInfo.xml` (the permissions each app type may ask for). 94
  definitions were installed, 81 of them watches; a device not installed locally was not surveyed.
- **assumed**: not stated by Garmin anywhere I found. Mostly long-standing developer-forum knowledge.
  An assumption the design rests on has a measurement in
  [What must be measured](#what-must-be-measured), named where the assumption is made. Two are left
  unmeasured on purpose, and say so: that the watch enforces the storage capacity its definition
  gives (the need is 0.08% of it), and that Lite's storage does not reach Premium (it cannot be
  tried before Premium exists).

The sibling note `design/system-heart-rate.md` (#1, PR #25) covers the system's heart-rate history in
depth, from the same SDK and definitions plus Garmin's developer forum. Where this note leans on it,
it says so.

## Summary

- **Storage space is not the constraint.** Everything the four periods need, at the resolution a plot
  can show, is about **8.1 KB** in all (the week alone 4.7 KB), against a documented 32 KB per value
  and a capacity the device definitions put at 10 MB. What constrains the layout is memory while
  loaded, the cost of rewriting a value on every change, and the work one call may do.
- **Store bytes, not Numbers.** A `ByteArray` costs about 1 byte per element in memory; an `Array` of
  Numbers about 5 (assumed, to be measured). The whole recommended layout loaded as `ByteArray`s is
  about 6% of a 128 KB watch-face heap; the same data as one Number per field would be about 25%.
- **Store at the plot's resolution**, in three rings: minutes for the hour, 5-minute buckets for the
  day and the last 24 hours (25 hours of them, for the day daylight saving ends), 30-minute buckets
  for the week: about one bucket a pixel on the widest plot.
- **Record by archiving the system's history, not by sampling.** The device definitions say the system
  keeps 6 hours of heart rate at one sample a minute on most watches. If #1's probe confirms that on
  the watch, the face (and a rare background run) copies the system's samples into its rings before
  the system forgets them. That also covers the time the face is not on screen, which sampling in
  `onUpdate` cannot.
- **Every bucket carries a mask of the minutes it has counted**, in the same value as its figures, and
  a run adds only minutes not in the mask. So a run stopped at any point, or two runs at once, cannot
  count a minute twice, and two runs that each saw different minutes of a bucket add up.
- **Every ring is archived on its own schedule**, whichever plot is shown: at least every 30 minutes
  while the face runs.
- **One process writes at a time.** The face and the service each announce a run in a small lease
  value and give way to the other; a run always starts from the ring in storage, never from a copy
  held for drawing. What can still be lost is about a minute per collision, and only if the leases
  fail.
- **The background sweep is best effort.** It narrows the gaps of the time off the face; it does not
  promise there are none.
- **A watch face may run a background service**, at most every 5 minutes, in 64 KB (32 KB on the
  Instinct 3 Solar and Instinct E), and only while it is the selected face.

## Where a watch face can persist data

### `Application.Storage`

| Property | Value | Basis |
|---|---|---|
| What it is | Key-value store on the device's file system, private to the app, written on every `setValue()` | documented (`docs/Core_Topics/Persisting_Data.html`) |
| Available | API 2.4.0; from a background process since API 3.2.0 | documented (`Toybox/Application/Storage.html`) |
| Value types | Number, Float, Long, Double, String, Boolean, Char, **ByteArray**, Array and Dictionary of those, null | documented by the `Storage.ValueType` typedef in `Toybox/Application/Storage.html` only: the list in `Persisting_Data.html` has no `ByteArray`. **Measured** (M2): a 372-byte `ByteArray` is stored and read back unchanged on the epix Pro |
| Limit per value | **32 KB**; whether that is the payload or its serialised form is not said | documented (`Storage.setValue()`) |
| Limit per app | "can vary between devices"; no figure in the documentation | documented |
| Limit per app, figure | `appStorageCapacity` = **10,485,760 bytes** in the `simulator.json` of all 89 definitions that carry the key (the five without it are CIQ 1.x devices) | definitions. That it is per app is read from the key's name only, and that the watch enforces the same figure is **assumed**; neither is measured, as the need is 0.08% of it |
| On overflow | `Lang.StorageFullException`, and the value is not saved | documented |
| Limit on number of keys | none stated | not documented |

`compiler.json` has no storage key at all: the capacity figure comes from `simulator.json` only.

**Write cost.** `setValue()` replaces the whole value: there is no partial update (documented by the
API having none). So the cost of a change is the size of the value it sits in, not the size of the
change, and a value that changes every minute should be small. The time one write takes, and whether
the serialiser needs a second copy of the value in memory while it runs, are **not documented**:
measure (M3, M4). **Measured** on the epix Pro: about 18 ms a write and 14 ms a read, for 372 bytes
and for four numbers alike (M3); and a `setValue()` of a 5,000-byte `ByteArray` **ended the face
with an out-of-memory error** that `try` did not catch (M4). The free memory at that moment was not
recorded; the figures either side are about 27 to 40 KB. Why it failed is not established: a
transient several times the value's size, or no free block large enough; the transient of a write is
still unmeasured.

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
| The face uninstalled | deleted | **assumed**; M5 tries it |
| Lite replaced by Premium | not carried over: storage belongs to the app, and the editions are different apps | **assumed**, not measurable before Premium exists |

Two consequences for the design, whatever the measurements say:

- The layout carries a **version** in a key of its own, so that an update which changes the layout can
  convert or clear what it finds.
- While another face is selected nothing records (see below), so coming back always starts with a gap.

A restart of the watch keeps the face's storage but, by the documented wording "up to the last power
cycle", probably empties the *system's* history (`design/system-heart-rate.md`, *Gaps and invalid
samples*; its step 7 measures it). What the face had not yet archived at that moment is lost.
**Measured once, 2026-12-09**: on the epix Pro the history came through the owner's restart whole
(360 entries over 359 minutes, none missing), and so did the face's storage
(`design/measurements/2026-12-09.md`, *Still unmeasured*, step 8). One restart: the design keeps the
loss as possible.

## When a watch face can record

### While it is shown: `onUpdate`

- In low power `onUpdate` runs **once a minute**; after a wrist raise, once a second until
  `onEnterSleep()` (documented, `docs/Connect_IQ_Basics/App_Types.html`, *Watch Face Sleep*).
- So one sample a minute is the finest a face can record by itself, and the finest bucket worth
  storing is one minute.
- **Not known:** whether `onUpdate` runs at all on an AMOLED watch while the display is off (always-on
  display disabled, sleep mode, battery saver). If it does not, sampling in `onUpdate` records only the
  minutes the wearer looked at the watch. **Assumed to be the case until measured** (M6), which is the
  main reason not to rely on sampling. **Measured** (M6): by day, with the wrist down and always-on
  display **assumed** on, `onUpdate` ran in every minute of six hours (nearly all of them asleep) and
  in 43 to 55 minutes of five others; through a night in sleep mode, in no minute of the hours 23 and
  01 to 05 and in 5 minutes at 00, whose cause is unknown. Always-on display off is not measured.
- The face does not run while a widget, an app or an activity is on screen (**assumed**: the
  documentation describes a face only as the home screen; M7 shows it).

### In the background: `System.ServiceDelegate` on a temporal event

| Question | Answer | Basis |
|---|---|---|
| Allowed for a watch face? | Yes: the `Background` permission lists Watch Face | documented (`docs/Core_Topics/Manifest_and_Permissions.html`); `Toybox.Background` carries no `disableWatchFace` in `api.mir` (definitions) |
| When does it run for a face? | Only for the **currently selected** face | documented (`docs/Connect_IQ_FAQ/How_Do_I_Create_a_Connect_IQ_Background_Service.html`) |
| Minimum interval | **5 minutes** since the last temporal event; one registration at a time; a `Duration` repeats | documented (`Background.registerForTemporalEvent()`) |
| Run time | Terminated after **30 seconds**; may be stopped at any time to free memory | documented (`docs/Core_Topics/Backgrounding.html`) |
| Runs during an activity? | "allowed to run at any time, including while the user is in an activity" | documented (same page); M7, not yet measured. **Measured**: it ran at 01:14, 03:14 and 05:14 in a night in sleep mode, hours in which the face had no `onUpdate()` (M6) |
| Memory | **65,536 bytes** on 73 of the 76 watches with a background type; **32,768** on `instinct3solar45mm`, `instincte40mm`, `instincte45mm` | definitions (`compiler.json`, `appTypes[type=background].memoryLimit`). **Measured** on the epix Pro: the development build's service used 12,936 B and had 48,448 B free (M7) |
| What counts against that memory | The code annotated `(:background)` and its data | documented (`Backgrounding.html`, *Application Scope*) |
| Heart-rate calls it may make | `SensorHistory.getHeartRateHistory()`, `ActivityMonitor.getHeartRateHistory()` and `Activity.getActivityInfo()` carry no `disableBackground`. `Toybox.Sensor` is disabled for a watch face but not for the background, and a face may ask for the `Sensor` permission with `dependsOn="Background"`, the same form as `Communications`, which a face's service is documented to use: so a face's service can probably call `Sensor.getInfo()` | definitions (`api.mir`; `projectInfo.xml`, `permissionMap appType="watchface"`). **Measured** (M7): the first three return data in the face's service on the epix Pro, 360 samples from each history. `Sensor.getInfo()` is not tried |
| Writing storage | `Storage.setValue()` works from the background since API 3.2.0, and the foreground, if running, gets `AppBase.onStorageChanged()` | documented (`Persisting_Data.html`, `AppBase.onStorageChanged()`) |
| Handing data over instead | `Background.exit(data)`: about **8 KB** at most (`ExitDataSizeLimitException`); delivered to `AppBase.onBackgroundData()` at once if the face runs, else when it next starts; **only the last payload is kept** unless the service merges with `Background.getBackgroundData()`; the types listed do not include `ByteArray` | documented (`Toybox/Background.html`; the last-payload statement is in the FAQ page named above) |

Every watch the family's reference face lists is at API 5.0 or later (definitions), so the background
can write `Application.Storage` directly. That is simpler than `Background.exit()`, which would force
the recordings into Arrays of Numbers and an accumulate-until-delivered protocol.

### Backfilling from the system's history

The depth and behaviour of the system history are the subject of #1: `design/system-heart-rate.md`
(PR #25). What follows is what the recorder needs from it.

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

  That the watch holds what its simulator definition says is **assumed**: #1's probe measures it.
  **Measured** on the epix Pro (M10): 360 samples, 60 s apart, the oldest 359 minutes old.
- **A watch face may call it.** The module table in `docs/Connect_IQ_Basics/App_Types.html` ticks
  `Toybox.SensorHistory` for Watch Face, `projectInfo.xml` lists the `SensorHistory` permission for
  `watchface` with no dependency, and `api.mir` has no `disableWatchFace` on the module. Only the
  permission table in `docs/Core_Topics/Manifest_and_Permissions.html` leaves Watch Face blank, which
  I take for a slip in that page. `Toybox.Activity` is the open one: the same module table leaves it
  blank for Watch Face, `api.mir` does not disable it, and faces are reported to read
  `Activity.getActivityInfo().currentHeartRate` (`design/system-heart-rate.md`, *The current value*).
- From `design/system-heart-rate.md`, and binding on the recorder below:
  - **Cap a read with a `Number` of entries, not a `Duration`**, and place samples by `when`: a
    `Duration` is reported to return too little.
  - **Do not build on the 48 hours.** The Venu 2 family has acknowledged, unfixed defects in exactly
    this call, and 2,880 samples in one call has tripped the watchdog in the field. Every watch is
    treated as a 6-hour one.
  - An invalid sample is `null` (or 255 from `ActivityMonitor`); `getMin()` and `getMax()` are not to
    be trusted. The recorder computes from the samples.
  - **A recorded activity may leave a hole** in the history (one report, cause not established). If
    it does on the watch, archiving cannot cover an activity, which is most of what "off the face"
    means for some wearers: see fallback 3 of the recorder.

**So gaps can be backfilled, up to the system's depth.** If the 6 hours at one sample a minute hold on
the watch:

- The hour plot needs **no recording of its own**: the last 60 samples of the system history are the
  plot.
- A gap shorter than 6 hours (a widget, the display off, and an activity if the history has no hole
  for it) is filled completely the next time anything of the face runs, unless the watch restarted
  in between.
- The day, the last 24 hours and the week need the face's own recording on every watch.
- The overlap (the last 6 hours exist both in the system and in the face's buckets) is 960 B: 72
  records of `d` and 12 of `w`. Leaving it out would mean stitching two sources in every plot; not
  worth it.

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
65,536. The limit is **assumed** to cover the face's code, loaded resources and data together, as
the family's faces have found (`playbook/reference/defects.md`, *Resources and memory*); M8 measures
the peak.

### Cost per element (assumed)

Garmin documents no object sizes. `docs/Monkey_C/Objects_and_Memory.html` says only that each object
takes a memory handle and that the heap limit is per device. The figures below are what developers
report from the simulator's memory viewer; they are the basis of the "in memory" column and must be
measured (M1):

| Container | In memory | Basis |
|---|---|---|
| `ByteArray` of n | about 15 + **1**·n bytes | assumed |
| `Array` of n Numbers (or Floats, Booleans, nulls) | about 15 + **5**·n bytes: a type tag and a 32-bit value per element | assumed |
| `Array` of n objects (Arrays, Longs, Strings) | 5·n for the references plus each object's own allocation | assumed; the layout uses none, M1 includes it for completeness |
| `Dictionary` | more per entry than an Array, plus keys | assumed; the layout uses none, M1 includes it for completeness |

Two single points **measured** on the epix Pro, not M1's procedure: a 372-byte `ByteArray` read back
from storage took about 400 B (`m +408` while holding it, against +8 after the writes), and an `Array`
of four `Number`s read back 48 B (the lease, `mem=0/48`). One size each, so header and slope are not
separated; both are a little above the assumed costs (15 + 372 = 387 B; 15 + 4 × 5 = 35 B).

In storage the serialised size is **assumed** to follow the same pattern (5 bytes per Number, 1 per
byte of a `ByteArray`, plus the key and a small header). The "stored" column below is the payload;
measure the file (M2).

One more assumed cost: `getValue()` returns a copy, and `setValue()` may build the serialised form in
memory before writing, so changing a stored value can briefly cost twice its size (M4).

## The storage estimate

### What a plot can show

The plot is at most about 300 px wide on a 416 px screen (given). The same proportion gives about
327 px on the 454 px definitions and 336 px on the widest, 466 px (`fenix9pro51mm`); the mock (#7)
decides the real width. A face gets at most one sample a minute. The rule used: **the round bucket
length that gives about one bucket a pixel on the widest plot**, since more buckets than pixels are
wasted and fewer lose resolution the screen has.

| Period | Minutes | Bucket | Samples | Pixels per bucket at 300 px | At 336 px |
|---|---|---|---|---|---|
| Last hour | 60 | **1 min** (the finest there is) | 60 | 5 | 5.6 |
| Day (since midnight) and last 24 hours | 1,440 | **5 min** | 288 | 1.04 | 1.17 |
| Week | 10,080 | **30 min** | 336 | 0.89 | 1.00 |

The week at 30 minutes is slightly finer than a 300 px plot shows (0.89 px a bucket) and exact on the
widest. The next round length, 60 minutes, would be 168 buckets at 1.8 to 2 px each: half the
resolution the screen has, to save 2.4 KB. So 30 minutes, and a 300 px plot merges about one bucket
in nine with its neighbour when drawing.

The day and the last 24 hours are two windows on the same buckets, so they share a ring. The ring
holds **25 hours, 300 buckets**, not 24: on the day daylight saving ends, the time since local
midnight reaches 25 hours, and a 288-slot ring would overwrite the day's first hour before the day is
over. (A 23-hour day needs nothing.) The day window is therefore defined as **since the last local
midnight, and at most 25 hours back**: the only case the limit cuts is a local day made longer than
that by travelling west across time zones, where the plot starts 25 hours back. A plot of 24 hours
shows 288 buckets and the 25-hour day 300, which is exactly one a pixel at 300 px.
On a smaller screen the face merges neighbours when drawing; the stored resolution stays the same on
every device.

### Bytes per sample

Heart rate fits a byte (0 to 255 bpm; 0 can mean "no sample").

| Encoding | Per bucket | Notes |
|---|---|---|
| Raw value per minute | 1 B | Exact; the distribution can be derived from it for any band limits |
| Min, mean, max | 3 B | Enough for a timeline; **cannot** give the distribution |
| Min, mean, max, n | 4 B | n = minutes with a sample in the bucket: marks gaps (n = 0). Exactly one 32-bit Number. **Cannot be added to safely**: nothing says which minutes are already in it |
| Min, max, sum, minute mask | 5 B (5 min: sum 2 B, mask 1 B), 8 B (30 min: sum 2 B, mask 4 B) | The mask has a bit per minute of the bucket: it marks gaps, gives n (its bit count) and the mean (sum / n), and lets a run add exactly the minutes not yet counted. The sum is at most 30 × 255 = 7,650, so 2 B. Packs into one Number (5 min: 32 bits) or two (30 min: 59 bits) |
| Minutes per heart-rate band, B bands | B × 1 B | A count is at most the bucket length (5 or 30), so a byte each. B = 6 below (under zone 1, and five zones): **assumed**, the bands are a design decision |
| The same, bit-packed | 18 bits, so 3 B (5 min, 3 bits a band); 30 bits, so 4 B (30 min, 5 bits a band) | Saves 3 B a day bucket and 2 B a week bucket, 1.6 KB in all; not worth the code |
| Histogram by 5 bpm, 40 bins | 40 B | Survives a change of band limits; 7 times the band counts |

### The table

"Stored" is the payload. "ByteArray" and "Array of Numbers" are the size loaded (assumed costs above);
for the Array, one Number per field (the sum and the mask one each), except where marked packed.
Shares are of the watch-face limit. The day rows count the ring's 300 buckets (25 hours). The rows
count records only: the recommended layout adds 8 bytes to each of `d` and `w`, a 4-byte cursor and
its copy at the end.

| Period | Bucket | Samples | Encoding | Stored | ByteArray | Array of Numbers | Of 131,072 (ByteArray) | Of 65,536 (ByteArray) |
|---|---|---|---|---|---|---|---|---|
| Hour | 1 min | 60 | raw, 1 B | 60 B | 75 B | 315 B | 0.06% | 0.11% |
| Day / 24 h | 5 min | 300 | min, max, sum, mask: 5 B | 1,500 B | 1,515 B | 6,015 B (1,515 B packed, one Number a bucket) | 1.2% | 2.3% |
| Day / 24 h | 5 min | 300 | 6 band counts: 6 B | 1,800 B | 1,815 B | 9,015 B | 1.4% | 2.8% |
| **Day / 24 h** | 5 min | 300 | **both: 11 B** | **3,300 B** | 3,315 B | 15,015 B | 2.5% | 5.1% |
| Week | 30 min | 336 | min, max, sum, mask: 8 B | 2,688 B | 2,703 B | 6,735 B (3,375 B packed, two Numbers a bucket) | 2.1% | 4.1% |
| Week | 30 min | 336 | 6 band counts: 6 B | 2,016 B | 2,031 B | 10,095 B | 1.5% | 3.1% |
| **Week** | 30 min | 336 | **both: 14 B** | **4,704 B** | 4,719 B | 16,815 B | 3.6% | 7.2% |
| **All three rings** | | 696 | | **8,064 B** | **8,109 B** | 32,145 B | **6.2%** | **12.4%** |
| *For comparison:* day, raw | 1 min | 1,440 | raw, 1 B | 1,440 B | 1,455 B | 7,215 B | 1.1% | 2.2% |
| *For comparison:* week, raw | 1 min | 10,080 | raw, 1 B | 10,080 B | 10,095 B | 50,415 B | 7.7% | 15.4% |
| *For comparison:* week, 40-bin histogram | 30 min | 336 | 40 B | 13,440 B | 13,455 B | 67,215 B | 10.3% | 20.5% |

Against the storage limits: all three rings are **0.08%** of the 10 MB capacity (definitions),
and the largest single value, 4,712 B, is about a seventh of the 32 KB per-value limit (documented).
Even a raw week (10 KB) would fit in one value.

What the table says:

- Storage never binds. Neither does memory, **provided the data stays in `ByteArray`s**: unpacked into
  Numbers, the three rings are 32.1 KB, nearly half of a 64 KB face and a quarter of a 128 KB one.
- The background service is the tighter case, and has its own table below.
- A raw week is affordable in bytes but not in work: every draw would aggregate 10,080 values into 336
  columns. Bucketing when recording is cheaper than bucketing when drawing.
- The share figures exclude the face's code, fonts and drawing buffers, which are unknown until it
  exists. Measure peak memory with the rings loaded (M8).

### In the background service

`setValue()` replaces a whole value, so an archiving run loads each ring it touches whole and writes
it whole, however few buckets change. (A run changes at most 72 day buckets and 12 week buckets,
because a read is capped at 360 samples on every watch.) The rings here are as recommended below,
with their cursor and its copy: `d` 3,308 B, `w` 4,712 B. Costs are the assumed ones.

| Held by the service at its peak | Bytes | Of 65,536 | Of 32,768 |
|---|---|---|---|
| The minute buffer: up to 360 samples as one byte each | 375 | 0.6% | 1.1% |
| `d` loaded | 3,323 | 5.1% | 10.1% |
| `w` loaded | 4,727 | 7.2% | 14.4% |
| **One ring at a time** (buffer, then `d` loaded, written and dropped, then `w`): buffer + `w` | **5,102** | **7.8%** | **15.6%** |
| The same, if a write needs a second copy of the value (M4) | 9,829 | 15.0% | 30.0% |
| Both rings loaded at once: buffer + `d` + `w` | 8,425 | 12.9% | 25.7% |
| The same, with a second copy of `w` during its write | 13,152 | 20.1% | 40.1% |

Not in the table, because nothing gives a figure before the code exists: the `(:background)` code
itself, which counts against the same limit, and the transient objects of the iterator (a
`SensorSample` and its `Moment` per `next()`; the sibling note lists that as a measurement). So:

- The service handles **one ring at a time**: that is what the per-ring cursor allows.
- On a 64 KB background the data is 8 to 15% of the limit. On the **32 KB** background of the MIP
  Instincts it is 16 to 30%, leaving about 23 KB for code and iterator: plausible for one small
  routine, but not shown. M7 logs the free memory inside the service; M8 repeats it on the 32 KB
  definition.

## Recommended layout

Input to #5. The rings below fix what *can* be kept; how long it *is* kept, when it is cleared and how
gaps are drawn are #5's.

**Three rings, each one `ByteArray` under its own storage key and each carrying its own cursor, and
two small lease values that keep the face and the service from writing at once.**

| Key | Content | Bytes | Stored | Rewritten |
|---|---|---|---|---|
| `v` | Layout version (Number) | | a few bytes | on a layout change |
| `h` | Minutes, last hour: bpm, 0 for none. **Only if #1 finds the system history cannot serve the hour plot** | 60 × 1 | 60 B | every minute, while shown |
| `d` | A cursor, then 5-minute buckets for the last 25 h: min, max, sum (2 B), a mask of the bucket's 5 minutes (1 B), then 6 band counts | 4 + 300 × 11 + 4 | 3,308 B | every 5 minutes while a day plot is shown, every 30 minutes while the face runs otherwise, and by every background run |
| `w` | A cursor, then 30-minute buckets for the last 7 days: the same record with a mask of 30 minutes (4 B) | 4 + 336 × 14 + 4 | 4,712 B | every 30 minutes while the face runs, and by every background run |
| `f` | The face's lease: the time of its last archiving run (Number); 0 when the face leaves | | a few bytes | by every run of the face, and in `onHide()` and `onStop()` |
| `b` | The service's lease: the time its run began (Number); 0 when it ends | | a few bytes | at the start and the end of every background run |

The **cursor** is the time of the newest system sample the ring has taken in (epoch minutes, 4
bytes). It lives inside the ring's value, so one `setValue()` writes the buckets and the cursor that
describes them together, and whichever version of a ring is on disk is consistent with itself. The
cursor only says how far back the next read must reach; what has been counted is said by the masks.

**The cursor is written twice, as the first and the last four bytes of the ring.** A ring whose
length is wrong or whose two cursors differ was not written whole: the reader clears it and fills it
again from the system's history, which costs what the system no longer holds (everything older than
6 hours in that ring) and nothing else. This is an integrity check that costs 4 bytes and no loop. It
catches a value cut short or written in order and stopped; it does not catch every possible damage,
which a checksum over 4.7 KB would, at a few thousand instructions per load and per write. Whether a
torn write can happen at all is M12.

The **mask** of a bucket has one bit per minute of it, set when that minute's sample has been counted
into the bucket's min, max, sum and band counts. n is the number of bits set, and the mean is the sum
over n, both worked out when drawing.

### Known limits of the ring layout

Found in review and left as they are, since `design/DESIGN.md` §16 does not use these rings:

- **`w` is one slot short of a rolling week.** Between two half-hour boundaries the last seven days
  touch 337 buckets, not 336: on a Monday at 00:10 the bucket of 00:00 reuses the slot of the
  previous Monday's 00:00, whose minutes from 00:10 on are still inside the last seven days. With 336
  slots the ring therefore serves the current bucket and the 335 before it: seven days less up to
  30 minutes at the old end. A rolling week needs 337 slots (14 B more). `d` does not have this: its
  windows (24 hours, and a local day of at most 25 hours starting on a bucket boundary) touch at most
  300 buckets.
- **`h` has no time base.** As laid out it is 60 bare bytes: no cursor, nothing that says which
  minute a slot holds, and nothing that clears a slot the face skipped. After a missed `onUpdate()`
  or a restart, which are the cases the sampling fallback (3) exists for, a byte left from an hour
  ago cannot be told from the current minute, and replaying `h` into `d` and `w` could put an old
  sample in the wrong bucket. To be usable as that fallback's source `h` needs the minute of its
  newest slot (4 B) and skipped slots set to 0 on every write; the figures in this note do not
  include that.

Properties of this layout:

- **A ring retains by construction.** The slot of a bucket is its index since the epoch modulo the ring
  length (`(epochSeconds / bucketSeconds) % slots`); advancing over a slot clears it. Nothing older
  than the ring's span can exist, and a gap is simply slots with an empty mask. #5 decides whether
  more than that is needed.
- **Buckets are aligned to UTC**, so a change of time zone or daylight saving moves nothing. Local
  midnight, for the day plot, is found when drawing. Every time zone offset is a multiple of 15
  minutes, so midnight always falls on a 5-minute bucket boundary; it can fall inside a 30-minute week
  bucket (offsets of :45), which a week plot does not show.
- **Both `d` and `w` are filled from the samples directly**, not `d` merged into `w` later, so the
  week does not depend on the day ring being complete, and each keeps exact sums.
- **The timeline and the distribution share a record.** The alternative, a key each, halves what a
  timeline-only face loads (1.5 KB instead of 3.3 KB for the day) and doubles the writes. At these
  sizes one key per ring is simpler.
- **Band counts are tied to the band limits in force when recorded.** If the limits can change (a
  setting, or the user's zones changing in the profile), the stored counts go stale: #5 or the design
  must say whether they are cleared, kept as they are, or replaced by the 40-bin histogram (13 KB a
  week, still affordable on 128 KB).
- **Between archiving runs the face holds only the selected period's ring**: 4.7 KB at most, none for
  the hour. Every 30 minutes each ring that is not shown is loaded, written and dropped in turn: up
  to 4.7 KB more for the length of one call, twice that if a write needs a second copy. So the
  face's peak is about 8 to 13 KB, not 4.7 KB, every 30 minutes.
- **Write load** (assumed serialised sizes): `d` up to 288 times a day (48 when no day plot is shown)
  and `w` 48 times, about 1.2 MB written a day at most if the face were on screen all day. Whether
  that matters for the flash is unknown; M3 measures the time per write.

**The recorder, in order of preference:**

1. **Archive the system history** (if #1's probe confirms it on the watch). One routine, shared by
   the face and the background service, run for one ring at a time:

   0. Take the turn (the writer protocol below). If the other process has it, do nothing now.
   1. Load the ring **from storage** and take its cursor. A copy the face holds for drawing is never
      the base of a write. If the ring fails its integrity check, start from an empty one.
   2. Read the system's newest samples, capped by a `Number`: the minutes from the cursor to now,
      plus a margin, and never more than 360. Put each valid sample in a minute buffer by its
      `when`; ignore the index, `getMin()` and `getMax()`.
   3. Clear the slots the ring advanced over. Then, for every minute in the buffer that falls in the
      ring's span: **if its bit in its bucket's mask is not set, set the bit and add the sample** to
      the bucket's min, max, sum and band count. A minute whose bit is set is skipped.
   4. Set the cursor, at both ends, to the newest sample's time and write the ring with one
      `setValue()`.

   **The schedule: each ring by its own clock, not by the plot shown.**

   | Plot shown | `d` is archived | `w` is archived |
   |---|---|---|
   | Hour | at start, and every 30 minutes | at start, and every 30 minutes |
   | Day or last 24 hours | at start, and every **5** minutes | at start, and every 30 minutes |
   | Week | at start, and every 30 minutes | at start, and every 30 minutes |
   | None: the face is not running | by the background sweep, when it runs | by the background sweep, when it runs |

   "Every 30 minutes" is the 30-minute boundary, or the first update after it if the face was not
   updated then (M6). So `d` is archived in every row: a face left on the hour or the week plot for a
   day, with no background service, still fills `d`. 30 minutes is a twelfth of the system's 6
   hours, so nothing ages out between runs; 5 minutes for a ring that is not shown would only add
   240 writes of 3.3 KB a day. The week plot is not refreshed more often than its bucket length
   either.

   **The writer protocol: one process at a time.** Masks make a run safe against itself, not against
   another process: `setValue()` replaces the whole ring, so if the face and the service both load a
   ring and both write, the later write discards what the earlier added, and its cursor hides that.
   So the two take turns, with the leases `f` and `b`:

   1. **Announce, then look.** A run first writes its own lease with the present time (`f` for the
      face, `b` for the service), and only then reads the other's.
   2. **Give way.** The service, finding `f` younger than 35 minutes, sets `b` to 0 and exits: the
      face is running and archives every 30 minutes itself. The face, finding `b` younger than 30
      seconds (the longest a service run may last, documented), skips this run and tries again at
      its next update.
   3. **Run and release.** Whoever goes on archives `d` and then `w`, each loaded from storage. The
      service then sets `b` to 0 and exits; the face sets `f` to 0 in `onHide()` and `onStop()`, so
      that a sweep right after it leaves is not turned away.

   In `onStorageChanged()` the face reloads the ring it holds for drawing.

   Because each side writes before it reads, the two cannot both find the other's lease clear,
   **provided a `setValue()` by one process is seen by the next `getValue()` of the other**
   (**assumed**: the documentation says only that the other process is told through
   `onStorageChanged()`; M11). A lease left behind by a process that was stopped expires by its age:
   the face waits at most 30 seconds, the service passes over at most one sweep, which is why the
   sweep interval is 2 hours and not 3 (two intervals and the 35 minutes still fit in 6 hours).

   **What can still go wrong, and how much it loses.**
   - *If the leases hold:* nothing is lost to concurrency. The cost is a run put off, by at most a
     minute for the face and one sweep for the service.
   - *If both run anyway* (the assumption above fails, or a lease is misread): both start from the
     same stored ring and read the same stretch of the system's history seconds apart, so the later
     write contains what the earlier added, except a minute that left the system's history between
     the two reads. That can only happen when the run reaches the far end of the history, a backfill
     of about 6 hours. The loss is then **at most about one minute per ring per collision**, shown as
     one bit less in one bucket. In a run that reads a few recent minutes it is nothing.
   - *The case the review named,* the face writing from a copy loaded long before, would lose
     everything the service archived in between. Step 1 of the routine removes it: no write starts
     from a held copy.
   - Not adopted: a generation number checked just before the write. Checking it means loading the
     ring again (4.7 KB and a second read) and still leaves the gap between the check and the write;
     the leases close the same gap for a few bytes.

   **Why a stopped run cannot double-count, and why partial runs add up.** A minute's bit and its
   contribution are in the same value and are written by the same `setValue()`. So on disk a minute
   is either counted with its bit set, or not counted with its bit clear; a run never adds a minute
   whose bit is set.

   | Stopped or raced | State left | Next run |
   |---|---|---|
   | Before the `setValue()` of a ring | The ring as it was, with its old cursor and masks | Reads from the old cursor and adds the same minutes |
   | After `d` is written, before `w` | `d` current, `w` behind, each with its own cursor | `w` catches up from its own cursor; in `d` every minute read again has its bit set |
   | Face and service both want the same ring | The writer protocol lets one go; the other gives way | The one that gave way runs later and finds the minutes already counted. If both ran in spite of it: see *What can still go wrong* |
   | A write was torn | The two cursors of the ring differ, or its length is wrong | The ring is cleared and filled again from the system's 6 hours |
   | Two runs each see different minutes of one bucket (a week bucket holding 00:00 to 00:09, then a run six hours later that can still read only 00:20 to 00:29) | Ten bits set, ten more readable and clear | The ten new minutes are added: the bucket holds twenty. Comparing counts could not tell these apart |
   | A run reads a minute that is already counted | Its bit is set | Skipped |

   **An unresolved risk: that a `setValue()` is all-or-nothing is not documented.** A write stopped
   inside (the watch losing power or resetting) could leave half a value. Nothing in this note shows
   it cannot; M12 tries to provoke it, and M7 does not test it. Until M12 is done the design does not
   rely on it: the cursor at both ends of a ring detects a write that stopped part-way, at the price
   of that ring's history beyond 6 hours. A lease is a single Number and is only compared with the
   clock, so a damaged lease can at worst delay one run.
   It no longer matters whether the system returns the same value for a minute on a second read:
   a counted minute is not read into the bucket again.

   **What it costs.**
   - *Bytes:* the mask is 1 B a day bucket and 4 B a week bucket, and the sum takes 2 B where a mean
     took 1; n is no longer stored. A day record is 11 B and a week record 14 B, where a plain
     min, mean, max, n and six counts would be 10 B: 0.3 KB more for `d`, 1.3 KB more for `w`.
   - *Work:* a bit test and, for a new minute, five small updates. A 5-minute run of `d` reads about
     6 samples and a 30-minute run about 31; a backfill reads 360 and touches 72 buckets of `d` and
     then 12 of `w` (M9). Nothing is read twice in the normal course.
   - *Whole-ring writes:* the cursor and the masks being in the ring means the smallest write is a
     ring, 3.3 or 4.7 KB, where a separate cursor would have been a few bytes. That is the price of
     consistency; the write load above counts a ring per run.
   - *A 375-byte minute buffer* for the length of a run.
   - *The leases:* two writes and one read of a few bytes per run.
   - *A limit that remains:* a minute the system has dropped (older than its depth, or before a
     restart of the watch) and that no run had archived is gone. The bucket keeps the minutes it
     has.

   Two alternatives, both rejected:
   - *Recompute each touched bucket from the system's samples and keep the record with the larger
     n.* No mask, 10 B a record. But two runs that each saw different minutes of a bucket are not
     merged: the later replaces the earlier or is dropped, and up to half of a bucket's observed
     minutes are lost after an interruption close to the system's depth. The mask costs 1.6 KB to
     avoid that.
   - *The cursor and both rings in one value.* Every run then loads and writes 8.1 KB, the face can
     never hold one ring only, and the 32 KB background pays for both rings at once (the last rows
     of the background table).
2. **A background temporal event as a sweeper**, not a sampler: registered with a `Duration` well
   under the system's depth (for 6 hours, every 2 hours), it runs the same routine for `d` and then
   `w`. It writes `Application.Storage` itself and exits with `Background.exit(null)`. Every 5
   minutes is possible but buys little over this, and costs battery.

   **The sweep is best effort, not a guarantee.** It runs only while this face is the selected one;
   the system may delay an event or stop the service at any time to free memory, and stops it after
   30 seconds (all documented); and it gives way to the face's lease. A sweep that does not happen
   is not made up later: once the system's history has rolled over, the minutes of that stretch are
   gone, and the stretch stays in the rings as buckets with empty masks, which is how #5 and the
   plots must treat it. With a sweep every 2 hours a single missed one is still covered by the next;
   a stretch is lost when the sweeps fail for 6 hours on end, when the watch restarts before one, or
   where the system history itself has a hole. So the claim is: the sweep makes gaps off the face
   rare, not impossible.
3. **Sampling**, as the fallback and for the live figure. In `onUpdate`,
   `Activity.getActivityInfo().currentHeartRate` once a minute goes into `h`, which then plays the
   part of the system history: `d` and `w` are filled from `h`'s 60 minutes by the same routine
   and the same masks. It records only while the face is drawn. If #1's probe finds a hole in the
   system history for a recorded activity, or the history unusable in a face, the background service
   becomes a sampler for that time: at best one value per 5 minutes, from
   `Activity.getActivityInfo()` or, with the `Sensor` permission, `Sensor.getInfo()`, set as a
   minute of its own (its bit is set with it, so a second attempt at the same minute is skipped).
   A 5-minute bucket then has one bit set.

What the face then reads from the system instead of storing: the **last hour** entirely (no `h`), and
everything since each ring's cursor, up to the system's depth.

**Permissions this recorder asks the user for** (`projectInfo.xml`: all three are allowed for a
watch face): `SensorHistory` for archiving (`ActivityMonitor.getHeartRateHistory` needs none, and is
the sibling note's alternative), `Background` for the sweeper, and `UserProfile` if the bands are the
user's zones. `Sensor` only if fallback 3 samples in the background that way. They are what #3 has to
describe.

## What must be measured

On the owner's watch (`epix2pro47mm`) unless the simulator is named. A throwaway watch face is enough
for all of it; it draws its results on screen, and can also write them with `System.println` (on the
watch that needs an empty `GARMIN/APPS/LOGS/<prg name>.TXT` created over USB first).

| # | Question | Procedure |
|---|---|---|
| M1 | Bytes per element in memory | Read `System.getSystemStats().usedMemory` before and after allocating `new [1000]b`, then an `Array` of 1,000 Numbers, then of 1,000 nulls, then of 100 two-element Arrays, then a `Dictionary` of 100 Number keys and values; divide the difference by the count and note the remainder as the header. Repeat with 100 to separate header from slope. In the simulator first (also *View > Memory*), then on the watch |
| M2 | Bytes per element in storage; the per-value limit | `Storage.setValue` a `ByteArray` of 4,712 and an `Array` of 4,712 Numbers under separate keys; compare the size of the app's storage file before and after (simulator: its `GARMIN/APPS/DATA` folder, location to be confirmed; watch: the same folder over USB, if the firmware exposes it). Then store `ByteArray`s of 32,000, 32,768 and 33,000 bytes and note which throw |
| M3 | Time per write and read | `System.getTimer()` around 100 `setValue` and 100 `getValue` calls for values of a few bytes (a lease), 75 B, 3,308 B and 4,712 B. On the watch: the simulator's file system says nothing about flash |
| M4 | Transient memory of a write | On the watch, find the smallest free heap at which `setValue` of a 4,712 B `ByteArray` still succeeds: fill the heap with a ballast `ByteArray` until `System.getSystemStats().freeMemory` is a chosen figure, call `setValue` inside `try`, and bisect the figure between 100 B and 10 KB over successive runs (an out-of-memory error ends the app, so the probe stores the figure it is about to try before each attempt and reads on restart which one it did not survive). The transient is that figure. The same for `getValue`. The simulator's peak is not evidence for the watch |
| M5 | What survives | Write a counter and a timestamp; then, checking each time: restart the watch; select another face for 10 minutes and come back; side-load a rebuilt PRG with a higher version over it; uninstall and reinstall. A store update needs two uploads of the same listing: check when the second beta version replaces the first on the watch (a beta has its own app id, so the first upload shows nothing, and beta to release is a different app) |
| M6 | Does `onUpdate` run with the display off? | Count **distinct minutes** with an `onUpdate`, not calls (after a wrist raise it runs every second, so six glances would also give 60 calls): keep the last minute counted, and add one to that hour's byte only when the minute changes, so a byte never passes 60. Beside it, count the same only for updates between `onEnterSleep()` and `onExitSleep()`. Two 24-byte arrays in storage. Wear overnight with always-on display off and sleep mode on, then a day with always-on display on. Near 60 low-power minutes an hour means it runs; a handful means it runs only when looked at |
| M7 | The background service of a face | Register a 5-minute temporal event. In `onTemporalEvent` append to storage: the time, `System.getSystemStats().freeMemory`, whether `Activity.getActivityInfo().currentHeartRate` is non-null, the number of samples and the newest sample's time from `SensorHistory.getHeartRateHistory`, and (in a build with the `Sensor` permission) whether `Toybox has :Sensor` and `Sensor.getInfo().heartRate` is non-null. Leave it for a day that includes the display off, a recorded activity of an hour, a widget left open, and an hour on another face. Read which runs happened, and whether the face got `onStorageChanged`. Best added to #1's probe, which asks for the same line |
| M8 | Peak memory with the rings loaded | Simulator, *View > Memory*, on `epix2pro47mm` and on the smallest device the display policy (#4) admits, with the shown ring loaded and one archiving run of 360 samples over both rings; and the service's free memory on a 32 KB background definition (`instinct3solar45mm`). Belongs to the implementation, listed here so it is not forgotten |
| M9 | Work per call | The archiving routine over 360 samples in one call, in the simulator on `fr255` or `fr255s` (`watchdogCount` 120,000 in their `simulator.json`, against 240,000 on the other API 5+ watches) and on the watch, with the profiler (`docs/Core_Topics/Profiling.html`). If it trips the watchdog, cap the samples per call and continue on the next update |
| M10 | System history: depth, interval, a hole during an activity, what a restart leaves | #1's probe (`design/system-heart-rate.md`, *Measuring on the epix Pro*, steps 1, 5 and 7), named here because the recorder rests on all four |
| M11 | Do the leases keep the face and the service apart? | A probe face that every second writes `f` with the time and reads `b`, and a service on a 5-minute temporal event that writes `b`, reads `f`, loads and stores a 4,712 B value to take some time, and writes `b` = 0; each stores what it read and when. Read back: whether each side ever read the other's lease older than the other's last write (a `setValue()` not yet seen across processes), and whether the face got `onStorageChanged()` for each of the service's writes. In the simulator (*Simulation > Trigger Background*, many times) and for a day on the watch |
| M12 | Can a `setValue()` be torn? | A probe that writes a 4,712 B `ByteArray` in a loop, every byte of one write holding the same counter value. While it writes, force the watch off (hold the power button until it resets), 20 times; after each restart the probe checks that the stored value has its full length and one value in every byte, or is absent, and counts anything else. Also once with the battery run down to empty while it writes. A count of zero does not prove a write is all-or-nothing, it only fails to show otherwise: the cursor at both ends stays whatever M12 finds |

### Measured on the watch, 2026-12-04

The owner's epix Pro (Gen 2) 47 mm, firmware 28.08, Connect IQ 6.0.4 (from the crash log), with the
development build: about 42 hours from 2026-12-02 16:15 to 2026-12-04 10:27, then the storage steps.
Screens and log lines: `design/measurements/2026-12-04.md`; what each field means:
`docs/measurements.md`. "Step" is `docs/measurements.md`'s. The development build is not this note's
recorder, so its figures answer the questions about the watch, not the rings' own costs.

| # | State | Measured | Where | Still to measure, and how |
|---|---|---|---|---|
| M1 | Two points, not the procedure | A 372-byte `ByteArray` read back: about 400 B held; an `Array` of four `Number`s read back: 48 B | Screen 11 after *Store 372 B*, `m +8 +408`; log `HRT probe 0B ... mem=0/48` | The procedure as written (sizes 100 and 1,000, each container): a step the development build does not have |
| M2 | **`ByteArray` storable: yes** | 372 B stored four times and read back unchanged (`ok`). A 5,000 B value was never stored: the face ran out of memory first (M4) | Screen 11, `372 ok`; log `HRT probe 372B code=1` | The stored size on the file system, and the per-value limit. Whether the 32 KB limit can be reached at all from the face's memory is unknown while the 5,000 B failure is not understood (M4) |
| M3 | **Answered for 372 B and a lease** | 372 B: 70 ms for four writes, 57 ms for four reads; four `Number`s: 74 ms and 56 ms. About 18 ms a write and 14 ms a read whatever the size, at these sizes. The development build's own store of its figures: 76 ms, at most 411 ms, about 950 times (the last digit is blurred, 0 or 8) with no failure | Screen 11; screen 8, `took 76ms max 411`, `saves 95? fail 0`; log `w4=70ms r4=57ms`, `w4=74ms r4=56ms` | 3,308 B and 4,712 B (this note's rings; `design/DESIGN.md`'s values are 372 to 696 B) |
| M4 | **Not measured; one failure** | `Storage.setValue()` of a 5,000-byte `ByteArray`: `Out Of Memory Error`, twice, not caught by its `try`; the array itself had been allocated. Free memory at that moment not recorded: about 40 KB on the page at 10:27 and after each restart, 27 to 30 KB in the log's history summaries. 372 B left 8 B in use after four writes | `CIQ_LOG.YML`, 09:41:34Z and 09:42:44Z, `DevStats.mc` line 500; screen 7; log `HRT start`, `HRT S` | The bisection as written, for 372 B and for 696 B (`design/DESIGN.md`'s largest value): a step the development build does not have |
| M5 | **In part** | The face's storage survives the face stopping and starting: 64 starts and 62 stops since the reset (the cable stops the face), and the figures since 2026-12-02 16:15 were all there. 2026-12-09: it survived a watch restart too, once (the counts went on, `HRT start #8 stops=6`, with no `onStop()` recorded) | Screen 7, `start 64 stop 62`; screen 8, `reset 12-02 16:15`; `design/measurements/2026-12-09.md`, step 8 | A watch restart, photographed (step 8); another face (step 5); a sideload over the build; an uninstall; a store update (a second beta version) |
| M6 | **In part**: a day with always-on **assumed** on, and a night in sleep mode; on 2026-12-09 a day with always-on on (the owner) | By day with the wrist down: 60/60 in six hours; 55/55, 49/48, 50/50, 46/45 and 43/43 in five others, for reasons not recorded (the second figure is asleep). The night, worn in sleep mode from about 22:10 (the owner): no minute in the hours 23 and 01 to 05, **5/1 at 00**, 10/1 at 22; what the 5 minutes at 00 were is unknown. 52,830 updates, 43,881 asleep; 43,076 in the low-power display mode, **9 with the display off**, at times not recorded. 2026-12-09: the always-on scene about 41 times a minute by day; an update at least every five minutes the face was on screen; the sleep schedule stops and starts the face at 22:00 and 06:00, and inside it the face went up to 113 minutes without an update | Screens 4 and 5; the owner; `design/measurements/2026-12-09.md` (screens 5, 10, 16; log) | The 5 minutes at 00 (a log line an hour through the night, and the owner); minutes per hour again (screen 4 went with #130). Always-on display off: the optional repeat of step 7 |
| M7 | **Answered but for an activity and another face** | Registered (`reg 2`, already); the last five runs every 2 hours on the dot (01:14 to 09:14, `late +0`), the last numbered 18, and 16 seen by the face. Each of those five read 360 samples from each history call (screen 10 shows only these counts and the lateness). The last run, at 09:14 (screen 9): the current value and both histories `ok val`; 12,936 B used and 48,448 B free in the service; storage readable (`st 1`); a property readable but **not writable** (`pr 1`, error `prop set: Background`); 310 ms in all, to the end (`stage 9`); `Background.getLastTemporalEventTime()` named the run being run (`ev +0`). The face got `onStorageChanged()` and `onBackgroundData()` 16 times each. The runs at 01:14, 03:14 and 05:14 fell in hours in which the face had no `onUpdate()` (M6) | Screens 8, 9, 10 | A recorded activity (step 6) and another face (step 5); a widget left open; `Sensor.getInfo()`, which the build does not try |
| M8 | **The development build's figures** | The face: at most 104,792 B used of 126,920 (least free 22,128 B); 102,360 to 102,608 B while redrawing the plot; a screen-sized `BufferedBitmap` took **448 B** of the face's memory. The service: 12,936 B used, 48,448 B free | Screens 7 and 9; log `HRT plot redraw`, `buffer 448 B` | With the recorder (#15) and its pages loaded |
| M9 | **Not measured** | A floor only: no trip in 42 hours of 360-sample walks in the face, and 720 samples (both calls) in one service run. Wall time: 360 samples 329 to 353 ms; 180 samples 125 to 137 ms; a plot redraw 103 to 155 ms of an update of 151 to 209 ms | Screens 2, 3, 10, 11 (`wd try 0`); log | The *Watchdog step* (step 9), until the face stops with `IQ!`; the recorder's own loop when it exists |
| M10 | **Depth and interval answered** | 360 samples, every interval 60 s, oldest 359 minutes, from both calls, which agree; the depth with no limit 359 minutes; invalid minutes are entries (8 of 360, no interval but 60 s) | Screens 2, 3, 12, 13; log `HRT S`, `HRT A`, `HRT depth` | An activity (step 6) and a restart (step 8) |
| M11 | **In part** | The face got `onStorageChanged()` 16 times, as many as the service's runs it saw; the service read the face's last stored key, 132 s old | Screen 8, `changed 16`; screen 9, `face key +132 old`; screen 10, `n 16` | Whether one process's `setValue()` is seen by the other's next `getValue()` at once: its own probe, not in the development build |
| M12 | **Not measured** | | | Its own probe, not in the development build |

What these change in this note's reasoning: the 6-hour, one-minute history holds on the epix Pro, so
archiving it is the recorder (preference 1) and sampling stays a fallback; through the night in sleep
mode the face had an `onUpdate` in 5 minutes of seven hours, so the background sweep (preference 2)
is what records it; and a
`setValue()` of 5,000 bytes failed in the face where one of 372 bytes passed, so this note's 3.3 and
4.7 KB ring writes cannot be assumed safe until M4 is measured, which counts for `design/DESIGN.md`'s
372-byte pages.

## Recommendation

1. Keep the recordings in `Application.Storage` as three `ByteArray` rings (`h` only if needed, `d`,
   `w`) with 11- and 14-byte records that carry a mask of the minutes counted, a cursor inside each
   ring and a layout version; `d` holds 25 hours. About 8.1 KB stored, about 12% of the smallest
   watch-face heap when all loaded, and about 7% of it for one ring.
2. Record by archiving the system's heart-rate history into the rings, adding only minutes not yet
   in a bucket's mask, each ring at least every 30 minutes while the face runs whichever plot is
   shown, one process at a time under the leases, and from a best-effort background sweep every 2
   hours; sample only if #1's probe rules
   the history out, or for the stretches it shows the history to miss.
3. Run M1, M4, M6, M7, M10 and M11 before the design is fixed: they can each change it (M1 and M4
   the memory figures, M6 and M10 the recorder, M7 whether the sweeper exists and fits, M11 whether
   the leases work or the service must hand its minutes to the face instead of writing). The others
   confirm. *As of 2026-12-04: M6 and M7 are answered but for an activity, another face and
   always-on off; M10's depth and interval are; M1, M4 and M11 are not (see
   [Measured on the watch](#measured-on-the-watch-2026-12-04)).*

## Open decisions for the owner

1. **The bands.** How many, and whether their limits are fixed, a setting, or the user's zones. Six
   are assumed here. If the limits can change, choose between clearing the counts, living with stale
   ones, and the 40-bin histogram (13 KB a week).
2. **A background service at all.** It adds the `Background` permission, beside `SensorHistory` for
   archiving and `UserProfile` if the bands are the user's zones (all shown at install; see #3), a
   second process to test, the writer protocol, and some battery. Without it, any stretch off the
   face longer than the system's depth (6 hours on most watches) is a gap; with it such gaps are
   rare, not excluded. Worth it?
3. **The day and the last 24 hours on one ring** of 25 hours at 5 minutes, with the day cut at 25
   hours when travel west makes a local day longer, and the week at 30. A week at 15 minutes
   (672 buckets, 8.1 KB) would be two buckets a pixel on every current screen: only worth it for a
   zoomed or scrolled week; say if wanted.
4. **Lite to Premium.** The history most likely cannot move between editions. Acceptable, or is it a
   reason to look for a way?
5. **The MIP Instincts** (64 KB face, 32 KB background) are the only watches where memory is half.
   The layout fits, but they are the tight case for the code: #4 decides whether they are targets.
