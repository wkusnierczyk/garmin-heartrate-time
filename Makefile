# Adapted from Climber Time's, with Matrix Time's editions: build, sim, run, test,
# sideload, export, check, clean and help. CI runs them from .github/workflows/build.yml
# (#11), and a v* tag exports the release from .github/workflows/release.yml (#12). The
# fonts, the icons (#20) and the store images come with their own issues.
#
# CIQ_HOME and SDK_BIN are macOS defaults read from the SDK manager's own pointer, so they
# follow whichever SDK is selected there and no version is written down here; on another
# platform, or for a pinned SDK, pass SDK_BIN=/path/to/sdk/bin.
## The SDK manager's directory: SDK_BIN's default, and the devices sideload knows
CIQ_HOME ?= $(HOME)/Library/Application Support/Garmin/ConnectIQ
# Trailing slashes are stripped in the shell: the file's format is not guaranteed, and
# make's own text functions split on whitespace, which the macOS path contains.
## The Connect IQ SDK's bin directory, for every target that runs the SDK locally
SDK_BIN  ?= $(shell sed -e 's:/*$$::' "$(CIQ_HOME)/current-sdk.cfg" 2>/dev/null)/bin
# ../garmin-keys/developer_key, beside the main checkout: resolved through git's common
# directory, which is the main checkout's .git from any worktree, where a plain ../ would
# point inside the repository (playbook, reference/build.md). Without git it is ../ from here.
MAIN_CHECKOUT := $(shell d=$$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null) && dirname "$$d")
## The developer key every local build signs with
DEV_KEY  ?= $(if $(MAIN_CHECKOUT),$(MAIN_CHECKOUT),.)/../garmin-keys/developer_key
## The product to build for, one of the manifest's
DEVICE   ?= epix2pro47mm
## The port the simulator listens on
SIM_PORT ?= 1234

# Which build: lite, the free edition; premium, the paid one; or dev, the development
# build, which has a master switch between the two (#29) and never goes to the store. One
# source tree builds all three. The edition picks the jungle list, the manifest -- and so
# the application id -- and the output name, so the builds never overwrite each other.
#
# dev is the default while the face is in development: it is the build the owner
# sideloads. Before the first release the default becomes lite, so that a slip builds the
# free edition and Premium stays opt-in.
#
# The edition jungle comes LAST in the list, always: it appends its exclusions to
# base.excludeAnnotations, and a jungle layered after it that replaced the list would
# silently drop them. See monkey.jungle.
#
# Taken from the command line only: EDITION is a plausible name for an environment
# variable, and one exported in the shell would otherwise silently build another app
# (playbook, reference/build.md). Its origin is "environment", or "environment override"
# under make -e.
## lite, the free edition; premium, the paid one; or dev, the development build
EDITION ?= dev
ifneq ($(findstring environment,$(origin EDITION)),)
  override EDITION := dev
endif
ifeq ($(EDITION),lite)
  MANIFEST := manifest.xml
  APP := HeartrateTime
else ifeq ($(EDITION),premium)
  MANIFEST := manifest-premium.xml
  APP := HeartrateTimePremium
else ifeq ($(EDITION),dev)
  MANIFEST := manifest-dev.xml
  APP := HeartrateTimeDev
else
  $(error EDITION must be lite, premium or dev, not "$(EDITION)")
endif
JUNGLES := monkey.jungle;$(EDITION).jungle
OUTPUT  := $(APP).prg
# Held in a variable so that make -n does not run the sub-make (playbook, testing.md).
SUBMAKE := $(MAKE)

# The store bundle export writes, named by the edition's version, read from its manifest
# (wkusnierczyk/garmin-matrix-time#216): export/HeartrateTime-0.1.0.iq for Lite,
# export/HeartrateTimePremium-0.1.0.iq for Premium. No "v": that is the tag's spelling,
# and an export reads the manifest, often on a commit no tag names. release.yml attaches
# this file under this name, after checking it against the version tools/release-notes.py
# read from the same manifest.
#
# Only MAJOR.MINOR.PATCH from exactly one <iq:application> start tag is taken, the format
# tools/release-notes.py requires, so the name never splits in the shell; anything else
# reads as no version, which export refuses. override, so the manifest stays the one
# record of it. Recursive, so the manifest is read only when export asks for the name.
override APP_VERSION = $(shell tr '\n\r\t' '   ' < "$(MANIFEST)" \
  | grep -oE '<iq:application[[:space:]][^>]*>' \
  | awk '{ tag = $$0 } END { if (NR == 1) print tag }' \
  | sed -nE 's/.*[[:space:]]version="((0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*))".*/\1/p')
