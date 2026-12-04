#!/usr/bin/env python3
"""Heartrate Time's launcher icons and store covers: a heart cut into Ember bars, on black.

As a module, this is the renderer garmin-graphics-generator draws the icons with. `make
icons` runs the shared icons command with it (#20), and with ICONS_README from the
Makefile, which names the page, docs/graphics.md, and the sentence there that the size
table follows. The command reads the products from manifest.xml and their icon sizes from
the SDK's device definitions, and writes resources-icon-<size>/, the fallback in
resources/drawables/, the mapping block in monkey.jungle and that table. The launcher icon
size is a per-device property, not a per-family one, which is why the mapping is per
product.

As a script, it does what that command does not -- the store covers, and the pixels' checks:

  tools/launcher_icon.py cover
  tools/launcher_icon.py check

The store covers (owner, 2026-12-04, #20) are the same drawing at the store's 500 x 500 on
black: Lite's as it is, and Premium's with the family's Premium mark, a five-point gold star
on a black disc in the top-right corner (Matrix Time's, #189: the same proportions and gold).
The launcher icons carry no star: Lite and Premium share them.

The artwork is the owner's pick on #20, candidate F of the second icon mock, "a chipped
heart of bars" (2026-12-03): the heart cut into the face's vertical bars, some of them
stopping short of the outline so that its top is ragged like a plot, each bar coloured
from the face's Ember by its own height. These are the mock's numbers exactly (its `F`
entry, with `heartPath`, `heartTop`, `ember` and `EMBER`), in its 100 x 100 box, so the
icon is what the owner approved: do not restyle it.

Where Pillow cannot do what the mock's canvas does, it is matched like this:

- The heart is six cubic Bezier curves. Pillow has no Bezier fill, so each curve is
  flattened into BEZIER_STEPS straight segments, far below a pixel of the supersampled
  image apart from the curve, and the polygon is filled as the clipping mask.
- `heartTop` probes the canvas path with isPointInPath at y = 0, 0.25, 0.5, ... at the bar's
  centre. Here the same probe runs on the heart's edge solved exactly: the x of each curve
  is a cubic in t, its roots give the crossings, and the first probe at or below the top
  crossing is the answer. Checked against the browser's own isPointInPath: the same values at
  every bar's centre (at the outline's four tangent points the two can differ by one step).
- The mock draws each size at 4 x on an anti-aliased canvas and lets the browser average it
  down. Pillow's fills are not anti-aliased, so each pixel of that 4 x image takes its
  coverage from 4 x 4 samples: the icon is drawn at 16 x and averaged down by whole blocks
  (Image.reduce), which is the exact coverage of each pixel, byte-reproducible. The covers,
  where 16 x would be an 8000 px image, are drawn at COVER_SUPERSAMPLE (8 x): 64 levels of
  coverage on a 500 px edge.

Rendering needs Pillow; it must be the one the icons were drawn with (the Makefile's
GRAPHICS_PILLOW_VERSION), since `check` compares pixels.
"""
import glob
import math
import os
import sys

BACKGROUND = (0x00, 0x00, 0x00)
# The face's Ember, low to high: the mock's EMBER stops, interpolated linearly in sRGB.
EMBER = ((0x6B, 0x5A, 0x1E), (0xC9, 0xA2, 0x27), (0xFF, 0x9F, 0x1C), (0xFF, 0x5A, 0x1F), (0xFF, 0x2D, 0x2D))

# The 100 x 100 box. The heart is the mock's, drawn about (CX, CY) at SCALE: a point (x, y)
# of HEART lands at (CX + (x - 50) * SCALE, CY + (y - 50) * SCALE).
BOX = 100
CX, CY, SCALE = 50, 53, 0.9
# The heart's outline from (50, 88), anticlockwise: six cubic Bezier curves, each given by
# its two control points and its end, as the mock's bezierCurveTo calls.
HEART_START = (50, 88)
HEART = (
    ((20, 66), (8, 50), (8, 34)),
    ((8, 20), (19, 10), (31, 10)),
    ((40, 10), (46, 15), (50, 22)),
    ((54, 15), (60, 10), (69, 10)),
    ((81, 10), (92, 20), (92, 34)),
    ((92, 50), (80, 66), (50, 88)),
)

