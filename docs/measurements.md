# Measuring on the watch

The design rests on figures nobody has measured yet: whether a watch face may read the heart-rate
history at all, how far back it goes, how often the face runs with the wrist down, what the storage
takes. The **development build** (`make build`, `make sideload`; `EDITION=dev`, the default) measures
them while it is worn as the watch face, and shows them on a **measurements page**. This is the
procedure for one day of wear on the epix Pro (Gen 2) 47 mm, and what to read off and send back.

The development build is an app of its own, *Heartrate Time Dev*, never in the store. Neither the
page nor the switch below is in the Lite or the Premium build (`make check-store`).

What the figures decide is in `design/DESIGN.md`, section 20, and in the notes it names:
`design/system-heart-rate.md` (checks A to F), `design/recording.md` (M1 to M12), `design/devices.md`
(section 8).

## The menu and the page

1. On the watch face, hold the menu button (the middle one on the left), choose **Watch Face**, select
   *Heartrate Time Dev*, and choose the entry that customises it (**Customize** on the epix Pro; the
   name differs between watches and software versions).
2. The menu has two entries:
   - **Edition**: *Lite* or *Premium*. Select flips it. The face shows `DEV Lite` or `DEV Premium`
     under the time while awake, so back out and look.
   - **Measurements**: opens the page.
