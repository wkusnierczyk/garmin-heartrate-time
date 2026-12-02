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
# Usage, through the Makefile:
#   SDK_BIN=... DEV_KEY=... MANIFEST=manifest-dev.xml APP=HeartrateTimeDev BETA_ID=<uuid> \
#   JUNGLES="monkey.jungle;dev.jungle" EXPORT_OPTS="-e -r -w" \
#   tools/export-beta.sh export/HeartrateTimeDev-0.1.0-beta.iq
set -eu
cd "$(dirname "$0")/.."

if [ $# -ne 1 ]; then
    echo "usage: $0 <output .iq>" >&2
    exit 2
fi
output="$1"
# The previous beta bundle goes first, before anything can fail: a run that stops part way must
# not leave it at the path that gets uploaded, where it would pass for this run's.
rm -f "$output"
: "${SDK_BIN:?SDK_BIN is not set; run this through \"make beta\"}"
: "${DEV_KEY:?DEV_KEY is not set; run this through \"make beta\"}"
: "${MANIFEST:?MANIFEST is not set}"
: "${APP:?APP is not set}"
: "${BETA_ID:?BETA_ID is not set}"
: "${JUNGLES:?JUNGLES is not set}"
: "${EXPORT_OPTS:?EXPORT_OPTS is not set}"

key="$(cd "$(dirname "$DEV_KEY")" && pwd)/$(basename "$DEV_KEY")"
test -f "$key" || { echo "Developer key not found: $DEV_KEY" >&2; exit 1; }
# Absolute too: monkeyc runs in the copy, where a relative SDK_BIN would lead nowhere.
sdk="$(cd "$SDK_BIN" 2> /dev/null && pwd)" || { echo "Connect IQ SDK not found at $SDK_BIN" >&2; exit 1; }

# The id is found by the element, not by its value, so a manifest's id that changes needs
# nothing here.
application_id() {  # <manifest> on stdin
    tr '\n\r\t' '   ' | sed -nE 's/.*<iq:application[^>]* id="([^"]*)".*/\1/p'
}
# Ids compared as monkeyc writes them into a bundle: lower case, without the hyphens.
normal() {
    printf '%s' "$1" | tr -d '-' | tr '[:upper:]' '[:lower:]'
}
beta="$(normal "$BETA_ID")"
printf '%s' "$beta" | grep -qxE '[0-9a-f]{32}' || { echo "BETA_ID $BETA_ID is not a UUID" >&2; exit 1; }

# The beta id must be no tracked manifest's, nor any manifest's here: a bundle under the
# development build's id, or a store edition's, would be that app's, and an upload of it
# publishes at once. And the manifest the copy starts from must still carry its own id.
for m in manifest*.xml; do
    id="$(application_id < "$m")"
    test -n "$id" || { echo "No <iq:application id=...> in $m" >&2; exit 1; }
    test "$(normal "$id")" != "$beta" || {
        echo "$m carries the beta id $BETA_ID." >&2
        echo "The beta id must be in no manifest: a bundle with it is the beta's, and a manifest's id" >&2
        echo "must stay that app's own. Put $m's own id back, or give BETA_ID another value." >&2
        exit 1; }
done
own_id="$(application_id < "$MANIFEST")"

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

sed -E "s/(<iq:application[^>]* id=\")$own_id\"/\1$BETA_ID\"/" "$MANIFEST" > "$copy/$MANIFEST"
test "$(application_id < "$copy/$MANIFEST")" = "$BETA_ID" ||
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
bundled="$(application_id < "$work/manifest.xml")"
test -n "$bundled" || { echo "The bundle's manifest.xml names no application id" >&2; exit 1; }
test "$(normal "$bundled")" = "$beta" ||
    { echo "The bundle carries id $bundled, not the beta's $BETA_ID" >&2; exit 1; }

mkdir -p "$(dirname "$output")"
cp "$bundle" "$output"
echo "Beta export complete: $output, application id $BETA_ID"