# The bars, in box units: 9 from 60 px, 7 below, from LEFT across WIDTH with a gap between.
# The outer two fall outside the heart and are clipped away, so 7 and 5 show.
LEFT, WIDTH = 7, 86
# How far each bar stops short of the heart's outline, in box units: a few chips, the
# lobes kept. A bar never reaches above its top, nor below BAR_FLOOR, and the colour scale
# measures each bar's height from BAR_BASE.
CHIPS = {9: (0, 9, 0, 4, 16, 6, 0, 12, 0), 7: (0, 10, 0, 16, 5, 0, 0)}
GAPS = {9: 2.4, 7: 3.2}
BAR_FLOOR = 84
BAR_BASE = 90
# The mock's heartTop: probes from y = 0 down in steps of PROBE_STEP, and 100 when none hits.
PROBE_STEP = 0.25

# The mock's supersampling (4 x), and Pillow's stand-in for the canvas's anti-aliasing
# (4 x 4 samples per pixel of it): see the docstring.
SUPERSAMPLE = 4 * 4
BEZIER_STEPS = 256

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FALLBACK = os.path.join(ROOT, 'resources/drawables/launcher_icon.png')

# The store covers: 500 x 500 is the size the store's dashboard asks for, and it allows
# 300 KB. Paths from the repository root, so the script works from any directory.
COVERS = {
    'lite': os.path.join(ROOT, 'store/lite/graphics/HeartrateTimeCover.png'),
    'premium': os.path.join(ROOT, 'store/premium/graphics/HeartrateTimePremiumCover.png'),
}
COVER_SIZE = 500
COVER_LIMIT = 300 * 1000
COVER_SUPERSAMPLE = 8

# Premium's mark, as fractions of the cover's edge: Matrix Time's star (#189), the family's.
GOLD = (0xFF, 0xC4, 0x2E)
STAR_RADIUS = 0.19
# From the top and right edges to the star's bounding circle.
STAR_INSET = 0.04
# The inner vertices, as a fraction of the outer radius.
STAR_INNER = 0.45
# The black disc behind the star, as a multiple of its radius, so it reads against the bars.
STAR_DISC = 1.12


# ------------------------------------------------------------------------ the drawing

def heart_point(p):
    """A point of HEART in the 100 x 100 box."""
    return CX + (p[0] - 50) * SCALE, CY + (p[1] - 50) * SCALE


def heart_curves():
    """The heart's six curves as (p0, p1, p2, p3), in box units."""
    curves, start = [], heart_point(HEART_START)
    for c1, c2, end in HEART:
        curve = (start, heart_point(c1), heart_point(c2), heart_point(end))
        curves.append(curve)
        start = curve[3]
    return curves


def bezier(curve, t):
    p0, p1, p2, p3 = curve
    u = 1 - t
    return tuple(u ** 3 * a + 3 * u * u * t * b + 3 * u * t * t * c + t ** 3 * d
                 for a, b, c, d in zip(p0, p1, p2, p3))


def heart_outline(steps=BEZIER_STEPS):
    """The heart as a polygon in box units, each curve flattened into `steps` segments."""
    points = [heart_curves()[0][0]]
    for curve in heart_curves():
        points += [bezier(curve, i / steps) for i in range(1, steps + 1)]
    return points


def cubic_roots(a, b, c, d):
    """The real roots in [0, 1] of a t^3 + b t^2 + c t + d."""
    eps = 1e-12
    if abs(a) < eps:
        if abs(b) < eps:
            roots = [] if abs(c) < eps else [-d / c]
        else:
            disc = c * c - 4 * b * d
            roots = [] if disc < 0 else [(-c + s * math.sqrt(disc)) / (2 * b) for s in (1, -1)]
    else:
        b, c, d = b / a, c / a, d / a
        q, r = (3 * c - b * b) / 9, (9 * b * c - 27 * d - 2 * b ** 3) / 54
        disc = q ** 3 + r * r
        if disc > 0:
            s = math.copysign(abs(r + math.sqrt(disc)) ** (1 / 3), r + math.sqrt(disc))
            u = math.copysign(abs(r - math.sqrt(disc)) ** (1 / 3), r - math.sqrt(disc))
            roots = [s + u - b / 3]
        else:
            theta = math.acos(max(-1.0, min(1.0, r / math.sqrt(-q ** 3)))) if q < 0 else 0.0
            m = 2 * math.sqrt(-q)
            roots = [m * math.cos((theta + 2 * math.pi * k) / 3) - b / 3 for k in range(3)]
    return [t for t in roots if -1e-9 <= t <= 1 + 1e-9]


