#!/usr/bin/env python3
"""Verify that nothing of the development build is in a store build.

The development build (dev.jungle, #29) has a master switch between Lite and Premium, an
on-watch menu, collectors, a service that only measures and a measurements page. None of
it may reach the Lite or the Premium binary. Two checks:

  1. The jungles, which need no build: lite.jungle and premium.jungle exclude the (:dev)
     annotation and name nothing under dev/; dev.jungle excludes (:store) and has
     dev/source on its sourcePath; monkey.jungle, which every build shares, names nothing
     under dev/.

  2. The binaries: every store .prg given (or found: HeartrateTime.prg,
     HeartrateTimePremium.prg, and the .prg inside each export/*.iq) is searched for the
     development build's strings. They are read from every file under dev/, so a string
     added there is looked for here: in each .mc file under dev/source but the tests, every
     string constant (the storage keys, the menu labels) and every other string of six
     characters or more (the labels and sublabels, the log lines), and in each .xml file
     under dev/, every string and property id. A .prg holds a string as 0x01, its length in
     two bytes, the text and a zero byte, and that whole record is what is searched for, so
     that a two-letter storage key cannot match by chance, nor a label match inside a
     longer name.

     HeartrateTimeDev.prg, when it is there, is the control: it must hold every one of the
     strings, or this check could not have found them in a store build either.

     A bundle whose manifest carries the store beta's id (--beta-id, the Makefile's BETA_ID,
     #39) is the development build's store beta, made by make beta, and is a control too:
     it must hold every string, being the development build. Every other bundle is a store
     bundle, searched as a store binary.

  3. The bundles' names against their ids, since the name is what the owner picks the file
     to upload by, and an upload publishes at once: a name ending -beta.iq must carry the
     beta id (so without --beta-id it fails); HeartrateTime-<version>.iq must carry
     manifest.xml's id and HeartrateTimePremium-<version>.iq manifest-premium.xml's; any
     other name, and any other id (the development build's tracked one among them), fails.
     make beta and make export cannot produce a mismatch; a copy, a rename or a stale file
     can. The ids are read by tools/manifest_id.py and compared as the bundle writes them.

With --require, a missing Lite, Premium or development .prg fails the check (make
check-store, which builds the three first). Without it, what is there is checked and what
is missing is named (make check, which needs no SDK).

Pure Python, no SDK.
"""
import glob
import re
import os
import shutil
import struct
import subprocess
import sys
import tempfile

from manifest_id import application_id, normal

STORE = {'lite.jungle': 'HeartrateTime.prg', 'premium.jungle': 'HeartrateTimePremium.prg'}
DEV_PRG = 'HeartrateTimeDev.prg'
# A string that is not a named constant is looked for from this length on: shorter ones
# (" @", "cur") are fragments a store build may well hold for reasons of its own.
MIN_LENGTH = 6
# The fewest strings the sources must yield, or the parsing is taken to be broken: well under the
# count (100 at #82, after ALLOWED), so that an entry added to ALLOWED or a label dropped does not
# trip it, while a reader that finds next to nothing does.
MIN_MARKERS = 80

# Strings of the development build that a store build may hold too, each for a reason.
ALLOWED = {
    'Edition': 'the menu label is also the name of the Edition module, which a debug build lists',
    'Recorder': 'the measurements screen\'s title is also the name of the Recorder class, which a debug build lists',
    'Premium': 'the edition switch\'s value is also the string Locked, the mark of a row Lite locks (#82), which every edition\'s resources hold',
}
# Entries of ALLOWED that hold only while a string resource outside dev/ has exactly that text:
# once none has, the entry is stale and fails, so that it cannot outlive its reason and hide the
# development build's own use of the text.
ALLOWED_WHILE_RESOURCE = {'Premium'}

fail = []


def check(ok, message):
    print(('  OK    ' if ok else '  FAIL  ') + message)
    if not ok:
        fail.append(message)


def setting(text, key):
    """The right-hand sides of every assignment to `key` in a jungle, comments dropped."""
    lines = [line.split('#', 1)[0] for line in text.splitlines()]
    return [line.split('=', 1)[1].strip() for line in lines if re.match(r'\s*' + re.escape(key) + r'\s*=', line)]


