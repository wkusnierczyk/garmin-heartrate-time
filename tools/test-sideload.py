#!/usr/bin/env python3
"""Test tools/sideload.sh log, the development build's device log (#68), without a watch.

make sideload creates GARMIN/Apps/LOGS/HeartrateTimeDev.TXT, empty, when it is not on the
watch, and must never send a second one (the watch would keep both: sending does not
overwrite) nor touch one that is there (it holds what the build logged). Every libmtp tool
the script can call is replaced here by a stub on PATH that plays a watch from a made-up
listing, so no run of this test reaches a real device: a stub that is not expected to be
called records the call and fails.

    tools/test-sideload.py      (make test-sideload, part of make check)

Needs sh, awk and perl, as tools/sideload.sh does. No SDK, no libmtp.
"""
import os
import shutil
import stat
import subprocess
import tempfile
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SIDELOAD = os.path.join(ROOT, 'tools', 'sideload.sh')
LOG = 'HeartrateTimeDev.TXT'

# The folders as mtp-folders prints them: "<id>\t<two spaces per level><name>".
FOLDERS = ['1\tGARMIN', '2\t  Apps', '3\t    LOGS', '4\t  Activity']

# The stub watch. State lives in files in the stub directory: files.txt holds one
# "id|name|size|parent" line per file, and calls.txt every call of a stub. send-mode
# says how the watch takes a send: ok; refuse; double (a second object appears);
# nonempty (the object lands with 5 bytes); upper (the watch lists it in capitals);
# listfail (the listing fails after it). folders-status is mtp-folders's exit status.
STUB = r'''#!/bin/sh
dir=$(dirname "$0")
tool=$(basename "$0")
printf '%s' "$tool" >> "$dir/calls.txt"; for a in "$@"; do printf ' %s' "$a" >> "$dir/calls.txt"; done
echo >> "$dir/calls.txt"
case $tool in
  mtp-files)
    [ ! -f "$dir/list-fails" ] || { echo "LIBMTP PANIC: unable to list"; exit 1; }
    while IFS='|' read -r id name size parent; do
      [ -n "$id" ] || continue
      printf 'File ID: %s\n   Filename: %s\n   File size %s (0x0) bytes\n   Parent ID: %s\n   Storage ID: 0x00010001\n' \
        "$id" "$name" "$size" "$parent"
    done < "$dir/files.txt"
    ;;
  mtp-folders)
    cat "$dir/folders.txt"
    exit "$(cat "$dir/folders-status")"
    ;;
  mtp-sendfile)
    mode=$(cat "$dir/send-mode")
    [ "$mode" != refuse ] || { echo "Parent folder could not be found, skipping"; exit 0; }
    [ "$2" = /GARMIN/Apps/LOGS ] || { echo "Parent folder could not be found, skipping"; exit 0; }
    size=$(wc -c < "$1" | tr -d ' ')
    name=$(basename "$1")
    echo "$size" > "$dir/sent-size"
    case $mode in
      nonempty) size=5 ;;
      upper)    name=$(printf '%s' "$name" | tr '[:lower:]' '[:upper:]') ;;
      listfail) touch "$dir/list-fails" ;;
    esac
    echo "100|$name|$size|3" >> "$dir/files.txt"
    [ "$mode" != double ] || echo "101|$name|0|3" >> "$dir/files.txt"
    echo "Sending $1 to $2"
    echo "New file ID: 100"
    ;;
  *)
    echo "unexpected call of $tool" >&2
    exit 99
    ;;
esac
'''

# perl, which tools/sideload.sh's bounded() runs every libmtp call under: the stub
# records the time limit and the tool, then hands over to the real perl.
PERL_STUB = '''#!/bin/sh
printf '%s %s\\n' "$3" "$4" >> "$(dirname "$0")/bounded.txt"
exec {perl} "$@"
'''

TOOLS = ('mtp-files', 'mtp-folders', 'mtp-sendfile', 'mtp-delfile', 'mtp-detect', 'mtp-getfile',
         'mtp-newfolder', 'mtp-connect')

BASE_FILES = ['10|GarminDevice.xml|4000|1', '11|HeartrateTimeDev.prg|300000|2',
              '12|CIQ_LOG.YAML|900|3']


