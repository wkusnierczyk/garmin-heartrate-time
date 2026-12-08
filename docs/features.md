# The face in detail

What the face draws today, element by element. The [README](../README.md) has the short version; the
design record, [`design/DESIGN.md`](../design/DESIGN.md), has the rules and the constants, and its
behavioural reference is the [browser simulator](../design/heartrate-time-simulator.html).

## What it shows

- **The line**: the time, a heart and the current heart rate, in Saira Semi Condensed, the time 52
  px high on a 416 px screen (chosen on the wrist, #43). Nothing stands under the heart rate: the
  `BPM` that did went as visual noise (#91). Every text on the face, the labels included, is Saira Semi
  Condensed (#52; [Fonts](fonts.md)). The time follows the watch's own 12 or 24 hour setting; on a
  12-hour watch `AM` or `PM` stands under it, at half size, right-aligned to the minutes. Every digit
  has a cell of one width, so nothing moves while the digits tick. The line is centred on what it
  shows, so the whole line moves by half a digit's width when the heart rate passes between 99 and
  100 or becomes `--` (or comes back), and when the hour gains or loses a digit (9 to 10, 12 to 1 on
  a 12-hour watch). Its widest case fits inside the screen and inside the gauge on every screen size
  the face is made for.
- **The heart** takes the colour of the current heart rate in the colour set (*Colours*), as the plot
  does; in Ember, the default and Lite's only set, from dim amber at 45 beats a minute and below,
  through orange, to bright red at 175 and above (four steps on a 64-colour screen).
- **No reading** (the watch off the wrist, the sensor off): `--` and a grey heart. For up to three
  minutes the newest value of the watch's own heart-rate history stands in first.
- **The date** above the line, as `WED 2 DEC`, right-aligned to the minutes: a Premium setting,
  *Date*, on by default. Lite does not show it. There are no seconds: they were removed to keep the line one line at a size that
  reads (#43).
- **The timeline**: the heart rate as the period went by, one bar (or one point of a curve) per bucket
  at the bucket's mean, coloured as the heart. Lite shows the last 24 hours in quarter hours; Premium
  also the last hour by the minute, the day since midnight and the week by the hour. Two themes, bars
  (the default) and a curve with a dim fill under it. The scale runs from the period's lowest to its
  highest value in tens, at least 40 apart; the times at the ends are the period's (the week's are
  dates), with marks between them. Where the history has nothing (the watch off the wrist, before it
  began) the plot has a gap, never a bridged line; with no history at all it reads `recording starts
  now`. In the day period (Premium) a small red dot marks now: a little above the current quarter
  hour's bar or curve point (in the gauge, a little towards the centre from it), or just above the
  baseline (just inside the base arc) while that quarter hour has no reading yet (#75).
- **The distribution**: how long the heart rate spent in each band over the period, as bars, always in
  the centre layout, each bar as high as its share of the fullest band and coloured by the band's middle
  value. The bands are 10 bpm wide (the default) or the wearer's own heart-rate zones from the watch's
  user profile, labelled `<Z1` and `Z1` to `Z5`. The 10 bpm bands run from 40 to the wearer's maximum
  heart rate rounded up to the next 10 (40 to 190 for a maximum of 185); in Premium they can instead
  follow the period's own lowest and highest value (*Distribution range*, adaptive). A minute below the
  first band counts in it, one above the last in the last. The band limits stand under the boundaries,
  as far apart as their width needs (#52); on the left, the fullest band's time (`45m`, `2.5h`,
  `11h`) at the top and `0` at the bottom.
- **Lowest, average and highest**: the period's lowest heart rate, its average and its highest, each a
  small symbol of three stacked bars and the value after it, the lit bar (bottom, middle, top) saying
  which is which. Under the line inside the gauge, or under the plot in the centre layout; not in
  always-on, and not while the period has no reading. Lite always shows it, with the lit bar white.
  In Premium it is hidden by default (*Low/avg/high*), and a second setting colours the lit bars
  green, yellow and red (*Low/avg/high colours*), both on the watch and in the phone app. The values
  are as large as the line under the gauge, 28 px on a 416 px screen, the symbols scaled with them, and
  the items twice as far apart as a symbol from its value (#75). The values
  are drawn a digit to a cell, so they never shift as they change. They come from the same data as the plot.
- **Where the plot comes from**: the face's own recording (#15), one value a minute, copied from the
  watch's heart-rate history (which holds the last six hours) by the face every five minutes while it
  is shown, and by a background service every two hours while it is not; kept for the edition's
  longest period, 24 hours in Lite and a week in Premium, and erased after it while this is the
  selected face. The plot is worked out from it again when the face starts, which takes a few
  updates, the plot empty meanwhile. Stretches the watch did not hold when the face or the service
  last copied are gaps.
- **Record history** and **Clear history**: off stops the copying and lets what is stored age out
  (`recording is off` once nothing is left); clearing erases everything recorded until then, and the
  watch's own last six hours are not copied back (`recording starts now`).
- **Colours** (Premium): Ember, Garmin's zone colours (from the wearer's own zones), Ice and Mono; on a
  64-colour screen each in a few palette steps.
- **Two layouts**: the line near the top with the timeline under it, or the line in the middle with the
  timeline drawn as a gauge round the bezel, open at the bottom, higher values reaching further in.
  Under the gauge one centred line names the period and gives the scale: the interval, a heart in dim
  grey and the scale's bounds, `24h ♥ 40–160` (#75). The interval's names are a Premium setting,
  *Interval names*: short, `1h`, `1d`, `24h`, `1w` (the default, and Lite's), or long, `1 hour`,
  `1 day`, `24 hours`, `1 week`. The setting applies on larger screens, from 280 px: on a 260 px
  watch the names are always short, since the long ones would reach the screen's edge (#42). In Lite the wearer chooses the plot: the
  timeline, drawn as the gauge, or the distribution, drawn in the centre. In Premium the timeline's
  layout is a setting, *Layout*; the distribution is always in the centre.
- **Always-on** (AMOLED): the time over the heart rate, both large (90 px on the epix Pro's 416 px
  screen) and right-aligned to one edge, a heart before the heart rate, and after the time, at half
  its size, `AM` or `PM` (on a 12-hour watch); no `BPM` after the heart rate (#91). All of it is light grey, the same
  in every layout, with nothing of the plot, and seen through a checkerboard that swaps every minute,
  so that no pixel stays lit two minutes running. The block stands still: it is centred on the
  screen in its widest form for the hour's number of digits and the heart rate's (three digits, or
  fewer and `--`), so it moves only at 9:59 to 10:00 and 12:59 to 1:00 and when the heart rate
  crosses 99 and 100. A shorter time or heart rate stands at most 5 px right of the centre. The heart rate is the current
  one, read once a minute, or `--` without a reading. When the watch turns the display off (for
  example in sleep mode, once its display timeout has passed) the face draws nothing, so the watch's own sleep-mode
  display settings hold. A MIP screen has no always-on scene: with the wrist down it keeps the whole
  face, redrawn once a minute.

## The settings menu

The settings and their values are in the [README](../README.md#settings). The menu on the watch is the
watch's own (a `Menu2`, #57): each row is a setting with its value under it, a switch reading plain
`On` or `Off`; select steps a list to its next value and turns a switch on or off. The value shown is
the one the face draws by. In Lite, a setting Lite does not offer reads the value Lite uses followed
by `· Premium` (`Last 24 h · Premium`) and does nothing when selected. A face installed from the store also has its settings in the
Connect IQ phone app; a sideloaded face has them on the watch only. The system lays the rows out in its own fonts and shortens what does not fit: the names, and the
values that may be cut with `· Premium` after them, are listed in [`design/DESIGN.md`](../design/DESIGN.md) §15.2 and §15.3.

The menu's last row, in both editions, is **About**, with `Credits` under it (#66). It is no setting:
select opens a page of text, the version installed on the watch, the build (the commit it was made
from) and the edition, `Lite` or `Premium` (#122), then the typeface's credit: *Font* Saira Semi Condensed, its copyright line as the licence
gives it, that the face draws it as Heartrate Semi Condensed, a modified version, and *Licence* SIL
Open Font License 1.1, `openfontlicense.org`. Grey labels stand over white values, the notes in a
lighter grey, in a column wrapped to the round screen between clear bands at the top and the bottom.
The page is taller than the screen: up and down (and a swipe) scroll it a line at a time, and a small
grey arrow above or below says there is more. Back returns to the menu. The phone app has no such
entry ([`design/DESIGN.md`](../design/DESIGN.md) §15.4).

The About page's last line, in white, is *Select: full text*: select (or a tap on a touch screen) opens
the font's licence, the SIL Open Font License 1.1, in full, as a page of its own. Its text is the
licence file's word for word, from the copyright line on, its headings in grey (white on a MIP
screen such as the fēnix 7's), its title in white and the rest in the lighter grey, in the same
column. Up and down (and a swipe) turn a page: the window
less one line, so the last line in view stays in view. The arrows say there is more, and a scroll bar,
an arc along the right edge, says where you are in the text. Back returns to the About page, where
it was. With the About page, the build itself carries the font's copyright notice and its licence, as
the licence's condition 2 asks of every copy ([`design/DESIGN.md`](../design/DESIGN.md) §15.5).

## The browser simulator

The interactive browser mock is [`design/heartrate-time-simulator.html`](../design/heartrate-time-simulator.html):
one file with no build step, opened from disk in a browser, that draws the face from synthetic heart-rate
data with a switch for every setting. Its fonts come from Google Fonts, with a system fallback offline.
