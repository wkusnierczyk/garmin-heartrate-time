#!/usr/bin/env python3
"""Check that the bitmap fonts agree with their configuration, the design and docs/fonts.md.

    python3 tools/check-font-config.py                  (make check-fonts)
    python3 tools/check-font-config.py --write          (make fonts: record the hashes, copy fonts.md's table into docs/fonts.md)

Adapted from Climber Time's. The sources of truth are resources/fonts/resolutions.json (the
reference resolution and the targets), resources/fonts/fonts.xml (each font's typeface and its
size at the reference, in its .fnt filename) and resources/fonts/charsets.json (each font's
glyphs). garmin-font-scaler derives everything else: the resources-<family>/fonts directories
and fonts.md, whose first table docs/fonts.md copies (#58). This script derives what those must be and
checks them, never the reverse. It also holds every size to the design's (DESIGN.md §6.1, the
fractions in source/utils/Layout.mc), every text the face draws to the glyphs of the font it is
drawn in, the typefaces and every bitmap to the SHA-256 hashes make fonts records in
fonts.sha256, and, where the SDK's device definitions are present, the families of the
products in manifest.xml to exactly the targets. Pure Python, no SDK, no font tools.

Every text is Saira Semi Condensed (owner, 2026-12-03, #43, #52): the time and the heart rate,
and, Medium, AM/PM at half the line's size, the date, the plots' small texts, and the
gauge's bottom line and low / avg / high's values (#75). Saira's ascender
and the digits' cap height, which the heart's height follows, are read from its TTF and held to
Layout.ASCENDER and Layout.CAP; the cap height is measured in every bitmap of the time and the
figures, and the em the face reads back from each line font's ascent (Layout.em) is checked.

The bitmaps are named HeartrateSemiCondensed (NAME), not after the typeface (owner, 2026-12-03,
#50): they are a Modified Version of Saira Semi Condensed under the SIL OFL, whose reserved font
name, read from the licence, no bitmap may carry, in its file name, its face= line, its page's
file name or its PNG's metadata. make fonts cuts them from the unchanged TTFs, read under NAME
(the Makefile's FONT_NAME and TYPEFACE, held to NAME and SAIRA here); ttf() maps a bitmap's
name back to its TTF. What the build carries of the licence is held to the licence file word for
word (#66): the About page's copyright line, and the licence page's blocks (licence_blocks()).

Last, the fit: the widest line a 12- or a 24-hour watch can draw, worked out from every target's
bitmaps (their advances, as Dc.getTextWidthInPixels sums them) with the face's own arithmetic
(LineLayout, Layout.frame, DevLine.fit), against the room of the centre layout (the round
screen less DevLine.MARGIN) and of the gauge (its inside). It prints a table per family, fails
on any overrun (owner, 2026-12-03: none is acceptable), and checks that its figures at 416 are
the ones the unit test measured on the simulator with the same bitmaps (DevLineTest.FIT).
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
# the seconds, #43); LineLabels AM and PM under the line, weight 500 (no BPM under the heart rate
# since #91, owner, 2026-12-06, and so no B); Labels the date, weight 500. The heart is a polygon (source/utils/Heart.mc), not a glyph.
CHARSETS = {
    'Time': '0123456789:',
    'Figures': '0123456789-',
    'LineLabels': 'AMP',
    'Labels': 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 ',
    # The plot's axis (#16): the end labels' weekdays, months and times, the scale's values, the
    # distribution's durations and zone names (#17), and the empty-history text.
    'Axis': 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 :.<hmacdefginorstw',
    # The gauge's bottom line (owner, 2026-12-04, #75): the interval's short and long names (1h,
    # 1 hour, 1 day, 24 hours, 1 week), the scale's bounds with an en dash between them; and low /
    # avg / high's values, drawn in the same font: no more than that.
    'BottomLine': '0123456789 \u2013adehkorsuwy',
    # Always-on (#67, owner's pick 2026-12-04): the time and the heart rate, the dashes of a
    # missing one included, weight 600; AM and PM after the time, weight 600 (no BPM after the
    # heart rate since #91, owner, 2026-12-06, and so no B).
    'AlwaysOnFigures': '0123456789:-',
    'AlwaysOnLabels': 'AMP',
}
# The typeface of each font, and the design's size for it: the constant in Layout.mc that is its
# fraction of s = min(W, H). The time and the heart rate are Saira Semi Condensed (owner,
# 2026-12-03, #43), and so is every label (owner, on the wrist, 2026-12-03, #52).
# SAIRA is the typeface's own name, its TTFs' and its licence's; NAME the bitmaps' (#50).
SAIRA = 'SairaSemiCondensed'
NAME = 'HeartrateSemiCondensed'
FACES = {'Time': f'{NAME}-SemiBold', 'Figures': f'{NAME}-Medium', 'LineLabels': f'{NAME}-Medium',
         'Labels': f'{NAME}-Medium', 'Axis': f'{NAME}-Medium', 'BottomLine': f'{NAME}-Medium',
         'AlwaysOnFigures': f'{NAME}-SemiBold', 'AlwaysOnLabels': f'{NAME}-SemiBold'}
DESIGN = {'Time': 'TIME_SIZE', 'Figures': 'TIME_SIZE', 'LineLabels': 'LABEL_SIZE', 'Labels': 'DATE_SIZE',
          'Axis': 'AXIS_SIZE', 'BottomLine': 'BOTTOM_SIZE', 'AlwaysOnFigures': 'ALWAYS_ON_SIZE',
          'AlwaysOnLabels': 'ALWAYS_ON_LABEL_SIZE'}
LICENCES = [f'resources/fonts/OFL-{SAIRA}.txt']
# Connect IQ's deviceFamily shapes; any other spelling makes a directory the compiler never
# selects, silently (wkusnierczyk/garmin-matrix-time#39).
CIQ_SHAPES = {'round', 'semiround', 'rectangle', 'semioctagon'}

# Where the SDK manager keeps the device definitions: macOS, then Linux. CIQ_DEVICES overrides.
DEVICE_DIRS = ['~/Library/Application Support/Garmin/ConnectIQ/Devices', '~/.Garmin/ConnectIQ/Devices']
HASHES = 'fonts.sha256'
PAGE = 'docs/fonts.md'   # the fonts page, which copies fonts.md's size table (#58)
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


def ttf(stem):
    """The TTF a bitmap's stem (NAME-<weight>) is cut from: SAIRA-<weight>.ttf, as make fonts
    links it."""
    return f"resources/fonts/{SAIRA}{stem[len(NAME):]}.ttf" if stem.startswith(NAME) else f"resources/fonts/{stem}.ttf"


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
    ok(os.path.exists(ttf(stem)), f"{ttf(stem)}, which {stem} is cut from, must be there")
for lic in LICENCES:
    ok(os.path.exists(lic) and 'SIL OPEN FONT LICENSE' in read(lic), f"each typeface's licence must be beside it ({lic})")
# make fonts reads the TTFs under the bitmaps' name: its two names must be these (#50).
_mk = read('Makefile')
_mk_names = [re.search(rf'^{v} := (\S+)$', _mk, re.M) for v in ('FONT_NAME', 'TYPEFACE')]
ok([m.group(1) if m else None for m in _mk_names] == [NAME, SAIRA],
   f"the Makefile's FONT_NAME and TYPEFACE must be {NAME} and {SAIRA}, the names make fonts cuts the bitmaps under and from")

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

# The bitmaps are a Modified Version of the typeface under the SIL OFL (FAQ 2.2: a change of format
# is a modification), and a Modified Version may not carry a Reserved Font Name (#50). The names
# are read from the licences ('with reserved font name "Saira"'); none may be in a bitmap's file
# name, in any line of a .fnt (its face= and its page's file=), in a fonts.xml, or in a .png's
# chunks other than the image data, compressed text chunks inflated.
RESERVED = sorted({n for lic in LICENCES if os.path.exists(lic)
                   for n in re.findall(r'[Rr]eserved [Ff]ont [Nn]ames? "([^"]+)"', read(lic))})
ok(RESERVED == ['Saira'], f"the licence must declare the reserved font name Saira (found {RESERVED})")

# The About page carries the typeface's copyright notice (#66, the licence's condition 2): its
# string must be the licence's first line, word for word, so that the two cannot drift apart.
_about = re.search(r'<string id="AboutCopyright">([^<]*)</string>', read('resources/strings/strings.xml'))
_notice = read(LICENCES[0]).splitlines()[0].strip() if os.path.exists(LICENCES[0]) else None
ok(_about is not None and _notice is not None and _about.group(1).replace('&quot;', '"') == _notice,
   "the About page's AboutCopyright must be the licence's first line, word for word")


def licence_blocks(text):
    """The licence file as the licence page shows it (DESIGN.md §15.5, #66): each paragraph (lines
    between blank lines) with its hard line breaks rejoined by single spaces, the dashed rules left
    out, and a paragraph's all-capital first line (PREAMBLE...) a block of its own."""
    blocks = []
    for para in re.split(r'\n\s*\n', text.replace('\r', '')):
        lines = [s.strip() for s in para.split('\n')]
        lines = [s for s in lines if s and not re.fullmatch(r'-+', s)]
        if not lines:
            continue
        if len(lines) > 1 and re.fullmatch(r'[A-Z &]+', lines[0]):
            blocks.append(lines.pop(0))
        blocks.append(re.sub(r'\s+', ' ', ' '.join(lines)))
    return blocks


