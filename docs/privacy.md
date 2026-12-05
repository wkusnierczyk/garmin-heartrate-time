# Your data

What Heartrate Time records, where it stays and how to erase it. This page is the face's privacy
statement, for both editions, Heartrate Time (Lite) and Heartrate Time Premium; the store
description opens with its short form. Every sentence here is a promise the face's code keeps; the
reasoning behind it is in [`design/DESIGN.md`](../design/DESIGN.md) §16 to §18 and
[`design/user-data.md`](../design/user-data.md).

- **What is recorded:** your heart rate, as the watch reports it, one value a minute, with the minute
  it belongs to. Nothing else about you is stored.
- **Where it comes from:** the heart-rate history your watch already keeps. The face copies it into a
  record of its own before the watch forgets it: while the face is shown, and every two hours from a
  background service while it is not. After installing, the record starts with the last six hours
  the watch holds.
- **What is read but not stored:** your maximum heart rate and heart-rate zones, from your Garmin
  profile, which set the bands of the distribution plot. They are read each time and never stored.
- **Where it stays:** in the face's own storage on your watch. The face has no internet access, no
  phone app and no analytics. Its developer never receives your data, and neither does anyone else
  through the face.
- **For how long:** at most 24 hours in Lite and at most 7 days in Premium, the longest period each
  edition can plot. Older readings are deleted automatically while Heartrate Time is your watch face.
  If you switch to another face, what was recorded until then stays on the watch until you switch
  back or clear it.
- **How to erase it:** *Clear history*, the last row of the face's settings on the watch (it asks
  *Clear history?* first), or the *Clear history* switch in the Connect IQ app. It erases everything
  recorded until then, and the watch's own last six hours are not copied back.
- **How to stop recording:** turn *Record history* off, on the watch or in the Connect IQ app. The
  face then copies nothing more; what is already recorded stays in the plot until it ages out, or
  until you clear it. Turned on again, the face records from then on, and the time it was off stays a
  gap.
- **Why the store lists permissions:**
  - *Heart rate, barometer, temperature, and altitude history*: to read the heart-rate history, and
    nothing else from that list.
  - *Run in the background when inactive*: the background service above, which copies new readings
    every two hours while the face is not shown (at night, for example), so that the plot has no
    gaps.
  - *Your Garmin Connect fitness profile*: the maximum heart rate and zones above, and nothing else
    from the profile.

  The face asks for no other permission: no communications, no notifications, no Bluetooth or ANT
  sensors, no location. A build that asked for one would fail the repository's checks.
- **What this does not cover:** your watch and Garmin Connect record your heart rate under Garmin's
  own privacy policy, whether or not this face is installed. *Clear history* erases the face's record
  only, not the watch's own history.
- **Not a medical device:** the plots are for information only, not for diagnosis or treatment.
- **Contact:** open an [issue](https://github.com/wkusnierczyk/garmin-heartrate-time/issues) in this
  repository.

A change to what the face records, keeps or reads changes this page in the same change.
