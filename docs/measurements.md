# Measuring on the watch

The design rests on figures nobody has measured yet: whether a watch face may read the heart-rate
history at all, how far back it goes, how often the face runs with the wrist down, what the storage
takes. The **development build** (`make build`, `make sideload`; `EDITION=dev`, the default) measures
them while it is worn as the watch face, and shows them on a **measurements page**. This is the
procedure for one day of wear on the epix Pro (Gen 2) 47 mm, and what to read off and send back.

The development build is an app of its own, *Heartrate Time Dev*, with no store listing. Neither the
page nor the switch below is in the Lite or the Premium build (`make check-store`).

## Sideloaded, or from the store beta

The same build reaches the watch two ways:

- **Sideloaded**, `make sideload`: no settings in the Connect IQ phone app, only on the watch.
- **From the store beta**, *Heartrate Time Dev (beta)*: `make beta` builds the bundle,
  `export/HeartrateTimeDev-<version>-beta.iq`, under the beta's own application id. Installed from
  the store, its settings are expected to show in the phone app too: the Connect IQ app, the watch,
  *My Watch Faces*, *Heartrate Time Dev*, *Settings* (the menu names vary between versions of the
  app; confirm at the first install).

**The beta was uploaded on 2026-12-03 and is in store review**, which a beta goes through as a
release does; until it is approved, sideload. Everything below about the phone is as expected, to be
confirmed at the first install. The steps: in the Connect IQ developer dashboard, upload the bundle as
a new app marked as a **beta app**, named *Heartrate Time Dev (beta)*, with a cover. Type a version
string not used before for that app: the store requires only that, and reads no version from the
bundle. Our convention is to type exactly `manifest-dev.xml`'s `version`, which `make beta` prints and
writes beside the bundle (`export/HeartrateTimeDev-<version>-beta.txt`, with the commit), so that
before each later upload `manifest-dev.xml`'s version is raised first, through a small PR into
`dev-0.1.0`, and `make beta` is run from that commit. Then, on the phone, in the Connect IQ app signed
in with the developer account, install *Heartrate Time Dev (beta)* on the watch, and select it as the
watch face. [The store beta](beta.md) has the details. **Please report
what the dashboard and the phone app actually show**, so that these steps can be corrected. **Delete
the beta app when it has served.**

**The two are two apps on the watch**: the beta has its own id, so installing it does not replace a
sideloaded development build. Both are expected to be listed as *Heartrate Time Dev* among the faces,
the app's own name (confirm at the first install). Remove the sideloaded one (or leave it unselected)
so that the face worn is the one meant. **Their measurements are separate**: each app has its own
storage, so the figures of the one run before do not carry over, and a day of measurements is run on
one of them throughout. The steps below are the same for both; for the beta, *Install* in step 1 is
the store install rather than `make sideload`.

What the figures decide is in `design/DESIGN.md`, section 20, and in the notes it names:
`design/system-heart-rate.md` (checks A to F), `design/recording.md` (M1 to M12), `design/devices.md`
(section 8).

## The menu and the page

1. On the watch face, hold the menu button (the middle one on the left), choose **Watch Face**, select
   *Heartrate Time Dev*, and choose the entry that customises it (**Customize** on the epix Pro; the
   name differs between watches and software versions).
