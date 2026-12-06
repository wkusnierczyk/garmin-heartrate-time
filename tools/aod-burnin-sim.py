#!/usr/bin/env python3
"""The face-geometry burn-in simulation of the always-on scene (DESIGN.md §14.2, #19, #67).

Draws the always-on scene of every minute of a day, in 12 and in 24 hours, on the 416 x 416
screen of the epix Pro (Gen 2) 47 mm, and reports for each scene: the share of the round
screen's pixels that are lit (any non-black, and brighter than 24 of 255), the luminance
share (the grey summed against an all-white screen), the longest run of minutes any pixel
stays lit, and how many lit pixels fall outside the masked box. The burn-in protector's
limits, read strictly as §14.2 does: 10 % of the pixels, and no pixel lit 3 minutes.

It is a reconstruction, not the check of record: that is the Connect IQ simulator's heat map
and the wrist (DESIGN.md §20, item 16).

The scene (the owner's pick, 2026-12-04, #67) is the same in every layout and both editions:
the time over the heart rate, AM or PM after the time, a heart before the heart rate, in
#A8A8A8, centred on the screen, under the checkerboard; no BPM after the heart rate since #91
(owner, 2026-12-06). LowPowerTest checks that the face draws
the same block in every layout, so one simulation covers them all.

What it is drawn from:
  - the face's own bitmap fonts at 416 (resources-round-416x416/fonts, the files fonts.xml names
    for AlwaysOnFigures and AlwaysOnLabels) and its mask bitmap (resources/drawables/checker.png),
    read as files;
  - the measures the face itself takes of those fonts, and a few cases of the block as the face
    draws it, from tools/aod-geometry-416.txt: the output of the one-off unit test
    tools/aod-geometry-dump.mc, run in the Connect IQ simulator on epix2pro47mm; how to refresh
    it is in that file's header;
  - AlwaysOn.ops and AlwaysOn.box, and Heart.outline, ported below (a few lines each), so that
    every minute's block is worked out; before anything is simulated, the port must give the
    dumped cases exactly (every text's position, the heart's polygon, the mask's box), or the
    script stops;
  - the heart filled with anti-aliasing, as the face fills it: its coverage, sampled 4 x 4 a
    pixel, with any covered pixel counted as lit;
  - heart rates: a plausible day (52 bpm at night, about 75 by day, a run to 165 at 18:00); the
    rate that lights the most pixels, held all day; and no reading ("--") all day.

The mask is tiled as Face.maskAt tiles it (Scene.checkerOrigin), from checker.png itself.
A calibration run without the mask must show pixels lit all day, or the check proves nothing.

Needs Python 3 with numpy and Pillow (pip install numpy pillow). A few seconds a scene, about a
minute for the offsets.

    python3 tools/aod-burnin-sim.py            # every scene
    python3 tools/aod-burnin-sim.py --quick    # the plausible day in 12 hours only
"""
import math
import re
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
W = H = 416
GREY = 0xA8          # Colours.ALWAYS_ON
PAD = 2              # Face.MASK_PAD
JUSTIFY_RIGHT, JUSTIFY_CENTER, JUSTIFY_LEFT = 0, 1, 2   # Graphics.TEXT_JUSTIFY_*

# Heart.mc
HEART_STEPS = 16
HEART_TIP = 0.8


def read_geometry(path):
    g = {'cases': []}
    case = None
    for line in path.read_text().splitlines():
        f = line.split()
        if not f or f[0] != 'AOD':
            continue
        if f[1] == 'screen':
            g['screen'] = tuple(map(int, f[2:4]))
        elif f[1] == 'fonts':
            g['fig_asc'], g['fig_h'], g['lab_asc'], g['lab_h'] = map(int, f[2:6])
        elif f[1] == 'measures':
            v = f[2:]
            keys = ['em', 'cap', 'cell', 'colon', 'dash', 'am', 'pm', 'gapLines', 'gapLabels', 'heartGap',
                    'heartH', 'heartW', 'digitRight', 'leftA', 'leftP']
            g['m'] = {k: int(x) for k, x in zip(keys, v)}
            g['m']['heartUnit'] = float(v[15])
            g['m']['digits'] = list(map(int, v[16:26]))
        elif f[1] == 'case':
            case = {'time': f[2], 'meridiem': None if f[3] == '-' else f[3], 'rate': f[4],
                    'box': tuple(map(int, f[5:9])), 'texts': [], 'heart': None}
            g['cases'].append(case)
        elif f[1] == 'text':
            case['texts'].append((f[2], int(f[3]), int(f[4]), int(f[5]), f[6]))
        elif f[1] == 'heart':
            v = list(map(float, f[2:]))
            case['heart'] = list(zip(v[0::2], v[1::2]))
        elif f[1] == 'memory':
            g['memory'] = int(f[2])
    return g


