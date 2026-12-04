#!/usr/bin/env python3
"""The face-geometry burn-in simulation of the always-on scene (DESIGN.md §14.2, #19).

Draws the always-on scene of every minute of a day, in 12 and in 24 hours, on the 416 x 416
screen of the epix Pro (Gen 2) 47 mm, and reports for each scene: the share of the round
screen's pixels that are lit (any non-black, and brighter than 24 of 255), the luminance
share (the grey summed against an all-white screen), the longest run of minutes any pixel
stays lit, and how many lit pixels fall outside every masked box. The burn-in protector's
limits, read strictly as §14.2 does: 10 % of the pixels, and no pixel lit 3 minutes.

It is a reconstruction, not the check of record: that is the Connect IQ simulator's heat map
and the wrist (DESIGN.md §20, item 16).

What it is drawn from:
  - the face's own bitmap fonts at 416 (resources-round-416x416/fonts) and its mask bitmap
    (resources/drawables/checker.png), read as files;
  - the geometry the face itself computes, from tools/aod-geometry-416.txt: the strokes, the
    fonts' ascents and heights, the frame of each layout with low/avg/high off (Premium's
    default) and on (Lite's), the texts Face.drawOps draws for the always-on line, and the
    mask's boxes from LineLayout.lowPowerBox and Timeline.lowPowerBox (padded by Face's
    MASK_PAD). That file is the output of the one-off unit test tools/aod-geometry-dump.mc,
    run in the Connect IQ simulator on epix2pro47mm; how to refresh it is in that file's
    header. The time box is therefore the face's own, not recomputed here;
  - the plot as TimelineDraw.centreLowPower / gaugeLowPower and DistributionDraw.lowPower
    draw it, ported below (a few lines each): the curve's points, a 3 px line through them
    with a 1 px anti-aliased fringe counted as lit, each run's 3 x 3 square, the 1 px
    #2A2A2A baseline or base arc, the distribution's stepped outline;
  - made-up heart rates: a plausible day (52 bpm at night, about 75 by day, a run to 165 at
    18:00), and worst cases for the line's length, buckets alternating 45 and 185.

The mask is tiled as Face.maskAt tiles it (Scene.checkerOrigin), from checker.png itself.
A calibration run without the mask must show pixels lit all day, or the check proves nothing.

Needs Python 3 with numpy and Pillow (pip install numpy pillow). About ten seconds a scene.

    python3 tools/aod-burnin-sim.py            # every scene
    python3 tools/aod-burnin-sim.py --quick    # Lite's plausible day only
"""
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
W = H = 416
GREY = 0x8A          # Colours.ALWAYS_ON
BASE_GREY = 0x2A     # Colours.BASELINE_AOD
START = 0.75 * math.pi
SWEEP = 1.5 * math.pi
LITE, PREMIUM = 1, 0     # the dump's low/avg/high flag: on in Lite, off by default in Premium
CENTRE, GAUGE = 0, 1


def read_geometry(path):
    g = {'frames': {}, 'cases': {}}
    case = None
    for line in path.read_text().splitlines():
        f = line.split()
        if not f or f[0] != 'AOD':
            continue
        if f[1] == 'stroke':
            g['pen'], g['side'], g['inset'] = map(int, f[2:5])
        elif f[1] == 'fonts':
            g['time_asc'], g['time_h'], g['label_asc'], g['label_h'] = map(int, f[2:6])
        elif f[1] == 'frame':
            v = list(map(int, f[2:]))
            g['frames'][(v[0], v[1])] = dict(
                width=v[2], height=v[3], cx=v[4], cy=v[5], lineBase=v[6], lineLabelBase=v[7],
                plotX=v[8], plotY=v[9], plotW=v[10], plotH=v[11], gaugeR=v[12], gaugeD=v[13],
                plotBox=tuple(v[14:18]), gauge=v[1] == GAUGE)
        elif f[1] == 'case':
            stats, layout, length, clock = map(int, f[2:6])
            case = {'box': tuple(map(int, f[6:10])), 'texts': []}
            g['cases'][(stats, layout, length, clock)] = case
        elif f[1] == 'text':
            case['texts'].append((f[2], int(f[3]), int(f[4]), int(f[5]), f[6]))
    return g


GEO = read_geometry(ROOT / 'tools' / 'aod-geometry-416.txt')
PEN, SIDE, INSET = GEO['pen'], GEO['side'], GEO['inset']
JUSTIFY_RIGHT, JUSTIFY_CENTER = 0, 1   # Graphics.TEXT_JUSTIFY_*