class Log(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.dir = self.tmp.name
        for tool in TOOLS:
            path = os.path.join(self.dir, tool)
            with open(path, 'w', encoding='utf-8') as handle:
                handle.write(STUB)
            os.chmod(path, os.stat(path).st_mode | stat.S_IXUSR)
        perl = os.path.join(self.dir, 'perl')
        with open(perl, 'w', encoding='utf-8') as handle:
            handle.write(PERL_STUB.format(perl=shutil.which('perl')))
        os.chmod(perl, os.stat(perl).st_mode | stat.S_IXUSR)
        self.watch(BASE_FILES)
        self.folders(FOLDERS)
        self.send_mode('ok')
        self.write('folders-status', ['0'])

    def tearDown(self):
        self.tmp.cleanup()

    def write(self, name, lines):
        with open(os.path.join(self.dir, name), 'w', encoding='utf-8') as handle:
            handle.write(''.join(line + '\n' for line in lines))

    def read(self, name):
        path = os.path.join(self.dir, name)
        if not os.path.exists(path):
            return ''
        with open(path, encoding='utf-8') as handle:
            return handle.read()

    def watch(self, files):
        self.write('files.txt', files)

    def folders(self, folders):
        self.write('folders.txt', folders)

    def send_mode(self, mode):
        self.write('send-mode', [mode])

    def run_sideload(self, *arguments):
        env = dict(os.environ, PATH=self.dir + os.pathsep + os.environ.get('PATH', ''),
                   TMPDIR=self.dir)
        done = subprocess.run(['sh', SIDELOAD, *arguments], capture_output=True, text=True,
                              env=env, check=False)
        # Every libmtp call went through bounded(), with a time limit.
        called = [line.split(' ')[0] for line in self.read('calls.txt').splitlines()]
        bounded = [line.split(' ') for line in self.read('bounded.txt').splitlines()]
        self.assertEqual(called, [tool for _, tool in bounded])
        self.assertTrue(all(secs.isdigit() and int(secs) > 0 for secs, _ in bounded), bounded)
        return done.returncode, done.stdout + done.stderr

    def run_log(self, name=LOG):
        return self.run_sideload('log', name)

    def calls(self, tool):
        return [line for line in self.read('calls.txt').splitlines() if line.split(' ')[0] == tool]

    def assert_no_change(self):
        self.assertEqual(self.calls('mtp-sendfile'), [])
        self.assertEqual(self.calls('mtp-delfile'), [])

    def test_absent_log_is_created_empty_in_logs(self):
        status, out = self.run_log()
        self.assertEqual(status, 0, out)
        self.assertIn('Created the device log /GARMIN/Apps/LOGS/HeartrateTimeDev.TXT, empty', out)
        sends = self.calls('mtp-sendfile')
        self.assertEqual(len(sends), 1)
        local, folder = sends[0].split(' ')[1:]
        self.assertEqual(os.path.basename(local), LOG)
        self.assertEqual(folder, '/GARMIN/Apps/LOGS')
        self.assertEqual(self.read('sent-size').strip(), '0')
        self.assertEqual(self.calls('mtp-delfile'), [])
        # The temporary file is gone.
        self.assertFalse(os.path.exists(local))

    def test_present_log_is_left_alone_whatever_its_size(self):
        for size in ('0', '4321'):
            with self.subTest(size=size):
                self.write('calls.txt', [])
                self.write('bounded.txt', [])
                self.watch(BASE_FILES + [f'13|{LOG}|{size}|3'])
                status, out = self.run_log()
                self.assertEqual(status, 0, out)
                self.assertIn(f'is on the watch already ({size} bytes); left as it is', out)
                self.assert_no_change()

    def test_present_log_in_another_case_is_left_alone(self):
        self.watch(BASE_FILES + ['13|heartratetimedev.txt|50|3'])
        status, out = self.run_log()
        self.assertEqual(status, 0, out)
        self.assertIn('left as it is', out)
        self.assert_no_change()

    def test_two_logs_are_reported_and_left_alone(self):
        self.watch(BASE_FILES + [f'13|{LOG}|50|3', f'14|{LOG}|0|3'])
        status, out = self.run_log()
        self.assertEqual(status, 0, out)
        self.assertIn('on the watch 2 times (object ids 13 14); left as they are', out)
        self.assert_no_change()

    def test_a_file_of_that_name_elsewhere_does_not_count(self):
        self.watch(BASE_FILES + [f'13|{LOG}|50|2'])
        status, out = self.run_log()
        self.assertEqual(status, 0, out)
        self.assertEqual(len(self.calls('mtp-sendfile')), 1)

    def test_logs_folder_in_another_case_is_found(self):
        self.folders(['1\tGARMIN', '2\t  Apps', '3\t    Logs'])
        self.watch(BASE_FILES + [f'13|{LOG}|50|3'])
        status, out = self.run_log()
        self.assertEqual(status, 0, out)
        self.assertIn('left as it is', out)
        self.assert_no_change()

    def test_no_logs_folder_is_refused_before_sending(self):
        self.folders(['1\tGARMIN', '2\t  Apps'])
        status, out = self.run_log()
        self.assertEqual(status, 1, out)
        self.assertIn('/GARMIN/Apps/LOGS does not exist on the watch', out)
        self.assert_no_change()

    def test_a_refused_send_fails(self):
        self.send_mode('refuse')
        status, out = self.run_log()
        self.assertEqual(status, 1, out)
        self.assertIn('Could not create the device log', out)
        self.assertEqual(self.calls('mtp-delfile'), [])

    def test_a_second_object_after_sending_fails_and_deletes_nothing(self):
        self.send_mode('double')
        status, out = self.run_log()
        self.assertEqual(status, 1, out)
        self.assertIn('lists 2 file(s) named HeartrateTimeDev.TXT', out)
        self.assertEqual(self.calls('mtp-delfile'), [])

    def test_a_non_empty_object_after_sending_fails(self):
        self.send_mode('nonempty')
        status, out = self.run_log()
        self.assertEqual(status, 1, out)
        self.assertIn('and 5 bytes under the new object id 100', out)
        self.assertEqual(self.calls('mtp-delfile'), [])

    def test_the_sent_log_listed_in_another_case_is_the_one_log(self):
        self.send_mode('upper')
        status, out = self.run_log()
        self.assertEqual(status, 0, out)
        self.assertIn('Created the device log', out)

    def test_a_failed_listing_after_sending_is_a_failure_not_no_watch(self):
        # Exit 2 would be retried, and the retry would pass on the file just sent.
        self.send_mode('listfail')
        status, out = self.run_log()
        self.assertEqual(status, 1, out)
        self.assertIn('may have been sent before this', out)
        self.assertEqual(len(self.calls('mtp-sendfile')), 1)

    def test_a_failed_or_stopped_folder_listing_is_no_watch(self):
        for code, text in (('1', 'mtp-folders exited 1'), ('142', 'mtp-folders was stopped')):
            with self.subTest(status=code):
                self.write('calls.txt', [])
                self.write('bounded.txt', [])
                self.write('folders-status', [code])
                status, out = self.run_log()
                self.assertEqual(status, 2, out)
                self.assertIn(text, out)
                self.assertNotIn('does not exist', out)
                self.assert_no_change()

    def test_an_empty_folder_listing_is_no_watch(self):
        self.folders([])
        status, out = self.run_log()
        self.assertEqual(status, 2, out)
        self.assertIn('lists no folders', out)
        self.assert_no_change()

    def test_install_takes_a_failed_folder_listing_as_no_watch(self):
        prg = os.path.join(self.dir, 'HeartrateTimeDev.prg')
        with open(prg, 'wb') as handle:
            handle.write(b'x' * 10)
        self.write('folders-status', ['1'])
        status, out = self.run_sideload('install', prg)
        self.assertEqual(status, 2, out)
        self.assertIn('mtp-folders exited 1', out)
        self.assertNotIn('does not exist', out)
        self.assert_no_change()

    def test_no_watch_exits_2(self):
        self.watch([])
        status, out = self.run_log()
        self.assertEqual(status, 2, out)
        self.assert_no_change()

    def test_a_path_is_not_a_name(self):
        status, out = self.run_log('LOGS/HeartrateTimeDev.TXT')
        self.assertEqual(status, 1, out)
        self.assertEqual(self.read('calls.txt'), '')


if __name__ == '__main__':
    unittest.main()
