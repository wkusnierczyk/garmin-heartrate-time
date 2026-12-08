#!/usr/bin/env python3
"""Write the measurements page's screens as resources of the development build.

    python3 tools/dev-screens.py            writes dev/resources-base/jsonData/screens.xml
    python3 tools/dev-screens.py --check    fails if that file is not what this writes (make check)

The development build's measurements page (dev/source/DevPageView.mc, docs/measurements.md) shows
one screen at a time. Its screens were Monkey C, about 6 KB of code and strings held in the face's
memory the whole day; on the watch the face ran out of memory opening the page (#78). They are now
data: one jsonData resource per screen, which the page loads for the screen shown and lets go when it
is left (DevScreen), and a small interpreter, DevPages.lines.

Each screen is its title, numbered as the page shows it (screen 1, gone in #95, is the awake update
times since #79; 13, gone then too, is the history's shape since #107; 16 is new with #79; every
screen keeps its number), and its lines, all Strings,
the fewest bytes the page holds while it is shown. A line is text with its figures between bars,
`upd |12| a |13|`: a figure is fmt * 100000 + src * 1000 + index, written in a format (F below)
from a source (S below): the collectors' arrays, what the screen read for itself, or a text. An index from 500 on counts from the end (999 the last). A line
whose figure is missing (an index past the end) is left out, which is how screens 7 and 10 show as
many lines as there are starts and runs. A format of two figures (the ages, the mean)
takes the next figure as its second (`|a||b|`). A line may open with a guard, a figure of format
GUARD + kind: G_POSITIVE shows the line only when the figure is above 0, G_EMPTY only when the
figure's source is empty. The constants below are DevPages' (dev/source/DevPages.mc), which this
checks; the indexes are the enums of the Monkey C sources, read from them here, so a field added to an
enum moves the screens with it.

Pure Python, no SDK.
"""
import json
import os
import re
import sys

OUT = 'dev/resources-base/jsonData/screens.xml'
PAGES = 'dev/source/DevPages.mc'

# DevPages' formats and sources: the same names and order there (checked below).
F = ['NUM', 'CLOCK', 'STAMP', 'CODE', 'SIGNED', 'MIN_AGO', 'SEC_AGO', 'MEAN', 'OUTCOME', 'FLOOR', 'FLAG',
     'LATE', 'TEXT', 'PAGE_BYTES', 'FREE']
S = ['COUNTERS', 'HISTORY', 'MATCH', 'PROBES', 'ALL', 'ASLEEP', 'STARTS', 'NUMBERS', 'MORE', 'SCREEN_TEXT', 'ERROR',
     'WORDS']
G = ['G_POSITIVE', 'G_EMPTY']
# A guard's format: GUARD + its kind (DevPages.GUARD).
GUARD = 98
TWO = ('MIN_AGO', 'SEC_AGO', 'MEAN')


def enums(src):
    """Every enum member of Monkey C source, by name: the members of a block count from 0, or on
    from an explicit value."""
    src = re.sub(r'//[^\n]*', '', src)
    out = {}
    for block in re.findall(r'\benum\s*\{(.*?)\}', src, re.S):
        n = 0
        for entry in block.split(','):
            entry = entry.strip()
            if not entry:
                continue
            if '=' in entry:
                name, value = (x.strip() for x in entry.split('=', 1))
                n = int(value)
            else:
                name = entry
            out[name] = n
            n += 1
    return out


def read(path):
    return open(path).read()


class Space:
    def __init__(self, **kw):
        self.__dict__.update(kw)


