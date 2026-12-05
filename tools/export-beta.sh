#!/usr/bin/env bash
# make beta (#39): the development build's store bundle under the application id of its store
# beta, a separate Connect IQ app, with every tracked manifest left as it is. Adapted from
# wkusnierczyk/garmin-matrix-time's tools/export-beta.sh (#201 there).
#
# The beta is the export of a copy of the tree whose manifest-dev.xml carries the beta id. The
# copy is the point: monkeyc takes the manifest from the jungle's project.manifest, will not let a
# later jungle set it again ("Attempting to reset project property 'manifest'"), and refuses -m
# alongside -f. Editing the tracked manifest in place and restoring it afterwards would leave the
# beta id in it after an interrupted run, where a commit would pick it up -- and an upload
# publishes at once (Matrix Time #121). So the tree is copied, the copy's manifest-dev.xml is
# rewritten, and monkeyc exports there with the flags and jungles the Makefile's export uses.
#
# make export refuses the development build, so this script, not make export, runs monkeyc in the
# copy; the flags come from the Makefile (EXPORT_OPTS, JUNGLES), so the two cannot drift apart.
#
# The bundle is checked in a staging directory under export/ -- its id, then tools/check-dev-leak.py,
# which requires the development build's strings in it and its name to match its id -- and only
# then moved to its upload path, so that an interrupted run leaves nothing there. Beside it goes
# <bundle>.txt (export/HeartrateTimeDev-0.1.0-beta.txt), recording the commit the beta was built
# from, -dirty when the tree had uncommitted changes, which are warned about but not refused: a
# beta of work in progress is a legitimate trial.
#
# The same commit is in the build, on its About page (#66): make writes the stamp, STAMP
# (dev/resources-stamp/strings/stamp.xml), before it runs this, and passes the commit it stamped as
# APP_COMMIT. The stamp is gitignored, so the copy lacks it; it is copied in, after checking that it
# carries this commit and APP_VERSION, so that the beta never shows Unknown or another build's.
#
# Usage, through the Makefile:
#   SDK_BIN=... DEV_KEY=... MANIFEST=manifest-dev.xml APP=HeartrateTimeDev BETA_ID=<uuid> \
#   APP_VERSION=0.1.0 APP_COMMIT=<commit> STAMP=dev/resources-stamp/strings/stamp.xml \
#   JUNGLES="monkey.jungle;dev.jungle" EXPORT_OPTS="-e -r -w" \
#   tools/export-beta.sh export/HeartrateTimeDev-0.1.0-beta.iq
set -eu
cd "$(dirname "$0")/.."

if [ $# -ne 1 ]; then
    echo "usage: $0 <output .iq>" >&2
    exit 2
fi
output="$1"
case "$output" in
    *-beta.iq) ;;
    *) echo "The beta bundle's name must end in -beta.iq, not $output" >&2; exit 2 ;;
esac
record="${output%.iq}.txt"
# The previous beta bundle goes first, before anything can fail: a run that stops part way
# must not leave it at the path that gets uploaded, where it would pass for this run's.
rm -f "$output" "$record"
: "${SDK_BIN:?SDK_BIN is not set; run this through \"make beta\"}"
: "${DEV_KEY:?DEV_KEY is not set; run this through \"make beta\"}"
: "${MANIFEST:?MANIFEST is not set}"
: "${APP:?APP is not set}"
: "${BETA_ID:?BETA_ID is not set}"
: "${APP_VERSION:?APP_VERSION is not set}"
: "${APP_COMMIT:?APP_COMMIT is not set; run this through \"make beta\"}"
: "${STAMP:?STAMP is not set; run this through \"make beta\"}"
: "${JUNGLES:?JUNGLES is not set}"
: "${EXPORT_OPTS:?EXPORT_OPTS is not set}"