# The licence page carries the licence's full text (#66, condition 2: "this license"): its string
# resources, Licence01 on, in order, must be the licence file's blocks word for word, and the list
# Licence.ids() loads them by must name them all, in the same order.
_strings = 'resources/strings/licence.xml'
if os.path.exists(_strings) and os.path.exists(LICENCES[0]):
    import xml.etree.ElementTree as ET
    _found = [(e.get('id'), e.text or '') for e in ET.parse(_strings).getroot().iter('string')]
    _want = licence_blocks(read(LICENCES[0]))
    _ids = [f'Licence{i:02d}' for i in range(1, len(_want) + 1)]
    ok([i for i, _ in _found] == _ids,
       f"{_strings} must hold Licence01 to Licence{len(_want):02d}, in order, and nothing else")
    _bad = [i for (i, t), w in zip(_found, _want) if t != w]
    ok(len(_found) == len(_want) and not _bad,
       f"the licence page's strings must be {LICENCES[0]}'s {len(_want)} blocks, word for word"
       + (f" (differ: {_bad[:3]})" if _bad else ""))
    # Licence.ids() names them through a local for Rez.Strings (r.Licence01): every .LicenceNN in
    # the code, comments left out, so that an id commented out counts as gone.
    _code = re.sub(r'/\*.*?\*/|//[^\n]*', '', read('source/Licence.mc'), flags=re.S)
    _loaded = re.findall(r'\.(Licence\d+)\b', _code)
    ok(_loaded == _ids, "Licence.ids() must load every licence block, in order")
    # Licence.kindOf takes a text longer than HEADING_MAX for a paragraph without looking at its
    # characters, so every heading must be no longer.
    _max = re.search(r'const HEADING_MAX = (\d+);', _code)
    _heads = [b for b in _want if re.fullmatch(r'[A-Z &]+', b)]
    ok(_max is not None and _heads and all(len(b) <= int(_max.group(1)) for b in _heads),
       "every heading of the licence must be no longer than Licence.HEADING_MAX"
       + (f" ({max(len(b) for b in _heads)} > {_max.group(1)})" if _max and _heads and max(len(b) for b in _heads) > int(_max.group(1)) else ""))
else:
    ok(False, f"{_strings} and {LICENCES[0]} must exist")


def png_text(path):
    """Every chunk of a PNG but its image data, as bytes: where a name could be (tEXt, iTXt...).
    The text of a zTXt chunk, and of an iTXt chunk whose compression flag is set, is deflated,
    so it is inflated here before it is matched; one that does not inflate is kept as it is."""
    with open(path, 'rb') as f:
        data = f.read()
    i, out = 8, b''
    while i + 8 <= len(data):
        n, kind = struct.unpack('>I4s', data[i:i + 8])
        body = data[i + 8:i + 8 + n]
        if kind != b'IDAT':
            out += kind + body
            try:
                if kind == b'zTXt':
                    # keyword, NUL, compression method (one byte), the deflated text
                    k = body.index(b'\0')
                    out += b' ' + zlib.decompress(body[k + 2:])
                elif kind == b'iTXt':
                    # keyword, NUL, compression flag, method, language tag, NUL, translated
                    # keyword, NUL, the text (deflated when the flag is 1)
                    k = body.index(b'\0')
                    if body[k + 1] == 1:
                        rest = body[k + 3:]
                        t = rest.index(b'\0', rest.index(b'\0') + 1)
                        out += b' ' + zlib.decompress(rest[t + 1:])
            except (ValueError, IndexError, zlib.error):
                pass
        i += 12 + n
    return out


carrying = []
for d in ['resources/fonts'] + [f"{x}/fonts" for x in dirs]:
    if not os.path.isdir(d):
        continue
    for f in sorted(os.listdir(d)):
        path = f'{d}/{f}'
        if f.endswith('.fnt') or f == 'fonts.xml':
            text = f + read(path)
        elif f.endswith('.png'):
            text = f + png_text(path).decode('latin-1')
        else:
            continue
        if any(n.lower() in text.lower() for n in RESERVED) and not (f == 'fonts.xml' and d == 'resources/fonts'):
            carrying.append(path)
# resources/fonts/fonts.xml names the TTFs in a comment, which is not the bitmaps' name: only its
# filename attributes are held to it.
if any(n.lower() in fn.lower() for _, fn in FONT_RE.findall(read('resources/fonts/fonts.xml')) for n in RESERVED):
    carrying.append('resources/fonts/fonts.xml')
ok(not carrying, f"no bitmap and no fonts.xml filename may carry the reserved name {RESERVED}"
   + (f" (found {len(carrying)}: {carrying[:3]})" if carrying else ""))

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
# The manifest's families must be exactly the targets: no product without fonts, no fonts for
# no product (#42 restored this after the manifests went back to the 69 products).
products = re.findall(r'<iq:product id="([^"]+)"', read('manifest.xml'))
if dev_dir is None:
    print(f"  SKIP  every product has a font family: no device definitions (looked in "
          f"{', '.join(DEVICE_DIRS)}; set CIQ_DEVICES)")
else:
    families, missing = {}, []
    for p in products:
        f = os.path.join(dev_dir, p, 'compiler.json')
        if os.path.exists(f):
            families.setdefault(json.loads(read(f))['deviceFamily'], []).append(p)
        else:
            missing.append(p)
    ok(bool(products), "manifest.xml must list at least one product")
    ok(not missing, f"every product in manifest.xml must have a device definition in {dev_dir}"
       + (f" (missing {missing})" if missing else ""))
    want_fam = {f"{s}-{w}x{h}" for w, h, s in targets}
    ok(set(families) == want_fam,
       f"the {len(products)} products' families must be exactly resolutions.json's targets"
       + ("" if set(families) == want_fam else
          f" (without fonts: {sorted(set(families) - want_fam)}, no product: {sorted(want_fam - set(families))})"))

# The typefaces and every bitmap, by the hashes make fonts records: a changed TTF, or a bitmap
# copied over another of the same name, passes every other check.
hashed = sorted([ttf(stem) for stem in {s for s, _ in refsize.values()}] +
                [f'{d}/{f}' for d in ['resources/fonts'] + [f"{x}/fonts" for x in dirs]
                 if os.path.isdir(d) for f in os.listdir(d) if f.endswith(('.fnt', '.png'))])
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
layout = read('source/utils/Layout.mc')
_m = re.search(r'const ASCENDER = ([\d.]+);', layout), re.search(r'const CAP = ([\d.]+);', layout)
ok(all(_m), "Layout.mc must declare ASCENDER and CAP, Saira Semi Condensed's ascender and cap height per em")
ASC, CAP = (float(x.group(1)) if x else 1.0 for x in _m)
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
        # ttf2bmp's base is the size times the typeface's ascender, rounded up: Saira's is
        # ASCENDER of it.
        # The face places a baseline at the top plus Graphics.getFontAscent, and reads a line
        # font's em back from it (Layout.em): that must give the size again.
        want = math.ceil(size * ASC - 1e-6) if stem.startswith(NAME) else size
        if base != want:
            ok(False, f"{path}: base {base} must be {want}, the baseline the face draws to"); bad += 1
        if stem.startswith(NAME) and int(base / ASC) != size:
            ok(False, f"{path}: Layout.em gives {int(base / ASC)} back from its ascent {base}, not {size}"); bad += 1
