# What the watch does to its heart-rate history around an activity

Outcome of the spike #107, after #104 (an activity's stretch drawn, then blank, on 2026-12-07) and the
rescan that followed it in #105. It answers three questions: when the system's heart-rate history
(`SensorHistory`) holds an activity's minutes, against the activity's save; whether the entry of the
minute in progress, stored without a value, gets its value later; and what explains the blank stretch
of 2026-12-07. Written for whoever designs and builds the recorder (`design/DESIGN.md`, §16.4).

| | |
|---|---|
| Device | epix Pro (Gen 2) 47 mm, `epix2pro47mm`, software 28.08 (*About*) |
| Build | The development build `964fa7c` (`dev-0.1.2`, with #129's log lines and #130's timings), sideloaded |
| Period | 2026-12-08 22:07 (*Reset everything*) to 2026-12-09 22:50, local time (CET) throughout |
| Activities | Two, on 2026-12-09: yoga, about 13:38 to 13:58, saved at 13:58; a second activity after 17:14, back on the face at 17:39 |
| Sources | The device log, `HeartrateTimeDev.TXT` and `.BAK`, copied over the cable at 15:08, 19:18, 19:51 and 22:51; it covers 08:40 to 15:06 and 15:30 to 22:50 (15:06 to 15:30 is in no copy). The owner's photographs of the face and of the measurement screens, and the owner's word |

The procedure was `docs/measurements.md`, *Around an activity (#107)*, which also says how to read the
log lines quoted here (`HRT F` a run of the face's recorder, `HRT B` the service's, `HRT S` a summary
of the history, `HRT H` its shape). The logs and photographs stay out of the repository.

Every claim is marked:

- **measured**: a log line or a screen of that day, quoted. Where a conclusion follows from several
  lines by arithmetic, the arithmetic is shown, and it is only as good as the lines.
- **documented**: stated by the Connect IQ SDK documentation (SDK 9.3.0, page named under its `doc/`).
- **assumed**: not shown by either.

## Answer in short

1. **At the return to the face, the history already held every minute of both activities, with a
   value.** The face's first read after each save placed every minute since its last run, 25 each
   time, none behind its cursor, and the history's shape had no stretch of three minutes or more
   without a value (**measured**). Both activities were drawn at once, with no gap (the owner).
   Whether the system holds those minutes during the activity, or writes them at the save, is **not
   shown**: nothing of the face's ran during either activity.
2. **No minute of either activity was filled later.** No rescan in the logs after either return
   filled a minute of the activity (**measured**, to 22:50: six hours after the first, five after the
   second). The hourly rescan found nothing of an activity to do on this day.
3. **The minute in progress normally has its value when it appears.** Of 66 runs of the face's
   recorder that read the minute in progress, 63 placed every entry they read, that minute's
   included; in 89 more the minute had no entry yet (**measured**). Entries without a value were seen
   only right after the watch came off its charging cable or restarted, and one of them, from about
   19:52, still had none three hours later (**measured**, by the summaries' counts). Whether that one
   was the minute in progress at 19:52 the counts cannot say. A rescan does not fill a minute every
   hour: 39 of the face's 44 rescans in the logs filled nothing.
4. **The blank stretch of 2026-12-07 is not explained by this day's activities.** A defect found on
   this day, #132 (the face's stored pages go back to an older version), has the same signature:
   a stretch drawn, then blank after a start of the face, and lost for good once the history no longer
   covers it. It is a **candidate explanation, not shown**: Lite kept no log on 2026-12-07.
5. **Five rescans did fill minutes behind the cursor, none of them an activity's.** Three repaired a
   page that had gone back (#132); two (17:12 and 21:20) are **unexplained**, both of minutes just
   after the watch came off its charging cable.

## The two activities

| | Yoga | The second activity |
|---|---|---|
| Off the face | 13:33 to 13:58: no `HRT F` line between | 17:14 to 17:39: no `HRT F` line between |
| The face's last run before | `HRT F 13:33 r* a360 w360 p0 f0 c-1 t5 344ms`: cursor 13:34 | `HRT F 17:14 r* a360 w360 p71 f2@125-124 c-1 t7 386ms`: cursor 17:15 |
| The save | 13:58 (the owner, who photographed the face at once) | Not noted |
| The return's rescan | `HRT F 13:58 r* a360 w360 p25 f0 c-1 t5 401ms` | `HRT F 17:39 r* a360 w360 p25 f0 c-1 t7 364ms` |
| The history at that moment | `HRT S 13:58 360 359m i0 ... new=34s ... hi=112`, `HRT H 360v112` | `HRT S 17:39 360 359m i2 ... new=23s ... hi=127`, `HRT H 360v127` |
| On the face (the owner) | No gap over the activity (14:10). Yoga is light: a 15-minute bucket's mean stays near the resting rate, so the plot cannot show it; the store does (screen 15, +28 minutes with a value over 29 minutes of span, 13:31 to 14:00) | Drawn at once, the newest bar the tallest (17:39); still drawn at 17:50 and at 19:09, after the hourly rescan |
| Filled later | Nothing: `f0` on every rescan in the logs to 19:52, about six hours after the return (15:06 to 15:30 is in no copy) | Nothing: `f0` on every rescan to 22:45, and none of the later fills is of 17:15 to 17:39 |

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
`HRT stop` and `HRT start` that follow it, and it is the rescan at a return after ten minutes or more
away (`design/DESIGN.md`, §16.4). No service run fell inside either activity: the service ran at
:06 every even hour, and gave way to the face each time (`HRT B 14:06 g* ...`, `HRT B 16:06 g* ...`,
`HRT B 18:06 g* ...`).

## 1. When the activity's minutes reach the history

**Measured**: by the face's first read after the save, within the minute of the save for the yoga,
the history held every minute of the activity with a value, through the minute in progress. Nothing
was filled into the activity's minutes afterwards.

**Not shown**: whether they were in the history during the activity. Nothing read the history between
the face's last run before the activity and its return, so "written live" and "written at the save,
before the face came back" give the same lines.

This weakens the reading #104 gave of 2026-12-07, that "the activities' minutes were filled in after
Lite's recorder had passed them (most likely when each activity was saved)", which `design/DESIGN.md`,
§16.4 (*The rescan*) repeats. That reading was inferred from the record lacking minutes the history
held at 13:49 that day; it was never seen that the history lacked them. On this day the face never
passed an activity's minutes before the history had them. It can still happen if something reads the
history during an activity, before a save, if the system writes the minutes only at the save:
the background service on its two-hour grid, or a look at the face in the middle of an activity. That
is untested (*What must be measured*, A).

Outside activities the history is written as it goes (**measured**): of the 155 forward runs of the
face's recorder (not rescans) in the logs, 66 ended `c-1`, the minute in progress already in the
history, and 89 ended `c0`, its entry not written yet (the newest entry the minute before).

## 2. The minute in progress

The question (#105's review, nit 6): if the history holds an entry for the minute in progress without
a value and gives it one later, the recorder passes the minute (a run's cursor moves past every entry
it reads, with a value or not: `source/utils/Recorder.mc`, `read()`), and the next rescan fills it,
nearly every hour.

**Measured, in normal wear: it does not arise.** A forward run walks one entry older than its cursor,
where it stops, so a run that placed every entry it read in range has walked one more than it placed
(`w` = `p` + 1). Of the 155 forward runs, 151 did, 63 of the 66 that read the minute in progress
among them: in those 63 the minute in progress had a value. The other four are below. Of the face's 44
rescans in the logs (at each start, at each return, hourly), 39 filled nothing (`f0`), and the five that
filled are of other minutes (section 4).

**Measured, the exceptions**, all at or just after a time on the cable or a restart:

| When | What | After |
|---|---|---|
| 16:10 | `HRT F 16:10 r a68 w68 p65`: two of 67 not placed | The cable at about 15:07; the two entries without a value the summaries count from 15:30 (`i2`, against `i0` at 15:06) |
| 19:52 | `HRT H 326v127 -10 23v83 -1`: the newest entry, the minute in progress, without a value; `i13` | The cable at about 19:50 (the log copied at 19:51) |
| 19:55 | `HRT F 19:55 r a4 w3 p1 f0 c0`: one of 19:53 and 19:54 not placed | The same |
| 20:10 | `HRT F 20:10 r a62 w62 p50`: 11 of 61 not placed: the ten of the cable at 19:17 to 19:26 (`-10` in the shapes) and one more | A page gone back (#132), read again from 19:09 |
| 22:45 | `HRT H 156v127 -10 193v104 -1`: the newest without a value; `i12` | The watch restarted (the owner) |
| 22:50 | `HRT F 22:50 r a6 w6 p3`: two of 22:46 to 22:50 not placed | The same; the log ends here |

**Does such an entry get its value later? Not established.** The summaries count the entries without
a value (`i`) among the 360: `i13` at 19:52, 20:00, 20:17, 20:30 and 21:00 (2 from the 15:07 cable, 10
from the 19:17 cable, 1 from 19:52 to 19:54); `i11` at 21:30, 22:00, 22:21 and 22:33, once the two of
15:07 had left the six hours; `i12` at 22:45, with the new one of the restart. So one entry without a
value from 19:52 to 19:54 still had none three hours later (**measured**, by the counts). At 19:52 it
was the minute in progress; at 19:55 one of 19:53 and 19:54 was not placed, yet the count did not
rise, so which minute it is, and whether 19:52's got a value while another lost one, the counts cannot
say. The 2026-12-07 dump (#104) also showed entries without a value at 13:33 to 13:42, 13:44, 13:45 and
the newest, 13:49, after the watch had been on the cable at about 13:31, when the logs of that day were
copied.

## 3. The 2026-12-07 blank stretch

What was seen (#104): on Lite `de178b0`, which had no rescan yet, a treadmill run at 11:24 and two
cardio sessions at 12:10 and 12:26. The gauge first drew the run's higher heart rate; after the third
activity was saved, 11:24 to about 12:45 was blank (reported at about 14:00). A dump of the history at
13:49 held every minute of all three activities; a build with the rescan, sideloaded at 13:59, filled
11:24 to 12:41 in Lite's record, and the gauge showed them again (the owner). No code path deletes
stored minutes (#104).

**Candidate: a stored page going back (#132), not shown.** On 2026-12-09 the face's pages went back
to an older version eleven times between 13:16 and 22:45, and each time the next run or rescan placed
the minutes again from the history (#132, and the notes of the day). Once more, not in the log, the page
of 07:00 to 13:00 went back to its state of about 07:45 between 19:09 and 19:29, when its minutes were
older than the history's six hours: about 315 minutes were lost for good, and a restart of the watch
did not bring them back (#132). It fits what was seen on 2026-12-07:

- **Drawn, then blank.** The face's plot data takes the minutes as the recorder places them, and keeps
  them while nothing raises the erasure count `"t"` (`design/DESIGN.md`, §16.7). A page that goes back
  raises nothing, so the stretch stays drawn until the plot data is built again from the store, at the
  next start of the face. In this build 24 of the 25 `HRT start` lines in the logs are followed by
  `HRT rec rebuild #1` before the next start (**measured**; the other, at 13:33, went off screen for
  the yoga first); that Lite `de178b0` did the same is **assumed** (the same §16.7). On 2026-12-09
  the stretch was drawn at 19:09 and blank at 19:29, after a start of the face (the owner's
  photographs).
- **Blank for good, without a rescan.** The recorder's cursor is the newest of the two newest pages'
  `upto` (`source/utils/Recorder.mc`, `findCursor()`, the same in `de178b0`). If the newest page goes
  back, so does the cursor, and a plain run reads its minutes again, as on 2026-12-09 at 14:10, 16:10
  and 18:10 (`a55 p54`, `a68 p65`, `a59 p57`). If the older of the two goes back, the cursor does not
  move, and only a rescan places its minutes again. Lite `de178b0` had none. 11:24 to 12:45 lies in
  the page of 07:00 to 13:00 (six-hour pages in UTC, so 07:00, 13:00, 19:00 and 01:00 local in CET),
  which was the older of the two from 13:00. **Not known**: whether the stretch was first seen blank
  before or after 13:00.

What is not shown: anything of Lite's store that day. Lite keeps no log, the dump of 13:49 was the
development build's (a separate app, with storage of its own), and the stretch was refilled at 13:59.

**The other reading, #104's** (the minutes reached the history only after the recorder had passed
them), would explain a stretch that stayed blank without a rescan, but not one drawn first. Day 1 gave
it no support (section 1); it is untested for a read during an activity.

## 4. Fills that are not of an activity

The face's rescans that filled minutes behind the cursor (`f` above 0), all of them in the logs:

| Rescan | Filled | What it was |
|---|---|---|
| `HRT F 17:12 r* a360 w360 p5 f2@122-121 c-1 t6 386ms` | 2 minutes, about 15:10 and 15:11 | **Unexplained**: just after the cable of about 15:07. The hourly rescan of 16:30 (`p5 f0`) did not fill them |
| `HRT F 17:14 r* a360 w360 p71 f2@125-124 c-1 t7 386ms` | The same 2 minutes again (the counts are a minute off) | A page gone back, as after 16:05 (#132) |
| `HRT F 19:16 r* a360 w360 p58 f55@71-17 c-1 t8 432ms` | 18:05 to 18:59 | The page of 13:00 to 19:00 gone back, as after 18:05 (#132) |
| `HRT F 21:20 r* a360 w360 p8 f3@120-87 c0 t9 400ms` | 3 minutes between 19:20 and 19:53 | **Unexplained**: the minutes of the cables at 19:17 and 19:50 |
| `HRT F 22:45 r* a360 w360 p165 f5@206-172 c-1 t10 410ms` | 5 minutes between 19:19 and 19:53 | The restart: the page as after 20:05 (#132) |

For the two unexplained, the log cannot tell whether the store lost those minutes (#132) or the history
gave them a usable value late. Against the second: the count of entries without a value did not fall
when they were filled (`i2` before and after 17:12; at 21:20 the fall from 13 to 11 is the two of 15:07
leaving the six hours), so if the history changed, it was from a value the recorder does not take (0
or 255, `source/utils/Page.mc`, `encode()`) to one it does, not from none. Against the first: a page
that goes back takes its cursor with it, and neither rescan placed more than the minutes since the
run before. Neither is an activity's.

## Side findings

- **A restart of the watch kept the history** (**measured**, once): at the face's first start after the
  restart, `HRT S 22:45 360 359m i12` and `HRT H 156v127 -10 193v104 -1`, six hours back with nothing
  missing but the cable. The SDK says the history goes back "up to the last power cycle"
  (**documented**, `Toybox/SensorHistory.html`, `getHeartRateHistory`). Whether a restart from the
  menu is a power cycle in that sense is **not known**.
- **A rescan costs 322 to 580 ms on the watch** (**measured**, the `r*` lines of the face), against 78
  to 352 ms for a plain run.

## What must be measured

On the owner's epix Pro (Gen 2) 47 mm, with the development build and its device log set up at the
sideload, the log read back within a few hours (`docs/measurements.md`, *The device log*).

**A. Does the history hold an activity's minutes during the activity?** Read screen 10 for the
service's grid (on 2026-12-09, :06 every even hour). Start a recorded activity at least ten minutes
before a service run and end it at least ten minutes after (for example 15:50 to 16:20 for a run at
16:06), the face not looked at in between, so that the service does not give way (that the service
runs during an activity is **assumed**; its `HRT B` line shows whether it did). Note the minute of the
start and of the save. In the log: the `HRT B` line of that run, and the face's rescan at the
return.

- The service's `p` covers the minutes from the face's last run to the service's minute, and the
  return's rescan has `f0`: the history holds the minutes live.
- The service's `p` stops at the activity's start, and the return's rescan fills the activity's
  minutes before the service's run (`f` with `@` in that range): the system writes them at the save,
  and a reader during an activity passes them. This is #104's reading, and the rescans are what
  repairs it.

**B. What happens to the entries right after the cable.** No new step: on the days still to come,
read the `i` of the `HRT S` lines and the `f` of the rescans across each time on the cable, and note
the cable's times. Whether an entry without a value ever gets one, and whether the 17:12 and 21:20
fills repeat.

**C. The 2026-12-07 sequence, with #132's diagnostic build.** Three recorded activities, an hour
apart, the third saved shortly before a six-hour page boundary (13:00 or 19:00 local), on the build that
logs each page's cursor as each process finds it (`HRT V`, #132). Whether a page goes back across a
save. This belongs to #132 and is listed here only because it would settle section 3.

## Recommendation

- **Keep the rescans** (at each start, at a return after ten minutes away, hourly on screen, and in
  every service run). On this day they filled no activity's minute. With the plain runs they placed
  again every page that went back while the history still covered it (#132), and one of those, the
  page of 13:00 to 19:00 found as after 18:05 at 19:16, when it was no longer the newest, only a
  rescan could. A may yet show that a reader during an activity needs them too. Their cost is 322
  to 580 ms each, about once an hour.
- **Treat #132 as the likelier explanation of 2026-12-07**, and settle #107's last question through
  #132: if its fix holds through a day with several activities, the blank stretch has its explanation.
- Once the owner accepts this note, **correct `design/DESIGN.md`, §16.4 (*The rescan*)**: the minutes
  were in the history at the return on 2026-12-09; "filled in later, most likely when each activity
  was saved" and "when the system fills an activity in, relative to its save, is not measured" become
  what A finds.

## Open decisions for the owner

1. Whether #107 closes on this note, leaving the proof for 2026-12-07 to #132, or stays open for A.
2. Whether A goes into a day still to come (#79's days 2 and 3, or #132's days with the diagnostic
   build): it costs only the timing of an activity.
3. Whether §16.4 is corrected in this PR or with #132's fix.

## What could not be established

- Whether the history holds an activity's minutes during it (A).
- The minute of the second activity's save, and either activity's start to the minute.
- Whether the history changes a value it already gave: a rescan fills only empty minutes, so it would
  not see one.
- The cause of the 17:12 and 21:20 fills.
- Anything of Lite's store on 2026-12-07, and the minute its blank stretch was first seen.
