#!/usr/bin/env python3
"""Check that the bitmap fonts agree with their configuration, the design and the README.

    python3 tools/check-font-config.py                  (make check-fonts)
    python3 tools/check-font-config.py --write          (make fonts: record the hashes, copy fonts.md's table in)

Adapted from Climber Time's. The sources of truth are resources/fonts/resolutions.json (the
reference resolution and the targets), resources/fonts/fonts.xml (each font's typeface and its
size at the reference, in its .fnt filename) and resources/fonts/charsets.json (each font's
glyphs). garmin-font-scaler derives everything else: the resources-<family>/fonts directories
and fonts.md, whose first table the README copies. This script derives what those must be and
checks them, never the reverse. It also holds every size to the design's (DESIGN.md §6.1, the
fractions in source/utils/Layout.mc), every text the face draws to the glyphs of the font it is
drawn in, the typefaces and every bitmap to the SHA-256 hashes make fonts records in
fonts.sha256, and, where the SDK's device definitions are present, every product in
manifest.xml to a family with fonts and the production list (design/production-products.txt)
to exactly the targets. Pure Python, no SDK, no font tools.

The digits' cap height, which the heart's height follows (#43), is measured in every bitmap of
the time and the figures and held to Layout.CAP. And the development build's line trial
(#43) has fonts of its own, dev/fonts: its configuration (dev/fonts/resources/fonts, the
scaler's project directory dev/fonts), its one target, 416x416, its bitmaps, its typefaces and
their licences are checked as the store's are, against DevLine.SIZES and FACES, and so is that they are on
the development build's resource path and on no store build's.
"""
import hashlib
import json
import math
import os
import re
import struct
import sys
import zlib

FONT_RE = re.compile(r'<font\s+id="(\w+)"\s+filename="([^"]+)"')
# The glyphs each font holds (DESIGN.md §6.7). Time is the time's digits and colon, weight 600;
# Figures the heart rate and the dashes of a missing one, weight 500 (no colon: the owner removed
# the seconds, #43); Labels AM, PM,
# BPM and the date, weight 500. The heart is a polygon (source/utils/Heart.mc), not a glyph.
CHARSETS = {
    'Time': '0123456789:',
    'Figures': '0123456789-',
    'Labels': 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 ',
    # The plot's axis (#16): the end labels' weekdays, months and times, the scale's values, the
    # distribution's durations and zone names (#17), and the empty-history text.
    'Axis': 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 :.<hmacdefginorstw',
}
# The typeface of each font, and the design's size for it: the constant in Layout.mc that is its
# fraction of s = min(W, H).
FACES = {'Time': 'BarlowCondensed-SemiBold', 'Figures': 'BarlowCondensed-Medium', 'Labels': 'BarlowCondensed-Medium',
         'Axis': 'BarlowCondensed-Medium'}
DESIGN = {'Time': 'TIME_SIZE', 'Figures': 'TIME_SIZE', 'Labels': 'SMALL_SIZE', 'Axis': 'AXIS_SIZE'}
LICENCE = 'resources/fonts/OFL-BarlowCondensed.txt'
# Connect IQ's deviceFamily shapes; any other spelling makes a directory the compiler never
# selects, silently (wkusnierczyk/garmin-matrix-time#39).
CIQ_SHAPES = {'round', 'semiround', 'rectangle', 'semioctagon'}

# Where the SDK manager keeps the device definitions: macOS, then Linux. CIQ_DEVICES overrides.
DEVICE_DIRS = ['~/Library/Application Support/Garmin/ConnectIQ/Devices', '~/.Garmin/ConnectIQ/Devices']
HASHES = 'fonts.sha256'
README = 'README.md'
WRITE = '--write' in sys.argv[1:]

fail = []


def ok(cond, msg):
    print(f"  {'OK  ' if cond else 'FAIL'}  {msg}")
    if not cond:
        fail.append(msg)


def sha(path):
    with open(path, 'rb') as f:
        return hashlib.sha256(f.read()).hexdigest()


def read(path):
    with open(path, encoding='utf-8') as f:
        return f.read()