GEO = read_geometry(ROOT / 'tools' / 'aod-geometry-416.txt')
M = GEO['m']


def font_file(font_id):
    """The bitmap fonts.xml names for an id at 416: a rename of the files needs no change here."""
    xml = (ROOT / 'resources-round-416x416' / 'fonts' / 'fonts.xml').read_text()
    m = re.search(rf'<font\s+id="{font_id}"\s+filename="([^"]+)\.fnt"', xml)
    if not m:
        sys.exit(f"resources-round-416x416/fonts/fonts.xml names no {font_id}")
    return m.group(1)


def load_font(name):
    d = ROOT / 'resources-round-416x416' / 'fonts'
    atlas = np.asarray(Image.open(d / (name + '.png')).convert('RGBA'))[:, :, 3].astype(np.float64) / 255.0
    chars = {}
    for line in (d / (name + '.fnt')).read_text().splitlines():
        if line.startswith('char '):
            f = dict(kv.split('=') for kv in line.split()[1:])
            chars[chr(int(f['id']))] = {k: int(v) for k, v in f.items()}
    return atlas, chars


FONTS = {'figure': load_font(font_file('AlwaysOnFigures')), 'label': load_font(font_file('AlwaysOnLabels'))}


def width(font, s):
    return sum(FONTS[font][1][c]['xadvance'] for c in s)


def draw_text(img, font, x, top, s, justify):
    atlas, chars = FONTS[font]
    w = width(font, s)
    if justify == JUSTIFY_CENTER:
        x -= w // 2
    elif justify == JUSTIFY_RIGHT:
        x -= w
    for c in s:
        g = chars[c]
        a = atlas[g['y']:g['y'] + g['height'], g['x']:g['x'] + g['width']]
        x0, y0 = x + g['xoffset'], top + g['yoffset']
        region = img[y0:y0 + g['height'], x0:x0 + g['width']]
        np.maximum(region, GREY * a, out=region)
        x += g['xadvance']


# --------------------------------------------------------------- AlwaysOn and Heart, ported

def is_digit(c):
    return '0' <= c <= '9'


def text_width(s, other):
    return sum(M['cell'] if is_digit(c) else other for c in s)


def lead_of(d):
    return M['cell'] // 2 - M['digits'][d] // 2


def lead(s):
    return lead_of(int(s[0])) if is_digit(s[0]) else 0


def figures_widest(twelve, one_digit_hour, three_digit_rate):
    any_first = min(lead_of(d) for d in range(1, 10))
    if twelve and one_digit_hour:
        time = 3 * M['cell'] + M['colon'] - any_first
    else:
        first = lead_of(1) if twelve else min(lead_of(0), lead_of(1), lead_of(2))
        time = 4 * M['cell'] + M['colon'] - first
    rate = ((3 * M['cell'] - min(lead_of(1), lead_of(2))) if three_digit_rate else (2 * M['cell'] - any_first)) \
        + M['heartGap'] + M['heartW']
    return max(time, rate)


def labels_right():
    return max(M['am'] - M['leftA'], M['pm'] - M['leftP'])


def widest(twelve, one_digit_hour, three_digit_rate):
    figures = figures_widest(twelve, one_digit_hour, three_digit_rate)
    return figures - M['digitRight'] + M['gapLabels'] + labels_right() if twelve else figures