def check_jungles():
    print('The jungles:')
    for name in STORE:
        text = open(name).read()
        code = '\n'.join(line.split('#', 1)[0] for line in text.splitlines())
        excluded = ';'.join(setting(text, 'base.excludeAnnotations')).split(';')
        check('dev' in excluded, f'{name} must exclude the dev annotation')
        check('store' not in excluded, f'{name} must not exclude the store annotation')
        check('dev/' not in code and 'dev.jungle' not in code, f'{name} must name nothing under dev/')
    shared = '\n'.join(line.split('#', 1)[0] for line in open('monkey.jungle').read().splitlines())
    check('dev/' not in shared, 'monkey.jungle must name nothing under dev/')
    dev = open('dev.jungle').read()
    excluded = ';'.join(setting(dev, 'base.excludeAnnotations')).split(';')
    check('store' in excluded, 'dev.jungle must exclude the store annotation')
    check('dev' not in excluded, 'dev.jungle must not exclude the dev annotation')
    check(any('dev/source' in value.split(';') for value in setting(dev, 'base.sourcePath')),
          'dev.jungle must have dev/source on its sourcePath')


def markers():
    found = set()
    sources = [p for p in sorted(glob.glob('dev/source/**/*.mc', recursive=True)) if '/tests/' not in p]
    for path in sources:
        code = '\n'.join(re.sub(r'//.*', '', line) for line in open(path).read().splitlines())
        found.update(re.findall(r'^\s*const\s+\w+\s*=\s*"([^"\\]+)"\s*;', code, re.M))
        found.update(s for s in re.findall(r'"([^"\\]*)"', code) if len(s) >= MIN_LENGTH)
    # Not the build stamp (#66), which make writes into dev/resources-stamp before a development
    # build: its version and commit are every edition's, on their About pages.
    resources = sorted(p for p in glob.glob('dev/**/*.xml', recursive=True)
                       if not p.startswith('dev/resources-stamp/'))
    for path in resources:
        text = re.sub(r'<!--.*?-->', '', open(path).read(), flags=re.S)
        found.update(re.findall(r'<string\s+id="[^"]*"\s*>([^<]+)</string>', text))
        found.update(re.findall(r'<property\s+id="([^"]+)"', text))
    check(len(sources) >= 10 and len(resources) >= 2, 'dev/ must hold the development build\'s sources and resources')
    return sorted(found - set(ALLOWED))


def record(text):
    data = text.encode('utf-8')
    return b'\x01' + struct.pack('>H', len(data)) + data + b'\x00'


def present(binary, strings):
    return [s for s in strings if record(s) in binary]


# The store bundles' names, as make export writes them, and the manifest whose id each must carry.
STORE_BUNDLES = {'HeartrateTime': 'manifest.xml', 'HeartrateTimePremium': 'manifest-premium.xml'}
STORE_NAME_RE = re.compile(r'^(' + '|'.join(STORE_BUNDLES) + r')-\d+\.\d+\.\d+\.iq$')


def store_ids():
    """{app: its tracked manifest's id} for the store editions."""
    out = {}
    for app, manifest in STORE_BUNDLES.items():
        with open(manifest, encoding='utf-8') as handle:
            out[app] = application_id(handle.read())
    return out


def name_problem(path, bundle_id, ids, beta_id):
    """Why the bundle `path`, whose manifest carries `bundle_id`, is misnamed, or None.

    `ids` is store_ids(); `beta_id` the beta's id, or None when it was not given."""
    name = os.path.basename(path)
    if not bundle_id:
        return f'{path} must carry an application id'
    if name.endswith('-beta.iq'):
        if not beta_id:
            return f'{path} is named as a beta, and no --beta-id was given to check it against'
        if normal(bundle_id) != normal(beta_id):
            return f'{path} is named as a beta but carries id {bundle_id}, not the beta\'s {beta_id}'
        return None
    store = STORE_NAME_RE.match(name)
    if not store:
        return (f'{path} must be named as make export or make beta names a bundle: '
                + ', '.join(f'{app}-<version>.iq' for app in STORE_BUNDLES) + ' or <app>-<version>-beta.iq')
    app = store.group(1)
    if normal(bundle_id) != normal(ids.get(app)):
        return f'{path} is named as {app} but carries id {bundle_id}, not {STORE_BUNDLES[app]}\'s {ids.get(app)}'
    return None


def bundle_binaries(path):
    """(application id, [(label, bytes) for each .prg]) of the bundle `path`, or None when
    the bundle cannot be read.

    An .iq is a 7-zip archive, not a zip (#12: Python's zipfile refuses it), and Python
    has no reader for one. libarchive's tar does: macOS's tar is it, and on Linux it is
    bsdtar (apt-get install libarchive-tools), where GNU tar cannot."""
    tar = shutil.which('bsdtar') or shutil.which('tar')
    if not tar:
        return None
    with tempfile.TemporaryDirectory() as directory:
        done = subprocess.run([tar, '-xf', path, '-C', directory], capture_output=True, check=False)
        if done.returncode != 0:
            return None
        manifest = os.path.join(directory, 'manifest.xml')
        if not os.path.isfile(manifest):
            return None
        with open(manifest, encoding='utf-8') as handle:
            found = application_id(handle.read())
        out = []
        for folder, _, names in sorted(os.walk(directory)):
            for name in sorted(names):
                if name.endswith('.prg'):
                    member = os.path.relpath(os.path.join(folder, name), directory)
                    with open(os.path.join(folder, name), 'rb') as handle:
                        out.append((f'{path}:{member}', handle.read()))
        return found, out