def png_alpha(path):
    """The alpha channel of an 8-bit RGBA PNG, as ttf2bmp writes them: a list of rows of bytes."""
    with open(path, 'rb') as f:
        data = f.read()
    w, h, depth, ctype, _, _, interlace = struct.unpack('>IIBBBBB', data[16:29])
    if (depth, ctype, interlace) != (8, 6, 0):
        raise ValueError(f"{path}: not an 8-bit RGBA PNG without interlacing")
    i, idat = 8, b''
    while i < len(data):
        n, kind = struct.unpack('>I4s', data[i:i + 8])
        if kind == b'IDAT':
            idat += data[i + 8:i + 8 + n]
        i += 12 + n
    raw, bpp, stride = zlib.decompress(idat), 4, w * 4
    rows, prev, p = [], bytearray(stride), 0
    for _ in range(h):
        kind, line = raw[p], bytearray(raw[p + 1:p + 1 + stride])
        p += 1 + stride
        for x in range(stride):
            a = line[x - bpp] if x >= bpp else 0
            b = prev[x]
            c = prev[x - bpp] if x >= bpp else 0
            if kind == 1:
                line[x] = (line[x] + a) & 255
            elif kind == 2:
                line[x] = (line[x] + b) & 255
            elif kind == 3:
                line[x] = (line[x] + (a + b) // 2) & 255
            elif kind == 4:
                pa, pb, pc = abs(b - c), abs(a - c), abs(a + b - 2 * c)
                line[x] = (line[x] + (a if pa <= pb and pa <= pc else b if pb <= pc else c)) & 255
        rows.append(bytes(line[3::4]))
        prev = line
    return rows


def cap_height(path):
    """The digits' cap height in a bitmap font: the lowest of the ten digits' ink above the
    baseline, ink being alpha of half or more. A flat digit (1, 4, 5, 7) reaches the cap height
    and a round one overshoots it by a pixel at some sizes, so the lowest is the cap height."""
    text = read(path)
    base = int(re.search(r'\bbase=(\d+)', text).group(1))
    rows = png_alpha(path[:-4] + '.png')
    tops = []
    for cid, x, y, w, h, yo in re.findall(
            r'^char id=(\d+) x=(\d+) y=(\d+) width=(\d+) height=(\d+) xoffset=-?\d+ yoffset=(-?\d+)', text, re.M):
        if chr(int(cid)) not in '0123456789':
            continue
        x, y, w, h, yo = map(int, (x, y, w, h, yo))
        inked = [r for r in range(h) if any(v >= 128 for v in rows[y + r][x:x + w])]
        if inked:
            tops.append(base - (yo + inked[0]))
    return min(tops) if len(tops) == 10 else None


def ttf_metrics(path):
    """(units per em, the hhea ascender, the OS/2 cap height) of a TrueType font."""
    with open(path, 'rb') as f:
        data = f.read()
    tables = {}
    for i in range(struct.unpack('>H', data[4:6])[0]):
        tag, _, off, length = struct.unpack('>4sIII', data[12 + 16 * i:28 + 16 * i])
        tables[tag.decode('latin-1')] = data[off:off + length]
    upm = struct.unpack('>H', tables['head'][18:20])[0]
    ascender = struct.unpack('>h', tables['hhea'][4:6])[0]
    os2 = tables['OS/2']
    cap = struct.unpack('>h', os2[88:90])[0] if struct.unpack('>H', os2[0:2])[0] >= 2 else None
    return upm, ascender, cap


def fnt(path):
    """lineHeight, base, and {char: xadvance}, from an AngelCode .fnt."""
    text = read(path)
    line = int(re.search(r'lineHeight=(\d+)', text).group(1))
    base = int(re.search(r'\bbase=(\d+)', text).group(1))
    adv = {chr(int(i)): int(a) for i, a in re.findall(r'^char id=(\d+)\s.*?xadvance=(-?\d+)', text, re.M)}
    return line, base, adv


# ---------------------------------------------------------------- sources of truth
res = json.loads(read('resources/fonts/resolutions.json'))
ref = res['reference']
rw, rh = ref['resolution']
targets = [(t['resolution'][0], t['resolution'][1], t['shape']) for t in res['targets']]
print("\nSOURCE OF TRUTH")
print(f"  resolutions.json  reference = {rw}x{rh} {ref['shape']}, {len(targets)} targets")

refsize = {}
for fid, fn in FONT_RE.findall(read('resources/fonts/fonts.xml')):
    m = re.match(r'(.+)-(\d+)\.fnt$', fn)
    if not m:
        ok(False, f"fonts.xml {fid}: filename {fn!r} must be <typeface>-<size>.fnt")
        continue
    refsize[fid] = (m.group(1), int(m.group(2)))
    print(f"  fonts.xml         {fid:7} -> {fn}  (reference size {m.group(2)})")

# Regular expressions, not xml.etree: Homebrew's Python on the owner's Mac has no working
# pyexpat (2026-11-16), and these files are the scaler's, in one known shape.
ATTR_RE = re.compile(r'(\w+)="([^"]*)"')
ELEM_RE = re.compile(r'<font\s([^>]*?)/>')


def font_elements(text):
    return [dict(ATTR_RE.findall(e)) for e in ELEM_RE.findall(text)]


def scaler_shape(text):
    """The scaler's output: a declaration, <resources><fonts>, <font/> elements, nothing else."""
    body = re.sub(r'\s+', '', ELEM_RE.sub('', text))
    return re.sub(r'^<\?xml[^>]*\?>', '', body) == '<resources><fonts></fonts></resources>'


base_fonts = font_elements(read('resources/fonts/fonts.xml'))


def k(w, h):
    return min(w / rw, h / rh)


def size_at(fid, w, h):
    """The scaler's rule: round(reference size x k), k the constraining dimension's ratio."""
    return round(refsize[fid][1] * k(w, h))


print("\nCHAIN")
ok(set(refsize) == set(CHARSETS), f"fonts.xml must declare exactly {sorted(CHARSETS)} (found {sorted(refsize)})")
ok(all(refsize.get(fid, ('',))[0] == face for fid, face in FACES.items()),
   f"each font must be cut from its typeface: {FACES}")
ok((rw, rh, ref['shape']) in targets, f"reference {rw}x{rh} {ref['shape']} must be one of the targets")
# The scaler names a bitmap by typeface and size alone, so two fonts of one typeface that come
# out at one size overwrite each other without a word. Sizes are rounded per target, so two that
# differ at the reference can still meet on a small screen: checked at every target.
clash = sorted({f"{w}x{h} {stem}-{size}"
                for w, h, _ in targets
                for stem, size in [(refsize[f][0], size_at(f, w, h)) for f in refsize]
                if sum(1 for g in refsize if (refsize[g][0], size_at(g, w, h)) == (stem, size)) > 1})
ok(not clash, "no two fonts may share a typeface and a size at any target" + (f" (they do at {clash})" if clash else ""))
for shape in sorted({ref['shape']} | {s for _, _, s in targets}):
    ok(shape in CIQ_SHAPES, f"shape {shape!r} must be a Connect IQ deviceFamily shape")
for stem in sorted({stem for stem, _ in refsize.values()}):
    ok(os.path.exists(f'resources/fonts/{stem}.ttf'), f"resources/fonts/{stem}.ttf must be there")
ok(os.path.exists(LICENCE) and 'SIL OPEN FONT LICENSE' in read(LICENCE), f"the typefaces' licence must be beside them ({LICENCE})")

dirs = sorted(d for d in os.listdir('.') if re.match(r'resources-(round|semiround|rectangle|semioctagon)-\d+x\d+$', d))
want_dirs = sorted(f"resources-{s}-{w}x{h}" for w, h, s in targets)
ok(dirs == want_dirs, f"the resources-<family> directories must be exactly the targets ({len(want_dirs)})"
   + ("" if dirs == want_dirs else f": found {dirs}"))

bad = 0
for w, h, shape in targets:
    d = f"resources-{shape}-{w}x{h}/fonts"
    if not os.path.exists(f'{d}/fonts.xml'):
        ok(False, f"{d}/fonts.xml must exist"); bad += 1
        continue
    text = read(f'{d}/fonts.xml')
    got = dict(FONT_RE.findall(text))
    # The whole file, as the scaler writes it: <resources><fonts> and the base's <font>
    # elements, every attribute as the base has it but the filename, and nothing else.
    want_attrs = [dict(e, filename=f"{refsize[e['id']][0]}-{size_at(e['id'], w, h)}.fnt")
                  for e in base_fonts if e.get('id') in refsize]
    if not scaler_shape(text) or font_elements(text) != want_attrs:
        ok(False, f"{d}/fonts.xml must be the scaler's output, each font at round(reference x k): {font_elements(text)}"); bad += 1
    for fid in sorted(set(got) & set(refsize)):
        want = f"{refsize[fid][0]}-{size_at(fid, w, h)}"
        if not all(os.path.exists(f"{d}/{want}.{e}") for e in ('fnt', 'png')):
            ok(False, f"{d} {fid}: {want}.fnt and its .png must exist"); bad += 1
if not bad:
    ok(True, "every target's fonts.xml is the scaler's, each font at round(reference x k), and its files are there")

orphans = []
for d in ['resources/fonts'] + [f"{x}/fonts" for x in dirs]:
    if not os.path.exists(f'{d}/fonts.xml'):
        continue
    keep = set(dict(FONT_RE.findall(read(f'{d}/fonts.xml'))).values())
    keep |= {f[:-4] + '.png' for f in keep}
    orphans += [f"{d}/{f}" for f in os.listdir(d) if f.endswith(('.fnt', '.png')) and f not in keep]
ok(not orphans, "no bitmap may be left that no fonts.xml declares" + (f" (found {orphans[:3]})" if orphans else ""))

# The scaler does not refresh resources/fonts/, which the compiler reads for any product without
# a directory of its own: those copies must be the reference resolution's, byte for byte.
refdir = f"resources-{ref['shape']}-{rw}x{rh}/fonts"
for fid, (stem, size) in sorted(refsize.items()):
    for ext in ('fnt', 'png'):
        b, r = f'resources/fonts/{stem}-{size}.{ext}', f'{refdir}/{stem}-{size}.{ext}'
        ok(os.path.exists(b) and os.path.exists(r) and sha(b) == sha(r),
           f"resources/fonts/{stem}-{size}.{ext} must be {refdir}'s, byte for byte")

# A product whose family has no fonts directory compiles with resources/fonts/'s copies, the
# reference's sizes, wrong for any other screen, and nothing else would say so.
dev_dir = os.environ.get('CIQ_DEVICES') or next(
    (p for p in map(os.path.expanduser, DEVICE_DIRS) if os.path.isdir(p)), None)
#
# Until production the manifests list the owner's watch only (#38), while the fonts keep the
# targets of the production list, design/production-products.txt. So the manifest's families
# must have fonts, and the production list's families must be exactly the targets: no family
# without fonts, no fonts for no family. Once the manifests list the production list again the
# two checks are the one they were.
PRODUCTION = 'design/production-products.txt'
products = re.findall(r'<iq:product id="([^"]+)"', read('manifest.xml'))
production = ([l.strip() for l in read(PRODUCTION).splitlines() if l.strip() and not l.strip().startswith('#')]
              if os.path.exists(PRODUCTION) else products)
if dev_dir is None:
    print(f"  SKIP  every product has a font family: no device definitions (looked in "
          f"{', '.join(DEVICE_DIRS)}; set CIQ_DEVICES)")
else:
    def families_of(ids, source):
        families, missing = {}, []
        for p in ids:
            f = os.path.join(dev_dir, p, 'compiler.json')
            if os.path.exists(f):
                families.setdefault(json.loads(read(f))['deviceFamily'], []).append(p)
            else:
                missing.append(p)
        ok(not missing, f"every product in {source} must have a device definition in {dev_dir}"
           + (f" (missing {missing})" if missing else ""))
        return set(families)
    want_fam = {f"{s}-{w}x{h}" for w, h, s in targets}
    ok(bool(products), "manifest.xml must list at least one product")
    ok(bool(production), f"{PRODUCTION} must list at least one product")
    fam = families_of(products, 'manifest.xml')
    ok(fam <= want_fam,
       f"the family of every product in manifest.xml ({len(products)}) must have fonts in resolutions.json's targets"
       + ("" if fam <= want_fam else f" (without fonts: {sorted(fam - want_fam)})"))
    if production is not products:
        fam = families_of(production, PRODUCTION)
    ok(fam == want_fam,
       f"the {len(production)} production products' families must be exactly resolutions.json's targets"
       + ("" if fam == want_fam else
          f" (without fonts: {sorted(fam - want_fam)}, no product: {sorted(want_fam - fam)})"))

# The typefaces and every bitmap, by the hashes make fonts records: a changed TTF, or a bitmap
# copied over another of the same name, passes every other check.
# The trial's (dev/fonts) too: its own typefaces, not the links to the store's, and its bitmaps.
TRIAL = 'dev/fonts'
TRIAL_CONF = f'{TRIAL}/resources/fonts'
TRIAL_OUT = f'{TRIAL}/resources-round-416x416/fonts'
hashed = sorted([f'resources/fonts/{stem}.ttf' for stem in {s for s, _ in refsize.values()}] +
                [f'{d}/{f}' for d in ['resources/fonts'] + [f"{x}/fonts" for x in dirs]
                 if os.path.isdir(d) for f in os.listdir(d) if f.endswith(('.fnt', '.png'))] +
                [f'{TRIAL_CONF}/{f}' for f in (os.listdir(TRIAL_CONF) if os.path.isdir(TRIAL_CONF) else [])
                 if f.endswith('.ttf') and not os.path.islink(f'{TRIAL_CONF}/{f}')] +
                [f'{TRIAL_OUT}/{f}' for f in (os.listdir(TRIAL_OUT) if os.path.isdir(TRIAL_OUT) else [])
                 if f.endswith(('.fnt', '.png'))])
now = {p: sha(p) for p in hashed}
if WRITE:
    with open(HASHES, 'w', encoding='utf-8') as f:
        f.writelines(f"{h}  {p}\n" for p, h in sorted(now.items()))
    print(f"  wrote {HASHES}")
recorded = {}
if os.path.exists(HASHES):
    for line in read(HASHES).splitlines():
        h, p = line.split(None, 1)
        recorded[p] = h
changed = sorted(p for p in set(now) | set(recorded) if now.get(p) != recorded.get(p))
ok(not changed, f"the typefaces and the bitmaps ({len(hashed)} files) must match {HASHES} (SHA-256)"
   + (f" (differ: {changed[:4]}; make fonts records them; a Git LFS pointer not checked out differs too)" if changed else ""))

# ---------------------------------------------------------------------- glyphs
print("\nGLYPHS")
charsets = {c['fontId']: c['fontCharset'] for c in json.loads(read('resources/fonts/charsets.json'))}
ok(set(charsets) == set(CHARSETS), f"charsets.json must have an entry for exactly {sorted(CHARSETS)} (found {sorted(charsets)}): "
   "without one the scaler makes a default set with no space, without a word")
for fid, chars in sorted(CHARSETS.items()):
    ok(sorted(charsets.get(fid, '')) == sorted(chars),
       f"charsets.json {fid} must hold exactly {chars!r} (found {charsets.get(fid)!r})")

bad = 0
for w, h, shape in targets:
    d = f"resources-{shape}-{w}x{h}/fonts"
    for fid, (stem, _) in sorted(refsize.items()):
        size = size_at(fid, w, h)
        path = f"{d}/{stem}-{size}.fnt"
        if not os.path.exists(path):
            continue
        line, base, adv = fnt(path)
        if sorted(adv) != sorted(CHARSETS[fid]):
            ok(False, f"{path}: must hold exactly {CHARSETS[fid]!r}, holds {''.join(sorted(adv))!r}"); bad += 1
        # Barlow Condensed's ascender is its em (1000 of 1000 units), so ttf2bmp's base is the
        # size: the face places a baseline at the top plus Graphics.getFontAscent.
        if base != size:
            ok(False, f"{path}: base {base} must be the size {size}, the baseline the face draws to"); bad += 1
if not bad:
    ok(True, "every bitmap holds exactly its charset, and its base is its size")

# Every text the face draws or measures must be in the font it is drawn in: a missing glyph is
# drawn as nothing and measured at a fallback width, without a word (playbook, fonts.md). The
# code's own texts are read out of the source, so one added there is checked here.
face = read('source/Face.mc')
font_of = {'timeFont': 'Time', 'figureFont': 'Figures', 'labelFont': 'Labels', 'dateFont': 'Labels'}
measured = re.findall(r'getTextWidthInPixels\("([^"]*)",\s*(\w+)\)', face)
ok(len(measured) >= 5 and all(v in font_of for _, v in measured),
   f"Face.mc's getTextWidthInPixels literals must each name one of {sorted(font_of)} ({measured})")
for text, var in measured:
    if var in font_of:
        ok(set(text) <= set(CHARSETS[font_of[var]]), f"Face.mc measures {text!r} in {font_of[var]}, which must hold it")
drawn = {
    'Labels': re.findall(r'"([A-Z]{2,3})"', read('source/utils/DateText.mc')) +
              re.findall(r'"([A-Z]{2})"', read('source/utils/TimeText.mc')) +
              re.findall(r'labelFont, "([^"]+)"', face),
    'Figures': re.findall(r'const NONE = "([^"]*)"', read('source/utils/HeartRate.mc')),
    # The plot's axis (#16): the end labels' weekdays, months, times and AM or PM, the scale's
    # values, and the empty-history text.
    'Axis': re.findall(r'"([A-Z]{2,3})"', read('source/utils/DateText.mc')) +
            re.findall(r'"([A-Z]{2})"', read('source/utils/TimeText.mc')) +
            re.findall(r'const EMPTY_TEXT = "([^"]*)"', read('source/utils/Timeline.mc')) +
            re.findall(r'"([0-9: ]+(?: AM)?)"', read('source/utils/Timeline.mc')) + ['0123456789:'],
}
ok(len(drawn['Labels']) == 7 + 12 + 2 + 1, f"the weekdays, the months, AM, PM and BPM must be found in the source ({len(drawn['Labels'])} texts)")
ok(len(drawn['Figures']) == 1, "HeartRate.NONE must be found in the source")
ok(len(drawn['Axis']) >= 7 + 12 + 2 + 1 and {'00:00', '24:00', '12:00 AM'} <= set(drawn['Axis'])
   and any(t.startswith('recording') for t in drawn['Axis']),
   f"the weekdays, the months, AM, PM, Timeline.EMPTY_TEXT and the day's ends must be found in the source ({len(drawn['Axis'])} texts)")
for fid, texts in drawn.items():
    missing = sorted({c for t in texts for c in t} - set(CHARSETS[fid]))
    ok(not missing, f"{fid} must hold every character the face draws in it" + (f" (missing {missing})" if missing else ""))

# ---------------------------------------------------------------------- design
# DESIGN.md §6.1: the time, the seconds and the heart rate are 0.106 of s = min(W, H), and AM/PM,
# BPM and the date half that. The scaler's factor from a square reference is min(W, H) / 416 too,
# so each size it derives must be the design's, as Layout.frame rounds it.
print("\nDESIGN")
layout = read('source/utils/Layout.mc')
bad = 0
for w, h, shape in targets:
    row = []
    for fid in sorted(refsize):
        m = re.search(rf'const {DESIGN[fid]} = ([\d.]+);', layout)
        want = int(float(m.group(1)) * min(w, h) + 0.5) if m else -1
        got = size_at(fid, w, h)
        row.append(f"{fid} {got}")
        if got != want:
            ok(False, f"{w}x{h} {fid}: the font is {got}, the design's Layout.{DESIGN[fid]} gives {want}"); bad += 1
    print(f"        {w}x{h}: {', '.join(row)}")
if not bad:
    ok(True, "every target's sizes are the design's, Layout.TIME_SIZE and Layout.SMALL_SIZE of min(W, H)")

# --------------------------------------------------------- the digits' height
# The heart is as tall as the digits (#43): the face takes their cap height as Layout.cap of the
# time font's ascent, which is its size (above), so Layout.CAP must be what the bitmaps have.
print("\nCAP HEIGHT")
m = re.search(r'const CAP = ([\d.]+);', layout)
CAP = float(m.group(1)) if m else None
ok(CAP is not None, "Layout.mc must declare CAP, the digits' cap height as a share of the size")
for stem in sorted({stem for stem, _ in refsize.values()}):
    path = f'resources/fonts/{stem}.ttf'
    if os.path.exists(path):
        upm, asc, cap = ttf_metrics(path)
        ok(asc == upm and cap is not None and CAP is not None and abs(cap / upm - CAP) < 0.0005,
           f"{stem}'s ascender must be its em and its cap height Layout.CAP of it (they are {asc} and {cap} of {upm})")


def check_caps(paths, share=None):
    bad = []
    for path, size in paths:
        if not os.path.exists(path):
            continue
        got = cap_height(path)
        share = share if share is not None else CAP
        want = int(share * size + 0.5) if share is not None else -1
        if got != want:
            bad.append(f"{path} {got} for {want}")
    return bad


store_caps = [(f"resources-{shape}-{w}x{h}/fonts/{refsize[fid][0]}-{size_at(fid, w, h)}.fnt", size_at(fid, w, h))
              for w, h, shape in targets for fid in ('Time', 'Figures') if fid in refsize]
bad = check_caps(store_caps)
ok(not bad, f"the digits of every Time and Figures bitmap ({len(store_caps)}) must be round(Layout.CAP x size) high"
   + (f" (they are not: {bad[:3]})" if bad else ""))

# --------------------------------------------------------------- the trial's fonts
# The development build's line trial (#43), its second round: DevLine's entries, each a typeface
# (DevLine.FACES, an index into TRIAL_FACES, in DevLine.TYPEFACES' order) and the time's size
# (DevLine.SIZES): Saira Semi Condensed at 48 and 50, Barlow Semi Condensed at 52. Every entry is
# three fonts of dev/fonts, made by garmin-font-scaler with dev/fonts as its project directory,
# for 416x416 alone. The store keeps Barlow Condensed until the owner's choice is final.
print("\nTRIAL (the development build's line trial, #43)")
TRIAL_FACES = [('Sa', 'SairaSemiCondensed'), ('S', 'BarlowSemiCondensed')]
TRIAL_CHARSETS = {'Time': '0123456789:', 'Figures': '0123456789-', 'Labels': 'ABMP'}
TRIAL_WEIGHT = {'Time': 'SemiBold', 'Figures': 'Medium', 'Labels': 'Medium'}
devline = read('dev/source/DevLine.mc') if os.path.exists('dev/source/DevLine.mc') else ''


def ints(name):
    m = re.search(rf'const {name} = \[([\d,\s]+)\]', devline)
    return [int(x) for x in m.group(1).split(',')] if m else []


sizes, faces = ints('SIZES'), ints('FACES')
m = re.search(r'const TYPEFACES = \[([^\]]*)\]', devline)
ok(len(sizes) == len(faces) > 0 and all(0 <= f < len(TRIAL_FACES) for f in faces),
   f"DevLine.SIZES and FACES must name one size and one of {len(TRIAL_FACES)} typefaces per entry (found {sizes}, {faces})")
ok(m is not None and re.findall(r'"(\w+)"', m.group(1)) == ['Saira', 'Semi'],
   "DevLine.TYPEFACES must be Saira and Semi, in TRIAL_FACES' order")


def floats(name):
    m = re.search(rf'const {name} = \[([\d.,\s]+)\]', devline)
    return [float(x) for x in m.group(1).split(',')] if m else []


ascenders, caps = floats('ASCENDERS'), floats('CAPS')
ok(len(ascenders) == len(caps) == len(TRIAL_FACES), "DevLine must declare ASCENDERS and CAPS, one per typeface")
want_trial = {}
for size, fi in zip(sizes, faces):
    tag, stem = TRIAL_FACES[fi] if 0 <= fi < len(TRIAL_FACES) else ('?', '?')
    for role in ('Time', 'Figures', 'Labels'):
        want_trial[f'{role}{tag}{size}'] = (f'{stem}-{TRIAL_WEIGHT[role]}', size // 2 if role == 'Labels' else size, role)
n_entries = len(sizes)
ok(len(want_trial) == 3 * n_entries, f"the trial must be {3 * n_entries} fonts, three for each of {n_entries} entries (found {len(want_trial)})")
# Each font of DevLine.fonts must be one of them, and each of them in DevLine.fonts.
used = set(re.findall(r'Rez\.Fonts\.(\w+)', devline))
ok(used == set(want_trial), f"DevLine.fonts must load exactly the trial's fonts"
   + ("" if used == set(want_trial) else f" (differs at {sorted(used ^ set(want_trial))})"))
# Each typeface's ascender and cap height per em, as the face takes them (DevLine.ASCENDERS and
# CAPS), must be its TTF's: from them the face recovers the em from a font's ascent and the
# digits' height from the em.
for i, (tag, stem) in enumerate(TRIAL_FACES):
    path = f'{TRIAL_CONF}/{stem}-SemiBold.ttf'
    if os.path.exists(path) and i < len(ascenders):
        upm, asc, cap = ttf_metrics(path)
        ok(abs(asc / upm - ascenders[i]) < 0.0005 and cap is not None and abs(cap / upm - caps[i]) < 0.0005,
           f"DevLine's ascender and cap height for {stem} must be its TTF's, {asc / upm} and {(cap or 0) / upm}")

conf = read(f'{TRIAL_CONF}/fonts.xml') if os.path.exists(f'{TRIAL_CONF}/fonts.xml') else ''
got_trial = {}
for fid, fn in FONT_RE.findall(conf):
    m = re.match(r'(.+)-(\d+)\.fnt$', fn)
    got_trial[fid] = (m.group(1), int(m.group(2))) if m else (fn, -1)
ok(got_trial == {k: v[:2] for k, v in want_trial.items()},
   f"{TRIAL_CONF}/fonts.xml must declare exactly the trial's fonts, each at its size"
   + ("" if got_trial == {k: v[:2] for k, v in want_trial.items()} else
      f" (differs at {sorted(set(got_trial.items()) ^ {(k, v[:2]) for k, v in want_trial.items()})[:4]})"))
ok(not set(got_trial) & set(refsize), "no trial font may reuse a store font's id")
tres = json.loads(read(f'{TRIAL_CONF}/resolutions.json')) if os.path.exists(f'{TRIAL_CONF}/resolutions.json') else {}
one = {'resolution': [416, 416], 'shape': 'round'}
ok(tres.get('reference') == one and tres.get('targets') == [one],
   f"{TRIAL_CONF}/resolutions.json must have 416x416 round as its reference and its one target")
tcs = ({c['fontId']: c['fontCharset'] for c in json.loads(read(f'{TRIAL_CONF}/charsets.json'))}
       if os.path.exists(f'{TRIAL_CONF}/charsets.json') else {})
want_cs = {k: TRIAL_CHARSETS[v[2]] for k, v in want_trial.items()}
ok({k: ''.join(sorted(v)) for k, v in tcs.items()} == {k: ''.join(sorted(v)) for k, v in want_cs.items()},
   f"{TRIAL_CONF}/charsets.json must give each trial font exactly its role's glyphs {TRIAL_CHARSETS}")
# What the trial draws in its labels' font is AM, PM and BPM; the date keeps the store's Labels.
ok(set('AMPMBPM') <= set(TRIAL_CHARSETS['Labels']) and 'dateFont' in face and 'Rez.Fonts.Labels' in face,
   "the trial's labels must hold AM, PM and BPM, and the date be drawn in the store's Labels")
for stem in sorted({v[0] for v in want_trial.values()}):
    ok(os.path.exists(f'{TRIAL_CONF}/{stem}.ttf'), f"{TRIAL_CONF}/{stem}.ttf must be there")
for family in sorted({stem for _, stem in TRIAL_FACES}):
    lic = f'{TRIAL_CONF}/OFL-{family}.txt'
    ok(os.path.exists(lic) and 'SIL OPEN FONT LICENSE' in read(lic), f"{family}'s licence must be beside it ({lic})")
for f in sorted(os.listdir(TRIAL_CONF)) if os.path.isdir(TRIAL_CONF) else []:
    if os.path.islink(f'{TRIAL_CONF}/{f}'):
        ok(os.path.realpath(f'{TRIAL_CONF}/{f}') == os.path.realpath(f'resources/fonts/{f}'),
           f"{TRIAL_CONF}/{f} must link to the store's resources/fonts/{f}")

outs = sorted(d for d in os.listdir(TRIAL) if d.startswith('resources-')) if os.path.isdir(TRIAL) else []
ok(outs == ['resources-round-416x416'], f"{TRIAL} must have one output directory, resources-round-416x416 (found {outs})")
text = read(f'{TRIAL_OUT}/fonts.xml') if os.path.exists(f'{TRIAL_OUT}/fonts.xml') else ''
ok(scaler_shape(text) and font_elements(text) == font_elements(conf),
   f"{TRIAL_OUT}/fonts.xml must be the scaler's output of {TRIAL_CONF}/fonts.xml")
declared = set(dict(FONT_RE.findall(text)).values())
files = set(os.listdir(TRIAL_OUT)) if os.path.isdir(TRIAL_OUT) else set()
missing = sorted(f for fn in declared for f in (fn, fn[:-4] + '.png') if f not in files)
extra = sorted(f for f in files if f.endswith(('.fnt', '.png')) and f not in declared | {d[:-4] + '.png' for d in declared})
ok(not missing and not extra, f"{TRIAL_OUT} must hold every trial bitmap and nothing else"
   + (f" (missing {missing[:3]}, extra {extra[:3]})" if missing or extra else ""))
bad = []
family_of = {stem: i for i, (_, stem) in enumerate(TRIAL_FACES)}
for fid, (stem, size, role) in sorted(want_trial.items()):
    path = f'{TRIAL_OUT}/{stem}-{size}.fnt'
    i = family_of[stem.rsplit('-', 1)[0]]
    if not os.path.exists(path) or i >= len(ascenders):
        continue
    _, base, adv = fnt(path)
    # ttf2bmp rounds the ascent up: the base is ceil(size x ascender), the size for Barlow.
    want_base = math.ceil(size * ascenders[i] - 1e-6)
    if sorted(adv) != sorted(TRIAL_CHARSETS[role]) or base != want_base:
        bad.append(f"{path}: holds {''.join(sorted(adv))!r}, base {base} for {want_base}")
    # And DevLine.capHeight's recovery of the em from that ascent is exact.
    if int(base / ascenders[i]) != size:
        bad.append(f"{path}: the em recovered from its ascent {base} is {int(base / ascenders[i])}, not {size}")
ok(not bad, "every trial bitmap holds exactly its charset, its base is ceil(size x ascender), and the em "
   "comes back from it" + (f" ({bad[:2]})" if bad else ""))
bad = []
for i, (_, stem) in enumerate(TRIAL_FACES):
    if i < len(caps):
        bad += check_caps([(f'{TRIAL_OUT}/{st}-{size}.fnt', size) for st, size, role in want_trial.values()
                           if role != 'Labels' and st.rsplit('-', 1)[0] == stem], caps[i])
ok(not bad, "the digits of every trial Time and Figures bitmap must be round(DevLine.CAPS x size) high"
   + (f" (they are not: {bad[:3]})" if bad else ""))

# Development only: the output on dev.jungle's resource path and on no other jungle's, the
# configuration on none, and no trial typeface in the store's configuration. tools/check-dev-leak.py
# and make check-store look in the built binaries for the trial's menu entries and property.
def resource_paths(name):
    lines = [line.split('#', 1)[0] for line in read(name).splitlines()]
    return ';'.join(line.split('=', 1)[1] for line in lines if re.match(r'\s*[\w.-]*resourcePath\s*=', line)).split(';')


out_dir = f'{TRIAL}/resources-round-416x416'
ok(out_dir in [p.strip() for p in resource_paths('dev.jungle')], f"dev.jungle must have {out_dir} on its resourcePath")
for name in ('monkey.jungle', 'lite.jungle', 'premium.jungle'):
    ok(not any(p.strip().startswith(TRIAL) for p in resource_paths(name)),
       f"{name} must have none of the trial's fonts ({TRIAL}) on its resourcePath: Lite and Premium carry none")
ok(not any(p.strip().startswith(f'{TRIAL}/resources/') or p.strip() == f'{TRIAL}/resources'
           for name in ('monkey.jungle', 'lite.jungle', 'premium.jungle', 'dev.jungle') for p in resource_paths(name)),
   f"{TRIAL}/resources, the scaler's configuration, must be on no resourcePath")
store_xml = read('resources/fonts/fonts.xml') + ''.join(
    read(f'{x}/fonts/fonts.xml') for x in dirs if os.path.exists(f'{x}/fonts/fonts.xml'))
ok(not any(stem in store_xml for _, stem in TRIAL_FACES) and not any(f'"{fid}"' in store_xml for fid in want_trial),
   "no store fonts.xml may name a trial font, Barlow Semi Condensed or Saira Semi Condensed")

# ------------------------------------------------------------------- the tables
print("\nTABLES")
ROW_RE = re.compile(r'^\|\s*(\d+)\s*x\s*(\d+)\s*\|\s*(\w+)\s*\|\s*(\w+)\s*\|\s*([\w ]+?)\s*\|\s*(\d+)\s*\|$')


def table(text, heading):
    """The lines of the first table after a heading."""
    out = []
    for line in text.split(heading, 1)[1].splitlines() if heading in text else []:
        if line.startswith('|'):
            out.append(line)
        elif out:
            break
    return out


fonts_md = read('fonts.md') if os.path.exists('fonts.md') else ''
got = {}
for line in table(fonts_md, '# Font sizes by resolution'):
    m = ROW_RE.match(line.strip())
    if m:
        got[(int(m.group(1)), int(m.group(2)), m.group(3), m.group(4))] = int(m.group(6))
want = {(w, h, s, fid): size_at(fid, w, h) for w, h, s in targets for fid in refsize}
ok(got == want, "fonts.md must have one row per target and font, at round(reference x k)"
   + ("" if got == want else f" (differs at {sorted(set(got.items()) ^ set(want.items()))[:3]})"))

by_element = table(fonts_md, '# Font sizes by element')
page = read(README)
START, END = '<!-- fonts.md: start -->', '<!-- fonts.md: end -->'
if WRITE:
    if START in page and END in page:
        head, rest = page.split(START, 1)
        page = head + START + '\n' + '\n'.join(by_element) + '\n' + END + rest.split(END, 1)[1]
        with open(README, 'w', encoding='utf-8') as f:
            f.write(page)
        print(f"  wrote fonts.md's table into {README}")
    else:
        ok(False, f"{README} must have a {START} ... {END} block to write the table into")
block = page.split(START, 1)[1].split(END, 1)[0].strip().splitlines() if START in page and END in page else []
ok(bool(by_element) and block == by_element, f"{README}'s size table must be fonts.md's, line for line (make fonts copies it)")
paragraphs = [' '.join(b.split()) for b in re.split(r'\n\s*\n', page)]
prose = [b for b in paragraphs if 'reference resolution' in b.lower()]
ok(any(re.search(rf'\b{rw}\s*[x×]\s*{rh}\b', b) and 'resolutions.json' in b for b in prose),
   f"{README} must name the reference resolution, {rw}x{rh}, and resolutions.json, in one paragraph")

print()
if fail:
    print(f"{len(fail)} check(s) failed.")
    sys.exit(1)
print("Font configuration is consistent.")
