#!/usr/bin/env python3
"""Test tools/release-notes.py, the check in front of a release (#12).

release.yml runs on v* tags alone, so no pull request exercises the check it starts
with, and the first real run is the day a release is cut. This runs the script as the
workflow and `make check-release` do, in made-up trees, and holds it to its refusals:
each thing a tag needs, missing or wrong, must stop it and be named, and a complete tree
must pass and give the notes and the bundle list. It also holds the script's editions to
the repository's own manifests, so that the made-up trees are not all it was tried on.

    tools/test-release-notes.py        (make test-release, part of make check)

Pure Python, no SDK.
"""
import json
import os
import subprocess
import sys
import tempfile
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SCRIPT = os.path.join(ROOT, 'tools', 'release-notes.py')

MANIFEST = '''<?xml version="1.0"?>
<iq:manifest version="3" xmlns:iq="http://www.garmin.com/xml/connectiq">
    <iq:application id="00000000-0000-0000-0000-000000000000" type="watchface"
        name="@Strings.AppName" entry="App" version="{version}" minApiLevel="5.0.0">
    </iq:application>
</iq:manifest>
'''
CHANGELOG = '''# Changelog

## 0.2.0 -- 2026-12-24

### Added

- The second thing.

## 0.1.0 -- 2026-12-03

### Added

- The first thing.
'''


