#!/usr/bin/env python3
"""Check the settings' schema against the design: the properties, the phone's screens and the menu.

    python3 tools/check-settings.py            (make check-settings, part of make check)

DESIGN.md §15.1's table is the source of truth: each setting's key, name, type, values, default
and edition. Every build declares its settings in properties.xml files and lists them for the
phone in settings.xml files, along its jungle's resource path, and the watch's menu lists them in
source/utils/MenuRows.mc (#18). This holds the three to the table, per edition:

  - Lite's table declares Lite's settings and none of Premium's; Premium's and the development
    build's declare all of them (the development build its own two besides), each with the
    table's type and default;
  - the phone's screen lists exactly the edition's settings (Lite its own five: DESIGN.md §15.3),
    in the table's order, each named as the table names it, a list with as many entries as the
    table has values, numbered from 0, a switch as a boolean;
  - the menu's rows are the table's settings in its order, and the ones it leaves open in Lite
    are the ones the table gives Lite.

A setting added on one side only, a default that drifted or a list that lost an entry fails
here; the unit tests (SettingsTest, SettingsMenuTest) check the same schema from inside a build.
Pure Python, no SDK.
"""
import os
import re
import sys

DESIGN = 'design/DESIGN.md'
# Each edition's resource directories in its jungles' order (monkey.jungle's resources and the
# families', then the edition's own). Settings files merge in this order.
PATHS = {
    'lite': ['resources', 'lite/resources-base'],
    'premium': ['resources', 'premium/resources-base'],
    'dev': ['resources', 'premium/resources-base', 'dev/resources-base'],
}
# Not a setting: the property table's marker (playbook, reference/settings.md).
MARKER = 'settingsSchema'

fail = []


def ok(cond, msg):
    print(f"  {'OK  ' if cond else 'FAIL'}  {msg}")
    if not cond:
        fail.append(msg)


def read(path):
    with open(path, encoding='utf-8') as f:
        return f.read()


def strip_comments(text):
    return re.sub(r'<!--.*?-->', '', text, flags=re.S)


# ----------------------------------------------------------------------- the design's table
section = re.search(r'### 15\.1 The settings\n(.*?)\n### ', read(DESIGN), re.S)
rows = []
if section:
    for line in section.group(1).splitlines():
        cells = [c.strip() for c in line.strip().strip('|').split('|')]
        m = re.fullmatch(r'`(\w+)`', cells[0]) if len(cells) == 6 else None
        if m:
            key, name, typ, values, default, edition = m.group(1), *cells[1:]
            rows.append({'key': key, 'name': name, 'type': typ, 'values': values, 'default': default,
                         'edition': edition})
print("\nDESIGN")
ok(len(rows) >= 14, f"{DESIGN} §15.1 must have its table of settings ({len(rows)} rows found)")


def editions_of(row):
    e = row['edition']
    if e.startswith('development build'):
        return {'dev'}
    if e.startswith('Lite'):
        return {'lite', 'premium', 'dev'}
    if e.startswith('Premium'):
        return {'premium', 'dev'}
    return set()


def count_of(row):
    """A list's values in the table: '0 Hour, 1 Day, ...', each after its number, 0, 1, 2 and on
    (a name may hold a number of its own: '0 Fixed, 40 to the maximum, 1 Adaptive')."""
    n = 0
    for v in re.findall(r'(?:^|, )(\d+) ', row['values']):
        n += int(v) == n
    return n


def default_of(row):
    d = row['default']
    if row['type'] == 'boolean':
        return {'on': 'true', 'off': 'false'}.get(d)
    return d if re.fullmatch(r'\d+', d) else None


bad = [r['key'] for r in rows if not (editions_of(r) and r['type'] in ('number', 'boolean') and default_of(r) is not None
                                       and (r['type'] == 'boolean' or count_of(r) >= 2))]
ok(not bad, "each row's edition, type, default and values must be readable" + (f" (not: {bad})" if bad else ""))

strings = {}
for d in {p for paths in PATHS.values() for p in paths}:
    f = f'{d}/strings/strings.xml'
    if os.path.exists(f):
        strings.setdefault(d, dict(re.findall(r'<string id="(\w+)">([^<]*)</string>', strip_comments(read(f)))))