def load_font(name):
    d = ROOT / 'resources-round-416x416' / 'fonts'
    atlas = np.asarray(Image.open(d / (name + '.png')).convert('RGBA'))[:, :, 3].astype(np.float64) / 255.0
    chars = {}
    for line in (d / (name + '.fnt')).read_text().splitlines():
        if line.startswith('char '):
            f = dict(kv.split('=') for kv in line.split()[1:])
            chars[chr(int(f['id']))] = {k: int(v) for k, v in f.items()}
    return atlas, chars


FONTS = {'time': load_font('SairaSemiCondensed-SemiBold-52'), 'label': load_font('SairaSemiCondensed-Medium-26')}


def draw_text(img, font, x, top, s, justify):
    atlas, chars = font
    width = sum(chars[c]['xadvance'] for c in s)
    if justify == JUSTIFY_CENTER:
        x -= width // 2
    elif justify == JUSTIFY_RIGHT:
        x -= width
    for c in s:
        g = chars[c]
        a = atlas[g['y']:g['y'] + g['height'], g['x']:g['x'] + g['width']]
        x0, y0 = x + g['xoffset'], top + g['yoffset']
        region = img[y0:y0 + g['height'], x0:x0 + g['width']]
        np.maximum(region, GREY * a, out=region)
        x += g['xadvance']


def draw_time(img, stats, layout, hour, minute, is24):
    """The always-on line at the positions the face drew the dump's sample in: the cells do not
    depend on which digits are shown (LineLayout), only on how many, so each character of this
    time goes where the sample's character of the same index went. Returns the face's box."""
    if is24:
        text, meridiem = '%02d:%02d' % (hour, minute), None
    else:
        text, meridiem = '%d:%02d' % (hour % 12 or 12, minute), ('AM' if hour < 12 else 'PM')
    case = GEO['cases'][(stats, layout, len(text), 24 if is24 else 12)]
    times = [t for t in case['texts'] if t[0] == 'time']
    labels = [t for t in case['texts'] if t[0] == 'label']
    for (_, x, top, justify, _), c in zip(times, text):
        draw_text(img, FONTS['time'], x, top, c, justify)
    if meridiem is not None:
        _, x, top, justify, _ = labels[0]
        draw_text(img, FONTS['label'], x, top, meridiem, justify)
    return case['box']


YY, XX = np.mgrid[0:H, 0:W]
PX, PY = XX + 0.5, YY + 0.5


def draw_segment(img, x0, y0, x1, y1, pen, grey):
    lo_x, hi_x = max(int(min(x0, x1) - pen - 2), 0), min(int(max(x0, x1) + pen + 2), W - 1)
    lo_y, hi_y = max(int(min(y0, y1) - pen - 2), 0), min(int(max(y0, y1) + pen + 2), H - 1)
    px, py = PX[lo_y:hi_y + 1, lo_x:hi_x + 1], PY[lo_y:hi_y + 1, lo_x:hi_x + 1]
    dx, dy = x1 - x0, y1 - y0
    ll = dx * dx + dy * dy
    t = np.zeros_like(px) if ll == 0 else np.clip(((px - x0) * dx + (py - y0) * dy) / ll, 0, 1)
    d = np.hypot(px - (x0 + t * dx), py - (y0 + t * dy))
    region = img[lo_y:hi_y + 1, lo_x:hi_x + 1]
    np.maximum(region, grey * np.clip(pen / 2.0 + 0.5 - d, 0, 1), out=region)


def fill_rect(img, x, y, w, h, grey):
    region = img[max(y, 0):y + h, max(x, 0):x + w]
    np.maximum(region, grey, out=region)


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


