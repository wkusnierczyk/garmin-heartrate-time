# Measuring on the watch

The design rests on figures nobody has measured yet: whether a watch face may read the heart-rate
history at all, how far back it goes, how often the face runs with the wrist down, what the storage
takes. The **development build** (`make build`, `make sideload`; `EDITION=dev`, the default) measures
them while it is worn as the watch face, and shows them on a **measurements page**. This is the
procedure for one day of wear on the epix Pro (Gen 2) 47 mm, and what to read off and send back.

The development build is an app of its own, *Heartrate Time Dev*, with no store listing. Neither the
page nor the switch below is in the Lite or the Premium build (`make check-store`).

## Onto the watch

The build reaches the watch by `make sideload`, which also creates the device log (*The device log*,
below). A sideloaded face has no settings in the Connect IQ phone app, only on the watch.

`make sideload` makes a **release build** (`-r`, #95): a debug build keeps debug information in the
face's memory, about 2.5 KB of the development build's, which the settings and the licence page
need. The `.prg.debug.xml` is written beside the `.prg` as before, so the address of a crash in
`CIQ_LOG.YML` (its `pc`) still maps to a file and a line, as it did for the licence page's crash
(#95), but only with the map of the build that crashed: `make build`, `make run` and `make check`
still make debug builds and write their own map over it, whose addresses differ. So `make sideload`
keeps a copy of what it sent, `.dev/sideloads/<app>-<commit>-<watch>.prg` and its
`.prg.debug.xml` (ignored by Git), and says where; map a crash with that one.

What the figures decide is in `design/DESIGN.md`, section 20, and in the notes it names:
`design/system-heart-rate.md` (checks A to F), `design/recording.md` (M1 to M12), `design/devices.md`
(section 8). The results so far are under `design/measurements/`, one file a day of measurements
(the first, `design/measurements/2026-12-04.md`: steps 1 to 3 and a night; steps 4, 5, 6, 8 and 9
still to run).

## The menu and the page

1. On the watch face, hold the menu button (the middle one on the left), choose **Watch Face**, select
   *Heartrate Time Dev*, and choose the entry that customises it (**Customize** on the epix Pro; the
   name differs between watches and software versions).
2. The menu is the face's settings menu (#18), and after its last row, *Clear history*, the
   development build's two, for the measurements. Scroll to the end:
   - **Edition**: *Lite* or *Premium*. Select flips it. The face shows `DEV Lite` or `DEV Premium`
     in its lower part while awake, so back out and look.
   - **Measurements**: opens the page.

   The line is the one the owner settled on (2026-12-03, #43): Saira Semi Condensed, the time at
   52 px, `AM`/`PM` under the time and `BPM` under the heart rate (gone since 2026-12-06, #91), the
   date above. Its widest case
   fits both layouts on the watch with 8 px to spare (2026-12-04, the device log's `line gauge
   416x416: 24h 288 -8 12h 288 -8`), so the face's check of it, the label `· wide` and those log
   lines are gone (#78); the unit tests and `make check-fonts` still check the fit. The *Line sample* row
   that drew that widest line on the face, the *Full history walk* and *Store 5000 B* are gone
   (owner, 2026-12-04, #15): their questions are answered, and the build needed their memory for the
   recorder. *Store 372 B* and *Store a lease* went next (#78), with the other figures whose
   questions are answered (*Memory*, below).
3. On the page, **up and down** (or a swipe up or down) step through sixteen screens, numbered 1 to 16 (*The screens*);
   it opens on screen 2, as before #79 (up from there is screen 1). **Back** returns to the menu, and **select** (the top right button, or a tap) opens **Run a step**:

   | Step | What it does |
   |:--|:--|
   | Summary now | Takes the history summaries of screens 2 and 3, the depth of screen 12 and the history's shape of screen 13 now, rather than at the next half hour. |
   | Watchdog step | Walks 360 samples of the history 1, 2, 4, 8... times in one call, doubling at each run, until the watch stops the face (`IQ!`). **It is meant to crash**: run it last. |
   | Reset everything | Clears every figure, the service's included, notes the time, and takes a summary at once. The count of starts begins again at 1, this run; the service's registration stays. |

Every figure is kept across restarts: the face stores them when it goes to sleep, when it is hidden,
when it stops, and after each round of history summaries (every half hour at least). The update times
of screens 1 and 16 (#79), which change at every update, are stored with the round, when the face is
hidden and when it stops, but not when it goes to sleep: a restart without a stop loses at most the
half hour before it.

**One screen at a time** (#78): only the screen shown is laid out, and what it reads from storage for
itself (the service's runs on screens 9 and 10, the history's shape and the runs that filled on 13,
the recorder's figures on 14, the store on 15) it reads when it is shown and lets go when it is left.
So screen 15 reads the store anew each time it is shown, a page an update, and the figures of screens
1, 14 and 16 are those of the moment the screen was shown (turn away and back to read them again).
The face itself lets go of its update times while the settings are open (#79: stored, and read back at
its next update that is not the recorder's rescan), so that the menu and the licence page have that
memory; screens 1 and 16 read them from storage meanwhile, about 1.3 KB while one is shown (by
arithmetic: the times, their figures and the screen's lines), within what screen 9 takes. That is why
the page opens on screen 2.

## The screens

The title of a screen is its number of sixteen and a name. `@hh:mm` is when a figure was last updated;
`--:--` is never. Screen 1, check A's calls until #95 (answered on 2026-12-04; its faults and error
lines moved to screen 11), is the awake update times since #79. Screen 13, the summaries' short lines,
went with #95 too (the log keeps them whole, `HRT S ...`, `HRT A ...`); since #107 its number is the
history's shape. Screen 16 is new with #79. Every screen keeps its number, so the steps below name
them as before; the page counts out of sixteen since #79 (`5/16 Display`).

| # | Title | What it shows |
|--:|:--|:--|
| 1 | Awake ms | Since the last reset (#79), the updates with the watch awake: `n` how many, and of them `c` those that copied the plot's buffer and `r` those that drew the plot again. Then for the whole update (`up`) and each of its parts, the median, the 95th percentile and the longest in milliseconds, and last the seconds they took in all (no unit, for the room): `ln` the line (the time, the heart, the heart rate, AM/PM, the date), `cp` the plot's buffer copied, `rd` the plot drawn again (less low / avg / high), `st` low / avg / high. *Reading screens 1 and 16*, below. Until #95, check A. |
| 2 | History SH | The last summary of `SensorHistory`, at most 360 samples: how the call ended; `n` samples, `nw` without a timestamp, `inv` without a value; the age of the oldest (minutes) and newest (seconds) sample; the median and largest interval in seconds; the smallest interval, the intervals over 150 s (`g`) and under 45 s (`s`); lowest-highest value; the time it took. |
| 3 | History AM | The same for `ActivityMonitor`. |
| 4 | Minutes/hour | For each clock hour of the last 24, the minutes that had an `onUpdate()`, and after the slash those that had one between `onEnterSleep()` and `onExitSleep()`. Three hours a line; the line starts with its first hour. 60 is every minute. |
| 5 | Display | `onUpdate()` calls in all (`upd`) and asleep (`a`); calls by `System.getDisplayMode()`: `hi`, `lo`, `off`, another value, no such call; calls not asleep by the callbacks while the display was not in high power; counts and last times of `onEnterSleep()`, `onExitSleep()`, `onShow()`, `onHide()`. |
| 6 | Low-power HR | Low-power reads of the current value that gave a value (`v`) and none (`n`), and when they were last paired. Then each read against four samples of the history: the one nearest to it in time (` 0`), the one before that (`-1`), the one before that again (`-2`) and the one after (`+1`): pairs, mean difference in beats (`d`), exact matches (`=`). `wk`: wakes within 10 s of a low-power read, the mean difference between that read and the first value read awake, and the last such pair. Then the last two reads: the value read, and the history's four values from `-2` to `+1` (0: none). See *Reading screen 6* below. |
| 7 | Starts, mem | Starts and stops of the face, the last stop, the last two starts; the face's memory at its last minute, used and at most (`u`, `mx`), free and at least (`f`, `mn`), the total; and `pg f`, the memory free now, with the menu and this page open. |
| 8 | Saves | How often the figures were stored, how many writes failed, how long the last store took and the longest; the stores in which a write failed (`bad`), the writes then left for the next store (`skip`: a store gives up after two failing writes, and tries what it left again next time; a store not made because less than 8,192 bytes were free counts one too) and when one last failed; `onStorageChanged()` and `onBackgroundData()` calls; when the figures were last reset. |
| 9 | Service, last | The background service's last run: its number, time and the stage it reached (`9`: finished; `5`: everything but the last step, the property; lower: it ended at a call, 2 the current value, 3 `SensorHistory`, 4 `ActivityMonitor`); how late it ran against two hours after the run before (`late`, seconds), and `ev`, the seconds since what `Background.getLastTemporalEventTime()` returned, which reads about 0 if that call names the event being run and about 7,200 if it names the one before: which of the two is not documented, and this figure says; the three calls there, with the samples counted; memory used and free there; `st 1` it could read storage; `pr`: `0` it could not read a property, `1` it could read one, `3` it could also write one; how old the face's last store was when it ran. |
| 10 | Service runs | How the registration went (`reg 0` not tried yet in this run, `1` registered, `2` it already was, `3` not on this watch, `5` failed) and when; runs the face has seen (`n`), how long after the last run it saw it and the longest; the last five runs: time, lateness, samples by each call. |
| 11 | Watchdog | The watchdog step's count being tried and the last that passed, with the samples of one walk, and when. Then the collectors' own faults (`faults`) and when the last was, and the last error text, or `no error` (on screen 1 until #95). |
| 12 | Depth, waits | The history's depth without a walk: an iterator over everything, asked only for its oldest and newest sample (`dep`, how the call ended; their ages; the memory the iterator took). This is the figure for a history deeper than 360 samples. Then the updates the face waited through under the settings (#78), by what decided: `wait h` it was hidden (`onHide()`), `v` a settings view was named on top with no `onHide()`; `wait stale`, such a view named for over two minutes and taken as stale (the face drew). Those updates count on screens 4 and 5 too, but walk no history. |
| 13 | Shape, fills | What the heart-rate history held at the face's last start, its last return after ten minutes or more away (an activity) or the last *Summary now*, #107: when (`12:50`), the newest entry's age in seconds with `+` for a value and `-` for none (`n30s-`: the minute in progress has no value yet), then the newest three lines of its runs of minutes, oldest first (*Reading the history's shape*, below). Then the face's last three recorder runs that **filled** minutes behind its cursor, newest first: `F` the time, `f` the minutes filled, and the oldest and newest of them in minutes ago (`---m` when the face took the minutes into its plot before they were noted). Last, the service's last recorder run: `B` the time, `f` the minutes it filled, `c` its cursor afterwards (minutes from the run's minute: `-1` is the next minute, so it kept up) and `t`, the erasure count; `c-` and `t-` when it gave way to the face (most daytime runs) or a write stopped it first. Until #95, the summaries' short lines. |
| 14 | Recorder | The face's recorder (#15): its runs, when the last was and how many gave way to the service (`g`); how the last ended (`ran`, `off`: *Record history* off, `gave`, `nohist`: the history call not to be had, `STOP`: a write not made), its milliseconds, and how many minutes the cursor was behind the run's minute (`lag`, 0 or 1 when it keeps up); the samples asked for and walked (`rd`), the minutes it set (`pl`); the most a run walked (`mx`), the erasure count (`t`) and the minutes the last run filled behind its cursor (`f`, #107); the face's writes (`wr`), the last one's milliseconds and the slowest; the free memory before the last write and the least seen (`fr`, `mn`); writes skipped for want of memory or that failed (`sk`), erasures (`er`, pages deleted or trimmed) and sweeps (`sw`); rebuilds of the plot data (`rb`), the last one's updates (`u`), its milliseconds and its slowest update's. |
| 15 | Store | What the store holds, read when the screen is shown: pages, their bytes, and slots holding anything else (`bad`); the minutes with a heart rate, and the oldest and newest of them, in minutes ago (`min`); the keep floor (`k`, set by *Clear history*), the copy floor (`c`, set when *Record history* comes back on) and *off since* (`o`), each as minutes ago or `-`; the flags `q` (a clearing from the phone acknowledged), `w` (*Record history* as last set on the watch, 1 off and 2 on), `d` (the history held more than one entry a minute) and the layout version `v`. Then the service's last recorder run (`bg`): its time, how it ended and its milliseconds; samples asked for and walked, minutes set; pages written, erasures, writes skipped; the least free memory before a write and the slowest write. |
| 16 | Always-on ms | Since the last reset (#79): `n` the updates not awake (always-on, or the display off), and how long ago the reset was (`in 810m`); `up` the whole update and `sc` the always-on scene (the update less the recorder: the time and the heart rate in grey, and their checkerboard; with the display off there is none, so those updates are in `n` and `up` but not in `sc`, and screen 5 counts them, `off`), as on screen 1; `rc` the recorder with the plot data, in every update, awake or not (most only find that no run is due); `runs` how many runs the face's recorder made, and `rn` their median, 95th percentile, longest and seconds in all. |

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

## Reading screens 1 and 16 (#79)

Each update of the face is timed with the watch's millisecond clock (`System.getTimer()`), all of it
and its parts, and counted in a histogram rather than kept: 0, 1, 2 and 3 ms each have a bucket, then
two buckets an octave (4-5, 6-7, 8-11, 12-15, 16-23, 24-31, 32-47, 48-63, 64-95, 96-127, 128-191) and
the last 192 ms and over. A median or a 95th percentile is shown as the top of its bucket (`47` for
32-47 ms), or as the longest when that is lower or the bucket is the last: never too low, up to about
half too high (11 for a bucket of 8 to 11 ms). The longest and the seconds in all are exact.

- **What is timed** is the face's update (`Face.drawFace`), and nothing of the development build's own
  work in it (its `DEV` label, its collectors, its log lines), which no store build has. The parts are
  the face's own calls: the line (`drawOps`), low / avg / high (`drawStats`, inside a redraw of the
  plot, and taken off `rd`), the plot (its own timing, `Plot.lastMs`: a copy of the buffer, or a
  redraw when a bucket closes, the data or a setting changed) and the recorder with the plot data
  (`Plot.update`). What is left of `up` is the screen's clear, the settings, fonts and layout when
  they change, and the reads of the clock and the heart rate.
- **Awake or not** is the scene the face drew (`Scene`). On a MIP watch with the wrist down the face
  draws its awake scene, the plot straight to the screen once a minute: those updates count on
  screen 1, their plot as `rd`. With the display off (`off` on screen 5) the face draws nothing: those
  updates count on screen 16 in `n`, `up` and `rc`, not in `sc`.
- **The times are not complete in two cases**: the face's first update after the settings close,
  when it is the recorder's rescan (its times are dropped, so that nothing is read in that update);
  and a restart without a stop, which loses the half hour before it.
- **Updates a day**: `n` over the time since the reset, on screen 16 (`in 810m`); screen 5 counts the
  same updates by display mode, screen 4 the minutes with one.
- **The time the face takes a day**: the seconds of `up` on screens 1 and 16 together, over the same
  time; each part's seconds say where it goes.
- **The recorder's runs**: `runs` and `rn` on screen 16; each run is also in the log, `HRT F ... 78ms`, and the
  last one on screen 14. **The service's runs**: each in the log (`HRT B ... 310ms`, and its whole run
  in `HRT service ...`), the last one on screens 9 and 15. **A rebuild of the plot data**: each in the
  log (`HRT rec rebuild #2: 5 steps, 410 ms ...`), the last one on screen 14 (`rb`).
- Every two hours the log has the figures of both screens in one line, `HRT P [...]` (*The device
  log*).

## What a walk costs

Measured in the simulator, which applies each product's limit on the instructions of one call (the
watchdog): a walk takes 170 to 190 instructions a sample, so the 360 samples of one scheduled
summary take about 65,000, which is 27 % of the epix Pro's 240,000 and 55 % of the Forerunner 255's
120,000. In the simulator the loop tripped between 630 and 720 samples on `fr255` and between 1,260
and 1,350 on `epix2pro47mm` (#33). The walk is cheaper since #78, which took out its memory readings
and the head it kept for the comparison of the two calls: in the simulator, on `epix2pro47mm`, the
**Watchdog step** now passes 4 walks of 360 (1,440 samples, so under 167 instructions a sample) and
trips at 8 (2026-12-04). So on the epix Pro expect `ok 4` and a trip at `try 8`, if the watch counts as
the simulator does; `ok 2` or `ok 8` there would say it does not.

## The device log

One-line summaries also go to the device log, `GARMIN/Apps/LOGS/HeartrateTimeDev.TXT`, and it is part
of the day: the page shows the latest figures, the log every summary in full. The watch writes to it
only if the file exists, and nothing on the watch creates it, so **`make sideload` does**: after
installing the development build it creates an empty `HeartrateTimeDev.TXT` in `GARMIN/Apps/LOGS`
when there is none, and says so (`Created the device log ...`). One that is there already, of any
size and in any case of its name, is left exactly as it is (`... on the watch already (N bytes); left
as it is`), so a sideload never empties the log of a day under way. Should it fail, the build is
installed all the same and `make sideload` says so: create the empty file by hand with an MTP client.
The store editions keep no log, and `make sideload EDITION=lite` or `premium` creates none.

It holds about 5 KB before it rotates into `.BAK`, which keeps the 5 KB before: about 10 KB in all,
so pull and read both. Connecting the cable stops the face, so photograph the page first.

**What the log holds** (#107). The sizes are those of the lines in the device log of 2026-12-07
and of the simulator's (the line formats of this build). An hour awake, always-on included, with the
plot's period at *Last 24 h* (or *Day* or *Week*), writes about 1.3 KB:

- the face's recorder, a line every five minutes (`HRT F`, about 39 bytes; a rescan's, once an hour,
  about 50): about 0.5 KB;
- the half-hourly summaries, `HRT S` and `HRT A` (about 120 bytes each), `HRT depth` (40) and, when
  low-power reads were paired, `HRT E` (about 90): up to about 0.7 KB, the most of it;
- every two hours the service's two lines (`HRT B`, `HRT service #...`, about 120 bytes together) and
  the face's `HRT saw service` (30);
- every two hours the update times (#79), `HRT P [...]`, about 290 bytes, at the first update after
  each two-hour boundary that is not busy with a summary or the recorder's rescan: the figures of screens 1 and
  16 in this order, five for each of nine histograms (the count, the median, the 95th percentile, the
  longest, the seconds in all) for an awake update, the line, the copy, the redraw, low / avg / high,
  an update not awake, its scene, the recorder and the recorder's runs; then the reset's time and the
  line's, in seconds since 1970.

Starts, stops and returns add a line or two each (`HRT start`, `HRT stop`, about 60 bytes), the
history's shape (`HRT H`) up to about 130 bytes, a rebuild about 100 (`HRT rec rebuild`). Sleep mode
adds only the service's lines and the update times'. So a day of 16 hours awake writes about 380 lines,
about 24 KB, and the log keeps about the last 7 hours awake, some 150 lines. With the period at *Hour* the recorder
runs every minute, five times the `HRT F` lines, and the log keeps only about the last 4 hours: **keep
*Last 24 h* for the day**, and **read the log back within a few hours of what is to be measured**,
not only at the end of the day.

## The day

Set **always-on display on** for the day. Wear the watch as usual. Each step ends with photographs of
the screens named; when in doubt, photograph all sixteen.

1. **Install and check.** `make sideload`, and select *Heartrate Time Dev* as the watch face.
   `make sideload` ends by naming the device log it created or found; if it did neither, create the
   log by hand before the day starts. Note the watch's software version and Connect IQ version
   (*Settings › System › About*). Open the menu, flip **Edition** to *Premium*, back out: the face says
   `DEV Premium`. Flip it back. Open the page, run **Reset everything**, note the time, and stay on the
   page for five seconds: the reset takes a summary at once.
   Send: a photograph of the face, and of screens 2, 10 (`reg 1` or `reg 2`), 11 (`faults`) and 12.
2. **Baseline.** Wear it for at least **seven hours** without restarting the watch, with the face
   as the watch face.
   Send: screens 2, 3, 4, 5, 7, 8, 9, 10, 11 and 12.
   Expected if the device definitions hold: on screen 2 `n360`,
   `old` about `360m`, `med 60`; on screen 3 the same as on screen 2; on screen 10 a run about every two hours; on
   screen 12 `old` about `360m` (more would mean the history is deeper than the definition says).
3. **The storage steps.** Done on 2026-12-04 (`design/measurements/2026-12-04.md`); the steps are
   gone from the build (#78).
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

Optional, any time after step 2: take the watch off for 15 minutes and put it back (screens 2
and 6: `inv`, `n`); and repeat step 7 with always-on display **off**.

## The recorder (#15)

The development build records as the store builds do, and keeps a week whatever its *Edition* says
(`design/DESIGN.md` §19): the plot is drawn from that recording. Screens 14 and 15 show what it did;
the log has a short line per run of the face's recorder (`HRT F ...`) and of the service's (`HRT B
...`; *Around an activity*, below, says how to read them; the long `HRT rec run` and `HRT service
rec` lines went with #107, for the log's room: their other figures are on screens 14 and 15) and a
line per rebuild (`HRT rec rebuild #2: 5 steps, 410 ms ...`). What changes on the face: the plot
fills beyond six hours as the day goes on, and after each start of the face it is empty for a few
updates while its data is worked out again (five in Lite, up to 34 with Premium's week).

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
   (`pg 1`, `min` 0 or a few, `k 0m`, or `k -1m` within the minute of the clearing: the floor is the minute after it), and a photograph an hour later.

## Around an activity (#107)

What the watch does to its heart-rate history around a recorded activity (#107, after #104): on
2026-12-07 the gauge first drew a treadmill run, and after a third activity was saved the stretch was
blank. Not known: when the system fills an activity's minutes into its history, against its save;
and whether the entry of the minute in progress, stored without a value, gets one later. These steps
go with step 6 of *The day*: one recorded activity of 20 minutes or more serves both.

**The order of the day** (with #76's steps of *The day*, and #79's, which its build adds): steps 1 to
4 of *The day* first; then this block, steps 1 to 8 below, with step 6 of *The day* as its activity;
then step 5 of *The day* (another face for 30 minutes), not before: a return to the face after ten
minutes away rescans, and one within the 65 minutes of step 6 below would hide the hourly rescan.
Steps 8 (the restart) and 9 (the watchdog, which ends the face) of *The day* come last, after this
block and its log read back. Keep the plot's period at *Last 24 h* all day (*The device log*). #79's
notes and photographs go with these steps and change none of them (*The cost of an update and the
battery*, below): day 1's battery window runs from step 1 of *The day* to just before the cable of
step 8 below; the battery comparison itself is two more days, a face of Garmin's and Premium.

**Set up at the sideload**: the empty `GARMIN/Apps/LOGS/HeartrateTimeDev.TXT` (`make sideload` makes
it; check that it says so). Nothing else: the screens keep their figures across restarts.

Screen 13's shape is taken at a start of the face, at a return after ten minutes or more away, and by
**Summary now** (the page's select, *Run a step*). Where a step says *a fresh shape*: run *Summary
now*, wait about five seconds on the page, then photograph screen 13 (its first line's time is the
shape's).

1. **Before.** Within ten minutes before the activity: photograph the face (the plot); open the page,
   a fresh shape; photograph screens 13, 14 and 15. Note the time.
2. **The activity.** Record it, 20 minutes or more (a walk, or the treadmill as on 2026-12-07), save
   it, and **note the minute of the save**.
3. **Back on the face, at once**: photograph the face. Is the activity drawn?
4. **Two minutes later**: open the page; photograph screens 13, 14 and 15 (and step 6's screens 2, 3,
   7 and 10). Screen 13 should show the shape taken at the return (its time), and an `F` line if the
   return's rescan filled minutes.
5. **Ten minutes after the return**: photograph the face.
6. **65 minutes after the return** (after the face's hourly rescan): photograph the face; open the
   page, a fresh shape; photograph screens 13 and 14.
7. **Optional, and telling**: a second and a third activity, the same way, as on 2026-12-07, an hour
   or more apart: the bars went after the third save.
8. **Read the log back the same day, within a few hours of the last activity** (*The device log*: it
   keeps about the last eight hours): connect the cable (it stops the face), copy
   `GARMIN/Apps/LOGS/HeartrateTimeDev.TXT` and `HeartrateTimeDev.BAK` (and
   `GARMIN/Apps/LOGS/CIQ_LOG.YML` if there is one), disconnect. Send them with the photographs; each
   photograph's time matters.

**What the log will show.** One line per run of the recorder, the face's (`F`) or the background
service's (`B`):

    HRT F 12:50 r a6 w6 p5 f0 c-1 t3 78ms
    HRT F 13:47 r* a360 w360 p40 f38@37-0 c-1 t4 412ms
    HRT B 14:00 r* a360 w360 p3 f2@44-43 c-1 t4 wr2 310ms
    HRT B 16:00 g a0 w0 p0 f0 c- t- wr0 12ms

the local time; how it ended (`r` ran, `o` *Record history* off, `n` the history call not to be had,
`s` a write not made, `g` it gave way to the other process, which held the store: a service's run
while the face was shown, since the face renews its turn at every run; a face's run that only gave
way is not logged) and `*` for a rescan, which reads the whole six hours again (at every start, at a
return after ten minutes or more, hourly, and in every service run); the samples asked for (`a`) and
walked (`w`); the minutes placed (`p`); of them, the minutes **filled** behind the cursor (`f`), with
the oldest and newest of them in minutes ago when known (`@37-0`); the cursor after the run, in
minutes from now (`c-1`: the next minute, so it kept up); and `t`, the erasure count, which a fill or
an erasure raises; `c-` and `t-` when the run did not get that far (it gave way, or a write stopped
it first). The face's line ends with the run's milliseconds (#79), and with ` k3` when writes were
skipped for want of memory (3 so far; such a line comes at most once a minute, the last run's figures
with the new count). The service's ends with the pages written and its milliseconds. At every start
of the face, at a return after ten minutes or more, and at *Summary now*, the summary
(`HRT S 13:47 360 359m ...`) is followed by the history's shape:

    HRT H 2v61 ~140 120v99 -12 40v163 -3 31v137 128v90 -1

### Reading the history's shape

The shape is the history (`SensorHistory`, the last 360 entries) as runs of minutes, oldest first:
`40v163` is 40 minutes with a value, the highest 163 (an activity stands out by it); `-12` twelve
entries without a value; `~140` 140 minutes with no entry at all (the watch off the wrist or on its
charger); `-3~2` both. A stretch without a value shorter than three minutes is counted into the run
around it, except at either end: a last `-1` is the minute in progress, stored without a value yet. A
`+2` in front says two older lines of runs did not fit (the log keeps six lines of 20 characters,
screen 13 the newest three). The summary's line before it has the counts: entries, minutes, the
newest entry's age.

What the analysis compares: the shape before the activity, at the return and an hour later (did the
activity's minutes appear, and when, against the save); the `F` and `B` lines' `f` (a rescan that
fills about twelve minutes every hour, spread across it, says the minute in progress gets its value
later); and `t` with the rebuild lines (`HRT rec rebuild`) against the photographs of the face (did
the drawn activity go when the plot was rebuilt).

## The cost of an update and the battery (#79)

What a day of wear says about the face's cost: the time per update as a distribution, awake and in
always-on, by part (screens 1 and 16, *Reading screens 1 and 16*); the updates a day; the recorder's,
the service's and the rebuild's run times (the log, and screens 14 to 16); and the battery against
one of the watch's own faces, with the same settings and activity (`playbook/reference/performance.md`).
The insights go to `docs/performance.md` and a note on the face's site once the days are done (#79).

**Set up at the sideload**: nothing besides the device log of *The device log*. **Only the owner can**:
wear the watch, note the battery and the times, photograph the screens, and wear a face of Garmin's
and the Premium build for the two days of the battery comparison.

**The battery comparison is day 3 against day 2**: the Premium store build against a face of
Garmin's, with the same settings, the same activity and the same interactions. **Day 1**, the day of
the development build, is for the timings; its battery is noted too, but it is only an upper bound:
its collectors, its log and its service's extra work run on it, and the measurements page keeps the
screen on while the owner reads it (as long as the day's page sessions last, which the owner notes).

**The same settings on all three days**, noted at the start of the first (a photograph of each
settings screen will do): always-on display on; the brightness, awake and in always-on; the
backlight's timeout and the gesture that wakes the screen; the power mode, the sleep schedule and Do
Not Disturb; Pulse Ox, the heart-rate sensor's settings, notifications, the phone connected over
Bluetooth, Wi-Fi; no music. The plot's period stays at *Last 24 h*.

**The same interactions on days 2 and 3**: battery notes only (raise the wrist, read the percentage,
lower it), at the same times; no page, no menu, no settings, no other app or widget, no sideload and
no cable during the window. **The same activity**: one recorded activity of the same profile, GPS
setting and length (20 minutes or more), at about the same time of day. Everyday use the owner cannot
hold the same (notifications that arrive, glances at the time) is noted roughly: a busy day against a
quiet one says more than the face does.

**The battery's figure** is the percentage the watch shows, in its battery widget or its controls
menu **[assumed: where the epix Pro shows it, and to what resolution; note what the watch shows, as
it shows it]**. With always-on display on, a watch of this size uses some 10 to 20 % a day
**[assumed]**, so a difference of one or two points between two faces over a day cannot be told from
noise: compare whole windows of the same length, the longer the better (a whole day each, if it can
be had). Charging ends a window, and so does the cable of a log read-back, which charges.

**Day 1, the development build (the timings; its battery an upper bound)**:

| When | Note | Photograph |
|:--|:--|:--|
| The night before | Charge to 100 %. | |
| Step 1 of *The day*, at **Reset everything** | The time and the battery; the settings above. The battery's window starts here. | Screens 1 and 16 (all zero) |
| End of step 2 (the seven-hour baseline) | The time and the battery. | Screens 1, 4, 5 and 16 |
| Step 4 (the changing heart rate), and the activity block's steps 1 and 4 | The time and the battery; the activity's start and its save. | Screens 1 and 16, with the step's own |
| **Just before the cable** of the activity block's step 8 (the log read-back) | The time and the battery. **The window ends here**: the cable charges. Roughly how long the page and the menu were open in the window. | Screens 1, 5 and 16 |
| After the read-back, at the day's later steps | | Screens 1 and 16 with each step's own |

**Day 2, a face of Garmin's**: one of the watch's own digital faces with always-on display on, charged
to 100 % the night before. Over a window as long as day 3's (the same clock times if it can be), with
the same settings, interactions and activity. Note the face's name, and the time and the battery at
the window's start, at its end, and every few hours. A photograph of the battery will do. The face's
own background service (every two hours) does not run while another face is shown **[assumed:
Connect IQ runs a watch face's temporal events only while it is the active face]**; the watch's own
work (the history, the sensors) runs as on the other days.

**Day 3, Premium, the store build**: `make sideload EDITION=premium`, charged to 100 % the night
before, *Last 24 h*, the same settings, interactions and activity as day 2, over the same window.
Its service runs the recorder every two hours, as it does for every wearer: that is part of the face's
cost. No screens: the store builds have none. Note the same as on day 2.

**What the results will compare**: the battery's points per hour of day 3 against day 2, the published
figure; day 1's beside them, as the upper bound with its screen-on time; and how the face's own figures
(from day 1) account for a difference: the seconds a day of screens 1 and 16 (the face's time on the
processor), the always-on updates a day (each a few milliseconds, about a thousand an hour), the
recorder's and the service's runs.

## Memory (#78)

On 2026-12-04 the build at `b3ddf0a` ran on the watch with about 6 KB free with the plot drawn, and
opening *Measurements* ended the face (`Out Of Memory`); *Customize* did once in two, and a change of
*Period* in the menu ended it and was lost. The recorder's writes, which need 8,192 bytes free, were
out of reach at steady state. What changed, and what the simulator measures (`epix2pro47mm`, the
development build as Lite, *Last 24 h*, the plot as a gauge; the simulator reads about 1.5 KB more
free than the watch):

- **Less held all day.** What is answered is no longer collected (the storage steps; the comparison
  of the two history calls, a walk's memory and iterator figures; the line's fit on the face), the
  page's screens are data loaded for the screen shown, and the summaries keep only what screen 13
  shows (screen 13 itself is gone since #95). The build's code and data: 93,461 bytes before, 85,087 after (Lite and Premium: 56,557 and 57,180).
- **Free with the plot drawn, at steady state**: 4,912 bytes before, 15,896 after; free before the
  recorder's write at the run after: 15,344 (the floor is 8,192).
- **The settings menu**: about 5.3 KB (7.2 KB before its locked rows shared one star; the star has
  gone since, #82, and the menu has not been measured again). **The page**,
  over the menu: 0.9 to 2.2 KB by screen, the most on screen 9 with eight service runs.
- **The face waits under the settings** (`design/DESIGN.md` §15.2): no recorder run, no rebuild of
  the plot data and no collector runs while the menu or this page is open; a change made there takes
  effect once the menu is closed. A rebuild needs about 3 to 4 KB besides (least free between updates,
  as Premium: *Hour* 12,240, *Day* 9,072, *Week* 8,304, *Last 24 h* 8,936 in a build with the
  measuring code, which itself takes about 3.5 KB), and starts only with 8,192 bytes free.
- **#107** (screen 13, the history's shape, the short run lines) adds 2,099 bytes of code and data
  to the release build (`--build-stats`, `epix2pro47mm`: 87,048 to 89,147, after #128); the
  background service's grows 619 bytes (14,040 to 14,659, of 64 KB). Lite and
  Premium do not change. Not yet measured in the simulator: what this leaves free at steady state
  and under the licence page.
- **#79** (screens 1 and 16, the update times) adds 2,283 bytes of code and data to the release build
  (`--build-stats`, `epix2pro47mm`: 89,147 to 91,430); the background service's grows 62 bytes (the
  storage keys). The update times themselves are 162 numbers, about 0.85 KB more held while the face
  runs, but not under the settings: the face stores them (three values of 54 numbers, each under a
  page's 372 bytes, each only with 8,192 bytes free) and lets them go before the menu is made, and
  reads them back at its next update that is not the recorder's rescan. So the menu, the About and
  licence pages and this page have about 2.3 KB less than before #79, and the face at steady state
  about 3.1 KB less (by arithmetic; not yet measured in the simulator or on the watch). Lite and
  Premium do not change.
- `pg f` on screen 7 is the free memory with the menu and the page open: the figure to photograph.
  Screen 9, with eight service runs, takes about 1.3 KB more than screen 7 (the simulator): on the
  watch the free memory there is expected below the collectors' 8,192-byte floor for a save, so
  leaving the page from screen 9 may skip a save (`skip` on screen 8 grows); it is made at the next.

## What this cannot measure

- Anything about the always-on scene, the fonts or the layout: those are the face's own, and are
  checked with it (`design/DESIGN.md`, section 20, questions 16 to 19).
- The update times of a store build: the development build's are of the same code, but its own work
  around each update and its extra service runs are not in them, and its battery is an upper bound
  (*The cost of an update and the battery*: day 3 is the store build's).
- Time spent outside the face's code: the system's own work between updates, the display's and the
  sensors'. Only the battery sees those.
- The installation prompt and the store's forms: they need a store install, not a sideload; they are
  the owner's to look at on the first store install (`design/user-data.md`, procedure 1).
- Whether a write can be torn by a power cut (M12), the smallest free memory a write needs (M4), the
  stored size of a value on the file system (M2) and what an uninstall or a store update leaves: each
  needs its own procedure.
- Whether a `Duration` works as the period of a history call (check C): the face asks for a number
  of samples, so nothing depends on it yet.
- The depth of `ActivityMonitor`'s history beyond 360 samples: its iterator has no oldest-sample
  call; `SensorHistory`'s depth is screen 12's.
- The complication's heart-rate value against the same two comparisons of screen 6.