DevStats = Space(**enums(read('dev/source/DevStats.mc')))
Hist = Space(**enums(read('dev/source/HistoryWalk.mc')))
DevKeys = Space(**enums(read('dev/source/DevKeys.mc')))
LowReads = Space(**enums(read('dev/source/LowReads.mc')))
# DevRecorder.mc holds two modules whose enums share names (TIME, SIZE): read apart.
_service_part, _face_part = read('dev/source/DevRecorder.mc').split('module DevRec {', 1)
DevRecService = Space(**enums(_service_part))
DevRec = Space(**enums(_face_part))
DevPerf = Space(**enums(read('dev/source/DevPerf.mc')))
# DevPerf's layouts follow on from the histograms by explicit numbers, which must match.
assert DevPerf.MAX == 2 * DevPerf.BUCKETS and DevPerf.LENGTH == DevPerf.HISTS * DevPerf.SIZE
assert DevPerf.RESET == DevPerf.HISTS * DevPerf.FIGS
# LowReads' constants that are not enums.
LowReads.PAIRS = int(re.search(r'const PAIRS = (\d+);', open('dev/source/LowReads.mc').read()).group(1))
MATCH_WAKE = LowReads.TOTALS + LowReads.PAIRS * LowReads.PAIR_SIZE   # DevStats.matchWake()
MATCH_LAST = MATCH_WAKE + DevStats.WAKE_SIZE                        # the time of the last scoring
RUN = DevKeys.RUN_SIZE


def fig(fmt, src, index):
    """A figure. A negative index counts from the end: -1 is the last, down to -500; a positive one
    is below 500, since an index from 500 on counts from the end."""
    assert -500 <= index < 500, index
    if index < 0:
        index += 1000
    return F.index(fmt) * 100000 + S.index(src) * 1000 + index


def c(name, fmt='NUM'):
    return fig(fmt, 'COUNTERS', getattr(DevStats, name))


def guard(kind, figure):
    return [G.index(kind), figure]


def encode(line):
    """A line as the page reads it: its text, each figure between bars."""
    out = ''
    for item in line:
        if isinstance(item, str):
            assert '|' not in item, item
            out += item
        elif isinstance(item, list):
            out += '|%d|' % ((GUARD + item[0]) * 100000 + item[1] % 100000)
        else:
            out += '|%d|' % item
    return out


# ---- The screens, in DevPages' order: title, then lines ----

def history(title, slot):
    at = getattr(Hist, slot) * Hist.SIZE

    def h(field, fmt='NUM'):
        return fig(fmt, 'HISTORY', at + getattr(Hist, field))
    return title, [
        [h('CODE', 'CODE')],
        ['n', h('N'), ' nw', h('NO_WHEN'), ' inv', h('INVALID')],
        ['old ', h('OLDEST', 'MIN_AGO'), h('TIME'), ' new ', h('NEWEST', 'SEC_AGO'), h('TIME')],
        ['med ', h('MEDIAN'), ' max ', h('MAX_GAP')],
        ['min ', h('MIN_GAP'), ' g', h('GAPS'), ' s', h('SHORT')],
        [h('LOW'), '-', h('HIGH')],
        [h('MS'), 'ms @', h('TIME', 'CLOCK')],
    ]


def minutes():
    out = []
    for row in range(8):
        line = ['%02d' % (row * 3)]
        for k in range(3):
            hour = row * 3 + k
            line += [' ', fig('NUM', 'ALL', hour), '/', fig('NUM', 'ASLEEP', hour)]
        out.append(line)
    return 'Minutes/hour', out


def display():
    return 'Display', [
        ['upd ', c('UPDATES'), ' a ', c('UPDATES_ASLEEP')],
        ['hi ', c('MODE_HIGH'), ' lo ', c('MODE_LOW')],
        ['off ', c('MODE_OFF'), ' oth ', c('MODE_OTHER'), ' no ', c('MODE_NONE')],
        ['awake not hi ', c('LAG')],
        ['sleep ', c('SLEEPS'), ' @', c('SLEEP_TIME', 'CLOCK')],
        ['wake ', c('WAKES'), ' @', c('WAKE_TIME', 'CLOCK')],
        ['show ', c('SHOWS'), ' @', c('SHOW_TIME', 'CLOCK')],
        ['hide ', c('HIDES'), ' @', c('HIDE_TIME', 'CLOCK')],
    ]


