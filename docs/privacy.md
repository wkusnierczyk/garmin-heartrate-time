# Your data

What Heartrate Time records, where it stays and how to erase it. This page is the face's privacy
statement, for both editions, Heartrate Time (Lite) and Heartrate Time Premium; the store
description opens with its short form. Every sentence here is a promise the face's code keeps; the
reasoning behind it is in
[`design/DESIGN.md`](https://github.com/wkusnierczyk/garmin-heartrate-time/blob/main/design/DESIGN.md)
§16 to §18 and
[`design/user-data.md`](https://github.com/wkusnierczyk/garmin-heartrate-time/blob/main/design/user-data.md).

- **What is recorded:** your heart rate, as the watch reports it, one value a minute, with the minute
  it belongs to; and, so that your choices hold, the minutes at which you cleared the record or
  turned recording off and on again. Nothing else about you is stored.
- **Where it comes from:** the heart-rate history your watch already keeps. The face copies it into a
  record of its own before the watch forgets it: while the face is shown, and every two hours from a
  background service while it is not. After installing, the record starts with the last six hours
  the watch holds.
- **What is read but not stored:** your maximum heart rate and heart-rate zones, from your Garmin
  profile, which set the bands of the distribution plot and, in Premium, the *Zones* colours. The
  face reads them when it starts, when its settings change and once an hour, and keeps them in
  memory only.
- **Where it stays:** in the face's own storage on your watch. The face has no internet access, no
  phone app and no analytics. Its developer never receives your data, and neither does anyone else
  through the face. Its settings, like every face's, are also kept by the Connect IQ app on your phone.
- **For how long:** 24 hours in Lite and 7 days in Premium, the longest period each edition can
  plot. Older readings are deleted automatically while Heartrate Time is your watch face: at once
  while it is on screen, and within two hours while only its background service runs. If you switch
  to another face, nothing of this face runs, so what was recorded until then stays on the watch,
  untouched, until you switch back.
- **How to erase it:** *Clear history*, the last row of the face's settings on the watch (it asks
  *Clear history?* first), or the *Clear history* switch in the Connect IQ app. It erases everything
  recorded until then, and the watch's own last six hours are not copied back. From the watch it
  takes effect at once. From the app it takes effect the next time the face runs: at once while it is
  on screen, within two hours otherwise; the switch turns itself off once the face itself has run.
- **How to stop recording:** turn *Record history* off, on the watch or in the Connect IQ app. From
  the next time the face runs (as above), it copies nothing more; what is already recorded stays in
  the plot until it ages out, or until you clear it. Turned on again, the face records again from the
  next time it runs.
- **Why the store lists permissions:**
  - *Heart rate, barometer, temperature, and altitude history*: to read the heart-rate history, and
    nothing else from that list.
  - *Run in the background when inactive*: the background service above, which copies new readings
    every two hours while the face is not shown (at night, for example), so that the plot has no
    gaps.
  - *Your Garmin Connect fitness profile*: the maximum heart rate and zones above, and nothing else
    from the profile.

  The face asks for no other permission: no communications, no notifications, no Bluetooth or ANT
  sensors, no location. A build that asked for another would fail the repository's checks.
- **What this does not cover:** your watch and Garmin Connect record your heart rate under Garmin's
  own privacy policy, whether or not this face is installed. *Clear history* erases the face's record
  only, not the watch's own history.
- **Not a medical device:** the plots are for information only, not for diagnosis or treatment.
- **Contact:** open an [issue](https://github.com/wkusnierczyk/garmin-heartrate-time/issues) in this
  repository.

A change to what the face records, keeps or reads changes this page in the same change.
