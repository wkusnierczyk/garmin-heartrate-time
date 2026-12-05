#!/usr/bin/env python3
"""Test the id checks that stand between a bundle and the store (#39).

An upload publishes at once, to whichever app the bundle's id names, so two things are held
to their refusals here, as tools/test-release-notes.py holds the release check to its own:

  - tools/manifest_id.py, the one parser of a manifest's application id that make export,
    make beta, tools/check-manifests.py and tools/check-dev-leak.py share: the first
    <iq:application, its id in double or single quotes;
  - tools/check-dev-leak.py's bundle names against their ids, in either direction: a bundle
    named -beta.iq must carry the beta id, and a store edition's name that edition's tracked
    id. The two cases of the review of PR #40 first: a Lite bundle copied to the beta's
    upload name, and the beta bundle copied to Lite's;
  - tools/check-manifests.py's permissions (#86): a permission outside the three the privacy
    statement names fails, even when all three manifests declare it.

The bundles are made-up 7-zip archives, written by libarchive's tar, as an .iq is: macOS's
tar, or bsdtar on Linux (apt-get install libarchive-tools). check-dev-leak.py runs from the
repository's root, as make runs it, on bundles in a temporary directory.

    tools/test-checks.py        (make test-checks, part of make check)

Pure Python, no SDK.
"""
import contextlib
import importlib.util
import io
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
import warnings

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TOOLS = os.path.join(ROOT, 'tools')
sys.path.insert(0, TOOLS)

import manifest_id  # noqa: E402

LEAK = os.path.join(TOOLS, 'check-dev-leak.py')
BETA = '0a1b2c3d-0000-4000-8000-000000000001'
OTHER = '99999999-9999-4999-8999-999999999999'


def load_leak():
    spec = importlib.util.spec_from_file_location('check_dev_leak', LEAK)
    module = importlib.util.module_from_spec(spec)
    cwd = os.getcwd()
    os.chdir(ROOT)
    try:
        spec.loader.exec_module(module)
    finally:
        os.chdir(cwd)
    return module


def tracked_id(path):
    with open(os.path.join(ROOT, path), encoding='utf-8') as handle:
        return manifest_id.application_id(handle.read())


LITE = tracked_id('manifest.xml')
PREMIUM = tracked_id('manifest-premium.xml')
DEV = tracked_id('manifest-dev.xml')


def libarchive_tar():
    for name in ('bsdtar', 'tar'):
        tar = shutil.which(name)
        if tar:
            done = subprocess.run([tar, '--version'], capture_output=True, text=True, check=False)
            if 'libarchive' in done.stdout:
                return tar
    return None


class ManifestId(unittest.TestCase):
    def test_double_quotes(self):
        self.assertEqual(manifest_id.application_id('<iq:application id="a-B" type="x">'), 'a-B')

    def test_single_quotes(self):
        self.assertEqual(manifest_id.application_id("<iq:application type='x' id='c-d'>"), 'c-d')

    def test_spaces_around_the_equals_sign(self):
        self.assertEqual(manifest_id.application_id('<iq:application\n  id = "e" >'), 'e')

    def test_the_first_application_wins(self):
        text = '<iq:application id="first"/>\n<!-- <iq:application id="second"> -->'
        self.assertEqual(manifest_id.application_id(text), 'first')

    def test_not_another_attribute_ending_in_id(self):
        self.assertEqual(manifest_id.application_id('<iq:application appid="no" id="yes">'), 'yes')
        self.assertIsNone(manifest_id.application_id('<iq:application appid="no">'))

    def test_no_application(self):
        self.assertIsNone(manifest_id.application_id('<iq:manifest id="not-this"/>'))

    def test_normal(self):
        self.assertEqual(manifest_id.normal('C709BA42-8701-49DB'), 'c709ba42870149db')

    def test_replace_keeps_the_quotes_and_the_rest(self):
        text = "<x/><iq:application type='w' id='old' name='n'><iq:application id='later'>"
        self.assertEqual(manifest_id.replace_id(text, 'new'),
                         "<x/><iq:application type='w' id='new' name='n'><iq:application id='later'>")

    def test_the_command_line(self):
        with tempfile.TemporaryDirectory() as directory:
            path = os.path.join(directory, 'm.xml')
            with open(path, 'w', encoding='utf-8') as handle:
                handle.write("<iq:application id='AB-CD'>")
            run = lambda *a: subprocess.run([sys.executable, os.path.join(TOOLS, 'manifest_id.py'), *a],
                                            capture_output=True, text=True, check=False)
            self.assertEqual(run(path).stdout, 'AB-CD\n')
            self.assertEqual(run('--normal', path).stdout, 'abcd\n')
            with open(path, 'w', encoding='utf-8') as handle:
                handle.write('<iq:application name="x">')
            self.assertEqual(run(path).returncode, 1)

    def test_the_tracked_manifests(self):
        for path, found in (('manifest.xml', LITE), ('manifest-premium.xml', PREMIUM), ('manifest-dev.xml', DEV)):
            self.assertRegex(found or '', r'^[0-9a-f-]{36}$', path)
        self.assertEqual(len({LITE, PREMIUM, DEV}), 3)