def low_power():
    def m(i, fmt='NUM'):
        return fig(fmt, 'MATCH', i)

    def match_line(at):
        return [m(at), ' d', m(at + 1, 'MEAN'), m(at), ' =', m(at + 2)]
    w = MATCH_WAKE
    out = [
        ['v', c('LOW_VALUE'), ' n', c('LOW_NULL'), ' @', m(MATCH_LAST, 'CLOCK')],
        ['-2 '] + match_line(LowReads.MINUS_2),
        ['-1 '] + match_line(LowReads.MINUS_1),
        [' 0 '] + match_line(LowReads.ZERO),
        ['+1 '] + match_line(LowReads.PLUS_1),
        ['wk ', m(w + DevStats.WAKE_N), ' d', m(w + DevStats.WAKE_SUM, 'MEAN'), m(w + DevStats.WAKE_N), ' ',
         m(w + DevStats.WAKE_LOW), '/', m(w + DevStats.WAKE_HIGH)],
    ]
    for p in range(2):
        at = LowReads.TOTALS + p * LowReads.PAIR_SIZE
        out.append([guard('G_POSITIVE', m(at)), m(at + LowReads.PAIR_VALUE), ' ', m(at + LowReads.PAIR_MINUS_2), '/',
                    m(at + LowReads.PAIR_MINUS_1), '/', m(at + LowReads.PAIR_ZERO), '/', m(at + LowReads.PAIR_PLUS_1)])
    return 'Low-power HR', out


def starts():
    return 'Starts, mem', [
        ['start ', c('STARTS'), ' stop ', c('STOPS')],
        ['stop ', c('STOP_TIME', 'STAMP')],
        ['start ', fig('STAMP', 'STARTS', -2)],
        ['start ', fig('STAMP', 'STARTS', -1)],
        ['u ', c('MEM_USED'), ' mx ', c('MEM_USED_MAX')],
        ['f ', c('MEM_FREE'), ' mn ', c('MEM_FREE_MIN')],
        ['total ', c('MEM_TOTAL'), ' @', c('MEM_TIME', 'CLOCK')],
        # The free memory now, the menu and this page open (#78).
        ['pg f ', fig('FREE', 'COUNTERS', 0)],
    ]


def saves():
    return 'Saves', [
        ['saves ', c('SAVES'), ' fail ', c('SAVE_FAILS')],
        ['took ', c('SAVE_MS'), 'ms max ', c('SAVE_MS_MAX')],
        ['last ', c('SAVE_TIME', 'STAMP')],
        ['bad ', c('SAVES_FAILED'), ' skip ', c('SAVE_SKIPS')],
        ['bad @', c('SAVE_FAIL_TIME', 'STAMP')],
        ['changed ', c('STORAGE_CHANGED'), ' @', c('STORAGE_CHANGED_TIME', 'CLOCK')],
        ['bg data ', c('BACKGROUND_DATA'), ' @', c('BACKGROUND_DATA_TIME', 'CLOCK')],
        ['reset ', c('RESET_TIME', 'STAMP')],
    ]


def last_run(field, fmt='NUM'):
    """A field of the service's last run, counted from the end of the runs."""
    return fig(fmt, 'NUMBERS', -RUN + getattr(DevKeys, field))


def service():
    empty = guard('G_EMPTY', fig('NUM', 'NUMBERS', 0))
    r = last_run
    return 'Service, last', [
        [empty, 'no run yet'],
        [empty, 'reg ', c('REGISTER_CODE'), ' @', c('REGISTER_TIME', 'CLOCK')],
        ['#', r('RUN_SEQ'), ' @', r('RUN_TIME', 'CLOCK'), ' stage ', r('RUN_STAGE')],
        ['late ', r('RUN_LATE', 'LATE'), ' ev ', r('RUN_EVENT_AGE', 'LATE')],
        ['cur ', r('RUN_CURRENT', 'CODE')],
        ['SH ', r('RUN_SENSOR', 'CODE'), ' n', r('RUN_SENSOR_N')],
        ['AM ', r('RUN_MONITOR', 'CODE'), ' n', r('RUN_MONITOR_N')],
        ['u ', r('RUN_USED'), ' f ', r('RUN_FREE')],
        ['st ', r('RUN_STORE'), ' pr ', r('RUN_PROPERTIES'), ' ', r('RUN_MS'), 'ms'],
        ['face key ', r('RUN_FACE_AGE', 'LATE'), ' old'],
    ]