3. On the page, **up and down** (or a swipe up or down) step through twelve screens, **back** returns
   to the menu, and **select** (the top right button, or a tap) opens **Run a step**:

   | Step | What it does |
   |:--|:--|
   | Summary now | Takes the history summaries of screens 2 and 3 now, rather than at the next half hour. |
   | Store 372 B | Stores a 372-byte `ByteArray` (one page of the face's store) four times, reads it back four times, times both, deletes it. Screen 11. |
   | Store 5000 B | The same with 5,000 bytes. |
   | Store a lease | The same with four numbers. |
   | Full history walk | Asks for the whole history with no limit of 360 samples and walks it in one call. On a watch with a 48-hour history this may end the face with `IQ!`. |
   | Watchdog step | Walks the history 1, 2, 4, 8... times in one call, doubling at each run, until the watch stops the face (`IQ!`). **It is meant to crash**: run it last. |
   | Reset everything | Clears every figure, the service's included, and notes the time. |

Every figure is kept across restarts: the face stores them when it goes to sleep, when it is hidden
and when it stops.

## The screens

The title of a screen is its number of twelve and a name. `@hh:mm` is when a figure was last updated;
`--:--` is never.

| # | Title | What it shows |
|--:|:--|:--|
| 1 | Calls | For each call the face makes — `cur` `Activity.getActivityInfo().currentHeartRate`, `SH` `SensorHistory.getHeartRateHistory`, `AM` `ActivityMonitor.getHeartRateHistory` — how it last ended and when, then how often it gave a value (`v`), worked but gave none (`n`), and failed (`f`). The endings: `ok val`, `ok none` (the call worked; no value was available, as off the wrist), `no sym` (not on this watch), `null`, `threw`, `not run`. Then the collectors' own faults, and the last error text. |
| 2 | History SH | The last summary of `SensorHistory`, at most 360 samples: how the call ended; `n` samples, `nw` without a timestamp, `inv` without a value; the age of the oldest (minutes) and newest (seconds) sample; the median and largest interval in seconds; the smallest interval, the intervals over 150 s (`g`) and under 45 s (`s`); lowest-highest value, and the iterator's own `getMin()`-`getMax()` after `it`; memory used after the iterator was returned, at the peak of the walk and after it, each relative to before the call (`m`); the time it took. |
| 3 | History AM | The same for `ActivityMonitor`, and `S=A`: `yes` the two calls returned the same samples, `NO` they differ, `moved` a sample arrived between the two walks (look again at the next one), `?` one of them did not work. |
| 4 | Minutes/hour | For each clock hour of the last 24, the minutes that had an `onUpdate()`, and after the slash those that had one between `onEnterSleep()` and `onExitSleep()`. Three hours a line; the line starts with its first hour. 60 is every minute. |
| 5 | Display | `onUpdate()` calls in all (`upd`) and asleep (`a`); calls by `System.getDisplayMode()`: `hi`, `lo`, `off`, another value, no such call; calls not asleep by the callbacks while the display was not in high power; counts and last times of `onEnterSleep()`, `onExitSleep()`, `onShow()`, `onHide()`. |
| 6 | Low-power HR | Low-power reads of the current value that gave a value (`v`) and none (`n`). Then each read against the history's sample of the minute before it (`bef`), of its own minute (`own`) and of the minute after (`aft`): pairs, mean difference in beats (`d`), exact matches (`=`). Then the last four reads: `:mm`, the value read, and the history's three values (0: none). |
| 7 | Starts, mem | Starts and stops of the face, the last stop, the last two starts; memory used now and at most (`u`, `mx`), free now and at least (`f`, `mn`), the total. |
| 8 | Saves | How often the figures were stored, how many writes failed, how long the last store took and the longest; `onStorageChanged()` and `onBackgroundData()` calls; when the figures were last reset. |
| 9 | Service | The background service's last run: its number, time and the stage it reached (9: finished); how late it ran against two hours after the run before (`late`, seconds) and the age of the system's last temporal event (`ev`); the three calls there, with the samples counted; memory used and free there; `st 1` it could read storage, `pr 3` it could read and write a property; how old the face's last store was when it ran. |
| 10 | Service runs | How the registration went (`reg 1` registered, `2` it already was, `3` not on this watch, `5` failed) and when; runs the face has seen (`n`), how long after the last run it saw it and the longest; the last five runs: time, lateness, samples by each call. |
| 11 | Probes | The three storage steps: `ok`, or `SET!` / `GET!` (the write or the read failed), `TYPE` (what came back is not what was stored), `DIFF`; milliseconds for four writes (`w`) and four reads (`r`); memory after the writes and holding the value read (`m`). The watchdog step's count being tried and the last that passed, with the samples of one walk. The full walk's samples, oldest age and time. |
| 12 | Summaries | The last eight history summaries, one line each: the call (`S`, `A`, or `F` for the full walk), the time, the samples, the oldest sample's age, the invalid ones. |

A line a little longer than the round screen is cut by its edge; the device log has every summary in
full.

## The device log (optional)

One-line summaries also go to the device log. On a sideloaded app the watch writes them only if the
file exists: with the watch connected, create an empty `HeartrateTimeDev.TXT` in `GARMIN/Apps/LOGS`.
It holds about 5 KB before it rotates into `.BAK`. Connecting the cable stops the face, so photograph
the page first.

## The day

Set **always-on display on** for the day. Wear the watch as usual. Each step ends with photographs of
the screens named; when in doubt, photograph all twelve.

1. **Install and check.** `make sideload`, and select *Heartrate Time Dev* as the watch face. Note the
   watch's software version and Connect IQ version (*Settings › System › About*). Open the menu, flip
   **Edition** to *Premium*, back out: the face says `DEV Premium`. Flip it back. Open the page, run
   **Reset everything**, and note the time.
   Send: a photograph of the face, and of screens 1 and 10.
2. **Baseline.** Wear it for at least **seven hours** without restarting the watch, with the face
   as the watch face.
   Send: screens 1, 2, 3, 4, 5, 7, 8, 9 and 10.
   Expected if the device definitions hold: on screen 1 all three calls `ok val`; on screen 2 `n360`,
   `old` about `360m`, `med 60`; `S=A yes` on screen 3; on screen 10 a run about every two hours.
3. **The storage steps.** On the page: select, **Store 372 B**; again, **Store 5000 B**; again,
   **Store a lease**.
   Send: screen 11.
4. **A changing heart rate, wrist down.** Sit for five minutes. Then, without looking at the watch,
   climb stairs or walk briskly for four minutes, and sit again for five. Do not raise the wrist
   during those fourteen minutes. Two minutes later open the page and run **Summary now**.
   Send: screen 6. (`own` with the smallest `d` means the low-power value is live; `bef` means it is a
   minute old.)
5. **Another face.** Switch to one of the watch's own faces for **30 minutes**, then back.
   Send: screens 2 and 3 (is the half hour there: `g`, the largest interval), 5 (did `hide` and `show`
   count), 7 (was the face stopped and started), 9 and 10 (did the service run meanwhile).
6. **An activity.** Record a **20-minute** activity (a walk), save it, return to the face.
   Send: screens 2, 3, 7 and 10. (Is the activity in the history, or is it a 20-minute gap?)
7. **Overnight.** Sleep with it.
   Send, in the morning: screens 4 (the night's hours), 5 (`off`), 2, 3, 9 and 10.
8. **Restart.** Power the watch off and on. Open the page at once.
   Send: screens 2 and 3 (`n` and `old`: the history is expected to be nearly empty), 4 and 7 (the
   face's own figures are expected to have survived), 8.
9. **Last, and optional: the watchdog.** Run **Watchdog step** again and again, opening the page
   anew each time, until the face stops with `IQ!`. Select the face again.
   Send: screen 11 (`wd try` is the count that failed, `ok` the last that passed).

Optional, any time after step 2: take the watch off for 15 minutes and put it back (screens 1, 2
and 6: `ok none`, `inv`, `n`); and repeat step 7 with always-on display **off**.

## What this cannot measure

- Anything about the always-on scene, the fonts or the layout: those are the face's own, and are
  checked with it (`design/DESIGN.md`, section 20, questions 16 to 19).
- The installation prompt and the store's forms: they need a beta upload, not a sideload.
- Whether a write can be torn by a power cut (M12), the smallest free memory a write needs (M4), the
  stored size of a value on the file system (M2) and what an uninstall or a store update leaves: each
  needs its own procedure.
- Whether a `Duration` works as the period of a history call (check C): the face asks for a number
  of samples, so nothing depends on it yet.