if not bad:
    ok(True, "every bitmap holds exactly its charset, its base is ceil(size x ascender), and the em comes back from it")

# Every text the face draws or measures must be in the font it is drawn in: a missing glyph is
# drawn as nothing and measured at a fallback width, without a word (playbook, fonts.md). The
# code's own texts are read out of the source, so one added there is checked here.
face = read('source/Face.mc')
font_of = {'timeFont': 'Time', 'figureFont': 'Figures', 'labelFont': 'LineLabels',
           'aodFigures': 'AlwaysOnFigures', 'aodLabels': 'AlwaysOnLabels'}
measured = re.findall(r'getTextWidthInPixels\("([^"]*)",\s*(\w+)\)', face)
ok(len(measured) >= 8 and all(v in font_of for _, v in measured)
   and {'aodFigures', 'aodLabels'} <= {v for _, v in measured},
   f"Face.mc's getTextWidthInPixels literals must each name one of {sorted(font_of)} ({measured})")
for text, var in measured:
    if var in font_of:
        ok(set(text) <= set(CHARSETS[font_of[var]]), f"Face.mc measures {text!r} in {font_of[var]}, which must hold it")
# Which font each part is drawn in: Face.fontIds' order, and Face.fontFor's index per role.
ids = re.findall(r'Rez\.Fonts\.(\w+)', re.search(r'function fontIds\(\)[^{]*\{(.*?)\n    \}', face, re.S).group(1))
ok(ids == ['Time', 'Figures', 'LineLabels', 'Labels', 'BottomLine'],
   f"Face.fontIds must load Time, Figures, LineLabels, Labels and BottomLine (low / avg / high's values), in order ({ids})")
aod_ids = re.findall(r'Rez\.Fonts\.(\w+)', re.search(r'function alwaysOnFontIds\(\)[^{]*\{(.*?)\n    \}', face, re.S).group(1))
ok(aod_ids == ['AlwaysOnFigures', 'AlwaysOnLabels'],
   f"Face.alwaysOnFontIds must load AlwaysOnFigures and AlwaysOnLabels, in order ({aod_ids})")
fontfor = dict(re.findall(r'case LineLayout\.(\w+): return (\d);', face))
ok(fontfor == {'RATE': '1', 'MERIDIEM': '2', 'DATE': '3', 'VALUE': '4'},
   f"Face.fontFor must draw the rate in Figures, AM/PM in LineLabels, the date in Labels, "
   f"low / avg / high's values in BottomLine ({fontfor})")
drawn = {
    'Labels': re.findall(r'"([A-Z]{3})"', read('source/utils/DateText.mc')),
    # AM and PM; and anything else the awake line writes in it (LineLayout's own texts), so
    # that a text put back there needs its glyphs back (BPM went in #91).
    'LineLabels': re.findall(r'"([A-Z]{2})"', read('source/utils/TimeText.mc')) +
                  re.findall(r'"([A-Z]+)"', re.sub(r'//[^\n]*', '', read('source/utils/LineLayout.mc'))),
    'Figures': re.findall(r'const NONE = "([^"]*)"', read('source/utils/HeartRate.mc')),
    # The gauge's bottom line (#75): every string literal of BottomLine (the interval's short and
    # long names, the en dash) and the bounds' digits; and low / avg / high's whole numbers of
    # beats a minute, formatted "%d" (Stats.group).
    'BottomLine': [s for s in re.findall(r'"([^"]*)"', re.sub(r'//[^\n]*', '', read('source/utils/BottomLine.mc')))
                   if not s.startswith('%')] + ['0123456789'] +
                  (['0123456789'] if '.format("%d")' in read('source/utils/Stats.mc') else ['?']),
    # Always-on (#67): the time's digits and colon, the heart rate's digits and HeartRate.NONE;
    # AM and PM, and anything else AlwaysOn writes (its own texts; BPM went in #91).
    'AlwaysOnFigures': ['0123456789:'] + re.findall(r'const NONE = "([^"]*)"', read('source/utils/HeartRate.mc')),
    'AlwaysOnLabels': re.findall(r'"([A-Z]{2})"', read('source/utils/TimeText.mc')) +
                      re.findall(r'"([A-Z]+)"', re.sub(r'//[^\n]*', '', read('source/utils/AlwaysOn.mc'))),
    # The plot's axis (#16): the end labels' weekdays, months, times and AM or PM, the scale's
    # values, and the empty-history text.
    'Axis': re.findall(r'"([A-Z]{2,3})"', read('source/utils/DateText.mc')) +
            re.findall(r'"([A-Z]{2})"', read('source/utils/TimeText.mc')) +
            re.findall(r'const (?:EMPTY|OFF)_TEXT = "([^"]*)"', read('source/utils/Timeline.mc')) +
            re.findall(r'"([0-9: ]+(?: AM)?)"', read('source/utils/Timeline.mc')) + ['0123456789:'] +
            # The distribution (#17): the zones' names, the durations' units and decimal point, and
            # the scale's 0; every string literal of the two files but the format strings.
            [t for p in ('source/utils/Distribution.mc', 'source/DistributionDraw.mc')
             for t in re.findall(r'"([^"]+)"', read(p)) if not t.startswith('%')],
}
ok(len(drawn['Labels']) == 7 + 12, f"the weekdays and the months must be found in the source ({len(drawn['Labels'])} texts)")
ok(sorted(set(drawn['LineLabels'])) == ['AM', 'PM'], f"AM and PM, and nothing else, must be found in the source ({drawn['LineLabels']})")
ok(len(drawn['Figures']) == 1, "HeartRate.NONE must be found in the source")
ok(sorted(set(drawn['AlwaysOnLabels'])) == ['AM', 'PM'] and len(drawn['AlwaysOnFigures']) == 2,
   f"always-on's AM and PM, and nothing else, and HeartRate.NONE must be found in the source ({drawn['AlwaysOnLabels']})")
for fid in ('LineLabels', 'AlwaysOnFigures', 'AlwaysOnLabels'):
    _drawn_chars = {c for t in drawn[fid] for c in t}
    ok(set(CHARSETS[fid]) == _drawn_chars, f"{fid} must hold no glyph {'the line' if fid == 'LineLabels' else 'always-on'} never draws"
       + ("" if set(CHARSETS[fid]) == _drawn_chars else f" (extra {sorted(set(CHARSETS[fid]) - _drawn_chars)})"))
ok({'1', 'h', 'd', '24', 'w', '1 hour', '1 day', '24 hours', '1 week', '\u2013'} <= set(drawn['BottomLine']),
   f"the interval's short and long names and the en dash must be found in BottomLine.mc ({drawn['BottomLine']})")
_bottom_drawn = {c for t in drawn['BottomLine'] for c in t}
ok(set(CHARSETS['BottomLine']) == _bottom_drawn, "BottomLine must hold no glyph the bottom line and low / avg / high never draw"
   + ("" if set(CHARSETS['BottomLine']) == _bottom_drawn else f" (extra {sorted(set(CHARSETS['BottomLine']) - _bottom_drawn)})"))
ok(len(drawn['Axis']) >= 7 + 12 + 2 + 1 and {'00:00', '24:00', '12:00 AM'} <= set(drawn['Axis'])
   and len({t for t in drawn['Axis'] if t.startswith('recording')}) >= 2,
   f"the weekdays, the months, AM, PM, Timeline.EMPTY_TEXT and OFF_TEXT and the day's ends must be found in the source ({len(drawn['Axis'])} texts)")
ok({'<Z1', 'Z5', 'm', 'h', '.', '0'} <= set(drawn['Axis']),
   "the distribution's zone names, the durations' m, h and decimal point, and its 0 must be found in the source")
for fid, texts in drawn.items():
    missing = sorted({c for t in texts for c in t} - set(CHARSETS[fid]))
    ok(not missing, f"{fid} must hold every character the face draws in it" + (f" (missing {missing})" if missing else ""))