def heart_top(x):
    """The mock's heartTop(x): the first y of 0, 0.25, 0.5, ... at which (x, y) is inside the
    heart, or 100 if none is. The heart is crossed by the vertical through x where a curve's
    x(t) equals x; the topmost crossing is its upper edge, and the first probe at or below it
    the answer (the probe on the edge itself counts as inside, as isPointInPath has it)."""
    tops = []
    for p0, p1, p2, p3 in heart_curves():
        xs = (p0[0], p1[0], p2[0], p3[0])
        a = -xs[0] + 3 * xs[1] - 3 * xs[2] + xs[3]
        b = 3 * xs[0] - 6 * xs[1] + 3 * xs[2]
        c = -3 * xs[0] + 3 * xs[1]
        d = xs[0] - x
        tops += [bezier((p0, p1, p2, p3), min(1.0, max(0.0, t)))[1] for t in cubic_roots(a, b, c, d)]
    if not tops:
        return 100
    y = math.ceil(min(tops) / PROBE_STEP - 1e-9) * PROBE_STEP
    return y if y <= 100 else 100


def bars(size):
    """The bars at `size` px, as (left, top, width, colour), in box units: the mock's F."""
    n = 9 if size >= 60 else 7
    gap = GAPS[n]
    w = (WIDTH - gap * (n - 1)) / n
    tops = []
    for i in range(n):
        x = LEFT + i * (w + gap)
        tops.append((x, min(BAR_FLOOR, heart_top(x + w / 2) + CHIPS[n][i])))
    tallest = max(BAR_BASE - top for _, top in tops)
    return [(x, top, w, ember(0.15 + 0.85 * (BAR_BASE - top) / tallest)) for x, top in tops]


def ember(t):
    """The mock's ember(t): Ember for t in [0, 1], between its stops, rounded per channel."""
    t = max(0.0, min(1.0, t))
    x = t * (len(EMBER) - 1)
    i = min(len(EMBER) - 2, math.floor(x))
    f = x - i
    # JavaScript's Math.round rounds halves up, Python's round to even: floor(v + 0.5).
    return tuple(math.floor(a + (b - a) * f + 0.5) for a, b in zip(EMBER[i], EMBER[i + 1]))


def render(size, supersample=SUPERSAMPLE):
    """The icon, `size` pixels square, drawn at `supersample` times and averaged down."""
    from PIL import Image, ImageDraw

    big = size * supersample
    unit = big / BOX                    # pixels of the supersampled image per box unit

    mask = Image.new('L', (big, big), 0)
    ImageDraw.Draw(mask).polygon([(x * unit, y * unit) for x, y in heart_outline()], fill=255)

    layer = Image.new('RGB', (big, big), BACKGROUND)
    draw = ImageDraw.Draw(layer)
    for x, top, w, colour in bars(size):
        # fillRect(x, top, w, 100 - top): the pixels whose centres fall inside the rectangle.
        x0, x1 = round(x * unit), round((x + w) * unit)
        y0 = round(top * unit)
        if x1 > x0 and big > y0:
            draw.rectangle((x0, y0, x1 - 1, big - 1), fill=colour)

    image = Image.new('RGB', (big, big), BACKGROUND)
    image.paste(layer, (0, 0), mask)
    return image.reduce(supersample)


def star_points(cx, cy, r):
    """The star's outline: ten points from the top one clockwise, outer and inner by turns."""
    return [(cx + (r if k % 2 == 0 else r * STAR_INNER) * math.cos(-math.pi / 2 + k * math.pi / 5),
             cy + (r if k % 2 == 0 else r * STAR_INNER) * math.sin(-math.pi / 2 + k * math.pi / 5))
            for k in range(10)]