def alternating(length):
    return lambda t: 45 if (t // length) % 2 == 0 else 185


def bucket_means(hr, now, n, length):
    end = (now // length + 1) * length
    start = end - n * length
    means = []
    for k in range(n):
        vals = [hr(t) for t in range(start + k * length, start + (k + 1) * length) if t <= now]
        means.append(int(round(sum(vals) / len(vals))) if vals else 0)
    return means


def scale(lowest, highest):
    lo, hi = (lowest // 10) * 10, ((highest + 9) // 10) * 10
    return lo, (lo + 40 if hi - lo < 40 else hi)


def line(img, pts):
    prev = None
    for p in pts:
        if p is None:
            prev = None
            continue
        if prev is not None:
            draw_segment(img, prev[0], prev[1], p[0], p[1], PEN, GREY)
        else:
            fill_rect(img, int(round(p[0] - SIDE / 2.0)), int(round(p[1] - SIDE / 2.0)), SIDE, SIDE, GREY)
        prev = p


def timeline(img, f, means):
    vals = [v for v in means if v]
    lo, hi = scale(min(vals), max(vals))
    n = len(means)
    if f['gauge']:
        r0 = f['gaugeR']
        for i in range(20000):
            a = START + SWEEP * i / 19999
            x, y = int(round(f['cx'] + r0 * math.cos(a))), int(round(f['cy'] + r0 * math.sin(a)))
            img[y, x] = max(img[y, x], BASE_GREY)
        pts = []
        for k, v in enumerate(means):
            if not v:
                pts.append(None)
                continue
            a = START + (k + 0.5) * SWEEP / n
            r = r0 - INSET - (v - lo) * (f['gaugeD'] - INSET) / (hi - lo)
            pts.append((f['cx'] + r * math.cos(a), f['cy'] + r * math.sin(a)))
    else:
        x, y, w, h = f['plotX'], f['plotY'], f['plotW'], f['plotH']
        fill_rect(img, x, y + h, w, 1, BASE_GREY)
        pts = [None if not v else (x + (k + 0.5) * w / n, y + h - (v - lo) * h / (hi - lo))
               for k, v in enumerate(means)]
    line(img, pts)


ZONES = [98, 117, 137, 156, 176, 195]   # a profile whose maximum is 195


def distribution(img, f, hr, now, zones):
    x, y, w, h = f['plotX'], f['plotY'], f['plotW'], f['plotH']
    base = y + h
    fill_rect(img, x, base, w, 1, BASE_GREY)
    limits = [40] + ZONES if zones else list(range(40, ((ZONES[5] + 9) // 10) * 10 + 1, 10))
    nb = len(limits) - 1
    mins = [0] * nb
    for t in range(now - 1439, now + 1):
        v = hr(t)
        k = next((j for j in range(nb) if limits[j] <= v < limits[j + 1]), 0 if v < limits[0] else nb - 1)
        mins[k] += 1
    most = max(mins)

    def edge(k):
        return x + (2 * k * w + nb) // (2 * nb)

    def height(c):
        return 0 if c <= 0 else max(1, (2 * c * h + most) // (2 * most))

    half, prev = PEN // 2, base
    for k in range(nb + 1):
        xk = edge(k)
        yk = base - height(mins[k]) if k < nb else base
        if yk != prev:
            fill_rect(img, xk - half, min(yk, prev) - half, PEN, abs(yk - prev) + PEN, GREY)
        if k < nb:
            fill_rect(img, xk - half, yk - half, edge(k + 1) - xk + PEN, PEN, GREY)
        prev = yk


# ------------------------------------------------------------------------------- the mask

CHECKER = np.asarray(Image.open(ROOT / 'resources' / 'drawables' / 'checker.png').convert('RGBA'))[:, :, 3] > 0


def mask(img, box, minute):
    """Face.maskAt: checker.png tiled from (Scene.checkerOrigin, box.y), clipped to the box."""
    x, y, w, h = box
    ox = x - (x + y + minute + 1) % 2
    ys, xs = np.arange(max(y, 0), min(y + h, H)), np.arange(max(x, 0), min(x + w, W))
    black = CHECKER[np.ix_((ys - y) % CHECKER.shape[0], (xs - ox) % CHECKER.shape[1])]
    img[ys[0]:ys[-1] + 1, xs[0]:xs[-1] + 1][black] = 0


ROUND = (PX - W / 2.0) ** 2 + (PY - H / 2.0) ** 2 <= (W / 2.0) ** 2
N_ROUND = int(ROUND.sum())


def run(name, stats, layout, plot, hr, is24, masked=True, start=10 * 60 + 42):
    f = GEO['frames'][(stats, layout)]
    epoch = 29_000_000 // 1440 * 1440
    run_len = np.zeros((H, W), dtype=np.int32)
    longest, lit_max, lit24_max, lum_max, lit_min, outside = 0, 0.0, 0.0, 0.0, 1.0, 0
    for i in range(1440):
        now = epoch + start + i
        img = np.zeros((H, W))
        if plot == 'day':
            timeline(img, f, bucket_means(hr, now, 96, 15))
        elif plot == 'week':
            timeline(img, f, bucket_means(hr, now, 168, 60))
        elif plot == 'hour':
            timeline(img, f, bucket_means(hr, now, 60, 1))
        else:
            distribution(img, f, hr, now, plot == 'zones')
        tbox = draw_time(img, stats, layout, (now % 1440) // 60, now % 60, is24)
        boxes = [f['plotBox']] if f['gauge'] else [tbox, f['plotBox']]
        covered = np.zeros((H, W), dtype=bool)
        for (x, y, w, h) in boxes:
            covered[max(y, 0):y + h, max(x, 0):x + w] = True
        outside += int(((img > 0) & ~covered).sum())
        if masked:
            for b in boxes:
                mask(img, b, now)
        lit = img > 0
        run_len = np.where(lit, run_len + 1, 0)
        longest = max(longest, int(run_len.max()))
        share = lit[ROUND].sum() / N_ROUND
        lit_max, lit_min = max(lit_max, share), min(lit_min, share)
        lit24_max = max(lit24_max, (img > 24)[ROUND].sum() / N_ROUND)
        lum_max = max(lum_max, img[ROUND].sum() / (255.0 * N_ROUND))
    verdict = 'FAILS' if lit_max > 0.10 or longest >= 3 or outside else 'ok'
    print(f"{name:<66} lit {100 * lit_min:5.2f} to {100 * lit_max:5.2f} % (>24: {100 * lit24_max:5.2f} %)  "
          f"luminance {100 * lum_max:5.2f} %  longest {longest:4d} min  outside {outside}  {verdict}", flush=True)


SCENES = [
    # name, low/avg/high, layout, plot, heart rates
    ('Lite: timeline as the gauge, last 24 h', LITE, GAUGE, 'day', hr_day),
    ('Lite: the same, buckets alternating 45/185', LITE, GAUGE, 'day', alternating(15)),
    ('Lite: distribution, 10 bpm', LITE, CENTRE, 'bpm10', hr_day),
    ('Lite: distribution, zones', LITE, CENTRE, 'zones', hr_day),
    ('Lite: distribution, 10 bpm, alternating', LITE, CENTRE, 'bpm10', alternating(15)),
    ('Premium: timeline in the centre, last 24 h', PREMIUM, CENTRE, 'day', hr_day),
    ('Premium: timeline in the centre, week', PREMIUM, CENTRE, 'week', hr_day),
    ('Premium: timeline in the centre, hour', PREMIUM, CENTRE, 'hour', hr_day),
    ('Premium: distribution, 10 bpm', PREMIUM, CENTRE, 'bpm10', hr_day),
    ('Premium: timeline in the centre, last 24 h, alternating per bucket', PREMIUM, CENTRE, 'day', alternating(15)),
    ('Premium: timeline in the centre, week, alternating per bucket', PREMIUM, CENTRE, 'week', alternating(60)),
    ('Premium: timeline in the centre, hour, alternating per minute', PREMIUM, CENTRE, 'hour', alternating(1)),
    ('Premium: timeline as the gauge, week, alternating per bucket', PREMIUM, GAUGE, 'week', alternating(60)),
    ('Premium: timeline as the gauge, hour, alternating per minute', PREMIUM, GAUGE, 'hour', alternating(1)),
    ('Premium, low/avg/high on: centre, last 24 h, alternating', LITE, CENTRE, 'day', alternating(15)),
    ('Premium, low/avg/high on: centre, week, alternating', LITE, CENTRE, 'week', alternating(60)),
]

if __name__ == '__main__':
    print(f"round screen: {N_ROUND} pixels; limits 10 % ({N_ROUND // 10}) and under 3 minutes")
    scenes = SCENES[:1] if '--quick' in sys.argv else SCENES
    for is24 in (False, True):
        for name, stats, layout, plot, hr in scenes:
            run(f"{name}, {'24' if is24 else '12'} h", stats, layout, plot, hr, is24)
    print("calibration, without the mask (must not pass):")
    run("Lite: timeline as the gauge, last 24 h, unmasked, 12 h", LITE, GAUGE, 'day', hr_day, False, masked=False)
    run("Lite: distribution, 10 bpm, unmasked, 24 h", LITE, CENTRE, 'bpm10', hr_day, True, masked=False)