def string(edition, sid):
    """A string as the edition's build resolves it: the last directory that has it."""
    got = None
    for d in PATHS[edition]:
        got = strings.get(d, {}).get(sid, got)
    return got


# ----------------------------------------------------------------------- per edition
for edition, paths in PATHS.items():
    print(f"\n{edition.upper()}")
    jungle = read(f'{edition}.jungle')
    for d in paths[1:]:
        ok(d in jungle, f"{edition}.jungle must put {d} on the resource path")
    props, settings = {}, []
    for d in paths:
        for f in (f'{d}/properties/properties.xml',):
            if os.path.exists(f):
                for pid, typ, val in re.findall(r'<property id="(\w+)" type="(\w+)">([^<]*)</property>',
                                                strip_comments(read(f))):
                    if pid in props:
                        ok(False, f"{pid} must be declared once ({f})")
                    props[pid] = (typ, val.strip())
        f = f'{d}/settings/settings.xml'
        if os.path.exists(f):
            for m in re.finditer(r'<setting propertyKey="@Properties\.(\w+)" title="@Strings\.(\w+)">(.*?)</setting>',
                                 strip_comments(read(f)), re.S):
                settings.append((m.group(1), m.group(2), m.group(3)))
    want = [r for r in rows if edition in editions_of(r)]
    declared = sorted(k for k in props if k != MARKER)
    ok(declared == sorted(r['key'] for r in want),
       f"the table must declare exactly the edition's settings ({len(want)})"
       + ("" if declared == sorted(r['key'] for r in want) else f": declares {declared}"))
    bad = [f"{r['key']} {props.get(r['key'])}" for r in want
           if r['key'] in props and props[r['key']] != (r['type'], default_of(r))]
    ok(not bad, "each with the design's type and default" + (f" (not: {bad})" if bad else ""))
    ok(MARKER in props, f"and the marker, {MARKER}, so that the table exists")

    listed = [k for k, _, _ in settings]
    ok(listed == [r['key'] for r in want],
       f"the phone's screen must list the edition's settings in §15.1's order ({listed})")
    by_key = {r['key']: r for r in rows}
    bad = []
    for key, title, body in settings:
        r = by_key.get(key)
        if r is None:
            continue
        if not key.startswith('dev') and string(edition, title) != r['name']:
            bad.append(f"{key} is named {string(edition, title)!r}, not {r['name']!r}")
        if r['type'] == 'boolean':
            if re.search(r'<settingConfig type="boolean"\s*/>', body) is None:
                bad.append(f"{key} is not a switch")
        else:
            values = re.findall(r'<listEntry value="(\d+)">@Strings\.(\w+)</listEntry>', body)
            if [int(v) for v, _ in values] != list(range(count_of(r))) or not all(string(edition, s) for _, s in values):
                bad.append(f"{key} lists {[v for v, _ in values]}, not its {count_of(r)} values with names")
    ok(not bad, "each named as the table names it (but the development build's own), a list with its values "
       "from 0, each with a name, a switch as a boolean" + (f" (not: {bad})" if bad else ""))

# ----------------------------------------------------------------------- the watch's menu
print("\nMENU")
consts = dict(re.findall(r'static const (\w+) = "(\w+)";', read('source/utils/Settings.mc')))
menurows = read('source/utils/MenuRows.mc')
keys_m = re.search(r'function keys\(\)[^{]*\{(.*?)\n    \}', menurows, re.S)
menu_keys = [consts.get(c) for c in re.findall(r'Settings\.(\w+)', keys_m.group(1))] if keys_m else []
store_rows = [r['key'] for r in rows if r['edition'] and not r['edition'].startswith('development build')]
ok(menu_keys == store_rows, f"MenuRows.keys must be §15.1's settings in its order ({menu_keys})")
locked_m = re.search(r'function locked\([^)]*\)[^{]*\{(.*?)\n    \}', menurows, re.S)
open_in_lite = sorted(consts.get(c) for c in re.findall(r'Settings\.(\w+)', locked_m.group(1))) if locked_m else []
want_open = sorted(r['key'] for r in rows if r['edition'].startswith('Lite'))
ok(open_in_lite == want_open, f"MenuRows.locked must leave open in Lite exactly the table's Lite settings ({open_in_lite})")

if fail:
    print(f"\n{len(fail)} check(s) failed.")
    sys.exit(1)
print("\nThe settings agree with the design.")