def cover(edition):
    """An edition's store cover: the icon at COVER_SIZE, and on Premium's the gold star."""
    from PIL import Image, ImageDraw

    image = render(COVER_SIZE, COVER_SUPERSAMPLE)
    if edition == 'premium':
        big = COVER_SIZE * COVER_SUPERSAMPLE
        r = big * STAR_RADIUS
        cx, cy = big - r - big * STAR_INSET, r + big * STAR_INSET
        d = r * STAR_DISC
        # Drawn on its own at COVER_SUPERSAMPLE: white where it covers, as a mask, so the
        # disc and the star are both averaged down exactly before they go over the icon.
        mask = Image.new('L', (big, big), 0)
        ImageDraw.Draw(mask).ellipse((cx - d, cy - d, cx + d, cy + d), fill=255)
        star = Image.new('L', (big, big), 0)
        ImageDraw.Draw(star).polygon(star_points(cx, cy, r), fill=255)
        mask, star = mask.reduce(COVER_SUPERSAMPLE), star.reduce(COVER_SUPERSAMPLE)
        image.paste(BACKGROUND, (0, 0, COVER_SIZE, COVER_SIZE), mask)
        image.paste(GOLD, (0, 0, COVER_SIZE, COVER_SIZE), star)
    return image


def write_covers():
    for edition, path in COVERS.items():
        os.makedirs(os.path.dirname(path), exist_ok=True)
        cover(edition).save(path, optimize=True)
        print(f"  {COVER_SIZE}x{COVER_SIZE}  {os.path.relpath(path, ROOT)}  "
              f"({os.path.getsize(path)} bytes, {edition}'s store cover)")


# --------------------------------------------------------------------------- the check

def png_size(path):
    """(width, height) out of the PNG header."""
    with open(path, 'rb') as f:
        head = f.read(24)
    if head[:8] != b'\x89PNG\r\n\x1a\n' or head[12:16] != b'IHDR':
        return None
    return int.from_bytes(head[16:20], 'big'), int.from_bytes(head[20:24], 'big')


def same_pixels(path, drawn):
    """Whether the PNG at `path` holds exactly the image `drawn`: decoded pixels, not file
    bytes, so zlib's output on another platform does not matter."""
    from PIL import Image
    with Image.open(path) as image:
        return image.convert('RGB').tobytes() == drawn.tobytes()


def check():
    """What garmin-graphics-generator icons --check does not check: every icon, the
    fallback and the two store covers hold what the renderer draws now (the tool checks
    sizes, the mapping and the table only), and the covers' size and weight. Needs the
    Pillow the icons were drawn with: another may draw differently."""
    fail = []

    def ok(cond, msg):
        print(f"  {'OK  ' if cond else 'FAIL'}  {msg}")
        if not cond:
            fail.append(msg)

    icons = sorted(glob.glob(os.path.join(ROOT, 'resources-icon-*', 'drawables', 'launcher_icon.png')))
    ok(icons, "resources-icon-*/ holds icons")
    for icon in icons + [FALLBACK]:
        got = png_size(icon) if os.path.exists(icon) else None
        ok(got is not None and got[0] == got[1] and same_pixels(icon, render(got[0])),
           f"{os.path.relpath(icon, ROOT)} is what the renderer draws; else run make icons")

    for edition, path in COVERS.items():
        name = os.path.relpath(path, ROOT)
        got = png_size(path) if os.path.exists(path) else None
        ok(got == (COVER_SIZE, COVER_SIZE),
           f"{name} is {COVER_SIZE}x{COVER_SIZE}"
           + ("" if got == (COVER_SIZE, COVER_SIZE) else
              f" (it is {got[0]}x{got[1]})" if got else " (missing, or not a PNG)"))
        weight = os.path.getsize(path) if got else None
        ok(weight is not None and weight <= COVER_LIMIT,
           f"{name} is at most {COVER_LIMIT // 1000} KB" + (f" ({weight} bytes)" if weight is not None else ""))
        ok(got == (COVER_SIZE, COVER_SIZE) and same_pixels(path, cover(edition)),
           f"{name} is what the renderer draws; else run make icons")

    print(f"\n{'ALL CONSISTENT' if not fail else f'{len(fail)} PROBLEM(S)'}\n")
    return 1 if fail else 0


if __name__ == '__main__':
    if sys.argv[1:] == ['cover']:
        write_covers()
    elif sys.argv[1:] == ['check']:
        sys.exit(check())
    else:
        sys.exit(__doc__)