def runs():
    out = [
        ['reg ', c('REGISTER_CODE'), ' @', c('REGISTER_TIME', 'CLOCK'), ' n ', c('SERVICE_SEEN')],
        ['seen ', c('SERVICE_DELAY', 'LATE'), ' max ', c('SERVICE_DELAY_MAX')],
    ]
    # The last five runs, the oldest first.
    for j in range(5, 0, -1):
        base = -j * RUN
        out.append([fig('CLOCK', 'NUMBERS', base + DevKeys.RUN_TIME), ' ', fig('LATE', 'NUMBERS', base + DevKeys.RUN_LATE),
                    ' ', fig('NUM', 'NUMBERS', base + DevKeys.RUN_SENSOR_N), '/',
                    fig('NUM', 'NUMBERS', base + DevKeys.RUN_MONITOR_N)])
    out.append([fig('TEXT', 'SCREEN_TEXT', 0)])
    return 'Service runs', out


def watchdog():
    p = DevStats
    return 'Watchdog', [
        ['wd try ', fig('NUM', 'PROBES', p.WATCHDOG_TRYING), ' ok ', fig('NUM', 'PROBES', p.WATCHDOG_PASSED), ' n',
         fig('NUM', 'PROBES', p.WATCHDOG_SAMPLES)],
        ['wd @', fig('STAMP', 'PROBES', p.WATCHDOG_TIME)],
        # The collectors' own faults and the last error text: screen 1's until it went (#95).
        ['faults ', c('FAULTS'), ' @', c('FAULT_TIME', 'CLOCK')],
        [fig('TEXT', 'ERROR', 0)],
        [guard('G_EMPTY', fig('TEXT', 'ERROR', 0)), 'no error'],
    ]


def depth():
    return 'Depth, waits', [
        ['dep ', c('DEPTH_CODE', 'CODE'), ' @', c('DEPTH_TIME', 'CLOCK')],
        ['old ', c('DEPTH_OLDEST', 'MIN_AGO'), c('DEPTH_TIME'), ' new ', c('DEPTH_NEWEST', 'SEC_AGO'), c('DEPTH_TIME')],
        ['m ', c('DEPTH_MEMORY', 'SIGNED')],
        # The updates the face waited through under the settings (#78), by what decided: hidden, a
        # settings view on top, and such a view taken as stale (not waited).
        ['wait h', c('WAIT_HIDDEN'), ' v', c('WAIT_VIEW')],
        ['wait stale ', c('WAIT_STALE')],
    ]


def shape():
    """The history's shape at the face's last start or return, the face's last three runs that filled
    minutes behind the cursor (newest first) and the service's last run (#107)."""
    def w(i):
        return [fig('TEXT', 'WORDS', i)]

    def fill(k):
        base = -k * DevRec.FILL

        def f(field, fmt='NUM'):
            return fig(fmt, 'NUMBERS', base + getattr(DevRec, field))
        return ['F ', f('FILL_TIME', 'CLOCK'), ' f', f('FILL_N'), ' ', f('FILL_OLD', 'FLAG'), '-', f('FILL_NEW', 'FLAG'),
                'm']

    def q(field, fmt='NUM'):
        return fig(fmt, 'MORE', getattr(DevRecService, field))
    return 'Shape, fills', [
        [guard('G_EMPTY', fig('TEXT', 'WORDS', 0)), 'no shape yet'],
        w(0), w(1), w(2), w(3),
        fill(1), fill(2), fill(3),
        [guard('G_POSITIVE', q('TIME')), 'B ', q('TIME', 'CLOCK'), ' f', q('FILLED'), ' c', q('CURSOR', 'LATE'), ' t',
         q('ERASURE_COUNT', 'FLAG')],
    ]