class NameProblem(unittest.TestCase):
    """check-dev-leak.py's name_problem, the rule itself."""

    leak = load_leak()
    ids = {'HeartrateTime': LITE, 'HeartrateTimePremium': PREMIUM}

    def problem(self, name, bundle_id, beta_id=BETA):
        return self.leak.name_problem(f'export/{name}', bundle_id, self.ids, beta_id)

    def test_names_that_match(self):
        self.assertIsNone(self.problem('HeartrateTime-0.1.0.iq', LITE))
        self.assertIsNone(self.problem('HeartrateTimePremium-1.2.3.iq', PREMIUM.upper().replace('-', '')))
        self.assertIsNone(self.problem('HeartrateTimeDev-0.1.0-beta.iq', BETA.replace('-', '')))

    def test_a_store_bundle_under_the_beta_name(self):
        self.assertIn('named as a beta', self.problem('HeartrateTimeDev-0.1.0-beta.iq', LITE))

    def test_the_beta_under_a_store_name(self):
        self.assertIn('named as HeartrateTime ', self.problem('HeartrateTime-0.1.0.iq', BETA))

    def test_one_edition_under_the_other_name(self):
        self.assertIsNotNone(self.problem('HeartrateTime-0.1.0.iq', PREMIUM))
        self.assertIsNotNone(self.problem('HeartrateTimePremium-0.1.0.iq', LITE))

    def test_an_unknown_id(self):
        self.assertIsNotNone(self.problem('HeartrateTime-0.1.0.iq', OTHER))
        self.assertIsNotNone(self.problem('HeartrateTime-0.1.0.iq', DEV))
        self.assertIsNotNone(self.problem('HeartrateTimeDev-0.1.0-beta.iq', DEV))

    def test_an_unknown_name(self):
        self.assertIsNotNone(self.problem('HeartrateTimeDev-0.1.0.iq', DEV))
        self.assertIsNotNone(self.problem('upload.iq', LITE))

    def test_a_beta_name_without_the_beta_id(self):
        self.assertIsNotNone(self.problem('HeartrateTimeDev-0.1.0-beta.iq', BETA, beta_id=None))

    def test_no_id(self):
        self.assertIsNotNone(self.problem('HeartrateTime-0.1.0.iq', None))


class Bundles(unittest.TestCase):
    """check-dev-leak.py run as make runs it, on made-up bundles."""

    leak = load_leak()

    @classmethod
    def setUpClass(cls):
        cls.tar = libarchive_tar()
        # Not skipped without it: a test that skips where CI runs it tests nothing.
        if not cls.tar:
            raise AssertionError('needs libarchive\'s tar to write 7-zip bundles: macOS\'s tar, or '
                                 'bsdtar on Linux (apt-get install libarchive-tools)')
        cwd = os.getcwd()
        os.chdir(ROOT)
        try:
            # markers() reports its own sanity check, and check-dev-leak.py reads its sources
            # without closing them: neither is this test's to show.
            with contextlib.redirect_stdout(io.StringIO()), warnings.catch_warnings():
                warnings.simplefilter('ignore', ResourceWarning)
                cls.strings = cls.leak.markers()
        finally:
            os.chdir(cwd)

    def setUp(self):
        self.directory = tempfile.mkdtemp()

    def tearDown(self):
        shutil.rmtree(self.directory)

    def bundle(self, name, bundle_id, development):
        """A made-up .iq: a manifest under `bundle_id` and one .prg, holding every string of
        the development build when `development`, none otherwise."""
        source = os.path.join(self.directory, 'src-' + name)
        os.makedirs(os.path.join(source, '006-B4313-00'))
        with open(os.path.join(source, 'manifest.xml'), 'w', encoding='utf-8') as handle:
            handle.write(f'<iq:manifest><iq:application entry="App" id="{manifest_id.normal(bundle_id)}" '
                         'type="watchface" version="0.1.0"/></iq:manifest>')
        body = b''.join(self.leak.record(s) for s in self.strings) if development else b'\x00' * 64
        with open(os.path.join(source, '006-B4313-00', 'App.prg'), 'wb') as handle:
            handle.write(body)
        path = os.path.join(self.directory, name)
        subprocess.run([self.tar, '--format', '7zip', '-cf', path, '-C', source, '.'], check=True)
        return path

    def leak_check(self, *paths, beta_id=BETA):
        options = ['--beta-id', beta_id] if beta_id else []
        return subprocess.run([sys.executable, LEAK, *options, *paths], cwd=ROOT,
                              capture_output=True, text=True, check=False)

    def test_the_right_names_pass(self):
        done = self.leak_check(self.bundle('HeartrateTime-0.1.0.iq', LITE, False),
                               self.bundle('HeartrateTimePremium-0.1.0.iq', PREMIUM, False),
                               self.bundle('HeartrateTimeDev-0.1.0-beta.iq', BETA, True))
        self.assertEqual(done.returncode, 0, done.stdout)

    def test_a_lite_bundle_copied_to_the_beta_name_fails(self):
        done = self.leak_check(self.bundle('HeartrateTimeDev-0.1.0-beta.iq', LITE, False))
        self.assertEqual(done.returncode, 1, done.stdout)
        self.assertIn('is named as a beta but carries id', done.stdout)

    def test_the_beta_copied_to_the_lite_name_fails(self):
        done = self.leak_check(self.bundle('HeartrateTime-0.1.0.iq', BETA, True))
        self.assertEqual(done.returncode, 1, done.stdout)
        self.assertIn('is named as HeartrateTime but carries id', done.stdout)

    def test_a_bundle_under_the_development_builds_tracked_id_fails(self):
        done = self.leak_check(self.bundle('HeartrateTimeDev-0.1.0-beta.iq', DEV, True))
        self.assertEqual(done.returncode, 1, done.stdout)

    def test_a_beta_without_the_beta_id_fails(self):
        done = self.leak_check(self.bundle('HeartrateTimeDev-0.1.0-beta.iq', BETA, True), beta_id=None)
        self.assertEqual(done.returncode, 1, done.stdout)

    def test_a_beta_without_the_development_build_fails(self):
        done = self.leak_check(self.bundle('HeartrateTimeDev-0.1.0-beta.iq', BETA, False))
        self.assertEqual(done.returncode, 1, done.stdout)
        self.assertIn('store beta of the development build, must hold every one of them', done.stdout)


