# Heartrate Time

A Garmin Connect IQ watch face that shows your heart rate over time, not only its current value: the
time and date, the current heart rate, and a plot of the heart rate the face has recorded over the
last hour, the day, the last 24 hours or the week.

Status: design phase. There is no Monkey C code yet. The design record follows in `design/`.

The interactive browser mock is [`design/heartrate-time-simulator.html`](design/heartrate-time-simulator.html):
one file with no build step, opened from disk in a browser, that draws the face from synthetic heart-rate
data with a switch for every setting. Its fonts come from Google Fonts, with a system fallback offline.

What was considered, what is decided and what is still open: [`docs/considerations.md`](docs/considerations.md).

Images and fonts are stored with [Git LFS](https://git-lfs.com): install it (`brew install git-lfs`,
then `git lfs install`) before cloning.

Tracked in this repository, and in the family's umbrella as
[`wkusnierczyk/garmin-watch-faces#47`](https://github.com/wkusnierczyk/garmin-watch-faces/issues/47).