key="$(cd "$(dirname "$DEV_KEY")" && pwd)/$(basename "$DEV_KEY")"
test -f "$key" || { echo "Developer key not found: $DEV_KEY" >&2; exit 1; }
# Absolute too: monkeyc runs in the copy, where a relative SDK_BIN would lead nowhere.
sdk="$(cd "$SDK_BIN" 2> /dev/null && pwd)" || { echo "Connect IQ SDK not found at $SDK_BIN" >&2; exit 1; }

# Every id is read by tools/manifest_id.py, the one parser make export and the Python checks use
# too: the first <iq:application, its id in either quotes. Ids are compared as monkeyc writes them
# into a bundle: lower case, without the hyphens.
manifest_id() {  # [--normal] <manifest>
    python3 tools/manifest_id.py "$@"
}
normal() {
    printf '%s' "$1" | tr -d '-' | tr '[:upper:]' '[:lower:]'
}
beta="$(normal "$BETA_ID")"
printf '%s' "$beta" | grep -qxE '[0-9a-f]{32}' || { echo "BETA_ID $BETA_ID is not a UUID" >&2; exit 1; }

# The beta id must be no tracked manifest's, nor any manifest's here: a bundle under the
# development build's id, or a store edition's, would be that app's, and an upload of it
# publishes at once. And the manifest the copy starts from must still carry its own id.
for m in manifest*.xml; do
    id="$(manifest_id --normal "$m")" || exit 1
    test "$id" != "$beta" || {
        echo "$m carries the beta id $BETA_ID." >&2
        echo "The beta id must be in no manifest: a bundle with it is the beta's, and a manifest's id" >&2
        echo "must stay that app's own. Put $m's own id back, or give BETA_ID another value." >&2
        exit 1; }
done

# Which commit this beta is, recorded beside it: seven hex digits of HEAD, -dirty when the tree
# differs from it (a tracked file changed, or a new file git does not ignore), as Matrix Time
# spells its stamp. Uncommitted changes are warned about, not refused.
commit="$(git -c safe.directory="$PWD" rev-parse HEAD 2> /dev/null | cut -c1-7)"
test -n "$commit" || { echo "Not in a git checkout: the beta's commit cannot be recorded" >&2; exit 1; }
if [ -n "$(git -c safe.directory="$PWD" status --porcelain 2> /dev/null)" ]; then
    commit="$commit-dirty"
    echo "WARNING: the tree has uncommitted changes, which go into the beta; it is recorded as $commit." >&2
    git -c safe.directory="$PWD" status --short >&2
fi
test "$commit" = "$APP_COMMIT" ||
    { echo "make stamped commit $APP_COMMIT, but the tree is at $commit: run make beta again" >&2; exit 1; }
test -f "$STAMP" || { echo "No build stamp at $STAMP: run this through \"make beta\"" >&2; exit 1; }
grep -qxF "    <string id=\"AppVersion\">$APP_VERSION</string>" "$STAMP" &&
    grep -qxF "    <string id=\"AppCommit\">$commit</string>" "$STAMP" ||
    { echo "The build stamp $STAMP is not of version $APP_VERSION and commit $commit" >&2; exit 1; }

# The bundle is checked by reading its manifest back out, and an .iq is a 7-zip archive, which
# libarchive's tar reads: macOS's tar is bsdtar; on Linux, install bsdtar (Debian and Ubuntu:
# libarchive-tools). GNU tar cannot. Found before the build rather than after it.
untar=tar
command -v bsdtar > /dev/null && untar=bsdtar
"$untar" --version 2> /dev/null | grep -q libarchive ||
    { echo "Needs a tar that reads 7-zip (bsdtar, from libarchive) to check the bundle" >&2; exit 1; }

work=$(mktemp -d "${TMPDIR:-/tmp}/export-beta.XXXXXX")
trap 'rm -rf "$work"' EXIT
copy="$work/tree"
mkdir "$copy"