# A branch build lands on the released bundle's path, the one a store upload is taken
# from, since the name carries only the manifest's version: test an export elsewhere,
# EXPORT_DIR=.dev/scratchpad/<x> (wkusnierczyk/garmin-matrix-time#181).
## The directory export writes the bundle to
EXPORT_DIR ?= export
# From the command line only, like EDITION: VERSION is a likely name for an environment
# variable, and a stale one would be checked in place of the release meant.
## The release check-release checks: x.y.z, without the tag's v
VERSION ?=
ifneq ($(findstring environment,$(origin VERSION)),)
  override VERSION :=
endif
EXPORT = $(EXPORT_DIR)/$(APP)-$(APP_VERSION).iq

# The store beta of the development build (#39): a separate Connect IQ app with an id of its own,
# so that the development build, with its Lite/Premium switch and its settings, can be installed
# from the store and its settings seen in the phone app. A bundle uploaded under another app's id
# publishes to that app at once (playbook, reference/store.md), so the beta id is in no manifest:
# it is kept here, as Matrix Time keeps its Premium beta's (wkusnierczyk/garmin-matrix-time#201),
# the same for every upload, so that each updates the one beta app. tools/export-beta.sh puts it
# into a copy of the tree's manifest-dev.xml. export refuses a store edition whose manifests carry
# it, check-manifests fails a manifest that does, and check-dev-leak takes a bundle under it for
# the development build it is. := rather than ?=: an exported BETA_ID in the shell does not reach
# it (make -e aside); the command line does, which is how its refusals are tried.
BETA_ID := c709ba42-8701-49db-8aa5-390e10c9a39d
# Named after the development build and its manifest's version, with -beta, so it cannot be taken
# for a store edition's bundle: export/HeartrateTimeDev-0.1.0-beta.iq.
BETA_EXPORT = $(EXPORT_DIR)/$(APP)-$(APP_VERSION)-beta.iq
# monkeyc names the .prg files inside a bundle after the bundle, so it is built as
# <app>.iq here and renamed after, keeping the inner names <app>.prg
# (wkusnierczyk/garmin-matrix-time#221).
EXPORT_STAGE = $(EXPORT_DIR)/.stage/$(APP)

# make sideload does not give up on a watch that is slow to show up. A watch just
# plugged in or restarted can take tens of seconds to offer MTP: it may be absent from
# the bus, or present as Garmin 091e:0003 rather than its MTP id, and the first MTP
# access right after it appears can fail ("Could not read GarminDevice.xml").
#   WAIT, EVERY     wait up to WAIT seconds for a watch to appear, looking every EVERY
#                   seconds (tools/sideload.sh wait; WAIT=0 does not wait)
#   TRIES, BACKOFF  attempts at each of detect and install, BACKOFF seconds before the
#                   second, doubling after each failure (5+10+20+40+80 s by default)
## Seconds sideload waits for a watch to appear
WAIT    ?= 300
## Seconds between sideload's looks for a watch
EVERY   ?= 5
## Attempts at detecting the watch, and at installing
TRIES   ?= 6
## Seconds before the second attempt, doubled each time
BACKOFF ?= 5

MONKEYC   = "$(SDK_BIN)/monkeyc"
MONKEYDO  = "$(SDK_BIN)/monkeydo"
CONNECTIQ = "$(SDK_BIN)/connectiq"

# Fail with a readable message rather than "No such file or directory". Checked in the
# recipes, so clean, check and help work on a machine without an SDK.
define require_sdk
@test -x "$(SDK_BIN)/monkeyc" || { \
  echo "Connect IQ SDK not found at \"$(SDK_BIN)\"."; \
  echo "Open the SDK manager and select an SDK, or override:"; \
  echo "  make $@ SDK_BIN=/path/to/sdk/bin"; \
  exit 1; }