class ReleaseNotes(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory()
        self.addCleanup(self.directory.cleanup)
        # A complete tree for v0.2.0: Lite at 0.2.0, the section, both store texts.
        self.write('manifest.xml', MANIFEST.format(version='0.2.0'))
        self.write('CHANGELOG.md', CHANGELOG)
        self.write('store/lite/description.txt', 'The description.\n')
        self.write('store/lite/whats-new-0.2.0.txt', 'What is new.\n')

    def path(self, name):
        return os.path.join(self.directory.name, name)

    def write(self, name, text):
        os.makedirs(os.path.dirname(self.path(name)), exist_ok=True)
        with open(self.path(name), 'w', encoding='utf-8') as handle:
            handle.write(text)

    def run_script(self, *arguments):
        return subprocess.run([sys.executable, SCRIPT, *arguments], cwd=self.directory.name,
                              capture_output=True, text=True, check=False)

    def refused(self, tag, *expected):
        result = self.run_script(tag)
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
        self.assertEqual(result.stdout, '', 'a refused tag must print no notes')
        for text in expected:
            self.assertIn(text, result.stderr)
        return result.stderr

    def test_complete_tree_passes(self):
        result = self.run_script('v0.2.0', '-b', 'bundles.json')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn('- The second thing.', result.stdout)
        self.assertNotIn('The first thing', result.stdout)
        self.assertNotIn('## 0.2.0', result.stdout)
        self.assertIn('`HeartrateTime-0.2.0.iq`: Lite 0.2.0, a new version', result.stdout)
        with open(self.path('bundles.json'), encoding='utf-8') as handle:
            self.assertEqual(json.load(handle), [
                {'edition': 'lite', 'app': 'HeartrateTime', 'version': '0.2.0', 'new': True}])

    def test_tag_without_v(self):
        self.refused('0.2.0', 'does not start with "v"')

    def test_tag_not_a_version(self):
        self.refused('v0.2', 'is not MAJOR.MINOR.PATCH')
        self.refused('v0.2.0-rc1', 'is not MAJOR.MINOR.PATCH')
        self.refused('v0.02.0', 'is not MAJOR.MINOR.PATCH')

    def test_manifest_ahead_of_tag(self):
        self.refused('v0.1.0', 'manifest.xml (0.2.0) is ahead of the tag (0.1.0)')

    def test_manifest_missing_or_without_version(self):
        self.write('manifest.xml', '<iq:manifest/>\n')
        self.refused('v0.2.0', 'no iq:application version found in manifest.xml')
        os.remove(self.path('manifest.xml'))
        self.refused('v0.2.0', 'cannot read manifest.xml')

    def test_no_changelog_section(self):
        self.write('manifest.xml', MANIFEST.format(version='0.3.0'))
        self.write('store/lite/whats-new-0.3.0.txt', 'What is new.\n')
        self.refused('v0.3.0', 'CHANGELOG.md has no section headed "## 0.3.0 -- YYYY-MM-DD"')

    def test_changelog_heading_in_another_form(self):
        # Keep a Changelog's own form, and a section still being written.
        for heading in ('## [0.2.0] - 2026-12-24', '## 0.2.0 - 2026-12-24', '## 0.2.0 -- TBD',
                        '## 0.2.0'):
            self.write('CHANGELOG.md', CHANGELOG.replace('## 0.2.0 -- 2026-12-24', heading))
            self.refused('v0.2.0', 'CHANGELOG.md has no section headed')

    def test_empty_changelog_section(self):
        self.write('CHANGELOG.md', CHANGELOG.replace('### Added\n\n- The second thing.\n', ''))
        self.refused('v0.2.0', "CHANGELOG.md's section for 0.2.0 is empty")

    def test_no_description(self):
        os.remove(self.path('store/lite/description.txt'))
        self.refused('v0.2.0', "store/lite/description.txt (Lite's store description) does not exist")

    def test_empty_description(self):
        self.write('store/lite/description.txt', ' \n')
        self.refused('v0.2.0', "store/lite/description.txt (Lite's store description) is empty")

    def test_no_whats_new_for_a_new_version(self):
        os.remove(self.path('store/lite/whats-new-0.2.0.txt'))
        self.refused('v0.2.0', "store/lite/whats-new-0.2.0.txt (Lite 0.2.0's What's New) does not exist")

    def test_carried_over_version_needs_no_whats_new(self):
        # A tooling-only release: the manifest stays at 0.1.0, the tag is 0.2.0.
        self.write('manifest.xml', MANIFEST.format(version='0.1.0'))
        os.remove(self.path('store/lite/whats-new-0.2.0.txt'))
        result = self.run_script('v0.2.0', '-b', 'bundles.json')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn('`HeartrateTime-0.1.0.iq`: Lite 0.1.0, carried over', result.stdout)
        with open(self.path('bundles.json'), encoding='utf-8') as handle:
            self.assertEqual(json.load(handle), [
                {'edition': 'lite', 'app': 'HeartrateTime', 'version': '0.1.0', 'new': False}])

    def test_forgotten_manifest_bump(self):
        # Everything written for 0.2.0, the manifest left at 0.1.0: not "carried over".
        self.write('manifest.xml', MANIFEST.format(version='0.1.0'))
        self.refused('v0.2.0', 'store/lite/whats-new-0.2.0.txt exists, but manifest.xml is at '
                     '0.1.0, not 0.2.0')

    def test_empty_whats_new(self):
        self.write('store/lite/whats-new-0.2.0.txt', '\n \n')
        self.refused('v0.2.0', "store/lite/whats-new-0.2.0.txt (Lite 0.2.0's What's New) is empty")

    def test_notes_stop_at_an_undated_heading(self):
        # A heading that is not a dated section, after the release's own.
        for heading in ('## Unreleased', '## 0.1.1 -- TBD', '## [0.1.0] - 2026-12-03', '##'):
            self.write('CHANGELOG.md', CHANGELOG.replace(
                '## 0.1.0 -- 2026-12-03', heading + '\n\n- Not in these notes.\n\n## 0.1.0 -- 2026-12-03'))
            result = self.run_script('v0.2.0')
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertIn('- The second thing.', result.stdout)
            self.assertIn('### Added', result.stdout)
            self.assertNotIn('Not in these notes', result.stdout, heading)
            self.assertNotIn('The first thing', result.stdout, heading)

    def test_the_workflow_s_invocation(self):
        # As release.yml runs it: the notes to a file, the bundles to another, and
        # nothing but a summary on the standard streams.
        result = self.run_script('v0.2.0', '-o', 'notes.md', '-b', 'bundles.json')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stdout, '')
        self.assertIn('v0.2.0: new versions of lite; notes written to notes.md', result.stderr)
        with open(self.path('notes.md'), encoding='utf-8') as handle:
            notes = handle.read()
        self.assertTrue(notes.startswith('### Added\n\n- The second thing.\n'), notes)
        self.assertTrue(notes.endswith(
            '### Bundles\n\n- `HeartrateTime-0.2.0.iq`: Lite 0.2.0, a new version in this release.\n'), notes)
        with open(self.path('bundles.json'), encoding='utf-8') as handle:
            self.assertEqual(json.load(handle), [
                {'edition': 'lite', 'app': 'HeartrateTime', 'version': '0.2.0', 'new': True}])

    def test_a_refused_tag_writes_no_files(self):
        os.remove(self.path('store/lite/description.txt'))
        result = self.run_script('v0.2.0', '-o', 'notes.md', '-b', 'bundles.json')
        self.assertEqual(result.returncode, 1)
        self.assertFalse(os.path.exists(self.path('notes.md')))
        self.assertFalse(os.path.exists(self.path('bundles.json')))

    def test_everything_missing_is_named_at_once(self):
        self.write('manifest.xml', MANIFEST.format(version='0.3.0'))
        os.remove(self.path('store/lite/description.txt'))
        self.refused('v0.3.0', 'CHANGELOG.md has no section headed',
                     'store/lite/description.txt', 'store/lite/whats-new-0.3.0.txt')

    def test_the_editions_are_this_repository_s(self):
        # Against the real tree: every edition the script releases has its manifest, the
        # Makefile's app name for it, and is never the development build.
        result = subprocess.run(
            [sys.executable, '-c',
             'import importlib.util, json, sys\n'
             'spec = importlib.util.spec_from_file_location("notes", sys.argv[1])\n'
             'notes = importlib.util.module_from_spec(spec)\n'
             'spec.loader.exec_module(notes)\n'
             'print(json.dumps([notes.MANIFESTS, notes.APPS, notes.NAMES]))', SCRIPT],
            cwd=ROOT, capture_output=True, text=True, check=True)
        manifests, apps, names = json.loads(result.stdout)
        self.assertEqual(set(manifests), set(apps))
        self.assertEqual(set(manifests), set(names))
        self.assertNotIn('dev', manifests)
        self.assertNotIn('manifest-dev.xml', manifests.values())
        with open(os.path.join(ROOT, 'Makefile'), encoding='utf-8') as handle:
            makefile = handle.read()
        for edition, manifest in manifests.items():
            self.assertTrue(os.path.isfile(os.path.join(ROOT, manifest)), manifest)
            self.assertIn(f'ifeq ($(EDITION),{edition})\n  MANIFEST := {manifest}\n'
                          f'  APP := {apps[edition]}\n', makefile)


if __name__ == '__main__':
    unittest.main()
