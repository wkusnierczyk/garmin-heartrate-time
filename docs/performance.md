# Performance

How much of the watch's time and battery Heartrate Time takes, and how that was measured. The figures
come from one watch, the owner's epix Pro (Gen 2) 47 mm (`epix2pro47mm`); no other watch has been
measured.

The figures are from one day of wear, **day 1**, and are a **development build's**: the face's own
drawing and recording code, the same as in the store builds, with the development build's instruments
around it. **What the face costs in battery against another face is not measured yet**: that takes two
more days, one on one of Garmin's own faces (**day 2**) and one on the Premium store build (**day 3**),
under the same settings ([#153](https://github.com/wkusnierczyk/garmin-heartrate-time/issues/153)).

In short, from day 1:

- **An update takes about 47 ms** at the median (between 32 and 47 ms), awake and in always-on alike:
  45 ms on average in always-on, 49 ms awake.
- **The face's updates took 1,407 s in 20.9 hours, 1.9 % of the time** (at that rate, about 27 minutes a day):
  1,209 s in always-on (1.6 % of the time) and 198 s awake (0.3 %).
- **86 % of that is in always-on, where the scene is drawn again at every update** though it changes
  once a minute: about 21 updates a minute on average, up to 57 over two hours. This is the largest cost, and
  the one to work on first (*What it means*).
- **The recorder** took 140 s in all, within the updates above: 45 s in its 217 runs (about 0.1 to
  0.6 s each), the rest in the updates between them, 2 ms or less in 95 % of all updates. The measuring
  itself added runs (*Background and periodic work*).
- **The battery** fell about 0.6 % an hour from 22:07 to 07:44 (mostly the night, in sleep mode) and
  about 1.0 % an hour by day, with the development build. That is an upper bound for the face, not a comparison (*The battery*).

## Contents

1. [What was measured, and how](#what-was-measured-and-how)
2. [An update, awake](#an-update-awake)
3. [An update in always-on](#an-update-in-always-on)
4. [Updates a day, and the face's time a day](#updates-a-day-and-the-faces-time-a-day)
5. [Background and periodic work](#background-and-periodic-work)
6. [The battery](#the-battery)
7. [What it means](#what-it-means)

## What was measured, and how

**Day 1**: 2026-12-08 22:07 to 2026-12-09 19:00, on the owner's epix Pro (Gen 2) 47 mm, software
28.08, worn as usual, with two activities (yoga, the face off the screen from 13:33 to 13:58, and a
second activity, from 17:14 to 17:39). The face was the **development build of `964fa7c`**, running as
**Lite** (the timeline of the last 24 hours round the bezel, Lite's defaults). The procedure is
[Measuring on the watch](measurements.md), *The day* and
[*The cost of an update and the battery*](measurements.md#the-cost-of-an-update-and-the-battery-79).

The watch's settings, held the same for days 2 and 3: always-on display on; brightness at its
maximum, 50 % during sleep; the backlight's timeout 15 s; the wrist gesture on; alerts on; red and
orange shift off; Pulse Ox on manual check; a sleep schedule from 22:00 to 06:00.

**The timing.** The development build times each update of the face with the watch's millisecond
clock (`System.getTimer()`): the whole update (`Face.drawFace`) and its parts, the line (the time, the
heart, the heart rate), the plot (its buffer copied, or drawn again when a bucket closes or the data
changes), low / avg / high, and the recorder with the plot's data (`Plot.update`), which runs in every
update. Each goes into a histogram rather than a list, so a median or a 95th percentile is known only
to its bucket: **`47` means between 32 and 47 ms**, and a figure is never too low, up to about half
too high. The longest and the seconds in all are exact (the seconds rounded down). How to read them:
[*Reading screens 1 and 16*](measurements.md#reading-screens-1-and-16-79). The times are elapsed
times on that clock, not processor time: whatever the watch does in the middle of an update, and any
wait, counts in it. **[inferred]** marks a figure worked out from the measured ones, not measured
itself.

The figures were read off the build's measurements page (screens 1, 5, 14 to 16), photographed at
steps of the day, and from its device log, which has all of them every two hours (`HRT P`). **Day 1's
final figures are the log's `HRT P` line of 19:00**, over the 20.9 hours (75,181 s) since the reset at
22:07.

**What the timing leaves out**: the development build's own work (its instruments, its log lines, its
half-hourly reading of the system's history, about 0.29 s each and 0.42 to 0.46 s at a start of the
face, and the `DEV` label), which no store build has; everything outside `Face.drawFace`: the face's
other callbacks (its start, `onShow`, the sleep callbacks, the settings menu) and its updates while
the settings cover it; the watch's own work to bring a drawn frame to the screen; and the background
service, which runs in a process of its own and is logged separately.

## An update, awake

4,052 updates with the watch awake, over the 20.9 hours; 3,906 of them copied the plot's buffer, 146
drew the plot again (a bucket closed, or the data or a setting changed).

| Part | Updates | Median ms | 95th percentile ms | Longest ms | Seconds in all | Average ms |
|:--|--:|--:|--:|--:|--:|--:|
| **The whole update** | 4,052 | 47 | 191 | 560 | 198 | 49 |
| The line | 4,052 | 23 | 31 | 32 | 78 | 19 |
| The plot, its buffer copied | 3,906 | 2 | 3 | 41 | 10 | 2.6 |
| The plot, drawn again | 146 | 127 | 191 | 207 | 17 | 116 |
| Low / avg / high (with a redraw) | 146 | 31 | 31 | 32 | 4 | 27 |

- **The line is the largest part timed on its own**: 78 of the 198 s, about 19 ms an update. It is
  drawn every second: its time changes once a minute, its heart rate whenever the reading does (the
  heart rate is read at every awake update, [design, 6.6](../design/DESIGN.md#66-the-current-heart-rate)).
- **The plot is cheap between buckets**: copying its buffer takes 2 to 3 ms. Drawing it again takes
  about 0.1 s, and comes once in about 28 awake updates.
- **The rest**, 89 s, is what is left over, not split further and larger than the line: the recorder's
  share of the awake updates (below), the screen's clear, the reads of the clock and the heart rate,
  the line's layout, and the settings, fonts and layout when they change **[inferred]**. The long updates (95th percentile 191 ms, longest
  560 ms) are those that drew the plot again or ran the recorder **[inferred]**.

## An update in always-on

26,859 updates in always-on. The always-on scene is the time and the heart rate in large figures
through a checkerboard that swaps every minute ([design, 14.2](../design/DESIGN.md#142-amoled-always-on));
it has no histogram of its parts (for the build's memory), so the whole update is the figure.

| Part | Updates | Median ms | 95th percentile ms | Longest ms | Seconds in all | Average ms |
|:--|--:|--:|--:|--:|--:|--:|
| **The whole update** | 26,859 | 47 | 47 | 630 | 1,209 | 45 |

The always-on update is as long as an awake one, and much steadier: 95 % of them took 47 ms or less.
The longest (630 ms) is an update that also ran the recorder **[inferred]**: its runs take up to 580 ms.

## Updates a day, and the face's time a day

**Updates.** Over the 20.9 hours: **4,052 awake** (194 an hour on average) and **26,859 in always-on**
(1,286 an hour, about 21 a minute); 3 more with the display off, when the face draws nothing and only
the recorder runs. Awake, the face is updated about once a second, so 4,052 awake updates are about
68 minutes of the screen awake **[inferred]**.

How often the watch updates the face in always-on varies a lot, and the face does not choose it. From
the `HRT P` lines, two hours apart:

| Until | Hours | Awake updates | an hour | Always-on updates | an hour | a minute | Face's time | Share of the time |
|:--|--:|--:|--:|--:|--:|--:|--:|--:|
| 09:00 (from 22:07: the night, sleep mode 22:00 to 06:00, and the morning to 09:00) | 10.9 | 691 | 63 | 9,305 | 855 | 14 | 453 s | 1.2 % |
| 11:00 | 2.0 | 342 | 171 | 3,680 | 1,845 | 31 | 179 s | 2.5 % |
| 13:00 | 2.0 | 800 | 400 | 6,789 | 3,394 | 57 | 322 s | 4.5 % |
| 15:00 (the yoga, the face off about 25 min) | 2.0 | 719 | 360 | 1,918 | 959 | 16 | 130 s | 1.8 % |
| 17:00 (a cable at about 15:07, the face off while connected) | 2.0 | 725 | 361 | 2,184 | 1,088 | 18 | 142 s | 2.0 % |
| 19:00 (the second activity, the face off about 25 min) | 2.0 | 775 | 388 | 2,983 | 1,494 | 25 | 181 s | 2.5 % |
| **All** | **20.9** | **4,052** | **194** | **26,859** | **1,286** | **21** | **1,407 s** | **1.9 %** |

The face's time is the awake and the always-on updates' seconds together. The first line covers the
night and the first three hours of the morning together, so it gives no rate for the night alone. **The
night's rate is not established**, only bounded: by 07:44 there had been 6,602 always-on updates since
the reset (screen 16), so at most about 14 a minute over the night's 7.9 hours, and there had been none
at all by 23:21. At the day's highest two-hour rate, 57 a minute, the time from 06:00 to 07:44 would
hold about 5,900 of them, and so about 700 would have come in the night **[inferred]**
([the day's note](../design/measurements/2026-12-09.md)). By day, the two-hour lines go from 16 to 57 a
minute; why the watch updates always-on so much more often at some times than at others is not
known. A first, shorter look on 2026-12-04 had seen about 1,000 an hour.

**The face's time a day**: 1,407 s in 20.9 hours, **1.9 % of the time**; at that rate, about 27 minutes
a day **[inferred]**: the window leaves out 19:00 to 22:07, and takes in the two activities and the
cable, with the face off. Where it goes:

| | Seconds | Share |
|:--|--:|--:|
| Always-on updates (the scene, and the recorder's share) | 1,209 | 86 % |
| Awake updates | 198 | 14 % |
| of them, the line | 78 | 6 % |
| of them, the plot (copied, drawn again, low / avg / high) | 31 | 2 % |
| The recorder and the plot's data, in every update (within the above) | 140 | 10 % |
| of it, the recorder's runs | 45 | 3 % |

## Background and periodic work

**The face's recorder** ([design, 16.4](../design/DESIGN.md#164-the-recorder)) runs in the face's
update every five minutes and at each start of the face; a run is a rescan of the system's six hours
of history at a start, when the face is shown again (at most every 10 minutes), and an hour after
the last rescan. Over day 1: **217 runs, 45 s in all** (about 207 ms on average), the median between
128 and 191 ms, the longest 580 ms. The log has each run from 08:40 to 19:00 (`HRT F`, 146 of them),
but for 15:06 to 15:30, which is in neither of its copies:

- the rescans of the whole six hours (`r*`, 360 samples; 30): 322 to 580 ms, a median of 357 ms;
- the runs of 1 to 4 samples (19), most of them soon after a start or a rescan: 79 to 280 ms, a median
  of 101 ms;
- the others (97), most of them the runs of every five minutes: a median of 115 ms, in two groups, 92 to
  130 ms (57 runs) and 250 to 352 ms (29), with 11 between; what makes the slower group is not
  established.

The runs until 07:44 were slower: more than half of those 55 took 192 ms or more (screen 16 at 07:44,
12 s in all). 24 of them ran before 23:21, while the owner was reading the first screens.

**The measuring added to these figures.** Each look at the measurements page starts the face again, and
each start rescans the six hours and rebuilds the plot's data: 15 of the log's 30 rescans came directly
after a start. A wearer of a store build, which has no such page, would see fewer runs and less time; how
much less was not measured.

Between its runs the recorder only finds that no run is due, and the plot's data follows: **the
recorder in every update** (30,914 updates) took 2 ms or less in 95 % of them and 140 s in all. The
runs are 45 s of it. Of the other 95 s, at most about 62 s can be in the updates at 2 ms or less; the
rest, about 33 s or more, is in the few updates that work out the plot's data again (after a run,
at a start, a rebuild's steps) **[inferred]**.

**A rebuild of the plot's data**, at each start of the face: 14 in the day's log (to 19:00), each over
5 updates, 400 to 444 ms for its steps in all, the slowest step of each 91 to 105 ms. The face starts again after an activity,
the settings or another app; on day 1 also after each look at the measurements page (32 starts by
17:41), which the store builds do not have.

**The background service** ([design, 16.4](../design/DESIGN.md#164-the-recorder)) runs every two
hours in a process of its own. In day 1's log (10:06 to 18:06, five runs) every run gave way to the
face, which was recording itself; the recorder's part of each took 44 to 46 ms. Since 0.1.2 the
recorder writes nothing in a run that gives way ([#143](https://github.com/wkusnierczyk/garmin-heartrate-time/pull/143)), so it should take less now **[inferred]**. A run that records, when the face has not run
for a while, is not in day 1's log: **its time is not measured yet** ([#153](https://github.com/wkusnierczyk/garmin-heartrate-time/issues/153)).

## The battery

**Day 1, the development build** (an upper bound, not a comparison). The percentage the watch shows,
in whole points:

| When | Battery | Since the last reading |
|:--|--:|:--|
| 2026-12-08 22:07 (the reset) | 87 % | |
| 2026-12-09 07:44 | 81 % | 6 points in 9 h 37 min: **about 0.6 % an hour**, overnight, mostly in sleep mode |
| 13:30 | 75 % | 6 points in 5 h 46 min: **about 1.0 % an hour**, by day |
| 14:00 | 74 % | after the yoga (the watch's activity, not the face) |

The table stops at the last reading before the cable of about 15:07, which charges: the readings after
it (74 % at 17:12, 73 % at 17:41, 71 % at 19:12) are not comparable with those before. From 22:07 to
14:00, 13 points in 15.9 hours, about 0.8 % an hour.

Why only an upper bound: the development build's instruments, its log and its half-hourly readings of
the history run on top of the face, and its background service makes a reading of its own (360
samples, 210 ms on screen 9 at 07:44) every two hours, and the measurements page kept the screen on while the owner read
it (several sessions a day, their length not noted). And one day is not a comparison: a reading is
to a whole point, and the day's own use (notifications, glances, the activity) moves the battery as
much as the face might.

### Against another face (not measured yet)

Two days of battery readings, over windows of the same length, with the same settings, activity and
interactions, each charged to 100 % the night before
([the procedure](measurements.md#the-cost-of-an-update-and-the-battery-79),
[#153](https://github.com/wkusnierczyk/garmin-heartrate-time/issues/153)):

- **Day 2**: one of the watch's own digital faces, always-on display on.
- **Day 3**: the Premium store build, *Last 24 h*, as a wearer has it, with its background service.

The comparison will be the points an hour of day 3 against day 2, with day 1's beside them as the upper
bound, and how much of a difference the face's time above accounts for.

## What it means

From day 1, for the work to come:

- **The always-on scene is drawn again at every update though it changes once a minute**
  ([design, 14.1](../design/DESIGN.md#141-which-scene)): the always-on updates are 1,209 of the face's
  1,407 s, at about 21 a minute on average (up to 57 over two hours). Drawing the scene once a minute would
  take the drawing to about a twentieth; the recorder's share of those updates (at most its 140 s)
  stays, so always-on's 1,209 s would fall to about a sixth or a seventh **[inferred]**. That holds
  if the watch keeps the screen between updates when the face draws nothing. **Whether the
  epix Pro does is not known**: to be tried in the development build before anything is changed
  ([#136](https://github.com/wkusnierczyk/garmin-heartrate-time/issues/136)).
- **The awake line** (78 s, 19 ms an update) is drawn every second, with the heart rate read each
  time; only its time is fixed for a minute. It is the largest awake part timed on its own, but awake
  updates are 14 % of the face's time: a smaller win ([#137](https://github.com/wkusnierczyk/garmin-heartrate-time/issues/137)).
- **The recorder's work between its runs** (95 s in the 20.9 hours, about 33 s or more of it in the few
  updates that work out the plot's data again **[inferred]**) costs about twice its runs; both are higher
  than a wearer's, by the starts the measuring caused. Worth a look once always-on is done.
- **The plot** (copied in 2 to 3 ms, drawn again in about 0.1 s about once in 28 awake updates) and
  **the rebuild** at a start (about 0.4 s) are not worth changing.

Each change will be measured on the watch again, with the development build, before and after.