endef

# Stops before monkeyc does, which answers a missing key with "Unable to load private
# key" and its whole usage text.
define require_key
@test -f "$(DEV_KEY)" || { \
  echo "No developer key at \"$(DEV_KEY)\"."; \
  echo "Pass its path:  make $@ DEV_KEY=/path/to/developer_key"; \
  exit 1; }
endef

# -w: warn, -y: private key, -d: device, -f: jungle files, -o: output. export packages
# every product in the manifest (-e, no -d) and strips debug information (-r).
BUILD_FLAGS  := -w -y "$(DEV_KEY)" -d $(DEVICE) -f "$(JUNGLES)"
TEST_FLAGS   := $(BUILD_FLAGS) --unit-test
# EXPORT_OPTS is shared with tools/export-beta.sh, which runs monkeyc for make beta.
EXPORT_OPTS  := -e -r -w
EXPORT_FLAGS := $(EXPORT_OPTS) -y "$(DEV_KEY)" -f "$(JUNGLES)"

.PHONY: all build sim run test sideload export beta check check-manifests check-dev-leak check-store \
        check-release test-release test-checks clean help check-help

## The default: build [DEVICE EDITION DEV_KEY]
all: build

## Build the .prg for DEVICE and EDITION [DEVICE EDITION DEV_KEY]
build:
	$(require_sdk)
	$(require_key)
	@echo "Building $(EDITION) for $(DEVICE)..."
	@$(MONKEYC) $(BUILD_FLAGS) -o $(OUTPUT)
	@echo "Build complete: $(OUTPUT)"

## Start the simulator unless it is running [SIM_PORT]
sim:
	$(require_sdk)
	@if nc -z 127.0.0.1 $(SIM_PORT) 2>/dev/null; then echo "Simulator already running."; else \
	  test -x $(CONNECTIQ) || { echo "Simulator launcher not found at $(CONNECTIQ)."; exit 1; }; \
	  $(CONNECTIQ) & n=0; until nc -z 127.0.0.1 $(SIM_PORT) 2>/dev/null; do \
	    n=$$((n+1)); test $$n -lt 60 || { echo "Simulator did not start."; exit 1; }; sleep 1; done; \
	  echo "Simulator ready."; fi

## Build and load into the simulator (stays attached; Ctrl-C to stop) [DEVICE EDITION DEV_KEY SIM_PORT]
run: build sim
	@$(MONKEYDO) $(OUTPUT) $(DEVICE)

# monkeydo exits 1 whether the suite passes or fails (SDK 9.2.0), so its status carries
# nothing: the summary line in the first column, "PASSED (passed=N, ...)", is the signal
# (wkusnierczyk/garmin-matrix-time#23). The output is printed rather than piped into grep,
# which would hide a real failure behind grep's bare "Error 1". With no (:test) functions
# monkeydo prints nothing at all (SDK 9.3.0), which fails too: an empty run is not a
# passing one. The simulator is started after the test build, through SUBMAKE, so that a
# build that fails does not open it, and make -n stays dry. printf, since sh's echo reads
# backslashes. Each edition has its own suite: run it once per EDITION, one at a time.
## Run the (:test) functions in the simulator [DEVICE EDITION DEV_KEY SIM_PORT]
test:
	$(require_sdk)
	$(require_key)
	@echo "Running the $(EDITION) unit tests on $(DEVICE)..."
	@$(MONKEYC) $(TEST_FLAGS) -o test_build.prg
	@$(SUBMAKE) --no-print-directory sim
	@output=$$($(MONKEYDO) test_build.prg $(DEVICE) -t 2>&1); \
	  test -n "$$output" || { \
	    echo "No tests ran: the build has no (:test) functions, or the simulator did not answer."; exit 1; }; \
	  printf '%s\n' "$$output"; \
	  printf '%s\n' "$$output" | grep -qE '^PASSED \(' || { echo "Unit tests did not report PASSED."; exit 1; }

