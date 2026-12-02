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

STORE = {'lite.jungle': 'HeartrateTime.prg', 'premium.jungle': 'HeartrateTimePremium.prg'}
DEV_PRG = 'HeartrateTimeDev.prg'
# A string that is not a named constant is looked for from this length on: shorter ones
# (" @", "cur") are fragments a store build may well hold for reasons of its own.
MIN_LENGTH = 6

# Strings of the development build that a store build may hold too, each for a reason.
ALLOWED = {
    'Edition': 'the menu label is also the name of the Edition module, which a debug build lists',
}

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
    resources = sorted(glob.glob('dev/**/*.xml', recursive=True))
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


def bundle_binaries(path):
    """(label, bytes) for each .prg inside the store bundle `path`, or None when the
    bundle cannot be read.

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
        out = []
        for folder, _, names in sorted(os.walk(directory)):
            for name in sorted(names):
                if name.endswith('.prg'):
                    member = os.path.relpath(os.path.join(folder, name), directory)
                    with open(os.path.join(folder, name), 'rb') as handle:
                        out.append((f'{path}:{member}', handle.read()))
        return out


def store_binaries(arguments):
    """(label, bytes) for each store binary to search."""
    out = []
    paths = arguments or [p for p in STORE.values() if glob.glob(p)] + sorted(glob.glob('export/*.iq'))
    for path in paths:
        if path.endswith('.iq'):
            inside = bundle_binaries(path)
            check(bool(inside), f'{path} must be readable and hold its .prg files (an .iq is a 7-zip '
                  'archive: this needs libarchive\'s tar, which is macOS\'s tar, and bsdtar on Linux)')
            out += inside or []
        else:
            out.append((path, open(path, 'rb').read()))
    return out


def check_binaries(arguments, require):
    strings = markers()
    print(f'The binaries, for {len(strings)} strings of the development build:')
    check(len(strings) >= 100, 'the sources must yield the development build\'s strings (storage keys, menu labels)')

    if glob.glob(DEV_PRG):
        held = present(open(DEV_PRG, 'rb').read(), strings)
        missing = sorted(set(strings) - set(held))
        check(not missing, f'{DEV_PRG}, the control, must hold every one of them'
              + (f' (not found: {", ".join(missing)})' if missing else ''))
    else:
        check(not require, f'{DEV_PRG} must be there as the control (make build EDITION=dev)')

    binaries = store_binaries(arguments)
    if not arguments:
        for name, prg in STORE.items():
            if not glob.glob(prg):
                check(not require, f'{prg} must be there to be checked (make build EDITION={name.split(".")[0]})')
    for label, binary in binaries:
        held = present(binary, strings)
        check(not held, f'{label} must hold none of them' + (f' (found: {", ".join(held)})' if held else ''))
    if not binaries:
        print('  --    no store binary here: only the jungles were checked.')


def main():
    arguments = [a for a in sys.argv[1:] if a != '--require']
    check_jungles()
    check_binaries(arguments, '--require' in sys.argv[1:])
    if fail:
        print(f'\n{len(fail)} check(s) failed: something of the development build is, or could be, in a store build.')
        return 1
    print('\nNothing of the development build is in a store build.')
    return 0


if __name__ == '__main__':
    sys.exit(main())