2. The menu is the face's settings menu (#18), and after its last row, *Clear history*, the
   development build's three: two for the measurements and *Line sample*, below. Scroll to the end:
   - **Edition**: *Lite* or *Premium*. Select flips it. The face shows `DEV Lite` or `DEV Premium`
     in its lower part while awake, so back out and look.
   - **Measurements**: opens the page.
   - **Line sample** (#43): *Current time* (the clock and the heart rate) or *Widest line*: the face
     draws, in place of them, the widest line the watch's 12- or 24-hour setting can draw, a
     two-digit hour (10 to 12 in 12 hours) with the minutes and a three-digit heart rate whose
     digits' glyphs measure widest in the line's font, awake and in always-on; the heart takes the
     sample's colour, and the plot, the date and low / avg / high keep their real data. The face's
     label then reads `SAMPLE Lite` or `SAMPLE Prem`, and the log names the sample (`line sample:
     12h 10:08 PM, 24h 08:08, 208 bpm`).

   The line is the one the owner settled on (2026-12-03, #43): Saira Semi Condensed, the time at
   52 px, `AM`/`PM` under the time and `BPM` under the heart rate, the date above. Should its widest
   case not fit the room of either layout (inside the gauge, or the round screen less 10 px in the
   centre layout), it is drawn anyway and the face's label says so: `DEV Premium · wide`. The device
   log has the widest line's width and what it has to spare (`-`) or by how much it overruns (`+`,
   and `!`), for both layouts, in 24 and 12 hours (`line gauge 416x416: 24h 288 -8 12h 288 -8`).

   **On the wrist** (#43): set *Line sample* to *Widest line* and look, in Lite with the timeline
   (the gauge) and in Premium with the plot in the centre (*Edition*), in 12- and in 24-hour time,
   that the line stays inside the gauge's highest bars and inside the screen's edge.
3. On the page, **up and down** (or a swipe up or down) step through fifteen screens, **back** returns
   to the menu, and **select** (the top right button, or a tap) opens **Run a step**:

   | Step | What it does |
   |:--|:--|
   | Summary now | Takes the history summaries of screens 2 and 3 and the depth of screen 12 now, rather than at the next half hour. |
   | Store 372 B | Stores a 372-byte `ByteArray` (one page of the face's store) four times, reads it back four times, times both, deletes it. Screen 11. |
   | Store 5000 B | The same with 5,000 bytes. |
   | Store a lease | The same with four numbers. |
   | Full history walk | Asks for the whole history with no limit of 360 samples and walks it 180 samples at a time, one part per update of the page, so that no single call is long. Stay on the page until screen 12 says `walk done`. |
   | Watchdog step | Walks 360 samples of the history 1, 2, 4, 8... times in one call, doubling at each run, until the watch stops the face (`IQ!`). **It is meant to crash**: run it last. |
   | Reset everything | Clears every figure, the service's included, notes the time, and takes a summary at once. The count of starts begins again at 1, this run; the service's registration stays. |

Every figure is kept across restarts: the face stores them when it goes to sleep, when it is hidden,
when it stops, and after each round of history summaries (every half hour at least).

## The screens

The title of a screen is its number of fifteen and a name. `@hh:mm` is when a figure was last updated;
`--:--` is never.

| # | Title | What it shows |
|--:|:--|:--|
| 1 | Calls | For each call the face makes — `cur` `Activity.getActivityInfo().currentHeartRate`, `SH` `SensorHistory.getHeartRateHistory`, `AM` `ActivityMonitor.getHeartRateHistory` — how it last ended and when, then how often it gave a value (`v`), worked but gave none (`n`), and failed (`f`). The endings: `ok val`, `ok none` (the call worked; no value was available, as off the wrist), `no sym` (not on this watch), `null`, `threw`, `not run`. Then the collectors' own faults, and the last error text. |
| 2 | History SH | The last summary of `SensorHistory`, at most 360 samples: how the call ended; `n` samples, `nw` without a timestamp, `inv` without a value; the age of the oldest (minutes) and newest (seconds) sample; the median and largest interval in seconds; the smallest interval, the intervals over 150 s (`g`) and under 45 s (`s`); lowest-highest value, and the iterator's own `getMin()`-`getMax()` after `it`; memory used after the iterator was returned, at the peak of the walk and after it, each relative to before the call (`m`); the time it took. |
| 3 | History AM | The same for `ActivityMonitor`, and `S=A`, the two calls compared over the stretch both walks cover (the second is taken an update later, a minute in low power, and may hold a newer sample): `same`; `diff` with what differs, `n` the number of samples, `i` the invalid ones, `v` the values; `none`, no stretch in common; `?`, one of the calls did not work. |
| 4 | Minutes/hour | For each clock hour of the last 24, the minutes that had an `onUpdate()`, and after the slash those that had one between `onEnterSleep()` and `onExitSleep()`. Three hours a line; the line starts with its first hour. 60 is every minute. |
| 5 | Display | `onUpdate()` calls in all (`upd`) and asleep (`a`); calls by `System.getDisplayMode()`: `hi`, `lo`, `off`, another value, no such call; calls not asleep by the callbacks while the display was not in high power; counts and last times of `onEnterSleep()`, `onExitSleep()`, `onShow()`, `onHide()`. |
| 6 | Low-power HR | Low-power reads of the current value that gave a value (`v`) and none (`n`), and when they were last paired. Then each read against four samples of the history: the one nearest to it in time (` 0`), the one before that (`-1`), the one before that again (`-2`) and the one after (`+1`): pairs, mean difference in beats (`d`), exact matches (`=`). `wk`: wakes within 10 s of a low-power read, the mean difference between that read and the first value read awake, and the last such pair. Then the last two reads: the value read, and the history's four values from `-2` to `+1` (0: none). See *Reading screen 6* below. |
| 7 | Starts, mem | Starts and stops of the face, the last stop, the last two starts; memory used now and at most (`u`, `mx`), free now and at least (`f`, `mn`), the total. |
| 8 | Saves | How often the figures were stored, how many writes failed, how long the last store took and the longest; the stores in which a write failed (`bad`), the writes then left for the next store (`skip`: a store gives up after two failing writes, and tries what it left again next time) and when one last failed; `onStorageChanged()` and `onBackgroundData()` calls; when the figures were last reset. |
| 9 | Service, last | The background service's last run: its number, time and the stage it reached (`9`: finished; `5`: everything but the last step, the property; lower: it ended at a call, 2 the current value, 3 `SensorHistory`, 4 `ActivityMonitor`); how late it ran against two hours after the run before (`late`, seconds), and `ev`, the seconds since what `Background.getLastTemporalEventTime()` returned, which reads about 0 if that call names the event being run and about 7,200 if it names the one before: which of the two is not documented, and this figure says; the three calls there, with the samples counted; memory used and free there; `st 1` it could read storage; `pr`: `0` it could not read a property, `1` it could read one, `3` it could also write one; how old the face's last store was when it ran. |
| 10 | Service runs | How the registration went (`reg 0` not tried yet in this run, `1` registered, `2` it already was, `3` not on this watch, `5` failed) and when; runs the face has seen (`n`), how long after the last run it saw it and the longest; the last five runs: time, lateness, samples by each call. |
| 11 | Probes | The three storage steps: `ok`, or `SET!` / `GET!` (the write or the read failed), `TYPE` (what came back is not what was stored), `DIFF`, `-` (not run); milliseconds for four writes (`w`) and four reads (`r`); memory after the writes and holding the value read (`m`). The watchdog step's count being tried and the last that passed, with the samples of one walk, and when. |
| 12 | Depth, walk | The history's depth without a walk: an iterator over everything, asked only for its oldest and newest sample (`dep`, how the call ended; their ages; the memory the iterator took). This is the figure for a history deeper than 360 samples. Then the full walk: `not run`, `running`, `done` or `threw`, with the samples, the oldest sample's age, the median and largest interval, the invalid samples, the calls it took and the time. **`walk DID NOT END`** means the walk was started and the face ended before it finished. |
| 13 | Summaries | The last eight history summaries, one line each: the call (`S`, `A`, or `F` for the full walk), the time, the samples, the oldest sample's age, the invalid ones. |
| 14 | Recorder | The face's recorder (#15): its runs, when the last was and how many gave way to the service (`g`); how the last ended (`ran`, `off`: *Record history* off, `gave`, `nohist`: the history call not to be had, `STOP`: a write not made), its milliseconds, and how many minutes the cursor was behind the run's minute (`lag`, 0 or 1 when it keeps up); the samples asked for and walked (`rd`), the minutes it set (`pl`); the most a run walked (`mx`) and the erasure count (`t`); the face's writes (`wr`), the last one's milliseconds and the slowest; the free memory before the last write and the least seen (`fr`, `mn`); writes skipped for want of memory or that failed (`sk`), erasures (`er`, pages deleted or trimmed) and sweeps (`sw`); rebuilds of the plot data (`rb`), the last one's updates (`u`), its milliseconds and its slowest update's. |
| 15 | Store | What the store holds, read when the page is opened: pages, their bytes, and slots holding anything else (`bad`); the minutes with a heart rate, and the oldest and newest of them, in minutes ago (`min`); the keep floor (`k`, set by *Clear history*), the copy floor (`c`, set when *Record history* comes back on) and *off since* (`o`), each as minutes ago or `-`; the flags `q` (a clearing from the phone acknowledged), `w` (*Record history* as last set on the watch, 1 off and 2 on), `d` (the history held more than one entry a minute) and the layout version `v`. Then the service's last recorder run (`bg`): its time, how it ended and its milliseconds; samples asked for and walked, minutes set; pages written, erasures, writes skipped; the least free memory before a write and the slowest write. |

A line a little longer than the round screen is cut by its edge; the device log has every summary in
full.

## Reading screen 6

The history holds about one sample a minute, each with its own time; a low-power read is kept with
its second. Sample ` 0` is the history sample nearest in time to the read, so at most half a minute
from it. While the heart rate is rising or falling:

- a **live** read is closest to sample ` 0`: ` 0` has the smallest `d`;
- a read **one minute old** is closest to `-1`, and one two minutes old to `-2`;
- `+1` is the control: if it has the smallest `d`, the history lags the read, and the wake pairs
  (`wk`) decide instead. A small `wk` difference says the low-power value and the value read
  seconds later, awake, agree.

With a steady heart rate the four lines read alike and say nothing: this is what step 4 of the day
is for. A wake pair needs a wrist raise within ten seconds of the face's once-a-minute read, so
there are few of them.

## What a walk costs

Measured in the simulator, which applies each product's limit on the instructions of one call (the
watchdog): a walk takes 170 to 190 instructions a sample, so the 360 samples of one scheduled
summary take about 65,000, which is 27 % of the epix Pro's 240,000 and 55 % of the Forerunner 255's
120,000. In the simulator the loop trips between 630 and 720 samples on `fr255` and between 1,260
and 1,350 on `epix2pro47mm`. So for the **Watchdog step**, which walks 360 samples 1, 2, 4... times
in one call, expect on the epix Pro `ok 2` and a trip at `try 4`, if the watch counts as the
simulator does; `ok 1` or `ok 4` there would say it does not.

## The device log (optional)

One-line summaries also go to the device log. On a sideloaded app the watch writes them only if the
file exists: with the watch connected, create an empty `HeartrateTimeDev.TXT` in `GARMIN/Apps/LOGS`.
An app installed from the store is in `GARMIN/Apps` under a name the store gives it, not
`HeartrateTimeDev.PRG`, and its log file takes that name; not tried with the beta yet.
It holds about 5 KB before it rotates into `.BAK`. Connecting the cable stops the face, so photograph
the page first.

## The day

Set **always-on display on** for the day. Wear the watch as usual. Each step ends with photographs of
the screens named; when in doubt, photograph all fifteen.

1. **Install and check.** `make sideload` (or install the store beta, above), and select *Heartrate Time Dev* as the watch face. Note the
   watch's software version and Connect IQ version (*Settings › System › About*). Open the menu, flip
   **Edition** to *Premium*, back out: the face says `DEV Premium`. Flip it back. Open the page, run
   **Reset everything**, note the time, and stay on the page for five seconds: the reset takes a
   summary at once.
   Send: a photograph of the face, and of screens 1, 2, 10 (`reg 1` or `reg 2`) and 12.
2. **Baseline.** Wear it for at least **seven hours** without restarting the watch, with the face
   as the watch face.
   Send: screens 1, 2, 3, 4, 5, 7, 8, 9, 10 and 12.
   Expected if the device definitions hold: on screen 1 all three calls `ok val`; on screen 2 `n360`,
   `old` about `360m`, `med 60`; `S=A same` on screen 3; on screen 10 a run about every two hours; on
   screen 12 `old` about `360m` (more would mean the history is deeper than the definition says:
   then run **Full history walk** and send screen 12 again).
3. **The storage steps.** On the page: select, **Store 372 B**; again, **Store 5000 B**; again,
   **Store a lease**.
   Send: screen 11.
4. **A changing heart rate, wrist down.** Sit for five minutes. Then, without looking at the watch,
   climb stairs or walk briskly for four minutes, and sit again for five. Do not raise the wrist
   during those fourteen minutes. Three minutes later open the page and run **Summary now**.
   Send: screen 6, read as *Reading screen 6* says: the smallest `d` on the line ` 0` means the
   low-power value is live, on `-1` that it is a minute old.
5. **Another face.** Switch to one of the watch's own faces for **30 minutes**, then back.
   Send: screens 2 and 3 (is the half hour there: `g`, the largest interval), 5 (did `hide` and `show`
   count), 7 (was the face stopped and started), 9 and 10 (did the service run meanwhile).
6. **An activity.** Record a **20-minute** activity (a walk), save it, return to the face.
   Send: screens 2, 3, 7 and 10. (Is the activity in the history, or is it a 20-minute gap?)
7. **Overnight.** Sleep with it.
   Send, in the morning: screens 4 (the night's hours), 5 (`off`), 2, 3, 9 and 10.
8. **Restart.** Power the watch off and on. Open the page at once.
   Send: screens 2, 3 and 12 (`n` and `old`: the history is expected to be nearly empty), 4 and 7
   (the face's own figures are expected to have survived), 8.
9. **Last, and optional: the watchdog.** Run **Watchdog step** again and again, opening the page
   anew each time, until the face stops with `IQ!`. Select the face again.
   Send: screen 11 (`wd try` is the count that failed, `ok` the last that passed; *What a walk
   costs* says what to expect).

Optional, any time after step 2: take the watch off for 15 minutes and put it back (screens 1, 2
and 6: `ok none`, `inv`, `n`); and repeat step 7 with always-on display **off**.

## The recorder (#15)

The development build records as the store builds do, and keeps a week whatever its *Edition* says
(`design/DESIGN.md` §19): the plot is drawn from that recording. Screens 14 and 15 show what it did;
the log has a line per run (`HRT rec run #12 ran 95 ms: asked 7 walked 7 placed 5, lag 0 min, t 3;
writes 26 ...`), per rebuild (`HRT rec rebuild #2: 5 steps, 410 ms ...`) and per service run (`HRT
service rec ...`). What changes on the face: the plot fills beyond six hours as the day goes on, and
after each start of the face it is empty for a few updates while its data is worked out again (five
in Lite, up to 34 with Premium's week).

1. **Install.** Sideload, select the face, open the page at once.
   Send: screens 14 and 15. Expected: `run 1` (or 2) `ran`, `rd 360/360`, `pl` about 350; `pg 2`,
   `min` about 350, `v1`, `k -` `c -` `o -`.
2. **An hour awake and asleep, as usual.**
   Send: screen 14. Expected: about 12 runs, `lag 0` or `1`, `g0`; the write times (`wr`, the last and
   the slowest; about 18 ms were measured for one page); `fr` and `mn` well above 8192 (below it a
   write is skipped, `sk` above 0: say so at once).
3. **Overnight**, in sleep mode as usual.
   Send, in the morning before anything else: a photograph of the face (is the night drawn, or is it a
   gap?), screen 15 (`bg`: the service's last run, expected `ran`, `rd` about 122) and screen 14
   (`rb` up by one or two: the service erased while the face was not drawn, and the face rebuilt; the
   rebuild's updates and milliseconds).
4. **A day later.** Send: a photograph of the face (the whole 24 hours drawn) and screen 15 (`min`
   about 1,440 by now, and growing towards a week).
5. **Another face for 30 minutes**, then back. Send: screen 14 (the run after coming back, its `rd`)
   and a photograph (the half hour is not a gap: the run copied it).
6. ***Record history* off** (the menu), wait 10 minutes, then on again. Send: screens 14 (`off`
   while off) and 15 (`o` while off; after on, `c` and `o -`). The 10 minutes are a gap in the plot.
7. ***Clear history*** (the menu, *yes*). The plot reads `recording starts now`. Send: screen 15
   (`pg 1`, `min` 0 or a few, `k 0m`), and a photograph an hour later.

## What this cannot measure

- Anything about the always-on scene, the fonts or the layout: those are the face's own, and are
  checked with it (`design/DESIGN.md`, section 20, questions 16 to 19).
- The installation prompt and the store's forms: they need the store beta, not a sideload; they are
  the owner's to look at on the first beta install (`design/user-data.md`, procedure 1).
- Whether a write can be torn by a power cut (M12), the smallest free memory a write needs (M4), the
  stored size of a value on the file system (M2) and what an uninstall or a store update leaves: each
  needs its own procedure.
- Whether a `Duration` works as the period of a history call (check C): the face asks for a number
  of samples, so nothing depends on it yet.
- The depth of `ActivityMonitor`'s history beyond 360 samples: its iterator has no oldest-sample
  call, and the full walk is `SensorHistory`'s, the call the design uses.
- The complication's heart-rate value against the same two comparisons of screen 6.