# The device is read off the watch rather than assumed, because a .prg built for another
# product installs without complaint and only fails once the watch runs it. An explicit
# DEVICE -- on the command line or in the environment, which "origin" separates from this
# file's default -- is honoured, as in Matrix Time:
#   - the watch is identified: DEVICE must be that product, or the run is refused;
#   - the watch answers but cannot be identified (tools/sideload.sh detect exits 1: no
#     GarminDevice.xml, no device definition for its part number): the build is for
#     DEVICE, at once and unconfirmed, which is the way out those errors advertise;
#   - no watch answers (exit 2): retried, then fatal whatever DEVICE says.
# Without DEVICE both failures are retried with the backoff.
## Build for the connected watch, or for DEVICE if it cannot be identified, and copy it over USB, retrying with backoff (MTP; brew install libmtp) [DEVICE EDITION DEV_KEY WAIT EVERY TRIES BACKOFF CIQ_HOME]
sideload:
	$(require_sdk)
	$(require_key)
	@tools/sideload.sh wait "$(WAIT)" "$(EVERY)" || exit 1
	@n=1; gap=$(BACKOFF); asked=; test "$(origin DEVICE)" = file || asked="$(DEVICE)"; \
	while :; do \
	  watch=$$(CIQ_HOME="$(CIQ_HOME)" tools/sideload.sh detect) && rc=0 || rc=$$?; \
	  test $$rc -ne 0 || break; \
	  if [ $$rc -ne 2 ] && [ -n "$$asked" ]; then watch=; break; fi; \
	  test $$n -lt $(TRIES) || { echo "The watch did not answer after $(TRIES) attempts."; exit 1; }; \
	  echo "Detect attempt $$n of $(TRIES) failed; trying again in $${gap}s."; \
	  sleep $$gap; n=$$((n+1)); gap=$$((gap*2)); \
	done; \
	if [ -z "$$watch" ]; then \
	  watch=$$asked; \
	  echo "Building for DEVICE=$$watch as asked; the watch could not confirm it."; \
	elif [ -n "$$asked" ] && [ "$$watch" != "$$asked" ]; then \
	  echo "DEVICE=$$asked was asked for, but the watch is a $$watch."; \
	  echo "A .prg built for another product fails on the watch, not at install time,"; \
	  echo "so this is refused. Drop DEVICE to build for the watch."; \
	  exit 1; \
	else \
	  echo "Watch detected: $$watch"; \
	fi; \
	grep -q '<iq:product id="'"$$watch"'"/>' $(MANIFEST) || { echo "$(MANIFEST) does not list $$watch."; exit 1; }; \
	$(SUBMAKE) --no-print-directory build DEVICE=$$watch || exit 1; \
	n=1; gap=$(BACKOFF); \
	until tools/sideload.sh install $(OUTPUT); do \
	  test $$n -lt $(TRIES) || { echo "Install failed after $(TRIES) attempts."; exit 1; }; \
	  echo "Install attempt $$n of $(TRIES) failed; trying again in $${gap}s."; \
	  sleep $$gap; n=$$((n+1)); gap=$$((gap*2)); \
	done

# The store bundle: one signed .iq with a .prg for every product the edition's manifest
# names, which is what the store takes. Only Lite and Premium are exported: the
# development build goes to no store listing, so EDITION=dev, the default while the face
# is in development, is refused before anything is deleted or built. Its one way to the
# store is make beta, under the beta's id. A manifest that carries the beta id is refused
# too, before the old bundle is deleted: a bundle under it would be the beta's.
#
# "export" with a colon is an ordinary rule, not GNU make's directive, since 3.81. The
# old bundle is deleted before the build, so a failed one cannot leave it at the path an
# upload is taken from (wkusnierczyk/garmin-matrix-time#216), but after the SDK and the
# key are found: a run that cannot build at all deletes nothing. monkeyc's progress lines, "<n> OUT OF
# <total> DEVICES BUILT", are padded so the column stands still. Its exit status crosses
# the pipe as a sentinel awk exits with (pipefail is not portable), matched anywhere in a
# line, since monkeyc's last line may lack a newline; stderr stays out of the pipe; awk
# flushes per line.
EXPORT_STATUS := __monkeyc_status__:

