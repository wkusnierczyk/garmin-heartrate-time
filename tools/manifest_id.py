#!/usr/bin/env python3
"""The application id of a Connect IQ manifest, read one way for every tool here (#39).

make export's beta-id check, tools/export-beta.sh, tools/check-manifests.py and
tools/check-dev-leak.py all need a manifest's id, and three parsers had drifted: a sed that
took the last <iq:application, Python that took the first, and none that read a
single-quoted id, which then passed every check unseen. This is the one parser:

  - the first <iq:application start tag, wherever its line breaks fall;
  - its id attribute, in double or single quotes, spaces allowed around the "=".

    manifest_id.py FILE                 the id, as written
    manifest_id.py --normal FILE        the id as monkeyc writes it into a bundle: lower case,
                                        without the hyphens; ids are compared this way
    manifest_id.py --replace ID FILE    FILE with that id replaced by ID, nothing else changed

Each fails (exit 1, a message on stderr) on a manifest with no <iq:application id=...>.
Pure Python, no SDK.
"""
import re
import sys

TAG_RE = re.compile(r'<iq:application\b[^>]*>')
ID_RE = re.compile(r'''(\sid\s*=\s*)(?:"([^"]*)"|'([^']*)')''')


def _match(text):
    tag = TAG_RE.search(text)
    if not tag:
        return None, None
    found = ID_RE.search(tag.group(0))
    return tag, found


def application_id(text):
    """The id of the first <iq:application> in `text`, or None."""
    _, found = _match(text)
    if not found:
        return None
    return found.group(2) if found.group(2) is not None else found.group(3)


def normal(value):
    """An id as monkeyc writes it into a bundle: lower case, without the hyphens."""
    return (value or '').replace('-', '').lower()


def replace_id(text, new_id):
    """`text` with the first <iq:application>'s id replaced by `new_id`, quotes kept."""
    tag, found = _match(text)
    if not found:
        raise ValueError('no <iq:application id=...>')
    quote = '"' if found.group(2) is not None else "'"
    start = tag.start() + found.start()
    end = tag.start() + found.end()
    return text[:start] + found.group(1) + quote + new_id + quote + text[end:]


def main(arguments):
    usage = 'usage: manifest_id.py [--normal | --replace ID] FILE'
    mode, new_id = 'id', None
    if arguments[:1] == ['--normal']:
        mode, arguments = 'normal', arguments[1:]
    elif arguments[:1] == ['--replace'] and len(arguments) >= 2:
        mode, new_id, arguments = 'replace', arguments[1], arguments[2:]
    if len(arguments) != 1:
        print(usage, file=sys.stderr)
        return 2
    path = arguments[0]
    try:
        text = open(path, encoding='utf-8').read()
    except OSError as error:
        print(f'{path}: {error.strerror}', file=sys.stderr)
        return 1
    found = application_id(text)
    if not found:
        print(f'{path}: no <iq:application id=...>', file=sys.stderr)
        return 1
    if mode == 'replace':
        sys.stdout.write(replace_id(text, new_id))
    else:
        print(normal(found) if mode == 'normal' else found)
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