def recorder():
    def n(field, fmt='NUM'):
        return fig(fmt, 'NUMBERS', getattr(DevRec, field))
    return 'Recorder', [
        ['run ', n('RUNS'), ' @', n('LAST_RUN', 'CLOCK'), ' g', n('GAVE_WAY')],
        [n('OUTCOME', 'OUTCOME'), ' ', n('RUN_MS'), 'ms lag ', n('LAG')],
        ['rd ', n('ASKED'), '/', n('WALKED'), ' pl ', n('PLACED')],
        ['mx ', n('MOST_WALKED'), ' t ', n('ERASURE_COUNT'), ' f ', n('FILLED')],
        ['wr ', n('WRITES'), ' ', n('WRITE_MS'), 'ms mx ', n('WRITE_MS_MAX')],
        ['fr ', n('FREE'), ' mn ', n('FREE_MIN')],
        ['sk ', n('SKIPPED'), ' er ', n('ERASURES'), ' sw ', n('SWEEPS')],
        ['rb ', n('REBUILDS'), ' u', n('REBUILD_STEPS'), ' ', n('REBUILD_MS'), '/', n('STEP_MS_MAX'), 'ms'],
    ]


def store():
    def n(field, fmt='NUM'):
        return fig(fmt, 'NUMBERS', getattr(DevRec, field))

    def q(field, fmt='NUM'):
        return fig(fmt, 'MORE', getattr(DevRecService, field))
    return 'Store', [
        ['pg ', n('PAGES'), ' ', n('PAGES', 'PAGE_BYTES'), 'B bad ', n('OTHER')],
        ['min ', n('MINUTES'), ' ', n('OLDEST', 'FLAG'), '-', n('NEWEST', 'FLAG'), 'm'],
        ['k ', n('KEEP', 'FLOOR'), ' c ', n('COPY', 'FLOOR')],
        ['o ', n('OFF_SINCE', 'FLOOR'), ' q', n('CLEARED', 'FLAG'), ' w', n('WATCH', 'FLAG'), ' d', n('DENSE', 'FLAG'),
         ' v', n('VERSION', 'FLAG')],
        ['bg ', q('TIME', 'CLOCK'), ' ', q('OUTCOME', 'OUTCOME'), ' ', q('MS')],
        ['bg rd ', q('ASKED'), '/', q('WALKED'), ' pl ', q('PLACED')],
        ['bg wr ', q('WRITTEN'), ' er ', q('ERASED'), ' sk ', q('SKIPPED')],
        ['bg fr ', q('FREE_MIN'), ' ', q('WRITE_MS'), 'ms'],
    ]


def times(label, hist):
    """One part of an update (#79): median / 95th percentile / largest, in ms, and its seconds in all, with
    no unit: a week's figures, four digits each, fill the narrowest screen's line (a Venu Sq 2's)."""
    at = getattr(DevPerf, hist) * DevPerf.FIGS

    def f(field):
        return fig('NUM', 'NUMBERS', at + getattr(DevPerf, field))
    return [label, f('P50'), '/', f('P95'), '/', f('TOP'), ' ', f('SECONDS')]


def counted(hist):
    return fig('NUM', 'NUMBERS', getattr(DevPerf, hist) * DevPerf.FIGS + DevPerf.N)


def awake_times():
    """The awake updates since the reset (#79): how many, how many copied the plot and how many drew it
    again; then the whole update and each part."""
    return 'Awake ms', [
        ['n ', counted('AWAKE'), ' c', counted('COPY'), ' r', counted('REDRAW')],
        times('up ', 'AWAKE'),
        times('ln ', 'LINE'),
        times('cp ', 'COPY'),
        times('rd ', 'REDRAW'),
        times('st ', 'STATS'),
    ]


def low_times():
    """The always-on updates since the reset, and the minutes since it (#79); the whole update; the
    recorder in every update, awake, in always-on or with the display off; the face's recorder's runs.
    (The always-on scene less the recorder had a histogram of its own until the build's memory needed
    its bytes: the recorder takes 0 or 1 ms in most updates, so `up` is close to it.)"""
    return 'Always-on ms', [
        ['n ', counted('LOW'), ' in ', fig('MIN_AGO', 'NUMBERS', DevPerf.RESET), fig('NUM', 'NUMBERS', DevPerf.NOW)],
        times('up ', 'LOW'),
        times('rc ', 'REC'),
        ['runs ', counted('RUNS')],
        times('rn ', 'RUNS'),
    ]