## Build the signed .iq store bundle for EDITION, lite or premium [EDITION DEV_KEY EXPORT_DIR]
export:
ifeq ($(EDITION),dev)
	@echo "The development build is not exported as a store edition: it has no store listing."
	@echo "Name a store edition:  make export EDITION=lite  or  make export EDITION=premium"
	@echo "For the development build's store beta, under its own id:  make beta"
	@exit 1
else
	@test -n "$(APP_VERSION)" || { echo "No MAJOR.MINOR.PATCH application version found in $(MANIFEST)."; exit 1; }
	$(require_sdk)
	$(require_key)
	@beta=$$(printf '%s' "$(BETA_ID)" | tr -d '-' | tr '[:upper:]' '[:lower:]'); \
	  for m in manifest*.xml; do \
	    id=$$(python3 tools/manifest_id.py --normal "$$m") || exit 1; \
	    test -z "$$beta" -o "$$id" != "$$beta" || { \
	      echo "$$m carries the beta id $(BETA_ID): a bundle with it would be the beta's, not $(APP)."; \
	      echo "Put $$m's own id back; the beta id belongs in the Makefile alone (make beta)."; exit 1; }; \
	  done
	@rm -f "$(EXPORT)"
	@echo "Exporting $(EXPORT) for every product in $(MANIFEST)..."
	@rm -rf "$(EXPORT_STAGE)" && mkdir -p "$(EXPORT_STAGE)"
	@{ $(MONKEYC) $(EXPORT_FLAGS) -o "$(EXPORT_STAGE)/$(APP).iq"; echo "$(EXPORT_STATUS)$$?"; } | awk -v s='$(EXPORT_STATUS)' '\
	  (i = index($$0, s)) > 0 { if (i > 1) print substr($$0, 1, i - 1); \
	    status = substr($$0, i + length(s)); fflush(); next } \
	  $$0 ~ /^[0-9]+ OUT OF [0-9]+ DEVICES BUILT$$/ { \
	    printf "%*d OUT OF %s DEVICES BUILT\n", length($$4), $$1, $$4; fflush(); next } \
	  { print; fflush() } \
	  END { exit status + 0 }'
	@mv "$(EXPORT_STAGE)/$(APP).iq" "$(EXPORT)"
	@echo "Export complete: $(EXPORT)"
endif

# The development build's store bundle under BETA_ID, for its store beta (#39). The one way the
# development build reaches the store, and only under the beta's id: export still refuses it.
# tools/export-beta.sh copies the tree, puts the beta id into the copy's manifest-dev.xml,
# exports there with export's flags and checks the id inside the bundle; it refuses a BETA_ID
# that any manifest here carries. The bundle is then searched as check-dev-leak searches: under
# the beta id it must hold every string of the development build, since it is that build, and its
# name must match its id. Only then is it moved to BETA_EXPORT, with the commit it was built from
# (-dirty, and a warning, for uncommitted changes) in a .txt beside it. Needs the developer key,
# so CI does not run it: upload only a bundle built here.
## Build the development build's store bundle under the beta id, for the store beta [DEV_KEY EXPORT_DIR]
beta:
ifneq ($(EDITION),dev)
	@echo "make beta exports the development build, whose switch shows both editions: drop EDITION=$(EDITION)."
	@exit 1
else
	@test -n "$(APP_VERSION)" || { echo "No MAJOR.MINOR.PATCH application version found in $(MANIFEST)."; exit 1; }
	$(require_sdk)
	$(require_key)
	@SDK_BIN="$(SDK_BIN)" DEV_KEY="$(DEV_KEY)" MANIFEST="$(MANIFEST)" APP="$(APP)" BETA_ID="$(BETA_ID)" \
	  APP_VERSION="$(APP_VERSION)" JUNGLES="$(JUNGLES)" EXPORT_OPTS="$(EXPORT_OPTS)" \
	  tools/export-beta.sh "$(BETA_EXPORT)"
endif

# The three manifests duplicate the product list, and everything else but the application
# id and version. Checked rather than generated, as in Matrix Time. Pure Python, no SDK.
## Check that the three manifests agree
check-manifests:
	@echo "Checking the manifests against each other..."
	@python3 tools/check-manifests.py --beta-id "$(BETA_ID)"