class ManifestPermissions(unittest.TestCase):
    """check-manifests.py on copies of the tracked manifests, run where the copies are."""

    MANIFESTS = ('manifest.xml', 'manifest-premium.xml', 'manifest-dev.xml')
    LAST = '<iq:uses-permission id="UserProfile"/>'

    def check(self, change=lambda text: text, extra=None):
        with tempfile.TemporaryDirectory() as work:
            for name, text in (extra or {}).items():
                with open(os.path.join(work, name), 'w', encoding='utf-8') as handle:
                    handle.write(text)
            for path in self.MANIFESTS:
                with open(os.path.join(ROOT, path), encoding='utf-8') as handle:
                    text = handle.read()
                self.assertIn(self.LAST, text, path)
                with open(os.path.join(work, path), 'w', encoding='utf-8') as handle:
                    handle.write(change(text))
            return subprocess.run([sys.executable, os.path.join(TOOLS, 'check-manifests.py')],
                                  cwd=work, capture_output=True, text=True, check=False)

    def test_the_tracked_manifests_pass(self):
        done = self.check()
        self.assertEqual(done.returncode, 0, done.stdout)

    def test_a_fourth_permission_in_every_manifest_fails(self):
        done = self.check(lambda text: text.replace(
            self.LAST, self.LAST + '\n<iq:uses-permission id="Communications"/>'))
        self.assertEqual(done.returncode, 1, done.stdout)
        for path in self.MANIFESTS:
            self.assertIn(f'FAIL  {path} may declare only Background, SensorHistory, UserProfile, '
                          'not Communications', done.stdout)

    def test_a_jungle_naming_a_fourth_manifest_fails(self):
        done = self.check(extra={'other.jungle': 'project.manifest = manifest-other.xml\n'})
        self.assertEqual(done.returncode, 1, done.stdout)
        self.assertIn('FAIL  other.jungle names manifest-other.xml', done.stdout)

    def test_a_permission_across_lines_is_read(self):
        done = self.check(lambda text: text.replace(
            self.LAST, self.LAST + '\n<iq:uses-permission\n  id = \'Positioning\' />'))
        self.assertEqual(done.returncode, 1, done.stdout)
        self.assertIn('FAIL  manifest.xml may declare only Background, SensorHistory, UserProfile, '
                      'not Positioning', done.stdout)

    def test_a_permission_it_cannot_read_fails(self):
        done = self.check(lambda text: text.replace(
            self.LAST, self.LAST + '\n<iq:uses-permission name="Positioning"/>'))
        self.assertEqual(done.returncode, 1, done.stdout)
        self.assertIn('FAIL  manifest.xml: every uses-permission, in a comment too, must read', done.stdout)


if __name__ == '__main__':
    unittest.main(verbosity=1)