# What git would commit: tracked and untracked files alike, ignored ones left out (so no build
# output and no key), a file deleted from the working tree skipped.
git -c safe.directory="$PWD" ls-files -z --cached --others --exclude-standard |
    while IFS= read -r -d '' f; do
        if [ -e "$f" ] || [ -L "$f" ]; then printf '%s\0' "$f"; fi
    done |
    tar --null -T - -cf - | tar -xf - -C "$copy"

manifest_id --replace "$BETA_ID" "$MANIFEST" > "$copy/$MANIFEST"
mkdir -p "$copy/$(dirname "$STAMP")"
cp "$STAMP" "$copy/$STAMP"
test "$(manifest_id "$copy/$MANIFEST")" = "$BETA_ID" ||
    { echo "Could not put the beta id into the copy of $MANIFEST" >&2; exit 1; }
diff "$MANIFEST" "$copy/$MANIFEST" | grep -c '^[<>]' | grep -qx 2 ||
    { echo "The copy of $MANIFEST differs by more than its id" >&2; exit 1; }

# monkeyc names the .prg files inside a bundle after the bundle, so it is built as <app>.iq and
# renamed after, keeping the inner names <app>.prg, as make export does. EXPORT_OPTS is split
# into words on purpose: it is the Makefile's flags, "-e -r -w".
echo "Exporting $APP as its store beta, $BETA_ID, from a copy of the tree..."
mkdir "$copy/stage"
# shellcheck disable=SC2086
(cd "$copy" && "$sdk/monkeyc" $EXPORT_OPTS -y "$key" -f "$JUNGLES" -o "stage/$APP.iq")

# The bundle, not the copy's manifest, is what gets uploaded: check it, and only then give it its
# name. First the whole archive, every entry read, so that a bundle damaged past its manifest
# cannot pass on a good manifest; then the manifest, extracted to a file so that tar's own status
# is seen rather than lost in a pipe. It is monkeyc's rewrite of the manifest.
bundle="$copy/stage/$APP.iq"
"$untar" -xOf "$bundle" > /dev/null 2> "$work/untar.log" ||
    { cat "$work/untar.log" >&2; echo "The bundle does not read back whole" >&2; exit 1; }
"$untar" -xOf "$bundle" manifest.xml > "$work/manifest.xml" 2> "$work/untar.log" ||
    { cat "$work/untar.log" >&2; echo "Could not read manifest.xml from the bundle" >&2; exit 1; }
bundled="$(manifest_id --normal "$work/manifest.xml")" ||
    { echo "The bundle's manifest.xml names no application id" >&2; exit 1; }
test "$bundled" = "$beta" ||
    { echo "The bundle carries id $bundled, not the beta's $BETA_ID" >&2; exit 1; }

# Staged under export/ by its final name, which check-dev-leak.py holds against its id, and
# moved to the upload path only once every check has passed: a copy or a check interrupted part
# way leaves nothing there. The stage is removed on the way out, whatever happens.
stage="$(dirname "$output")/.stage/beta.$$"
mkdir -p "$stage"
trap 'rm -rf "$work" "$stage"' EXIT
staged="$stage/$(basename "$output")"
cp "$bundle" "$staged"
python3 tools/check-dev-leak.py --beta-id "$BETA_ID" "$staged" > "$work/leak.log" ||
    { cat "$work/leak.log" >&2; echo "The beta bundle failed tools/check-dev-leak.py: not uploadable" >&2; exit 1; }
tail -1 "$work/leak.log"
printf '%s\n' \
    "bundle:         $(basename "$output")" \
    "application id: $BETA_ID (the store beta, Heartrate Time Dev (beta))" \
    "version:        $APP_VERSION (from $MANIFEST; type exactly this at upload)" \
    "commit:         $commit" > "$stage/record.txt"
mv "$staged" "$output"
mv "$stage/record.txt" "$record"
echo "Beta export complete: $output, application id $BETA_ID, commit $commit."
echo "Upload it to the beta app and type its version: $APP_VERSION. Recorded in $record."