# Nothing of the development build (#29: the switch, the menu, the collectors, the service,
# the measurements page) may be in a store build. tools/check-dev-leak.py checks the
# jungles, and searches every Lite and Premium .prg it finds here, and the .prg inside each
# export/*.iq, for the development build's strings, which it reads from dev/. A bundle under
# BETA_ID is the development build's store beta (make beta), and must hold them all instead.
# Pure Python: it checks what is built and says what is not.
## Check that no store build here holds anything of the development build
check-dev-leak:
	@echo "Checking the store builds for the development build..."
	@python3 tools/check-dev-leak.py --beta-id "$(BETA_ID)"

# The same check with the three builds made first, so that none is missing or stale.
## Build Lite, Premium and the development build for DEVICE, then check-dev-leak [DEVICE DEV_KEY]
check-store:
	@$(SUBMAKE) --no-print-directory build EDITION=lite
	@$(SUBMAKE) --no-print-directory build EDITION=premium
	@$(SUBMAKE) --no-print-directory build EDITION=dev
	@python3 tools/check-dev-leak.py --require --beta-id "$(BETA_ID)"

# What release.yml checks before it builds anything, run here before the tag exists: the
# released editions' manifests are not ahead of VERSION, CHANGELOG.md has a dated,
# non-empty section "## VERSION -- YYYY-MM-DD", and store/<edition>/ has the description
# and, for an edition whose manifest is at VERSION, its What's New. On success it prints
# the notes the draft release would get. Pure Python, no SDK. It does not check that the
# tag would be on main: the workflow does, when there is a tag.
## Check that VERSION (x.y.z, no v) can be tagged: the manifests, CHANGELOG.md and the store texts [VERSION]
check-release:
	@test -n "$(VERSION)" || { echo "Name the release:  make check-release VERSION=x.y.z"; exit 1; }
	@python3 tools/release-notes.py "v$(VERSION)"

# tools/release-notes.py is the gate in front of the signed release, and release.yml runs
# on tags alone, so no pull request exercises it. Its refusals are tested here instead, on
# made-up trees. Pure Python, no SDK.
## Test the refusals of the release check, tools/release-notes.py
test-release:
	@echo "Testing the release check..."
	@python3 tools/test-release-notes.py

# Every check that needs no SDK, so it runs on a bare clone. check-dev-leak fails a Lite or
# Premium build that holds anything of the development build; on a tree with no build it
# checks the jungles alone, and check-store is the one that builds first.
# tools/manifest_id.py, the one parser of a manifest's id, and check-dev-leak's bundle names
# against their ids (#39): an upload publishes to whichever app the id names, so a misnamed
# bundle must fail. Writes made-up 7-zip bundles, so it needs libarchive's tar: macOS's tar, or
# bsdtar on Linux (libarchive-tools). No SDK.
## Test the id checks: the manifest id parser, and bundle names against their ids
test-checks:
	@echo "Testing the id checks..."
	@python3 tools/test-checks.py

## Run the consistency checks: the manifests, the store builds, the tests of the release and id checks, and the help
check: check-manifests check-dev-leak test-release test-checks check-help

## Remove build output
clean:
	@rm -Rf HeartrateTime*.prg HeartrateTime*-settings.json test_build* *.debug.xml gen/ internal-mir/ external-mir/ export/
	@echo "Clean complete."

# The help is the "## " line above each target and ?= variable; tools/make-help.py
# (as in Matrix Time) reads them out, with the values make passes in.
## List the targets and the variables
help:
	@python3 tools/make-help.py Makefile \
	  $(foreach v,$(shell python3 tools/make-help.py Makefile --variables),'$(v)=$(subst ','\'',$($(v)))')
	@test -x "$(SDK_BIN)/monkeyc" || echo "No Connect IQ SDK at SDK_BIN: the targets that run the SDK locally need one."

# Fails on a target in .PHONY, or a ?= variable, with no "## " line above it.
## Check that every target and variable has help
check-help:
	@echo "Checking the help..."
	@python3 tools/make-help.py Makefile --check