# ---------------------------------------------------------------------- design
# DESIGN.md §6.1: the time and the heart rate are 0.125 of s = min(W, H), AM/PM half
# that, the date 0.053. The scaler's factor from a square reference is min(W, H) / 416 too, and
# it rounds half to even, as Python's round does: so each size it derives must be the design's
# fraction of s rounded so. (Geometry.len rounds half up, a pixel more at 260 for the time and at
# 360 for the labels: the face reads the line's em from its fonts, Layout.em.)
print("\nDESIGN")
bad = 0
for w, h, shape in targets:
    row = []
    for fid in sorted(refsize):
        m = re.search(rf'const {DESIGN[fid]} = ([\d.]+);', layout)
        want = round(float(m.group(1)) * min(w, h)) if m else -1
        got = size_at(fid, w, h)
        row.append(f"{fid} {got}")
        if got != want:
            ok(False, f"{w}x{h} {fid}: the font is {got}, the design's "
                      f"Layout.{DESIGN[fid]} gives {want}"); bad += 1
    print(f"        {w}x{h}: {', '.join(row)}")
if not bad:
    ok(True, "every target's sizes are the design's, Layout's fractions of min(W, H)")

# --------------------------------------------------------- the digits' height
# The heart is as tall as the digits (#43): the face takes their cap height as Layout.cap of the
# time font's em, so Layout.CAP must be what the bitmaps have, and Layout.ASCENDER and CAP
# Saira's own.
print("\nCAP HEIGHT")
for stem in sorted({stem for stem, _ in refsize.values() if stem.startswith(NAME)}):
    path = ttf(stem)
    if os.path.exists(path):
        upm, asc, cap = ttf_metrics(path)
        ok(abs(asc / upm - ASC) < 0.0005 and cap is not None and abs(cap / upm - CAP) < 0.0005,
           f"{stem}'s ascender and cap height must be Layout.ASCENDER and Layout.CAP of its em "
           f"(they are {asc / upm:.4f} and {(cap or 0) / upm:.4f})")


def check_caps(paths, share):
    bad = []
    for path, size in paths:
        if not os.path.exists(path):
            continue
        got = cap_height(path)
        want = int(share * size + 0.5)
        if got != want:
            bad.append(f"{path} {got} for {want}")
    return bad


store_caps = [(f"resources-{shape}-{w}x{h}/fonts/{refsize[fid][0]}-{size_at(fid, w, h)}.fnt", size_at(fid, w, h))
              for w, h, shape in targets for fid in ('Time', 'Figures', 'AlwaysOnFigures') if fid in refsize]
bad = check_caps(store_caps, CAP)
ok(not bad, f"the digits of every Time, Figures and AlwaysOnFigures bitmap ({len(store_caps)}) must be round(Layout.CAP x size) high"
   + (f" (they are not: {bad[:3]})" if bad else ""))

# The trials of #43 and #52 are over: no fonts of their own may come back.
ok(not os.path.exists('dev/fonts'), "the trials' fonts (dev/fonts) must be gone: the store's fonts are the face's")
ok(all('dev/fonts' not in read(j) for j in ('monkey.jungle', 'lite.jungle', 'premium.jungle', 'dev.jungle')),
   "no jungle may name dev/fonts")

# ------------------------------------------------------------------------ fit
# The widest line, from each target's bitmaps, with the face's arithmetic: Monkey C's Math.round
# is half up, its integer division truncates (every value here is positive), and its Floats are
# single precision, which moves none of these figures.
print("\nFIT (the widest line against its room; - is to spare, + an overrun)")
lineloc = read('source/utils/LineLayout.mc')
devline = read('dev/source/tests/DevLine.mc') if os.path.exists('dev/source/tests/DevLine.mc') else ''


def const(text, name):
    m = re.search(rf'const {name} = ([\d.]+);', text)
    return float(m.group(1)) if m else None


def half_up(x):
    return int(math.floor(x + 0.5))


def frac_len(frac, s_):
    return half_up(frac * s_)


GAP_HEART, GAP_RATE, HEART_BOX = (const(lineloc, n) for n in ('GAP_HEART', 'GAP_RATE', 'HEART_BOX'))
MARGIN, PAD = const(devline, 'MARGIN'), const(devline, 'PAD')
L = {n: const(layout, n) for n in ('CENTRE_LINE', 'GAUGE_LINE', 'LABEL_DROP', 'GAUGE_R', 'GAUGE_D')}
heart_m = re.search(r'const HEIGHT = ([\d.]+);', read('source/utils/Heart.mc'))
HEART_H = float(heart_m.group(1)) if heart_m else None
ok(None not in (GAP_HEART, GAP_RATE, HEART_BOX, MARGIN, PAD, HEART_H) and None not in L.values(),
   "LineLayout's gaps and heart box, DevLine's MARGIN and PAD, Heart.HEIGHT and Layout's positions must be read")