def store_binaries(arguments, beta_id):
    """(store, betas): (label, bytes) for each store binary to search, and for each .prg of
    a bundle under the beta id, which must hold every string instead."""
    out, betas = [], []
    ids = store_ids()
    paths = arguments or [p for p in STORE.values() if glob.glob(p)] + sorted(glob.glob('export/*.iq'))
    for path in paths:
        if path.endswith('.iq'):
            read = bundle_binaries(path)
            inside = read[1] if read else None
            check(bool(inside), f'{path} must be readable and hold its .prg files (an .iq is a 7-zip '
                  'archive: this needs libarchive\'s tar, which is macOS\'s tar, and bsdtar on Linux)')
            if read:
                problem = name_problem(path, read[0], ids, beta_id)
                check(not problem, problem or f'{path} is named for the app whose id it carries, {read[0]}')
            if read and beta_id and normal(read[0]) == normal(beta_id):
                print(f'  --    {path} is under the beta id {beta_id}: the development build\'s store beta')
                betas += inside or []
            else:
                out += inside or []
        else:
            out.append((path, open(path, 'rb').read()))
    return out, betas


def check_allowed():
    print('The allowances:')
    texts = set()
    paths = sorted(set(glob.glob('resources*/**/*.xml', recursive=True) + glob.glob('lite/**/*.xml', recursive=True)
                       + glob.glob('premium/**/*.xml', recursive=True)))
    for path in paths:
        text = re.sub(r'<!--.*?-->', '', open(path, encoding='utf-8').read(), flags=re.S)
        texts.update(re.findall(r'<string\s+id="[^"]*"\s*>([^<]+)</string>', text))
    for entry in sorted(ALLOWED_WHILE_RESOURCE):
        held = entry in texts
        check(held, f'ALLOWED entry {entry!r} must be the text of a string resource outside dev/'
              + ('' if held else ': ALLOWED entry stale'))


def check_binaries(arguments, require, beta_id):
    strings = markers()
    print(f'The binaries, for {len(strings)} strings of the development build:')
    check(len(strings) >= MIN_MARKERS, f'the sources must yield the development build\'s strings (storage keys, menu labels; '
          f'{MIN_MARKERS} at least)')

    if glob.glob(DEV_PRG):
        held = present(open(DEV_PRG, 'rb').read(), strings)
        missing = sorted(set(strings) - set(held))
        check(not missing, f'{DEV_PRG}, the control, must hold every one of them'
              + (f' (not found: {", ".join(missing)})' if missing else ''))
    else:
        check(not require, f'{DEV_PRG} must be there as the control (make build EDITION=dev)')

    binaries, betas = store_binaries(arguments, beta_id)
    for label, binary in betas:
        missing = sorted(set(strings) - set(present(binary, strings)))
        check(not missing, f'{label}, the store beta of the development build, must hold every one of them'
              + (f' (not found: {", ".join(missing)})' if missing else ''))
    if not arguments:
        for name, prg in STORE.items():
            if not glob.glob(prg):
                check(not require, f'{prg} must be there to be checked (make build EDITION={name.split(".")[0]})')
    for label, binary in binaries:
        held = present(binary, strings)
        check(not held, f'{label} must hold none of them' + (f' (found: {", ".join(held)})' if held else ''))
    if not binaries and not betas:
        print('  --    no store binary here: only the jungles were checked.')


def main():
    arguments, require, beta_id = [], False, None
    rest = sys.argv[1:]
    while rest:
        argument = rest.pop(0)
        if argument == '--require':
            require = True
        elif argument == '--beta-id' and rest:
            beta_id = rest.pop(0)
        elif argument.startswith('--beta-id='):
            beta_id = argument.split('=', 1)[1]
        elif argument.startswith('--'):
            print(f'usage: {sys.argv[0]} [--require] [--beta-id UUID] [store .prg or .iq ...]')
            return 2
        else:
            arguments.append(argument)
    check_jungles()
    check_allowed()
    check_binaries(arguments, require, beta_id)
    if fail:
        print(f'\n{len(fail)} check(s) failed: something of the development build is, or could be, in a store build.')
        return 1
    print('\nNothing of the development build is in a store build.')
    return 0


if __name__ == '__main__':
    sys.exit(main())
