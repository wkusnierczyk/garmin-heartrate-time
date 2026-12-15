# What the watch does to its heart-rate history around an activity

Outcome of the spike #107, after #104 (an activity's stretch drawn, then blank, on 2026-12-07) and the
rescan that followed it in #105. It answers three questions: when the system's heart-rate history
(`SensorHistory`) holds an activity's minutes, against the activity's save; whether an entry stored
without a value, such as the minute in progress, gets its value later; and what explains the blank
stretch of 2026-12-07. Written for whoever designs and builds the recorder (`design/DESIGN.md`, §16.4,
which takes its account of the rescan from this note).

| | |
|---|---|
| Device | epix Pro (Gen 2) 47 mm, `epix2pro47mm`, software 28.08 (*About*) |
| Build | The development build `964fa7c` (`dev-0.1.2`, with #129's log lines and #130's timings), sideloaded |
| Period | 2026-12-08 22:07 (*Reset everything*) to 2026-12-09 22:50, local time (CET) throughout |
| Activities | Two, on 2026-12-09: yoga, saved at 13:58, the face off screen from 13:33; a second activity, the face off screen from 17:14 to 17:39 |
| Sources | The device log, `HeartrateTimeDev.TXT` and `.BAK`, copied over the cable at 15:08, 19:18, 19:51 and 22:51; it covers 08:40 to 15:06 and 15:30 to 22:50 (15:06 to 15:30 is in no copy). The owner's photographs of the face and of the measurement screens, and the owner's word |

The procedure was `docs/measurements.md`, *Around an activity (#107)*, which also says how to read the
log lines quoted here (`HRT F` a run of the face's recorder, `HRT B` the service's, `HRT S` a summary
of the history, `HRT H` its shape). The logs and photographs stay out of the repository. The question
goes back to `design/recording.md` (*Backfilling from the system's history*: "a recorded activity may
leave a hole", one report) and its M10.

Every claim is marked:

- **measured**: a log line or a screen of that day, quoted. Where a conclusion follows from several
  lines by arithmetic, the arithmetic is shown, and it is only as good as the lines.
- **documented**: stated by the Connect IQ SDK documentation (SDK 9.3.0, page named under its `doc/`).
- **from the code**: read from the source named.
- **assumed**: not shown by any of these.

## Answer in short

1. **At the return to the face, the history already held every minute of both activities, with a
   value.** The face's first read after each save placed every minute since its last run, 25 each
   time, none behind its cursor (**measured**). Both activities were drawn at once, with no gap (the
   owner). Whether the system holds those minutes during the activity, or writes them at the save, is
   **not shown**: nothing read the history during either activity. A test is planned (A, below).
2. **No minute of either activity was filled later.** No rescan filled a minute of either activity
   while the history still covered it, six hours after each return (**measured**).
3. **Entries without a value do get their value later, after the cable.** In normal wear the minute
   in progress had its value when it appeared: 63 of the 66 runs of the face's recorder that read it
   placed every entry they read (**measured**). Just after the watch came off its charging cable,
   entries were written without a value (at 19:52 the minute in progress among them), and some got
   their value one to two hours later: the rescans of 17:12 and 21:20 filled minutes that earlier runs
   and rescans had read without a value (**measured**). The summaries' count of entries without a
   value did not fall when they did, which is **unexplained**.
4. **The blank stretch of 2026-12-07 has no proven explanation.** #132 (the face's stored pages go back
   to an older version, found on this day) explains a stretch drawn, then blank after a start of the
   face, but predicts a blank to 13:00, where the owner saw it end at about 12:45 and the history held
   values from 12:42. #104's reading (the minutes reached the history after the recorder had passed
   them) explains those bounds but not the drawing first. A combination is possible. **Not shown**:
   Lite kept no log that day. The proof stays with #132.
5. **Five rescans filled minutes behind the cursor, none of them an activity's.** Four were of minutes
   just after the cable that got their value late (17:12, 21:20, and with a page gone back, 17:14 and
   22:45); only 19:16 was a pure repair of a page gone back (#132).

## The two activities

| | Yoga | The second activity |
|---|---|---|
| Off the face | 13:33 to 13:58: no `HRT F` line between | 17:14 to 17:39: no `HRT F` line between |
| The face's last run before | `HRT F 13:33 r* a360 w360 p0 f0 c-1 t5 344ms`: cursor 13:34 | `HRT F 17:14 r* a360 w360 p71 f2@125-124 c-1 t7 386ms`: cursor 17:15 |
| The save | 13:58 (the owner, who photographed the face at once) | Not noted |
| The return's rescan | `HRT F 13:58 r* a360 w360 p25 f0 c-1 t5 401ms` | `HRT F 17:39 r* a360 w360 p25 f0 c-1 t7 364ms` |
| The history at that moment | `HRT S 13:58 360 359m i0 ... new=34s ... hi=112`, `HRT H 360v112` | `HRT S 17:39 360 359m i2 ... new=23s ... hi=127`, `HRT H 360v127` |
| On the face (the owner) | No gap over the activity (14:10). Yoga is light: a 15-minute bucket's mean stays near the resting rate, so the plot cannot show it; the store does (screen 15, +28 minutes with a value over 29 minutes of span, 13:31 to 14:00) | Drawn at once, the newest bar the tallest (17:39); still drawn at 17:50 and at 19:09, after the hourly rescan |
| Filled later | No rescan in the logs to 19:52, when the history no longer covered 13:34, filled a minute of 13:34 to 13:58 (15:06 to 15:30 is in no copy) | No rescan to 22:45 filled a minute of 17:15 to 17:39 |

How the table reads (**measured**, the arithmetic from the lines): a run's cursor after it is the
minute it names plus `c` (`c-1`: the next minute). From the cursor 13:34 to the minute in progress,
13:58, are 25 minutes, and the return's rescan placed 25, with `f0`: none of them behind the cursor.
So every minute of 13:34 to 13:58 had a value in the history at 13:58, when its newest entry was 34
seconds old (`new=34s`). The same for 17:15 to 17:39, at 23 seconds (`new=23s`). The shape `360v112`
is 360 minutes with a value and no stretch of three minutes or more without one (a shorter one is
counted into the run around it: `docs/measurements.md`, *Reading the history's shape*); at 17:39
the highest value rose from 112 to 127, the second activity's peak. (The 112 is older than the yoga:
`HRT S 13:16 ... hi=112`, before it.)

The face was hidden, not stopped, during each activity: the return's rescan comes before the
`HRT stop` and `HRT start` that follow it, and it is the rescan of a face shown again 10 minutes or
more after its last rescan (`design/DESIGN.md`, §16.4). No service run fell inside either activity:
the service ran at :06 every even hour, and gave way to the face each time (`HRT B 14:06 g* ...`,
`HRT B 16:06 g* ...`, `HRT B 18:06 g* ...`).

## 1. When the activity's minutes reach the history

**Measured**: by the face's first read after the save, within the minute of the save for the yoga,
the history held every minute of the activity with a value, through the minute in progress. Nothing
was filled into the activity's minutes afterwards.

**Not shown**: whether they were in the history during the activity. Nothing read the history between
the face's last run before the activity and its return, so "written live" and "written at the save,
before the face came back" give the same lines.

This weakens the reading #104 gave of 2026-12-07, that "the activities' minutes were filled in after
Lite's recorder had passed them (most likely when each activity was saved)". That reading was
inferred from the record lacking minutes the history held at 13:49 that day; it was never seen that
the history lacked them. On this day the face never passed an activity's minutes before the history
had them. It can still happen if something reads the history during an activity and the system writes
the minutes only at the save: the background service on its two-hour grid ("Background services are
allowed to run at any time, including while the user is in an activity", **documented**,
`docs/Core_Topics/Backgrounding.html`; not yet measured on this watch), or a look at the face in the
middle of an activity. Test A, below, is planned for it.

Outside activities the history is written as it goes (**measured**): of the 155 forward runs of the
face's recorder (not rescans) in the logs, 66 ended `c-1`, the minute in progress already in the
history, and 89 ended `c0`, its entry not written yet (the newest entry the minute before).

## 2. Entries without a value, and the minute in progress

The question (#105's review, nit 6): if the history holds an entry for the minute in progress without
a value and gives it one later, the recorder passes the minute (a run's cursor moves past every entry
it reads, with a value or not: **from the code**, `source/utils/Recorder.mc`, `read()`), and the next
rescan fills it, nearly every hour.

**In normal wear it does not arise (measured).** A forward run walks one entry older than its cursor,
where it stops, so a run that placed every entry it read in range has walked one more than it placed
(`w` = `p` + 1). Of the 155 forward runs, 151 did, 63 of the 66 that read the minute in progress
among them: in those 63 the minute in progress had a value. Of the face's 42 rescans in the logs (at
each start, at each return, hourly; two more fell in 15:06 to 15:30, which no copy has), 37 filled
nothing (`f0`). The other four forward runs and the five rescans that filled are all at or just after
a time on the cable or a restart:

| When | What | After |
|---|---|---|
| 16:10 | `HRT F 16:10 r a68 w68 p65`: two of 67 (15:04 to 16:10) not placed | The cable at about 15:07; the summaries count two entries without a value from 15:30 (`i2`, against `i0` at 15:06) |
| 19:28 | `HRT F 19:28 r* a360 w360 p2 f0 c-1`, `HRT S 19:28 ... i12`, `HRT H 350v127 -10`: of 19:17 to 19:28, the newest ten without a value | The cable at about 19:17 |
| 19:52 | `HRT H 326v127 -10 23v83 -1`: the newest entry, the minute in progress, without a value; `i13` | The cable at about 19:50 (the log copied at 19:51) |
| 19:55 | `HRT F 19:55 r a4 w3 p1 f0 c0`: one of 19:53 and 19:54 not placed | The same |
| 20:10 | `HRT F 20:10 r a62 w62 p50`: 11 of 61 (19:10 to 20:10) not placed | A page gone back (#132), read again from 19:10 |
| 22:45 | `HRT H 156v127 -10 193v104 -1`: the newest without a value | The watch restarted (the owner) |
| 22:50 | `HRT F 22:50 r a6 w6 p3`: two of 22:46 to 22:50 not placed | The same; the log ends here |

**Such entries do get their value later (measured).** A rescan fills a minute behind the cursor only
if the store has nothing there and the history now has a value, and earlier runs and rescans place
every minute that has one. So a minute filled by a rescan, with no page gone back between, had no
value when the runs before it read it:

- 15:10 and 15:11 (`HRT F 17:12 r* ... f2@122-121`): not placed at 16:10, not filled at 16:30
  (`HRT F 16:30 r* a360 w360 p5 f0`), filled at 17:12. A value about two hours after the minute.
- 19:20, 19:53 and one minute between (`HRT F 21:20 r* ... f3@120-87`): 19:20 among the ten without a
  value at 19:28, the minutes not placed at 20:10, not filled at 20:17 (`HRT F 20:17 r* a360 w360 p3
  f0`), filled at 21:20. A value one to two hours after the minute.

Neither rescan moved the cursor back: each placed, beyond its fills, only the minutes since the run
before (17:12: `p5`, 3 since 17:10; 21:20: `p8`, 5 since 21:15), so the store had not gone back.

**Unexplained: the count did not fall.** The summary's walk counts the entries without a value among
the 360 (`i`, **from the code**, `dev/source/HistoryWalk.mc`). It read `i2` before and after 17:12,
and `i13` at 21:00 and `i11` at 21:30, a fall the two entries of 15:07 leaving the six hours accounts
for, not three that got a value. The 19:28 lines show the entries the recorder left were without a
value (`i12`, `-10`), not a value it refuses (0 or 255, `source/utils/Page.mc`, `encode()`), so that
does not explain it. Why the history gives the recorder a value the summary's walk does not see as
changed, the logs do not say.

**Whether the minute in progress at 19:52 got its own value**, the counts cannot say: at 19:55 one of
19:53 and 19:54 was not placed, and 19:53 was later filled; of 19:52 the log says nothing more. The
2026-12-07 dump (#104) also showed entries without a value at 13:33 to 13:42, 13:44, 13:45 and the
newest, 13:49, after the watch had been on the cable at about 13:31, when the logs of that day were
copied.

## 3. The 2026-12-07 blank stretch

What was seen (#104): on Lite `de178b0`, which had no rescan yet, a treadmill run at 11:24 and two
cardio sessions at 12:10 and 12:26. The gauge first drew the run's higher heart rate; after the third
activity was saved, 11:24 to about 12:45 was blank (reported at about 14:00). A dump of the history at
13:49 held every minute of all three activities, 11:30 to 12:41 above 95 bpm, and resting values from
12:42 to 13:02. A build with the rescan, sideloaded at 13:59, filled the
stretch in Lite's record, and the gauge showed it again (the owner; "11:24 to 12:41" in a comment on
#104, where the end is the activities', not a reading of the record). No code path deletes stored
minutes (#104).

**#132, a stored page going back: a partial fit.** On 2026-12-09 the face's pages went back to an
older version eleven times between 13:16 and 22:45, and each time the next run or rescan placed the
minutes again from the history (#132). Once more, not in the log, the page of 07:00 to 13:00 went back
to its state of about 07:45 between 19:09 and 19:29, when its minutes were older than the history's
six hours: about 315 minutes were lost for good, and a restart of the watch did not bring them back
(#132).

- **It explains "drawn, then blank".** The face's plot data takes the minutes as the recorder places
  them, and keeps them while nothing raises the erasure count `"t"` (`design/DESIGN.md`, §16.7). A page
  that goes back raises nothing, so the stretch stays drawn until the plot data is built again from
  the store, at the next start of the face: the plot data is not kept between runs of the face, so
  every start rebuilds it (**from the code**, `source/RecorderSource.mc`'s header, the same in
  `de178b0`). In this build 24 of the 25 `HRT start` lines are followed by `HRT rec rebuild #1` before
  the next start (**measured**; the other, at 13:33, went off screen for the yoga first). On 2026-12-09
  the stretch was drawn at 19:09 and blank at 19:29, after a start of the face (the owner's
  photographs).
- **It does not explain the bounds.** The recorder's cursor is the newest of the two newest pages'
  `upto` (**from the code**, `source/utils/Recorder.mc`, `findCursor()`, the same in `de178b0`). A
  newest page that goes back takes the cursor with it, and the next plain run reads its minutes again
  from the history, as on 2026-12-09 at 14:10, 16:10 and 18:10 (`a55 p54`, `a68 p65`, `a59 p57`): no
  lasting blank, if the history has the values. Only the older of the two going back leaves a blank
  that stays without a rescan. 11:24 to 12:45 lies in the page of 07:00 to 13:00 (six-hour pages in
  UTC: 07:00, 13:00, 19:00 and 01:00 local in CET), the older of the two from 13:00. But a page gone
  back to a state of about 11:24 lacks everything after it, so it would be blank to 13:00, and the
  history had values from 12:42 for the rescan to place again. The owner saw the blank end at about
  12:45, read off a 24-hour gauge.

**#104's reading** (the minutes reached the history only after the recorder had passed them) fits the
bounds, 11:24 to the end of the activities, and a blank that stays without a rescan, but not the
run drawn first: the run's minutes were placed once, so the history had them then. Day 1 gave it no
support at a return (section 1), and showed values reaching the history late only after the cable
(section 2).

**A combination** fits both: a page gone back while still the newest, before 13:00, read again from
its old cursor while the history did not have the activities' values. Nothing shows it.

What is not shown: anything of Lite's store that day. Lite keeps no log, the dump of 13:49 was the
development build's (a separate app, with storage of its own), and the stretch was refilled at 13:59.

## 4. Fills that are not of an activity

The face's rescans that filled minutes behind the cursor (`f` above 0), all of them in the logs:

| Rescan | Filled | What it was |
|---|---|---|
| `HRT F 17:12 r* a360 w360 p5 f2@122-121 c-1 t6 386ms` | About 15:10 and 15:11 | **A late value** (section 2): just after the cable of about 15:07 |
| `HRT F 17:14 r* a360 w360 p71 f2@125-124 c-1 t7 386ms` | About 15:09 and 15:10 | **A page gone back** (#132), as after 16:05, from before those minutes had their value: the page lost 17:12's fill, and the late value filled them again. That they are 17:12's two minutes, the counts a minute off, is an inference |
| `HRT F 19:16 r* a360 w360 p58 f55@71-17 c-1 t8 432ms` | 18:05 to 18:59 | **A page gone back** (#132), the page of 13:00 to 19:00 as after 18:05. The only pure repair: those minutes had their values when first read |
| `HRT F 21:20 r* a360 w360 p8 f3@120-87 c0 t9 400ms` | 19:20, 19:53 and one between | **A late value** (section 2): just after the cables of about 19:17 and 19:50 |
| `HRT F 22:45 r* a360 w360 p165 f5@206-172 c-1 t10 410ms` | Five minutes between 19:19 and 19:53 | **A page gone back** (#132) at the restart, as after 20:05, from before those minutes had their value; five against 21:20's three |

## Side findings

- **A restart of the watch kept the history** (**measured**, once): at the face's first start after the
  restart, `HRT S 22:45 360 359m i12` and `HRT H 156v127 -10 193v104 -1`, six hours back with no
  minute missing (`i12` is the ten of the cable at 19:17, one of 19:52 to 19:54 and the newest). The
  SDK says the history goes back "up to the last power cycle" (**documented**,
  `Toybox/SensorHistory.html`, `getHeartRateHistory`). Whether a restart from the menu is a power
  cycle in that sense is **not known**.
- **A rescan costs 322 to 580 ms on the watch** (**measured**, the `r*` lines of the face), against 78
  to 352 ms for a plain run. The logs hold 42 of the face's rescans in about 14 hours, about three an
  hour, most of them at starts of the face.
- **An activity can wake the service** (**documented**, `docs/Core_Topics/Backgrounding.html`:
  `Background.registerForActivityCompletedEvent()`, API 3.1.0, "Wakes your background service when the
  user completes an activity"). Not used by the face; a rescan right after each save would not wait
  for the face's return. Not needed on this day's evidence.

## What must be measured

On the owner's epix Pro (Gen 2) 47 mm, with the development build and its device log set up at the
sideload, the log read back within a few hours (`docs/measurements.md`, *The device log*).

**A. Does the history hold an activity's minutes during the activity?** Planned for one of the days
still to come (the owner, 2026-12-15). Read it with #132's `HRT V` lines (the diagnostic build that
logs each page's cursor as each process finds it), or after #132's fix: the first run after a
service run is where pages went back on 2026-12-09, and a page gone back would read like a fill.

Read screen 10 for the service's grid (on 2026-12-09, :06 every even hour). Start a recorded activity
at least ten minutes before a service run and end it at least ten minutes after (for example 15:50 to
16:20 for a run at 16:06), the face not looked at in between, so that the service does not give way.
Note the minute of the start and of the save. In the log: the `HRT B` line of that run (that it ran
during the activity shows there), and the face's rescan at the return.

- The service's `p` covers the minutes from the face's last run to the service's minute, and the
  return's rescan has `f0`: the history holds the minutes live.
- The service's `p` stops at the activity's start, and the return's rescan fills the activity's
  minutes before the service's run (`f` with `@` in that range): the system writes them at the save,
  and a reader during an activity passes them. This is #104's reading, and the rescans are what
  repairs it.

**B. Entries after the cable.** No new step: on the days still to come, note the cable's times, and
read the rescans' `f` and the summaries' `i` across each. How late the values come, whether every
entry without a value gets one, and why `i` does not fall.

**C. The 2026-12-07 sequence.** Three recorded activities, an hour apart, the third saved shortly
before a six-hour page boundary (13:00 or 19:00 local), on #132's diagnostic build. Whether a page goes
back across a save. This belongs to #132.

## Recommendation

- **Keep every rescan** (at each start, when shown again 10 minutes or more after the last, hourly on
  screen, and in every service run). On this day they filled no activity's minute, but they are what
  placed the late values after the cable (17:12, 21:20), and with the plain runs what placed again
  the pages that went back while the history still covered them (#132); one of those, the page of
  13:00 to 19:00 found as after 18:05 at 19:16, when it was no longer the newest, only a rescan could.
  The hourly rescan is the one that found 21:20's late values. Their cost is 322 to 580 ms each.
- **Leave the explanation of 2026-12-07 to #132.** Neither #132 nor #104's reading fits all of it; if
  #132's fix holds through a day with several activities, and A shows the minutes in the history
  during an activity, nothing is left of it.
- `design/DESIGN.md`, §16.4 (*The rescan*) now says what this note shows: values that come late after
  the cable, an activity's minutes there at the return, and 2026-12-07 open.

## Outcomes (the owner, 2026-12-15)

1. #107 closes on this note; the proof for 2026-12-07 stays with #132.
2. Test A is planned for one of the days still to come, read with #132's `HRT V` lines or after its
   fix.
3. `design/DESIGN.md`, §16.4 is corrected in the same change as this note.

## What could not be established

- Whether the history holds an activity's minutes during it (A).
- The minute of the second activity's save, and either activity's start.
- Why the summaries' count of entries without a value does not fall when they get one.
- Whether the minute in progress at 19:52 got its value.
- Whether the history changes a value it already gave: a rescan fills only empty minutes, so it would
  not see one.
- Anything of Lite's store on 2026-12-07, and the minute its blank stretch was first seen.