def fit_of(w, h, shape):
    """[(layout, width, over 24h, over 12h)] for a target, and its em."""
    d = f"resources-{shape}-{w}x{h}/fonts"
    t = fnt(f"{d}/{refsize['Time'][0]}-{size_at('Time', w, h)}.fnt")
    f = fnt(f"{d}/{refsize['Figures'][0]}-{size_at('Figures', w, h)}.fnt")
    lab = fnt(f"{d}/{refsize['LineLabels'][0]}-{size_at('LineLabels', w, h)}.fnt")
    em = int(t[1] / ASC)
    cap = half_up(CAP * em)
    gap_heart, gap_rate = frac_len(GAP_HEART, em), frac_len(GAP_RATE, em)
    heart_box = half_up(HEART_BOX * cap / HEART_H)
    tcell = max(t[2][c] for c in '0123456789')
    fcell = max(f[2][c] for c in '0123456789')
    colon = t[2][':']
    meridiem = max(lab[2]['A'], lab[2]['P']) + lab[2]['M']
    s_ = min(w, h)
    cx, cy = w // 2, h // 2
    rows = []
    for gauge in (False, True):
        overs = []
        width = None
        for is24 in (True, False):
            base = (h - s_) // 2 + frac_len(L['GAUGE_LINE' if gauge else 'CENTRE_LINE'], s_)
            label_base = base + frac_len(L['LABEL_DROP'], s_)
            tw = 4 * tcell + colon
            line = tw + gap_heart + heart_box + gap_rate + 3 * fcell
            left = cx - line // 2
            right = left + line
            xs = [left, right]                       # nothing under the rate (#91)
            if not is24:
                xs.append(left + tw - meridiem)      # PM under the minutes
            lo, hi = min(xs), max(xs)
            width = hi - lo
            margin = frac_len(MARGIN, s_)
            if not gauge and shape != 'round':
                over = max(cx - lo, hi - cx) - (w // 2 - margin)
            else:
                r = (frac_len(L['GAUGE_R'], s_) - frac_len(L['GAUGE_D'], s_)) if gauge else s_ // 2 - margin
                ys = [base - cap, label_base + frac_len(PAD, s_)]
                far = max(math.hypot(x - cx, y - cy) for x in (lo, hi) for y in ys)
                over = math.ceil(far - r)
            overs.append(over)
        rows.append(('gauge' if gauge else 'centre', width, overs[0], overs[1]))
    return em, rows


over_any, fit416 = [], None
print(f"        {'family':22} {'em':>3} {'width':>5} {'centre 24h':>10} {'12h':>4} {'gauge 24h':>9} {'12h':>4}")
for w, h, shape in targets:
    try:
        em, rows = fit_of(w, h, shape)
    except (OSError, KeyError, AttributeError) as e:
        ok(False, f"{shape}-{w}x{h}: the fit cannot be worked out ({e})")
        continue
    c, g = rows
    print(f"        {shape + '-' + str(w) + 'x' + str(h):22} {em:>3} {c[1]:>5} {c[2]:>+10} {c[3]:>+4} {g[2]:>+9} {g[3]:>+4}")
    over_any += [f"{shape}-{w}x{h} {lay} by {o} px" for lay, _, o24, o12 in rows for o in {o24, o12} if o > 0]
    if (w, h) == (416, 416):
        fit416 = [c[1], c[2], g[2]]
ok(not over_any, "the widest line must fit both layouts on every family" + (f" (it overruns: {over_any})" if over_any else ""))
m = re.search(r'const FIT = \[([-\d,\s]+)\]', read('dev/source/tests/DevLineTest.mc')) \
    if os.path.exists('dev/source/tests/DevLineTest.mc') else None
want416 = [int(x) for x in m.group(1).split(',')] if m else None
ok(fit416 is not None and fit416 == want416,
   f"the figures at 416 ({fit416}) must be DevLineTest.FIT's ({want416}), measured on the simulator")

# ------------------------------------------------------------------ always-on
# The always-on block (#67), from each target's bitmaps with the face's own arithmetic
# (AlwaysOn: the figures in cells, right-aligned; the heart before the heart rate; on a 12-hour
# watch AM's or PM's ink GAP_LABELS after the ink of the widest last digit, and nothing after the
# heart rate since #91; the block placed once per clock mode, centred on its widest form). First,
# the ink margins AlwaysOn takes as constants, since the face has no ink at run time: how far
# short of its cell's end the furthest-reaching digit's ink stops (DIGIT_RIGHT, of the figures'
# em), and A's and P's left bearings (LEFT_A, LEFT_P, of the labels' em), each within a pixel of every bitmap's (ink: alpha of half
# or more). Then the widest block: its corners must stay on the screen, inside the round screen,
# inside the width and height on a rectangle. Printed: the block, its least room to the edge.
print("\nALWAYS-ON (the ink margins, px, bitmap/AlwaysOn; the widest block and its corners' least room to the edge)")
aodsrc = read('source/utils/AlwaysOn.mc')
A = {n: const(aodsrc, n) for n in ('GAP_LINES', 'GAP_LABELS', 'HEART_HEIGHT', 'HEART_GAP', 'DIGIT_RIGHT', 'LEFT_A',
                                   'LEFT_P')}
hw_m = re.search(r'const HALF_WIDTH = ([\d.]+);', read('source/utils/Heart.mc'))
ok(None not in A.values() and hw_m is not None and HEART_H is not None,
   "AlwaysOn's gaps, heart and ink margins, and Heart's HEIGHT and HALF_WIDTH, must be read")


def ink_columns(path):
    """{char: (first inked column, last inked column, width)} of a bitmap font's glyphs."""
    text = read(path)
    rows = png_alpha(path[:-4] + '.png')
    out = {}
    for cid, x, y, w, h in re.findall(r'^char id=(\d+) x=(\d+) y=(\d+) width=(\d+) height=(\d+)', text, re.M):
        x, y, w, h = map(int, (x, y, w, h))
        cols = [c for c in range(w) if any(rows[y + r][x + c] >= 128 for r in range(h))]
        if cols:
            out[chr(int(cid))] = (cols[0], cols[-1], w)
    return out


aod_over, aod_ink = [], []
if None not in A.values() and hw_m is not None and HEART_H is not None:
    HALF_W = float(hw_m.group(1))
    for w, h, shape in targets:
        d = f"resources-{shape}-{w}x{h}/fonts"
        try:
            fpath = f"{d}/{refsize['AlwaysOnFigures'][0]}-{size_at('AlwaysOnFigures', w, h)}.fnt"
            lpath = f"{d}/{refsize['AlwaysOnLabels'][0]}-{size_at('AlwaysOnLabels', w, h)}.fnt"
            fig, lab = fnt(fpath), fnt(lpath)
            fink, link = ink_columns(fpath), ink_columns(lpath)
        except (OSError, KeyError, AttributeError) as e:
            ok(False, f"{shape}-{w}x{h}: the always-on block cannot be worked out ({e})")
            continue
        em, lem = int(fig[1] / ASC), int(lab[1] / ASC)
        cap = half_up(CAP * em)
        digits = {c: fig[2][c] for c in '0123456789'}
        cell = max(digits.values())

        def lead_of(c):
            return cell // 2 - digits[c] // 2
        # The ink's margins, in the bitmaps and as AlwaysOn has them.
        reach = max(lead_of(c) + fink[c][1] + 1 for c in digits)
        got = (cell - reach, link['A'][0], link['P'][0])
        want = (half_up(A['DIGIT_RIGHT'] * em), half_up(A['LEFT_A'] * lem), half_up(A['LEFT_P'] * lem))
        if any(abs(g - v) > 1 for g, v in zip(got, want)):
            aod_ink.append(f"{shape}-{w}x{h} {got} for {want}")
        heart_h = half_up(A['HEART_HEIGHT'] * em)
        heart_w = 2 * math.ceil(HALF_W * heart_h / HEART_H)
        right_in, left_a, left_p = want
        rows = []
        for twelve in (True, False):
            # The widest block of the clock mode: on a 12-hour watch a two-digit hour's, which a
            # one-digit hour's is never wider than.
            first = lead_of('1') if twelve else min(lead_of('0'), lead_of('1'), lead_of('2'))
            figures = max(4 * cell + fig[2][':'] - first,
                          3 * cell - min(lead_of('1'), lead_of('2')) + half_up(A['HEART_GAP'] * em) + heart_w)
            # AM or PM after the time on a 12-hour watch; nothing after the figures on a 24-hour one.
            labels = max(lab[2]['A'] + lab[2]['M'] - left_a, lab[2]['P'] + lab[2]['M'] - left_p)
            bw = figures - right_in + half_up(A['GAP_LABELS'] * lem) + labels if twelve else figures
            bh = 2 * cap + half_up(A['GAP_LINES'] * em)
            if shape == 'round':
                room = math.floor(min(w, h) / 2 - math.hypot(bw / 2, bh / 2))
            else:
                room = min((w - bw) // 2, (h - bh) // 2)
            rows.append((bw, bh, room))
            if room < 0:
                aod_over.append(f"{shape}-{w}x{h} {'12' if twelve else '24'}h by {-room} px")
        print(f"        {shape + '-' + str(w) + 'x' + str(h):22} figures {em:>3}, labels {lem:>2}: "
              f"ink margins {got[0]}/{want[0]} {got[1]}/{want[1]} {got[2]}/{want[2]}; "
              f"12h {rows[0][0]} x {rows[0][1]}, {rows[0][2]} px to spare; 24h {rows[1][0]} x {rows[1][1]}, {rows[1][2]}")
ok(not aod_ink, "AlwaysOn's ink margins (DIGIT_RIGHT, LEFT_A, LEFT_P) must be every family's bitmaps' within a pixel"
   + (f" (they are not: {aod_ink})" if aod_ink else ""))
ok(not aod_over, "the widest always-on block must stay on the screen on every family"
   + (f" (it does not on {aod_over})" if aod_over else ""))

# ------------------------------------------------------------ the gauge's bottom line
# One line under the gauge (owner, 2026-12-04, #75): the interval, a heart and the scale's bounds,
# centred on cx, with the face's arithmetic (BottomLine.place: the short name's number and unit
# UNIT_GAP em apart, NAME_GAP em to the heart's box, HEART_BOX hs wide with hs half of HEART_CAP
# em, RANGE_GAP em to the bounds; Monkey C's half-up rounding and truncating division). Every
# period's short and long name is drawn with every scale's bounds a heart rate can give (lo from 0
# to 220, hi from lo + 40 to 260, the highest a value under 255 rounds up to), measured in each
# target's bitmap by its ink (alpha of half or more, the glyphs' own pixels, not their boxes) and
# the heart by its box. The ink must stay on the screen (inside the round screen; inside the width
# on a rectangle), and the line a pixel clear of the gauge where it ends (its bars and base arc at
# 45 and 135 degrees). On a round screen the line's box (its ends, from the digits' cap height to
# the baseline) must stay inside too, as BottomLineTest measures it on the simulator: at 260 the
# long names kept the ink on the screen by 0 px and the box overran by 1.4, so below
# BottomLine.LONG_MIN only the short names are drawn and measured (owner, 2026-12-04, #42).
# Printed: the widest line, its ink's and its box's least room to the edge, and its clearance from
# the gauge's ends.
print("\nBOTTOM LINE (the widest line; its ink's least room to the screen's edge and to the gauge's ends, px)")
bl = read('source/utils/BottomLine.mc')
B = {n: const(bl, n) for n in ('UNIT_GAP', 'NAME_GAP', 'RANGE_GAP', 'HEART_CAP', 'HEART_BOX')}
# The long names are drawn only from LONG_MIN px (owner, 2026-12-04, #42): below it the short ones,
# whatever the setting, so a smaller screen is measured with the short names alone.
LONG_MIN = const(bl, 'LONG_MIN')
L_CAP = const(layout, 'CAP')
_short = re.search(r'const SHORT = \[(.*?)\] as', bl, re.S)
_long = re.search(r'const LONG = \[(.*?)\] as', bl, re.S)
_dash = re.search(r'const DASH = "([^"]*)"', bl)
SHORT_NAMES = [list(p) for p in re.findall(r'\["([^"]*)", "([^"]*)"\]', _short.group(1))] if _short else []
LONG_NAMES = re.findall(r'"([^"]*)"', _long.group(1)) if _long else []
DASH = _dash.group(1) if _dash else '?'
G_BOTTOM = const(layout, 'GAUGE_BOTTOM')
ok(None not in B.values() and LONG_MIN is not None and L_CAP is not None and G_BOTTOM is not None and len(SHORT_NAMES) == 4 and len(LONG_NAMES) == 4 and DASH == '–',
   "BottomLine's gaps, heart, names, en dash and LONG_MIN and Layout.GAUGE_BOTTOM and CAP must be read")
HEART_HALF = const(read('source/utils/Heart.mc'), 'HALF_WIDTH')
HEART_TIP = const(read('source/utils/Heart.mc'), 'TIP')
HEART_TOP = const(read('source/utils/Heart.mc'), 'TOP')
BOUNDS = [f"{lo}{DASH}{hi}" for lo in range(0, 230, 10) for hi in range(lo + 40, 270, 10)]


def ink(path):
    """(base, {char: xadvance}, {char: [(dx, dy)]}) of a bitmap font: each glyph's inked pixels
    (alpha of half or more) from the pen's x and the baseline, y down."""
    text = read(path)
    base = int(re.search(r'\bbase=(\d+)', text).group(1))
    rows = png_alpha(path[:-4] + '.png')
    adv, pix = {}, {}
    for cid, x, y, w, h, xo, yo, xa in re.findall(
            r'^char id=(\d+) x=(\d+) y=(\d+) width=(\d+) height=(\d+) xoffset=(-?\d+) yoffset=(-?\d+) xadvance=(-?\d+)',
            text, re.M):
        x, y, w, h, xo, yo = map(int, (x, y, w, h, xo, yo))
        c = chr(int(cid))
        adv[c] = int(xa)
        pix[c] = [(xo + i, yo + j - base) for j in range(h) for i in range(w) if rows[y + j][x + i] >= 128]
    return base, adv, pix


def ink_points(text, x, base, adv, pix):
    """The inked pixels of a text drawn left-aligned from x on a baseline."""
    out = []
    for c in text:
        out += [(x + dx, base + dy) for dx, dy in pix.get(c, [])]
        x += adv.get(c, 0)
    return out


def ray_clearance(cx, cy, a, r0, r1, box):
    """The least distance from the ray at angle a, radii r0 to r1 about (cx, cy), to a box
    (x0, y0, x1, y1); 0 when they meet."""
    x0, y0, x1, y1 = box
    best = 999.0
    for i in range(101):
        r_ = r0 + (r1 - r0) * i / 100
        px, py = cx + r_ * math.cos(a), cy + r_ * math.sin(a)
        dx = max(x0 - px, 0, px - x1)
        dy = max(y0 - py, 0, py - y1)
        best = min(best, math.hypot(dx, dy))
    return best


bottom_over, bottom416 = [], None
for w, h, shape in targets:
    d = f"resources-{shape}-{w}x{h}/fonts"
    size = size_at('BottomLine', w, h)
    try:
        fbase, adv, pix = ink(f"{d}/{refsize['BottomLine'][0]}-{size}.fnt")
        width = lambda t: sum(adv[c] for c in t)
        widest_b = max(map(width, BOUNDS))
    except (OSError, KeyError) as e:
        ok(False, f"{shape}-{w}x{h}: the gauge's bottom line cannot be measured ({e})")
        continue
    em = int(fbase / ASC)
    s_ = min(w, h)
    cx, cy = w // 2, h // 2
    base = (h - s_) // 2 + frac_len(G_BOTTOM, s_)
    unit_gap, name_gap, range_gap = (frac_len(B[n], em) for n in ('UNIT_GAP', 'NAME_GAP', 'RANGE_GAP'))
    cap = B['HEART_CAP'] * em
    hs = cap / 2
    box = half_up(B['HEART_BOX'] * hs)
    gr, gd = frac_len(L['GAUGE_R'], s_), frac_len(L['GAUGE_D'], s_)

    def room(px, py):
        """How far a pixel's centre is inside the screen."""
        return (s_ / 2 - math.hypot(px + 0.5 - w / 2, py + 0.5 - h / 2)) if shape == 'round' else min(px, w - 1 - px)

    least, clear, widest = 999.0, 999.0, (0, '')
    # And by the line's box, as BottomLineTest.theWidestLineFits measures it on the simulator: its
    # ends from the digits' cap height to the baseline, inside the round screen (on a rectangle the
    # ink's room above is the same measure).
    capline = base - half_up(L_CAP * em) if L_CAP is not None else base
    boxed = 999.0
    longs = [[n] for n in LONG_NAMES] if LONG_MIN is not None and s_ >= LONG_MIN else []
    for names in longs + SHORT_NAMES:
        name_w = sum(width(n) for n in names) + unit_gap * (len(names) - 1)
        for b in (b for b in BOUNDS if width(b) >= widest_b - 6):
            total = name_w + name_gap + box + range_gap + width(b)
            left = cx - total // 2
            pts, x = [], left
            for n in names:
                pts += ink_points(n, x, base, adv, pix)
                x += width(n) + unit_gap
            hx = left + name_w + name_gap + box // 2
            hy = base - cap / 2
            heart = [(hx - HEART_HALF * hs, hy - HEART_TOP * hs), (hx + HEART_HALF * hs, hy + HEART_TIP * hs)]
            pts += [(px, py) for px in (heart[0][0], heart[1][0]) for py in (heart[0][1], heart[1][1])]
            pts += ink_points(b, left + name_w + name_gap + box + range_gap, base, adv, pix)
            least = min(least, min(room(px, py) for px, py in pts))
            if shape == 'round':
                boxed = min(boxed, s_ / 2 - max(math.hypot(x_ - cx, y_ - cy)
                                                for x_ in (left, left + total) for y_ in (capline, base)))
            ink_box = (min(p[0] for p in pts), min(p[1] for p in pts), max(p[0] for p in pts) + 1, max(p[1] for p in pts) + 1)
            clear = min(clear, min(ray_clearance(cx, cy, a, gr - gd, gr, ink_box) for a in (math.pi / 4, 3 * math.pi / 4)))
            if total > widest[0]:
                widest = (total, ''.join(names) + ' ' + b)
    print(f"        {shape + '-' + str(w) + 'x' + str(h):22} size {size:>2}: widest {widest[0]:>3} px ({widest[1]}), "
          f"{math.floor(least):>3} px to the edge ({'box ' + format(boxed, '.1f') if shape == 'round' else 'box as ink'}), "
          f"{clear:4.1f} px clear of the gauge's ends" + ("" if longs else " (short names only)"))
    if least < 0 or clear < 1 or boxed < 0:
        bottom_over.append(f"{shape}-{w}x{h}")
    if (w, h) == (416, 416):
        bottom416 = widest[0]
ok(not bottom_over, "the gauge's bottom line must stay on the screen, by its ink and by its box, and a pixel clear of the gauge's ends on every family"
   + (f" (it does not on {bottom_over})" if bottom_over else ""))

# ------------------------------------------------------------- the timeline's end labels
# In the centre layout the times at the axis's ends stand under the marks along it (#52: at 21 px
# at 416 the mock's placement ran them into the quarter marks): the highest ink of any capital,
# digit or colon, on the end labels' baseline (Timeline.HLABEL_DY), must be a pixel under the
# marks' foot (DISK_DY + DISK_R), on every family, with and without low / avg / high.
print("\nEND LABELS (px between the marks along the axis and the end labels' highest ink)")
tl = read('source/utils/Timeline.mc')
P = {n: const(layout, n) for n in ('CENTRE_PLOT_X', 'CENTRE_PLOT_Y', 'CENTRE_PLOT_W', 'CENTRE_PLOT_H', 'CENTRE_PLOT_H_STATS')}
TM = {n: const(tl, n) for n in ('HLABEL_DY', 'DISK_DY', 'DISK_R')}
marks_over = []
for w, h, shape in targets:
    try:
        _, _, pix = ink(f"resources-{shape}-{w}x{h}/fonts/{refsize['Axis'][0]}-{size_at('Axis', w, h)}.fnt")
    except (OSError, KeyError) as e:
        ok(False, f"{shape}-{w}x{h}: the end labels cannot be measured ({e})")
        continue
    s_ = min(w, h)
    rise = -min(dy for c in 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789:' for _, dy in pix.get(c, [(0, 0)]))
    gaps = []
    for stats in (True, False):
        top = (h - s_) // 2 + frac_len(P['CENTRE_PLOT_Y'], s_)
        base = top + frac_len(P['CENTRE_PLOT_H_STATS' if stats else 'CENTRE_PLOT_H'], s_)
        foot = base + frac_len(TM['DISK_DY'], s_) + max(1, frac_len(TM['DISK_R'], s_))
        gaps.append(base + frac_len(TM['HLABEL_DY'], s_) - rise - foot)
    print(f"        {shape + '-' + str(w) + 'x' + str(h):22} {min(gaps):>3}")
    if min(gaps) < 1:
        marks_over.append(f"{shape}-{w}x{h}")
ok(not marks_over, "the end labels must stand a pixel under the marks along the axis on every family"
   + (f" (they do not on {marks_over})" if marks_over else ""))

# ------------------------------------------------------------- the distribution's labels
# The distribution (#17, DESIGN.md §9.3) in the centre layout, with low / avg / high (Lite) and
# without (Premium): the band limits under the boundaries, a step of bands apart that holds 1.5 times
# the last limit's width and 6 px at 416 (Distribution.step, .labelled; #52), a centred one dropped where it would run into the
# last (Distribution.clearOf), the first left-aligned to the plot's edge and the last
# right-aligned; or the zones' six names centred under their bands; and the largest band's
# duration, right-aligned left of the ticks. With the face's arithmetic (Layout.frame,
# Timeline.edge) and each family's bitmap advances, for every range there can be: fixed, 40 to
# every maximum from 50 to 260; adaptive (Premium), every lo to hi at least 40 apart from 0 to
# 260; and the zones. Every label must be at least a pixel clear of the next and on the screen,
# from its baseline to a capital's top (0.7 of the size); printed: the narrowest gap and the room
# to the screen's edge.
print("\nDISTRIBUTION LABELS (the narrowest gap between two labels; px to spare to the screen's edge)")
dist = read('source/utils/Distribution.mc')
D = {n: const(dist, n) for n in ('LABEL_PAD', 'FROM', 'WIDTH')}
T = {n: const(tl, n) for n in ('VLABEL_DX', 'VLABEL_DY', 'HLABEL_DY')}
ZONE_NAMES = re.findall(r'"([^"]+)"', re.search(r'ZONE_NAMES = \[(.*?)\]', dist).group(1))
ok(None not in D.values() and None not in T.values() and None not in P.values() and len(ZONE_NAMES) == 6,
   "Distribution's, Timeline's and Layout's constants and the zones' six names must be read")
DURATIONS = ([f"{m}m" for m in range(60)] + [f"{t // 10}.{t % 10}h" for t in range(10, 100)]
             + [f"{h}h" for h in range(10, 169)])
RANGES = ([list(range(40, to + 1, 10)) for to in range(50, 261, 10)]
          + [list(range(lo, hi + 1, 10)) for lo in range(0, 230, 10) for hi in range(lo + 40, 261, 10)])
dist_over = []


def dist_labels(x, w, s_, ranges, width):
    """[(left, right)] of the labels under the baseline, for each range and for the zones."""
    edge = lambda n, k: x + (2 * k * w + n) // (2 * n)
    out = []
    for limits in ranges:
        nb = len(limits) - 1
        last_w = width(str(limits[nb]))
        # Distribution.step: a step of bands that holds 1.5 times the last limit and LABEL_PAD.
        step = max(1, -(-nb * (3 * last_w + 2 * frac_len(D['LABEL_PAD'], s_)) // (2 * w)))
        last_left = x + w - last_w
        row = []
        for k in range(nb + 1):
            if not (k == nb or (k % step == 0 and nb - k >= step)):
                continue
            lw, at = width(str(limits[k])), edge(nb, k)
            if k == 0:
                row.append((at, at + lw))
            elif k == nb:
                row.append((last_left, x + w))
            elif at - lw // 2 + lw < last_left:
                row.append((at - lw // 2, at - lw // 2 + lw))
        out.append(row)
    zrow = []
    for k, name in enumerate(ZONE_NAMES):
        mid, lw = (edge(6, k) + edge(6, k + 1)) // 2, width(name)
        zrow.append((mid - lw // 2, mid - lw // 2 + lw))
    out.append(zrow)
    return out


for w, h, shape in targets:
    d = f"resources-{shape}-{w}x{h}/fonts"
    size = size_at('Axis', w, h)
    try:
        _, _, adv = fnt(f"{d}/{refsize['Axis'][0]}-{size}.fnt")
        width = lambda t: sum(adv[c] for c in t)
        widest = max(map(width, DURATIONS))
    except (OSError, KeyError) as e:
        ok(False, f"{shape}-{w}x{h}: the distribution's labels cannot be measured ({e})")
        continue
    s_ = min(w, h)
    cx, cy = w // 2, h // 2
    cap = half_up(0.7 * size)
    x = (w - s_) // 2 + frac_len(P['CENTRE_PLOT_X'], s_)
    pw = frac_len(P['CENTRE_PLOT_W'], s_)
    gap, spare, scale_spare = 999, 999, 999

    def room(px, py):
        return (s_ / 2 - math.hypot(px - cx, py - cy)) if shape == 'round' else min(px, w - px)

    for stats in (True, False):
        top = (h - s_) // 2 + frac_len(P['CENTRE_PLOT_Y'], s_)
        base = top + frac_len(P['CENTRE_PLOT_H_STATS' if stats else 'CENTRE_PLOT_H'], s_)
        ly = base + frac_len(T['HLABEL_DY'], s_)
        for row in dist_labels(x, pw, s_, RANGES, width):
            for i, (left, right) in enumerate(row):
                if i:
                    gap = min(gap, left - row[i - 1][1])
                for y in (ly - cap, ly):
                    spare = min(spare, math.floor(room(left, y)), math.floor(room(right, y)))
        # The scale: the fullest band's duration at the top, 0 at the bottom, right-aligned at lx.
        lx = x - frac_len(T['VLABEL_DX'], s_)
        for y, text_w in ((top + frac_len(T['VLABEL_DY'], s_), widest), (base + frac_len(T['VLABEL_DY'], s_), width('0'))):
            for yy in (y - cap, y):
                scale_spare = min(scale_spare, math.floor(room(lx - text_w, yy)))
    print(f"        {shape + '-' + str(w) + 'x' + str(h):22} size {size:>2}, plot {pw:>3} px: narrowest gap {gap:>2} px, "
          f"{spare:>3} px to the edge under the plot, {scale_spare:>3} at the scale (widest {widest})")
    spare = min(spare, scale_spare)
    if gap < 1 or spare < 0:
        dist_over.append(f"{shape}-{w}x{h}")
ok(not dist_over, "the distribution's labels must be a pixel apart and on the screen on every family"
   + (f" (they are not on {dist_over})" if dist_over else ""))

# ------------------------------------------------------------------ low / avg / high
# The three items (#48, DESIGN.md §11), with the face's arithmetic (Stats.group, Layout.frame) and
# each family's BottomLine bitmap, the values' font (#75): the widest group a screen can show, three
# three-digit values, each item the symbol, the gap and a cell per digit (the widest digit's
# advance), the items apart by ITEMS_PER_GAP times the gap, centred on cx. Its room is measured by
# ink, as the bottom line's: the bars' pixels, and every digit's inked pixels (alpha of half or
# more) drawn centred in every cell, each pixel's centre against the gauge's inside (GR - GD) in
# the gauge layout, where the highest bars at the sweep's two ends can reach, and against the
# round screen (or the rectangle's sides) in the centre layout. Above and below, by the symbol's
# top or the digits' ink, whichever is higher, down to the baseline (digits and bars reach nothing
# below it): under the labels' row, AM/PM's (its baseline) and over the bottom line (its ink's top) in the
# gauge layout; under the plot's end labels and band limits (their baseline) in the centre layout.
# The gauge layout's row is raised 6 px at 416 (owner, 2026-12-04, #75, mock round 5), and further
# where a screen needs it (Stats.gaugeBase: the lowest baseline where the widest group's box is
# inside GR - GD), so that the widest group clears the gauge's inside on every family. Printed:
# the room to each, in pixels, and the gauge layout's baseline.
print("\nLOW / AVG / HIGH (the widest group, by ink; px to spare to its room, to what is above, to what is below)")
stats_src = read('source/utils/Stats.mc')
S = {n: const(stats_src, n) for n in ('SYMBOL_W', 'BAR_H', 'TOP_RISE', 'GAP', 'ITEMS_PER_GAP')}
Q = {n: const(layout, n) for n in ('GAUGE_STATS', 'CENTRE_STATS', 'GAUGE_BOTTOM')}
ok(None not in S.values() and None not in Q.values(), "Stats' and Layout's constants for low / avg / high must be read")


def ink_top(path, chars):
    """How far above the baseline the highest of these glyphs' ink (alpha half or more) reaches."""
    text = read(path)
    base = int(re.search(r'\bbase=(\d+)', text).group(1))
    rows = png_alpha(path[:-4] + '.png')
    top = 0
    for cid, x, y, w, h, yo in re.findall(
            r'^char id=(\d+) x=(\d+) y=(\d+) width=(\d+) height=(\d+) xoffset=-?\d+ yoffset=(-?\d+)', text, re.M):
        if chr(int(cid)) not in chars:
            continue
        x, y, w, h, yo = map(int, (x, y, w, h, yo))
        inked = [r for r in range(h) if any(v >= 128 for v in rows[y + r][x:x + w])]
        if inked:
            top = max(top, base - (yo + inked[0]))
    return top


stats_over = []
print(f"        {'family':22} {'size':>4} {'cell':>4} {'width':>5}   {'gauge: base':>11} {'room':>5} {'above':>5} {'below':>5}"
      f"   {'centre: room':>12} {'above':>5}")
for w, h, shape in targets:
    d = f"resources-{shape}-{w}x{h}/fonts"
    size = size_at('BottomLine', w, h)
    path = f"{d}/{refsize['BottomLine'][0]}-{size}.fnt"
    try:
        _, adv, pix = ink(path)
        cell = max(adv[c] for c in '0123456789')
        digits_top = ink_top(path, '0123456789')
        # The bottom line's highest ink: its letters' and digits' (h, d and k reach highest).
        ends_top = ink_top(path, CHARSETS['BottomLine'])
    except (OSError, KeyError, AttributeError) as e:
        ok(False, f"{shape}-{w}x{h}: low / avg / high cannot be measured ({e})")
        continue
    s_ = min(w, h)
    cx, cy = w // 2, h // 2
    y0 = (h - s_) // 2
    symbol, gap = frac_len(S['SYMBOL_W'], s_), frac_len(S['GAP'], s_)
    between = int(S['ITEMS_PER_GAP']) * gap
    width = 3 * (symbol + gap + 3 * cell) + 2 * between
    left = cx - width // 2
    right = left + width
    rise = max(frac_len(S['TOP_RISE'], s_), digits_top)
    bar = max(1, frac_len(S['BAR_H'], s_))
    rises = [frac_len(S['TOP_RISE'], s_), (frac_len(S['TOP_RISE'], s_) + bar) // 2, bar]
    row = []
    gr_in = frac_len(L['GAUGE_R'], s_) - frac_len(L['GAUGE_D'], s_)
    _room = gr_in * gr_in - (width / 2) ** 2
    gauge_base = min(y0 + frac_len(Q['GAUGE_STATS'], s_), cy + math.floor(math.sqrt(_room)) if _room > 0 else cy)
    for gauge in (True, False):
        base = gauge_base if gauge else y0 + frac_len(Q['CENTRE_STATS'], s_)
        top = base - rise
        pts, x = [], left
        for _item in range(3):
            for rr in rises:
                pts += [(px, py) for px in (x, x + symbol - 1) for py in (base - rr, base - rr + bar - 1)]
            for k_ in range(3):
                centre = x + symbol + gap + k_ * cell + cell // 2
                for dg in '0123456789':
                    pts += ink_points(dg, centre - adv[dg] // 2, base, adv, pix)
            x += symbol + gap + 3 * cell + between
        if gauge or shape == 'round':
            r = (frac_len(L['GAUGE_R'], s_) - frac_len(L['GAUGE_D'], s_)) if gauge else s_ / 2
            room = round(r - max(math.hypot(px + 0.5 - cx, py + 0.5 - cy) for px, py in pts), 1)
        else:
            room = min(min(px for px, _ in pts), w - 1 - max(px for px, _ in pts), h - base)
        if gauge:
            above = top - (y0 + frac_len(L['GAUGE_LINE'], s_) + frac_len(L['LABEL_DROP'], s_))
            below = (y0 + frac_len(Q['GAUGE_BOTTOM'], s_) - ends_top) - base
        else:
            plot_base = y0 + frac_len(P['CENTRE_PLOT_Y'], s_) + frac_len(P['CENTRE_PLOT_H_STATS'], s_)
            above = top - (plot_base + frac_len(T['HLABEL_DY'], s_))
            below = None
        row.append((room, above, below))
        if room < 0 or above < 1 or (below is not None and below < 1):
            stats_over.append(f"{shape}-{w}x{h} {'gauge' if gauge else 'centre'}")
    g, c = row
    print(f"        {shape + '-' + str(w) + 'x' + str(h):22} {size:>4} {cell:>4} {width:>5}   {gauge_base:>11} {g[0]:>5} {g[1]:>5} {g[2]:>5}"
          f"   {c[0]:>12} {c[1]:>5}")
ok(not stats_over, "low / avg / high's widest group must stay in its room, by ink, and clear of what is above and below "
   "it on every family" + (f" (it does not on {stats_over})" if stats_over else ""))

# ------------------------------------------------------------------- the tables
print("\nTABLES")
# The scaler writes an id's words apart ("Line labels" for LineLabels): they are joined back.
ROW_RE = re.compile(r'^\|\s*(\d+)\s*x\s*(\d+)\s*\|\s*(\w+)\s*\|\s*([\w ]+?)\s*\|\s*([\w ]+?)\s*\|\s*(\d+)\s*\|$')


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
        fid = ''.join(word[:1].upper() + word[1:] for word in m.group(4).split())
        got[(int(m.group(1)), int(m.group(2)), m.group(3), fid)] = int(m.group(6))
want = {(w, h, s, fid): size_at(fid, w, h) for w, h, s in targets for fid in refsize}
ok(got == want, "fonts.md must have one row per target and font, at round(reference x k)"
   + ("" if got == want else f" (differs at {sorted(set(got.items()) ^ set(want.items()))[:3]})"))

by_element = table(fonts_md, '# Font sizes by element')
page = read(PAGE) if os.path.exists(PAGE) else ''
START, END = '<!-- fonts.md: start -->', '<!-- fonts.md: end -->'
if WRITE:
    if START in page and END in page:
        head, rest = page.split(START, 1)
        page = head + START + '\n' + '\n'.join(by_element) + '\n' + END + rest.split(END, 1)[1]
        with open(PAGE, 'w', encoding='utf-8') as f:
            f.write(page)
        print(f"  wrote fonts.md's table into {PAGE}")
    else:
        ok(False, f"{PAGE} must have a {START} ... {END} block to write the table into")
block = page.split(START, 1)[1].split(END, 1)[0].strip().splitlines() if START in page and END in page else []
ok(bool(by_element) and block == by_element, f"{PAGE}'s size table must be fonts.md's, line for line (make fonts copies it)")
paragraphs = [' '.join(b.split()) for b in re.split(r'\n\s*\n', page)]
prose = [b for b in paragraphs if 'reference resolution' in b.lower()]
ok(any(re.search(rf'\b{rw}\s*[x×]\s*{rh}\b', b) and 'resolutions.json' in b for b in prose),
   f"{PAGE} must name the reference resolution, {rw}x{rh}, and resolutions.json, in one paragraph")
# The README names the typeface and links the fonts page, with no size table of its own (owner,
# 2026-12-03, #58).
# A table is caught by its rows, not only by the markers: any row of either of fonts.md's tables,
# or any table row that names the typeface, fails it (#60's review).
readme = read('README.md')
readme_rows = [line.strip() for line in readme.splitlines() if line.lstrip().startswith('|')]
size_rows = {line.strip() for line in by_element + table(fonts_md, '# Font sizes by resolution')}
copied = [r for r in readme_rows if r in size_rows or SAIRA in r or NAME in r]
ok(START not in readme and not copied and '](docs/fonts.md' in readme,
   "README.md must link docs/fonts.md and carry no size table of its own"
   + (f" (it has {len(copied)} size-table row(s), the first: {copied[0][:60]}...)" if copied else ""))

print()
if fail:
    print(f"{len(fail)} check(s) failed.")
    sys.exit(1)
print("Font configuration is consistent.")