# Each screen with the number it has always had, which the procedure and the notes of the days of
# measurements use: screen 1 (the calls, check A) went in #95 (the memory it took) and is the awake
# update times since #79; screen 13 (the summaries, gone in #95; the log keeps them whole) is the
# history's shape and the runs that filled since #107; 16 is new with #79, and the page counts out of
# 16 since.
NUMBERED = 16
SCREENS = [(1, awake_times()), (2, history('History SH', 'SENSOR')), (3, history('History AM', 'MONITOR')), (4, minutes()),
           (5, display()), (6, low_power()), (7, starts()), (8, saves()), (9, service()), (10, runs()),
           (11, watchdog()), (12, depth()), (13, shape()), (14, recorder()), (15, store()),
           (16, low_times())]


def readable(line):
    """A line as its comment shows it: each figure as {format source[index]}."""
    out = ''
    for item in line:
        if isinstance(item, str):
            out += item
        elif isinstance(item, list):
            out += '[' + G[item[0]] + ' ' + readable([item[1]]) + '] '
        else:
            fmt, rest = divmod(item, 100000)
            src, index = divmod(rest, 1000)
            if index >= 500:
                index -= 1000
            out += '{%s %s[%d]}' % (F[fmt], S[src], index)
    return out.replace('--', '- -')


def write():
    parts = ['<!-- Generated by tools/dev-screens.py: do not edit; edit that and run it (#78). The measurements',
             "     page's screens, one jsonData resource each, loaded for the screen shown (DevScreen). -->",
             '<resources>']
    for i, (number, (title, lines)) in enumerate(SCREENS):
        parts.append('')
        parts.append('    <!-- %d %s' % (number, title))
        for line in lines:
            parts.append('         ' + readable(line))
        parts.append('    -->')
        # The title as the page shows it, its number out of NUMBERED.
        shown = '%d/%d %s' % (number, NUMBERED, title)
        parts.append('    <jsonData id="DevScreen%d">%s</jsonData>' % (
            i + 1, json.dumps([shown] + [encode(line) for line in lines], separators=(',', ':'), ensure_ascii=False)))
    parts.append('')
    parts.append('</resources>')
    return '\n'.join(parts) + '\n'


def check_pages():
    """DevPages declares the formats, sources and guards in this order, and as many screens."""
    src = open(PAGES).read()
    bad = []
    if not re.search(r'const GUARD = %d;' % GUARD, src):
        bad.append('DevPages.GUARD is not %d' % GUARD)
    for names in (F, S, G):
        want = [(n if n.startswith('G_') else (('F_' if names is F else 'S_') + n)) for n in names]
        decl = re.search(r'enum\s*\{([^}]*' + re.escape(want[0]) + r'[^}]*)\}', src)
        declared = [x.strip().split('=')[0].strip() for x in re.sub(r'//[^\n]*', '', decl.group(1)).split(',')
                    if x.strip()] if decl else []
        if declared != want:
            bad.append('DevPages declares %s, this writes %s' % (declared, want))
    pages = re.search(r'enum\s*\{\s*(AWAKE_TIMES,.*?),\s*COUNT\s*\}', src, re.S)
    if pages is None or len(SCREENS) != len(re.findall(r'[A-Z_]+', pages.group(1))):
        bad.append('DevPages has another number of screens than the %d written here' % len(SCREENS))
    return bad


def main():
    bad = check_pages()
    text = write()
    if '--check' in sys.argv[1:]:
        have = open(OUT).read() if os.path.exists(OUT) else ''
        if have != text:
            bad.append('%s is not what tools/dev-screens.py writes: run it' % OUT)
        if bad:
            for b in bad:
                print('dev-screens: ' + b)
            return 1
        print('The measurements page\'s screens are up to date (%d screens).' % len(SCREENS))
        return 0
    if bad:
        for b in bad:
            print('dev-screens: ' + b)
        return 1
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, 'w') as f:
        f.write(text)
    print('Wrote %s (%d screens).' % (OUT, len(SCREENS)))
    return 0


if __name__ == '__main__':
    sys.exit(main())
