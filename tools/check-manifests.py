#!/usr/bin/env python3
"""Verify the manifests agree on everything they are meant to share.

manifest.xml is Lite's, manifest-premium.xml is Premium's and manifest-dev.xml is the
development build's (as in wkusnierczyk/garmin-matrix-time#135, plus the third). Each
jungle names one, because monkeyc will not set project.manifest twice in one build, so
the product list -- and the permissions, languages, API level, entry point and launcher
icon with it -- exists three times. This is the check that the copies have not drifted:
a product added to one and not another would ship one edition to a watch the other does
not support, and nothing else would notice.

Two things may differ, and one must:

  - the application id MUST differ. It is what makes each a separate app in the store
    and on the watch rather than an update of another;
  - the version may differ. The owner gives each edition a new version on its own terms;
  - nothing else. The name is @Strings.AppName in all three, and Premium's and the
    development build's own names come from their resources-base directories, not from
    the manifest.

Each may declare only the permissions in PERMITTED, the three of design/DESIGN.md §18: the
privacy statement, docs/privacy.md, promises that the face asks for nothing else, no
communications above all, so a fourth fails here even when all three manifests add it (#86).
Every mention of uses-permission counts, in a comment too, and each must read
<iq:uses-permission id="..."/>: a form this check cannot read fails rather than passes. make
export and make beta run this check before they sign anything. Every jungle that sets
project.manifest must name one of the three, so a fourth manifest cannot go unchecked.

And none may carry the application id of the development build's store beta (#39), which
the Makefile keeps as BETA_ID and passes in as --beta-id: a bundle under it is the beta's,
and an upload of it publishes to the beta. Without --beta-id that is not checked, and said.

manifest.xml is the one to edit first; copy the change across. Pure Python, no SDK.
"""
import difflib
import glob
import re
import sys
import uuid

from manifest_id import application_id, normal

LITE = 'manifest.xml'
OTHERS = ('manifest-premium.xml', 'manifest-dev.xml')
ALL = (LITE,) + OTHERS

# The attributes of <iq:application> that are allowed to differ, replaced by a
# placeholder before the files are compared as text.
PER_EDITION = ('id', 'version')

APPLICATION_RE = re.compile(r'<iq:application\b[^>]*>')

# The permissions the face may declare (design/DESIGN.md §18, docs/privacy.md): the
# heart-rate history, the background service, the profile's maximum and zones.
PERMITTED = ('Background', 'SensorHistory', 'UserProfile')
# Every mention of uses-permission, and those whose id can be read: a mention that is not
# read is a permission this check cannot vouch for, and fails as one.
USES_PERMISSION_RE = re.compile(r'uses-permission\b')
PERMISSION_RE = re.compile(r'''<iq:uses-permission\s+id\s*=\s*(?:"([^"]*)"|'([^']*)')\s*/?>''')

fail = []


def ok(cond, msg):
    print(f"  {'OK  ' if cond else 'FAIL'}  {msg}")
    if not cond:
        fail.append(msg)


def application(text, path):
    tags = APPLICATION_RE.findall(text)
    if len(tags) != 1:
        sys.exit(f"{path}: expected one <iq:application> element, found {len(tags)}")
    return tags[0]




def shared(text, tag):
    """The manifest with the per-edition attributes blanked out."""
    blanked = tag
    for name in PER_EDITION:
        blanked = re.sub(rf'''(\s{name}\s*=\s*)(?:"[^"]*"|'[^']*')''', r'\g<1>"<per-edition>"', blanked)
    return text.replace(tag, blanked)


def valid_uuid(value):
    try:
        uuid.UUID(value)
        return True
    except (TypeError, ValueError):
        return False


arguments = sys.argv[1:]
beta_id = None
while arguments:
    argument = arguments.pop(0)
    if argument == '--beta-id' and arguments:
        beta_id = arguments.pop(0)
    elif argument.startswith('--beta-id='):
        beta_id = argument.split('=', 1)[1]
    else:
        sys.exit(f"usage: {sys.argv[0]} [--beta-id UUID]")

texts = {path: open(path, encoding='utf-8').read() for path in ALL}
tags = {path: application(text, path) for path, text in texts.items()}
# The id through tools/manifest_id.py, the one parser make export and make beta use too.
ids = {path: application_id(text) for path, text in texts.items()}

print("\nMANIFESTS")
for path in ALL:
    ok(valid_uuid(ids[path]), f"{path} application id {ids[path]} must be a UUID")
ok(len(set(ids.values())) == len(ALL),
   "the manifests must have different application ids, so each is a separate app")

if beta_id is None:
    print("  --    no --beta-id given: the beta's id is not checked against the manifests")
else:
    ok(valid_uuid(beta_id), f"the beta id {beta_id} must be a UUID")
    for path in ALL:
        ok(normal(ids[path]) != normal(beta_id),
           f"{path} must not carry the beta id {beta_id}, which belongs in the Makefile alone")

print("\nJUNGLES")
for jungle in sorted(glob.glob('*.jungle')):
    for named in re.findall(r'^\s*project\.manifest\s*=\s*(\S+)', open(jungle, encoding='utf-8').read(), re.M):
        ok(named in ALL, f"{jungle} names {named}, which must be one of {', '.join(ALL)}")

print("\nPERMISSIONS")
for path in ALL:
    found = [double or single for double, single in PERMISSION_RE.findall(texts[path])]
    ok(len(found) == len(USES_PERMISSION_RE.findall(texts[path])),
       f"{path}: every uses-permission, in a comment too, must read <iq:uses-permission id=\"...\"/>")
    extra = sorted(set(found) - set(PERMITTED))
    ok(not extra, f"{path} may declare only {', '.join(PERMITTED)}"
       + (f", not {', '.join(extra)}" if extra else ""))

lite = shared(texts[LITE], tags[LITE])
for path in OTHERS:
    other = shared(texts[path], tags[path])
    same = lite == other
    ok(same, f"{path} must match {LITE} in everything but {' and '.join(PER_EDITION)}")
    if not same:
        sys.stdout.writelines(difflib.unified_diff(
            lite.splitlines(keepends=True), other.splitlines(keepends=True),
            fromfile=LITE, tofile=path))

print(f"\n{'ALL CONSISTENT' if not fail else f'{len(fail)} PROBLEM(S)'}\n")
sys.exit(1 if fail else 0)