def ops(cx, cy, time, meridiem, rate):
    """AlwaysOn.ops: [(kind, role, text, x, base)], placed by the widest form of the clock mode and,
    in 12 hours, of the hour's number of digits, and of the heart rate's class; Monkey C's integer
    division truncates, and every value it divides here is positive."""
    form = (meridiem is not None, len(time) == 4, len(rate) == 3)
    right = cx - widest(*form) // 2 + figures_widest(*form)
    column = right - M['digitRight'] + M['gapLabels']
    time_w, rate_w = text_width(time, M['colon']), text_width(rate, M['dash'])
    base = cy - (2 * M['cap'] + M['gapLines']) // 2 + M['cap']
    rate_base = base + M['gapLines'] + M['cap']
    rate_x = right - rate_w
    out = [('cells', 'time', time, right - time_w, base)]
    if meridiem is not None:
        out.append(('text', 'meridiem', meridiem, column - (M['leftA'] if meridiem == 'AM' else M['leftP']), base))
    out.append(('heart', 'heart', '', rate_x + lead(rate) - M['heartGap'] - M['heartW'] // 2,
                rate_base - M['cap'] // 2 + M['heartH'] // 2))
    out.append(('cells', 'rate', rate, rate_x, rate_base))
    return out


def box(the_ops):
    """AlwaysOn.box, padded by PAD."""
    xs, ys = [], []
    for kind, role, text, x, base in the_ops:
        if kind == 'heart':
            xs += [x - M['heartW'] // 2, x - M['heartW'] // 2 + M['heartW']]
            ys += [base - M['heartH'], base]
            continue
        if kind == 'cells':
            xs += [x + lead(text), x + text_width(text, M['colon'] if role == 'time' else M['dash'])]
            asc, h = GEO['fig_asc'], GEO['fig_h']
        else:
            xs += [x, x + {'AM': M['am'], 'PM': M['pm']}[text]]
            asc, h = GEO['lab_asc'], GEO['lab_h']
        ys += [base - asc, base - asc + h]
    return (min(xs) - PAD, min(ys) - PAD, max(xs) - min(xs) + 2 * PAD, max(ys) - min(ys) + 2 * PAD)


def heart_outline(x, y, hs):
    pts = [None] * (2 * HEART_STEPS)
    for i in range(HEART_STEPS):
        t = i / HEART_STEPS
        u = 1.0 - t
        bx = 3.0 * u * u * t * -1.5 + 3.0 * u * t * t * -0.6
        by = u * u * u * 0.8 + 3.0 * u * u * t * -0.2 + 3.0 * u * t * t * -1.25 + t * t * t * -0.45
        pts[i] = (x + bx * hs, y + by * hs)
        s = 1.0 - t
        v = 1.0 - s
        mx = 3.0 * v * v * s * 1.5 + 3.0 * v * s * s * 0.6
        my = v * v * v * 0.8 + 3.0 * v * v * s * -0.2 + 3.0 * v * s * s * -1.25 + s * s * s * -0.45
        pts[HEART_STEPS + i] = (x + mx * hs, y + my * hs)
    return pts


def texts_of(the_ops):
    """What Face.drawAlwaysOn draws: (role, x, top, justify, text), the figures a character at a
    time, each centred in its cell (LineLayout.centres)."""
    out = []
    for kind, role, text, x, base in the_ops:
        if kind == 'cells':
            other = M['colon'] if role == 'time' else M['dash']
            for c in text:
                w = M['cell'] if is_digit(c) else other
                out.append(('figure', x + w // 2, base - GEO['fig_asc'], JUSTIFY_CENTER, c))
                x += w
        elif kind == 'text':
            out.append(('label', x, base - GEO['lab_asc'], JUSTIFY_LEFT, text))
    return out


def heart_of(the_ops):
    x, base = next((x, base) for kind, _, _, x, base in the_ops if kind == 'heart')
    hs = M['heartUnit']
    return heart_outline(float(x), base - HEART_TIP * hs, hs)


def check_port():
    """The port must give what the face drew for every dumped case, exactly."""
    sw, sh = GEO['screen']
    bad = []
    for c in GEO['cases']:
        o = ops(sw // 2, sh // 2, c['time'], c['meridiem'], c['rate'])
        if box(o) != c['box']:
            bad.append(f"{c['time']} {c['rate']}: box {box(o)} for the face's {c['box']}")
        if texts_of(o) != c['texts']:
            bad.append(f"{c['time']} {c['rate']}: texts {texts_of(o)} for the face's {c['texts']}")
        if max(abs(a - b) for p, q in zip(heart_of(o), c['heart']) for a, b in zip(p, q)) > 0.01:
            bad.append(f"{c['time']} {c['rate']}: the heart's polygon differs")
    if bad or not GEO['cases']:
        sys.exit("the port does not draw what the face drew:\n  " + "\n  ".join(bad or ['no cases dumped']))


SS = 4   # the heart's coverage, sampled SS x SS a pixel


def draw_heart(img, pts):
    xs, ys = [p[0] for p in pts], [p[1] for p in pts]
    x0, y0 = int(math.floor(min(xs))), int(math.floor(min(ys)))
    x1, y1 = int(math.ceil(max(xs))) + 1, int(math.ceil(max(ys))) + 1
    mask = Image.new('L', ((x1 - x0) * SS, (y1 - y0) * SS), 0)
    ImageDraw.Draw(mask).polygon([((x - x0) * SS, (y - y0) * SS) for x, y in pts], fill=255)
    cover = np.asarray(mask, dtype=np.float64).reshape(y1 - y0, SS, x1 - x0, SS).mean(axis=(1, 3)) / 255.0
    region = img[y0:y1, x0:x1]
    np.maximum(region, GREY * cover, out=region)


def draw_block(img, time, meridiem, rate):
    o = ops(W // 2, H // 2, time, meridiem, rate)
    for font, x, top, justify, s in texts_of(o):
        draw_text(img, font, x, top, s, justify)
    draw_heart(img, heart_of(o))
    return box(o)


# ------------------------------------------------------------------------------- the data

def hr_day(t):
    m = t % 1440
    if m < 6 * 60 + 30:
        return int(round(52 + 4 * math.sin(m / 37.0)))
    if m < 18 * 60:
        return int(round(74 + 10 * math.sin(m / 23.0) + 6 * math.sin(m / 7.0)))
    if m < 19 * 60:
        return int(round(150 + 15 * math.sin(m / 5.0)))
    return int(round(68 + 6 * math.sin(m / 11.0)))


def heaviest_rate():
    """The heart rate from 100 to 229 whose digits light the most pixels at 416."""
    def lit(rate):
        img = np.zeros((H, W))
        draw_text(img, 'figure', 0, 0, rate, JUSTIFY_LEFT)
        return int((img > 0).sum())
    return max((str(r) for r in range(100, 230)), key=lit)


# ------------------------------------------------------------------------------- the mask

CHECKER = np.asarray(Image.open(ROOT / 'resources' / 'drawables' / 'checker.png').convert('RGBA'))[:, :, 3] > 0


def mask(img, b, minute):
    """Face.maskAt: checker.png tiled from (Scene.checkerOrigin, box.y), clipped to the box."""
    x, y, w, h = b
    ox = x - (x + y + minute + 1) % 2
    ys, xs = np.arange(max(y, 0), min(y + h, H)), np.arange(max(x, 0), min(x + w, W))
    black = CHECKER[np.ix_((ys - y) % CHECKER.shape[0], (xs - ox) % CHECKER.shape[1])]
    img[ys[0]:ys[-1] + 1, xs[0]:xs[-1] + 1][black] = 0


YY, XX = np.mgrid[0:H, 0:W]
ROUND = (XX + 0.5 - W / 2.0) ** 2 + (YY + 0.5 - H / 2.0) ** 2 <= (W / 2.0) ** 2
N_ROUND = int(ROUND.sum())


def clock(minute_of_day, is24):
    hour, minute = divmod(minute_of_day, 60)
    if is24:
        return '%02d:%02d' % (hour, minute), None
    return '%d:%02d' % (hour % 12 or 12, minute), ('AM' if hour < 12 else 'PM')


def run(name, rate_of, is24, masked=True, start=10 * 60 + 42):
    epoch = 29_000_000 // 1440 * 1440
    run_len = np.zeros((H, W), dtype=np.int32)
    longest, lit_max, lit24_max, lum_max, lit_min, outside = 0, 0.0, 0.0, 0.0, 1.0, 0
    for i in range(1440):
        now = epoch + start + i
        time, meridiem = clock(now % 1440, is24)
        img = np.zeros((H, W))
        b = draw_block(img, time, meridiem, rate_of(now))
        covered = np.zeros((H, W), dtype=bool)
        covered[max(b[1], 0):b[1] + b[3], max(b[0], 0):b[0] + b[2]] = True
        outside += int(((img > 0) & ~covered).sum())
        if masked:
            mask(img, b, now)
        lit = img > 0
        run_len = np.where(lit, run_len + 1, 0)
        longest = max(longest, int(run_len.max()))
        share = lit[ROUND].sum() / N_ROUND
        lit_max, lit_min = max(lit_max, share), min(lit_min, share)
        lit24_max = max(lit24_max, (img > 24)[ROUND].sum() / N_ROUND)
        lum_max = max(lum_max, img[ROUND].sum() / (255.0 * N_ROUND))
    verdict = 'FAILS' if lit_max > 0.10 or longest >= 3 or outside else 'ok'
    print(f"{name:<44} lit {100 * lit_min:5.2f} to {100 * lit_max:5.2f} % (>24: {100 * lit24_max:5.2f} %)  "
          f"luminance {100 * lum_max:5.2f} %  longest {longest:4d} min  outside {outside}  {verdict}", flush=True)


def ink_offset(time, meridiem, rate):
    """How far the ink of a block stands right of the screen's centre (px; negative: left)."""
    img = np.zeros((H, W))
    draw_block(img, time, meridiem, rate)
    xs = np.nonzero((img >= GREY / 2).any(axis=0))[0]
    return (xs[0] + xs[-1] + 1) / 2.0 - W / 2.0


# Heart rates with every first and last digit, which set the ink's ends (#91: on a 24-hour watch
# nothing follows the figures, so the last digits' ink is the block's right end).
OFFSET_RATES = ['--'] + [str(r) for r in list(range(10, 100)) + list(range(100, 110)) + list(range(200, 210))
                         + list(range(250, 255))]


def offsets(is24):
    """The block stands still and is centred on its widest form: how far off the centre its ink
    is, by the hour's number of digits and the heart rate's (no reading, two, three), from the
    furthest left to the furthest right over every minute of a day and every heart rate's first
    and last digit; and over a plausible day."""
    worst = {}
    for minute in range(1440):
        time, meridiem = clock(minute, is24)
        for rate in OFFSET_RATES:
            key = (len(time) - 3, 'no reading' if rate == '--' else f"{len(rate)} digits")
            off = ink_offset(time, meridiem, rate)
            case = f"{time}{' ' + meridiem if meridiem else ''}, {rate}"
            lo, hi = worst.get(key, ((off, case), (off, case)))
            worst[key] = (min(lo, (off, case)), max(hi, (off, case)))
    for (hour, rate), ((lo, lcase), (hi, hcase)) in sorted(worst.items()):
        print(f"{'24' if is24 else '12'} h, {hour}-digit hour, heart rate {rate}: {lo:+.1f} px ({lcase}) "
              f"to {hi:+.1f} px ({hcase})")
    day = [abs(ink_offset(*clock(m, is24), str(hr_day(m)))) for m in range(0, 1440, 7)]
    over = sum(o > 10 for o in day) / len(day)
    print(f"{'24' if is24 else '12'} h, a plausible day: {min(day):.1f} to {max(day):.1f} px off, "
          f"{100 * over:.0f} % of it more than 10 px", flush=True)


if __name__ == '__main__':
    check_port()
    heavy = heaviest_rate()
    print(f"round screen: {N_ROUND} pixels; limits 10 % ({N_ROUND // 10}) and under 3 minutes")
    print(f"the face's block reproduced for {len(GEO['cases'])} dumped cases; the heaviest heart rate: {heavy}")
    scenes = [('a plausible day', lambda t: str(hr_day(t))), (f'{heavy} bpm all day', lambda t: heavy),
              ('no reading (--) all day', lambda t: '--')]
    for is24 in ((False,) if '--quick' in sys.argv else (False, True)):
        for name, rate_of in (scenes[:1] if '--quick' in sys.argv else scenes):
            run(f"{'24' if is24 else '12'} h, {name}", rate_of, is24)
    if '--quick' not in sys.argv:
        offsets(False)
        offsets(True)
    print("calibration, without the mask (must not pass):")
    run("12 h, a plausible day, unmasked", scenes[0][1], False, masked=False)
