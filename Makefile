# Adapted from Climber Time's, with Matrix Time's editions: build, sim, run, test,
# sideload, fonts, export, beta, check, clean and help. CI runs them from .github/workflows/build.yml
# (#11), and a v* tag exports the release from .github/workflows/release.yml (#12). The
# launcher icons and the store covers are drawn by icons and checked by check-icons (#20);
# the store gallery, the README's screenshots and the hero draft are captured by graphics
# and preview (#21).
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

# Which build: lite, the free edition; premium, the paid one; or dev, the development
# build, which has a master switch between the two (#29) and never goes to the store. One
# source tree builds all three. The edition picks the jungle list, the manifest -- and so
# the application id -- and the output name, so the builds never overwrite each other.
#
# dev is the default: it is the build the owner sideloads and wears (owner, 2026-12-06,
# #22, which kept it past the first release). A slip cannot reach the store with it: a
# bare make export is refused while dev is the default, and the release workflow names
# each edition.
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
# Set here alone, below for the development build: override, so that a DEVICE_LOG in the
# environment or on the command line cannot give a store edition a log (#68).
override DEVICE_LOG :=
ifeq ($(EDITION),lite)
  MANIFEST := manifest.xml
  APP := HeartrateTime
else ifeq ($(EDITION),premium)
  MANIFEST := manifest-premium.xml
  APP := HeartrateTimePremium
else ifeq ($(EDITION),dev)
  MANIFEST := manifest-dev.xml
  APP := HeartrateTimeDev
  # The development build's device log, GARMIN/Apps/LOGS/<prg name>.TXT, which make
  # sideload creates on the watch if it is not there (#68); the store editions keep none.
  override DEVICE_LOG := $(APP).TXT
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

# The About page (DESIGN.md §15.4, #66) shows the version installed on the watch and the commit it
# was built from, and an app cannot read either for itself: the SDK has no call that returns an
# app's own version, and the manifest's version attribute never reaches the .prg. So every build
# of every edition first writes both into a string resource, STAMP, which the edition's jungle
# puts after its resources-base, so that its AppVersion and AppCommit replace the Unknown
# fallbacks committed in resources/strings. The version is APP_VERSION, the edition's manifest's,
# read as export reads it, so the manifest stays the one record of it; a manifest with none fails
# the build. Each edition has its own directory, <edition>/resources-stamp, which no other
# edition's jungle names; all three are gitignored, and make clean removes them. As Matrix Time
# Premium's (wkusnierczyk/garmin-matrix-time#181; playbook, reference/settings.md).
#
# The commit rather than the day of the build, so that a build is a function of its commit: the
# first seven hex digits of HEAD, cut rather than taken from git's --short, whose length grows
# with the repository; with -dirty after it when the tree differs from that commit -- a tracked
# file changed, or a new one git does not ignore -- so that a build of uncommitted work cannot pass
# for the commit. safe.directory because CI's container jobs run as another user than the one
# owning the checkout. Without git, or outside a repository, it is empty, and the build fails.
#
# APP_COMMIT can be given on the command line. So recipes read it from their environment, as
# "$$APP_COMMIT", rather than spliced into the shell source, and check its shape with case, which
# matches the whole value, so a quote or a second line is refused rather than run. make beta
# passes it to tools/export-beta.sh, which builds in a copy of the tree with no stamp directory
# (it is ignored) and checks that the stamp it copies there carries it. APP_VERSION can be spliced
# in: it is override, and only ever digits and dots, or empty.
#
# The stamp is written to a temporary file and renamed into place, so that two recipes run in
# parallel, make -j build export say, never let monkeyc read a half-written one; monkeyc ignores a
# file that does not end in .xml in a resource directory.
STAMP_DIR := $(EDITION)/resources-stamp
STAMP := $(STAMP_DIR)/strings/stamp.xml
STAMP_DIRS := lite/resources-stamp premium/resources-stamp dev/resources-stamp
GIT := git -c safe.directory="$(CURDIR)"
APP_COMMIT := $(shell commit=$$($(GIT) rev-parse HEAD 2>/dev/null | cut -c1-7); \
  test -z "$$commit" || { test -z "$$($(GIT) status --porcelain 2>/dev/null)" && echo "$$commit" || \
  echo "$$commit-dirty"; })
export APP_COMMIT
# Seven lower-case hex digits, spelt out: a range such as [a-f] matches capitals too in some
# locales, macOS's among them.
HEXDIGIT := [0123456789abcdef]
HEX := $(HEXDIGIT)$(HEXDIGIT)$(HEXDIGIT)$(HEXDIGIT)$(HEXDIGIT)$(HEXDIGIT)$(HEXDIGIT)
define stamp
@test -n "$(APP_VERSION)" || { echo "No MAJOR.MINOR.PATCH application version found in $(MANIFEST)."; exit 1; }
@test -n "$$APP_COMMIT" || { echo "No git commit to stamp into the About page: build from a git checkout."; exit 1; }
@case "$$APP_COMMIT" in $(HEX) | $(HEX)-dirty) ;; *) \
  echo "APP_COMMIT must be seven hex digits, with -dirty or not, not \"$$APP_COMMIT\"."; exit 1 ;; esac
@mkdir -p $(dir $(STAMP)) && printf '%s\n' \
  '<!-- Written by make before every build (#66); see STAMP in the Makefile. -->' \
  '<resources>' \
  '    <string id="AppVersion">$(APP_VERSION)</string>' \
  "    <string id=\"AppCommit\">$$APP_COMMIT</string>" \
  '</resources>' > $(STAMP).$$$$ && mv -f $(STAMP).$$$$ $(STAMP)
endef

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

.PHONY: all build sim run test sideload export beta fonts check-fonts check-ttf2bmp install-ttf2bmp \
        check-garmin-font-scaler install-garmin-font-scaler check check-manifests check-dev-leak \
        check-store check-capture check-capture-day check-dev-screens check-release test-release test-checks test-sideload check-settings check-garmin-graphics-generator \
        install-garmin-graphics-generator graphics preview icons check-icons clean help check-help

## The default: build [DEVICE EDITION DEV_KEY]
all: build

## Build the .prg for DEVICE and EDITION [DEVICE EDITION DEV_KEY]
build:
	$(require_sdk)
	$(require_key)
	$(stamp)
	@echo "Building $(EDITION) for $(DEVICE)..."
	@$(MONKEYC) $(BUILD_FLAGS) -o $(OUTPUT)
	@echo "Build complete: $(OUTPUT)"

# The simulator listens on the first free port from 1234 up, so tools/sim.sh looks on 1234 to
# 1238 (#64), and monkeydo looks there by itself. The simulator is shared with other sessions:
# one that answers is used, whoever started it; one is started only when none answers; none is
# ever stopped here.
## Start the simulator unless one answers on ports 1234 to 1238
sim:
	$(require_sdk)
	@tools/sim.sh start $(CONNECTIQ)

## Build and load into the simulator (stays attached; Ctrl-C to stop) [DEVICE EDITION DEV_KEY]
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
## Run the (:test) functions in the simulator [DEVICE EDITION DEV_KEY]
test:
	$(require_sdk)
	$(require_key)
	$(stamp)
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
#
# The development build then gets its device log (#68): a sideloaded app's System.println
# lines reach GARMIN/Apps/LOGS/HeartrateTimeDev.TXT only if that file exists, so an empty
# one is created when it is not there; one that is there is left as it is. Retried only
# when no watch answered (exit 2), as detect is: any other failure, and every failure
# after the file was sent, is final, since a retry would find the file it had just sent
# and pass without the check. The face is installed by then, so a failure says so.
## Build for the connected watch, or for DEVICE if it cannot be identified, and copy it over USB, retrying with backoff; for the development build, also create its device log if absent (MTP; brew install libmtp) [DEVICE EDITION DEV_KEY WAIT EVERY TRIES BACKOFF CIQ_HOME]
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
	done; \
	test -n "$(DEVICE_LOG)" || exit 0; \
	n=1; gap=$(BACKOFF); \
	while :; do \
	  tools/sideload.sh log "$(DEVICE_LOG)" && rc=0 || rc=$$?; \
	  test $$rc -ne 0 || break; \
	  test $$rc -eq 2 || { echo "$(OUTPUT) is installed, but its device log was not created (above)."; exit 1; }; \
	  test $$n -lt $(TRIES) || { \
	    echo "$(OUTPUT) is installed, but the watch did not answer the device log step after $(TRIES) attempts."; exit 1; }; \
	  echo "Device log attempt $$n of $(TRIES) found no watch; trying again in $${gap}s."; \
	  sleep $$gap; n=$$((n+1)); gap=$$((gap*2)); \
	done

# The font tools, as in Climber Time: ttf2bmp turns a TTF into bitmap fonts, garmin-font-scaler drives
# it once per resolution. Neither comes with the SDK. The check looks on PATH, where
# garmin-font-scaler looks too; the install puts each in BIN_DIR, which must be on PATH.
## Where the install targets put the font tools; must be on PATH
BIN_DIR ?= $(HOME)/.local/bin
# The lowest ttf2bmp the fonts were built with, and the release install-ttf2bmp fetches. Each release carries a .tar.gz of one binary for
# darwin-arm64, darwin-amd64 and linux-amd64; the binary's name inside varies (linux-amd64
# holds ttf2bmp-linux), so the install takes the one file the archive holds.
TTF2BMP_VERSION := 0.3.0
TTF2BMP_RELEASES := https://github.com/wkusnierczyk/ttf2bmp/releases/download

# Exits 1 when $(1)'s version, MAJOR.MINOR.PATCH, is below $(2)'s, or is not one.
version_at_least = awk -v have="$(1)" -v need="$(2)" 'BEGIN { \
  if (have !~ /^[0-9]+\.[0-9]+\.[0-9]+$$/) exit 1; split(have, h, "."); split(need, n, "."); \
  for (i = 1; i <= 3; i++) { if (h[i] + 0 != n[i] + 0) exit (h[i] + 0 < n[i] + 0) } }'

# "ttf2bmp --version" prints "ttf2bmp version v0.3.0".
define require_ttf2bmp
@have=$$(ttf2bmp --version 2>/dev/null | head -n 1 | sed -nE 's/.*version v?([0-9]+\.[0-9]+\.[0-9]+).*/\1/p'); \
  $(call version_at_least,$$have,$(TTF2BMP_VERSION)) || { \
  if command -v ttf2bmp >/dev/null; then \
    echo "make $@ needs ttf2bmp $(TTF2BMP_VERSION) or newer; $$(command -v ttf2bmp) is $${have:-of no known version}."; \
  else echo "make $@ needs ttf2bmp $(TTF2BMP_VERSION) or newer, and there is none on PATH."; fi; \
  echo "Install it into $(BIN_DIR) with: make install-ttf2bmp"; exit 1; }
endef

## Check that PATH has ttf2bmp, new enough for the fonts
check-ttf2bmp:
	$(require_ttf2bmp)
	@echo "ttf2bmp $$(ttf2bmp --version | sed -nE 's/.*version v?//p') at $$(command -v ttf2bmp)."

# Replaces a ttf2bmp already in BIN_DIR, even a newer one, but only with a binary that runs and
# reports TTF2BMP_VERSION or newer. curl and tar are on macOS and on the CI image.
## Install ttf2bmp's release binary into BIN_DIR [BIN_DIR]
install-ttf2bmp:
	@os=$$(uname -s | tr '[:upper:]' '[:lower:]'); arch=$$(uname -m); \
	case $$arch in x86_64|amd64) arch=amd64 ;; arm64|aarch64) arch=arm64 ;; esac; \
	case $$os-$$arch in darwin-arm64|darwin-amd64|linux-amd64) ;; \
	  *) echo "ttf2bmp $(TTF2BMP_VERSION) has no release binary for $$os-$$arch."; exit 1 ;; esac; \
	url="$(TTF2BMP_RELEASES)/v$(TTF2BMP_VERSION)/ttf2bmp-$$os-$$arch.tar.gz"; \
	tmp=$$(mktemp -d) || exit 1; trap 'rm -rf "$$tmp"' EXIT; \
	echo "Downloading $$url..."; \
	curl -fsSL -o "$$tmp/ttf2bmp.tar.gz" "$$url" || { echo "Download failed."; exit 1; }; \
	mkdir "$$tmp/x" && tar -xzf "$$tmp/ttf2bmp.tar.gz" -C "$$tmp/x" || exit 1; \
	set -- "$$tmp"/x/*; test $$# -eq 1 && test -f "$$1" || { \
	  echo "The archive does not hold one file: $$(ls "$$tmp/x" | tr '\n' ' ')"; exit 1; }; \
	chmod 755 "$$1"; got=$$("$$1" --version 2>/dev/null | head -n 1 | sed -nE 's/.*version v?([0-9]+\.[0-9]+\.[0-9]+).*/\1/p'); \
	$(call version_at_least,$$got,$(TTF2BMP_VERSION)) || { \
	  echo "The downloaded file does not run as ttf2bmp $(TTF2BMP_VERSION); nothing installed."; exit 1; }; \
	mkdir -p "$(BIN_DIR)" && install -m 755 "$$1" "$(BIN_DIR)/ttf2bmp" || exit 1; \
	echo "Installed $$("$(BIN_DIR)/ttf2bmp" --version) at $(BIN_DIR)/ttf2bmp."; \
	case ":$$PATH:" in *":$(BIN_DIR):"*) ;; \
	  *) echo "$(BIN_DIR) is not on PATH: add it, or make check-ttf2bmp will not find ttf2bmp." ;; esac

# The lowest garmin-font-scaler the fonts were built with, and the tag
# install-garmin-font-scaler installs. It is not on PyPI, so pip takes it from
# the tag, into a virtual environment of its own, linked into BIN_DIR.
FONT_SCALER_VERSION := 0.3.0
FONT_SCALER_REPO := https://github.com/wkusnierczyk/garmin-font-scaler.git
## The scaler's virtual environment, which install-garmin-font-scaler replaces
FONT_SCALER_VENV ?= $(HOME)/.local/share/venvs/garmin-font-scaler
# Not whichever python3 is first on PATH: on the owner's Mac, Homebrew's (3.13, 3.15)
# cannot bootstrap pip in a new environment, as platform.mac_ver() returns empty strings
# there and pip's vendored truststore fails parsing them
# (wkusnierczyk/garmin-climber-time#32). Apple's /usr/bin/python3
# (3.9, older pip) works, so it is tried first, then python3 on PATH (Linux, where
# /usr/bin/python3 may lack venv); the first that makes an environment with pip is kept.
# pip is not upgraded in the environment, which would bring truststore back. On macOS
# /usr/bin/python3 is tried only with the developer tools installed, or it opens a dialog.
## The Python to build the scaler's environment on; empty tries /usr/bin/python3, then python3
FONT_SCALER_PYTHON ?=

# "garmin-font-scaler --version" prints "garmin-font-scaler 0.3.0".
define require_font_scaler
@have=$$(garmin-font-scaler --version 2>/dev/null | head -n 1 | sed -nE 's/^garmin-font-scaler v?([0-9]+\.[0-9]+\.[0-9]+).*/\1/p'); \
  $(call version_at_least,$$have,$(FONT_SCALER_VERSION)) || { \
  if command -v garmin-font-scaler >/dev/null; then \
    echo "make $@ needs garmin-font-scaler $(FONT_SCALER_VERSION) or newer; $$(command -v garmin-font-scaler) is $${have:-of no known version}."; \
  else echo "make $@ needs garmin-font-scaler $(FONT_SCALER_VERSION) or newer, and there is none on PATH."; fi; \
  echo "Install it into $(BIN_DIR) with: make install-garmin-font-scaler"; exit 1; }
endef

## Check that PATH has garmin-font-scaler, new enough for the fonts
check-garmin-font-scaler:
	$(require_font_scaler)
	@echo "$$(garmin-font-scaler --version) at $$(command -v garmin-font-scaler)."

# A working environment is moved aside, not deleted, and put back if the new one fails or the
# run is interrupted; an environment left aside by an interrupted run stays the backup. The
# environment's path is made absolute, so the link into BIN_DIR resolves from anywhere.
# make_venv is that shell: $(1) the
# environment, $(2) the Python to build it on (empty tries /usr/bin/python3, then python3),
# $(3) that Python's variable. It leaves $$venv made, with pip, and the traps set; restore
# puts the previous one back. After the install is checked: trap - INT TERM; rm -rf "$$old".
make_venv = venv="$(1)"; case $$venv in /*) ;; *) venv="$$PWD/$$venv" ;; esac; old="$$venv.old"; \
  nodev=; if test "$$(uname -s)" = Darwin && ! xcode-select -p >/dev/null 2>&1; then nodev=1; fi; \
  if test -e "$$venv"; then rm -rf "$$old" && mv "$$venv" "$$old" || exit 1; fi; \
  restore() { rm -rf "$$venv"; if test -e "$$old"; then mv "$$old" "$$venv"; echo "Kept the previous $$venv."; fi; }; \
  trap 'restore; exit 1' INT TERM; \
  try() { p=$$(command -v "$$1") || { echo "No $$1."; return 1; }; \
    if test -n "$$nodev" && test "$$p" = /usr/bin/python3; then \
      echo "Skipping $$p: without the developer tools it opens their install dialog."; return 1; fi; \
    echo "Making $$venv with $$p ($$("$$p" --version 2>&1))..."; \
    if "$$p" -m venv "$$venv" && "$$venv/bin/python" -m pip --version >/dev/null; then return 0; fi; \
    echo "$$p cannot make a virtual environment with pip."; rm -rf "$$venv"; return 1; }; \
  if test -n "$(2)"; then try "$(2)"; \
  else try /usr/bin/python3 || try python3; fi || { \
    echo "No Python made one; pick one with $(3)=/path/to/python3."; restore; exit 1; }

## Install garmin-font-scaler in its own environment, linked into BIN_DIR [BIN_DIR FONT_SCALER_VENV FONT_SCALER_PYTHON]
install-garmin-font-scaler:
	@$(call make_venv,$(FONT_SCALER_VENV),$(FONT_SCALER_PYTHON),FONT_SCALER_PYTHON); \
	echo "Installing garmin-font-scaler $(FONT_SCALER_VERSION) from $(FONT_SCALER_REPO)..."; \
	"$$venv/bin/python" -m pip install --quiet --disable-pip-version-check \
	  "git+$(FONT_SCALER_REPO)@v$(FONT_SCALER_VERSION)" || { echo "pip install failed."; restore; exit 1; }; \
	got=$$("$$venv/bin/garmin-font-scaler" --version 2>/dev/null | head -n 1 | sed -nE 's/^garmin-font-scaler v?([0-9]+\.[0-9]+\.[0-9]+).*/\1/p'); \
	$(call version_at_least,$$got,$(FONT_SCALER_VERSION)) || { \
	  echo "The installed garmin-font-scaler does not run as $(FONT_SCALER_VERSION) or newer."; restore; exit 1; }; \
	trap - INT TERM; rm -rf "$$old"; \
	mkdir -p "$(BIN_DIR)" && ln -sf "$$venv/bin/garmin-font-scaler" "$(BIN_DIR)/garmin-font-scaler" || exit 1; \
	"$(BIN_DIR)/garmin-font-scaler" --version >/dev/null 2>&1 || { \
	  echo "$(BIN_DIR)/garmin-font-scaler does not run."; exit 1; }; \
	echo "Installed garmin-font-scaler $$got at $(BIN_DIR)/garmin-font-scaler."; \
	case ":$$PATH:" in *":$(BIN_DIR):"*) ;; \
	  *) echo "$(BIN_DIR) is not on PATH: add it, or make check-garmin-font-scaler will not find the scaler." ;; esac

# The bitmap fonts: garmin-font-scaler writes every resources-<family>/fonts/ from
# resources/fonts/ (fonts.xml, charsets.json, resolutions.json), and fonts.md: Saira Semi
# Condensed, every text's (owner, 2026-12-03, #43, #52). It does not
# refresh resources/fonts/'s own bitmaps, which the compiler reads for a product with no
# directory of its own, so they are copied from the reference resolution's; the reference is
# read from resolutions.json. docs/fonts.md's size table is copied from fonts.md (#58: the
# README names the typeface and links that page, with no table), and the typefaces' and the
# bitmaps' SHA-256 recorded in fonts.sha256; then all of it is checked.
#
# The bitmaps' name (owner, 2026-12-03, #50). Saira's licence, the SIL OFL, reserves the name
# "Saira", and a conversion to another format is a Modified Version (OFL FAQ 2.2), which may not
# carry it: so the bitmaps, and the face= line inside each .fnt, are named FONT_NAME, not
# TYPEFACE. The scaler finds a bitmap's TTF by the bitmap's name (<name>-<size>.fnt reads
# <name>.ttf), and ttf2bmp names its files and the face= line after the TTF it reads; so the run
# reads the TTFs, unchanged, through links named FONT_NAME-<weight>.ttf in FONT_STAGE/fonts/,
# beside links to fonts.xml and its two JSON files (the scaler writes each target's fonts to the
# same subdirectory name as it reads them from, so it stays fonts/), and nothing is renamed or
# rewritten afterwards.
# FONT_STAGE is removed after the run, however it ends. tools/check-font-config.py holds the
# same two names.
FONT_NAME := HeartrateSemiCondensed
TYPEFACE := SairaSemiCondensed
FONT_STAGE := .fonts-stage
## Regenerate the bitmap fonts, fonts.md, fonts.sha256 and docs/fonts.md's size table (needs ttf2bmp and garmin-font-scaler)
fonts:
	$(require_ttf2bmp)
	$(require_font_scaler)
	@rm -rf "$(FONT_STAGE)" && mkdir -p "$(FONT_STAGE)/fonts" && trap 'rm -rf "$(FONT_STAGE)"' EXIT && \
	  for f in fonts.xml charsets.json resolutions.json; do ln -s "../../resources/fonts/$$f" "$(FONT_STAGE)/fonts/$$f" || exit 1; done && \
	  for t in resources/fonts/$(TYPEFACE)-*.ttf; do \
	    w=$${t##*/$(TYPEFACE)-}; ln -s "../../$$t" "$(FONT_STAGE)/fonts/$(FONT_NAME)-$$w" || exit 1; done && \
	  garmin-font-scaler --resources-dir "$(FONT_STAGE)" --table fonts.md
	@ref=$$(python3 -c 'import json; r = json.load(open("resources/fonts/resolutions.json"))["reference"]; print("resources-%s-%dx%d" % (r["shape"], *r["resolution"]))') && \
	  for f in $$(sed -nE 's/.*filename="([^"]+)\.fnt".*/\1/p' resources/fonts/fonts.xml); do \
	    cp "$$ref/fonts/$$f.fnt" "$$ref/fonts/$$f.png" resources/fonts/ || exit 1; done
	@python3 tools/check-font-config.py --write

# Pure Python, no SDK and no font tools, so it runs on a bare clone (with Git LFS: the
# bitmaps and the typefaces it hashes are LFS objects).
## Check that the fonts agree with their configuration, the design's sizes and docs/fonts.md
check-fonts:
	@echo "Checking the fonts..."
	@python3 tools/check-font-config.py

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
	@python3 tools/check-manifests.py --beta-id "$(BETA_ID)" >/dev/null || { \
	  echo "The manifests fail make check-manifests (a permission, an id): run it for the details."; exit 1; }
	$(require_sdk)
	$(require_key)
	$(stamp)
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
	@python3 tools/check-manifests.py --beta-id "$(BETA_ID)" >/dev/null || { \
	  echo "The manifests fail make check-manifests (a permission, an id): run it for the details."; exit 1; }
	$(require_sdk)
	$(require_key)
	$(stamp)
	@SDK_BIN="$(SDK_BIN)" DEV_KEY="$(DEV_KEY)" MANIFEST="$(MANIFEST)" APP="$(APP)" BETA_ID="$(BETA_ID)" \
	  APP_VERSION="$(APP_VERSION)" JUNGLES="$(JUNGLES)" EXPORT_OPTS="$(EXPORT_OPTS)" STAMP="$(STAMP)" \
	  tools/export-beta.sh "$(BETA_EXPORT)"
endif

# The three manifests duplicate the product list, and everything else but the application
# id and version. Checked rather than generated, as in Matrix Time. Each may declare only the
# three permissions of DESIGN.md §18, which docs/privacy.md promises (#86); export and beta
# run it first, so no bundle is signed with another. Pure Python, no SDK.
## Check that the three manifests agree, with only the face's three permissions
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
## Build Lite, Premium and the development build for DEVICE, then check-dev-leak and check-capture [DEVICE DEV_KEY]
check-store:
	@$(SUBMAKE) --no-print-directory build EDITION=lite
	@$(SUBMAKE) --no-print-directory build EDITION=premium
	@$(SUBMAKE) --no-print-directory build EDITION=dev
	@python3 tools/check-dev-leak.py --require --beta-id "$(BETA_ID)"
	@$(SUBMAKE) --no-print-directory check-capture

# The capture builds of make graphics (graphics.jungle before the edition's jungle) are
# compiled by nothing else, so a change to the face that breaks capture/ would show only at
# the next make graphics. They go to gen/, under names check-dev-leak does not search, and
# never over a store build.
## Compile make graphics' capture builds of Lite and Premium for DEVICE, into gen/ [DEVICE DEV_KEY]
check-capture:
	@mkdir -p gen
	@for edition in lite premium; do \
	  $(SUBMAKE) --no-print-directory build EDITION=$$edition \
	    JUNGLES="monkey.jungle;graphics.jungle;$$edition.jungle" OUTPUT=gen/capture-$$edition.prg \
	    || exit 1; \
	done

# What release.yml checks before it builds anything, run here before the tag exists: the
# released editions' manifests (manifest.xml for Lite, manifest-premium.xml for Premium,
# #99) are not ahead of VERSION, CHANGELOG.md has a dated, non-empty section
# "## VERSION -- YYYY-MM-DD", and store/lite/ and store/premium/ each have the description
# and, for an edition whose manifest is at VERSION, its What's New; an edition whose
# manifest stays behind needs none, so one edition may move alone. On success it prints
# the notes the draft release would get, naming both bundles. Pure Python, no SDK. It does
# not check that the tag would be on main: the workflow does, when there is a tag.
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

# tools/sideload.sh log, which make sideload runs on the watch and nothing else exercises:
# the development build's device log is created empty when absent, and one that is there,
# in any case, is never sent again nor touched (#68). Played against stubs of the libmtp
# tools on a made-up listing, so no watch is reached. Needs sh, awk and perl; no SDK.
## Test the device log step of sideload against a made-up watch
test-sideload:
	@echo "Testing the device log step of sideload..."
	@python3 tools/test-sideload.py

# DESIGN.md §15.1's table against the three builds' properties and phone settings, and the
# watch's menu rows (#18). Pure Python, no SDK.
## Check the settings' properties, phone screens and menu rows against the design's table
check-settings:
	@echo "Checking the settings against the design..."
	@python3 tools/check-settings.py

# capture/Day.mc is written by tools/make-graphics.py --write-day from the day it describes;
# this checks the two still agree. Pure Python: neither the generator nor Docker.
## Check that capture/Day.mc is the day tools/make-graphics.py describes
check-capture-day:
	@echo "Checking the capture build's day..."
	@python3 tools/make-graphics.py --check-day

# The measurements page's screens are data (#78): tools/dev-screens.py writes them, from the
# collectors' enums, into dev/resources-base/jsonData/screens.xml; this checks the file is what it
# writes. Pure Python, no SDK.
## Check that the measurements page's screens are what tools/dev-screens.py writes
check-dev-screens:
	@echo "Checking the measurements page's screens..."
	@python3 tools/dev-screens.py --check

## Run the consistency checks: the manifests, the fonts, the settings, the store builds, the capture day, the measurements page's screens, the tests of the release and id checks and of sideload's device log, and the help
check: check-manifests check-fonts check-settings check-dev-leak check-capture-day check-dev-screens test-release test-checks test-sideload check-help

# The store and README images (#21), captured by garmin-graphics-generator: the Connect IQ
# simulator in a container under Xvfb, so Docker and nothing else -- no desktop simulator,
# no GUI, no macOS screen-recording permission. The container is CI's tester image, a
# private package: docker login ghcr.io first. tools/make-graphics.py holds the inventory,
# the screens each image shows; each is a build of its own through graphics.jungle, layered
# before the edition's jungle, with the clock fixed at 10:08 and a fixed day of heart rate
# for the plot (source/Now.mc, capture/). On an arm64 Mac the image runs emulated, a minute
# or so a build.
#
# Run make graphics again whenever what the face draws changes: nothing reports the images
# stale. They are deterministic, the same face drawing the same images, but for the hero's
# placement, which is random: look at the draft and run again if it is poor.
#
# The tool runs in GRAPHICS_PYTHON, which must have it installed. It is not on PyPI, so
# install-garmin-graphics-generator installs it from its tag, in a virtual environment of
# its own, GRAPHICS_VENV, and GRAPHICS_PYTHON is that environment's Python once it exists,
# as in Climber Time. 0.8.1 is the release the targets were written and run against
# (tools/make-graphics.py), and the first that records the renderer in the jungle's
# "Regenerate with:" line, so every machine writes that line the same way. Pillow is pinned
# to GRAPHICS_PILLOW_VERSION, Climber Time's and the family's pin and CI's
# (.github/workflows/build.yml): check-icons (#20) compares pixels, which only one Pillow
# reproduces.
## The generator's virtual environment, which install-garmin-graphics-generator replaces
GRAPHICS_VENV ?= $(HOME)/.local/share/venvs/garmin-graphics-generator
# test -x, not $(wildcard): wildcard splits a path with spaces, and reads [ and * as patterns.
## The Python icons, check-icons, graphics and preview run in: GRAPHICS_VENV's, else python3
GRAPHICS_PYTHON ?= $(shell test -x "$(GRAPHICS_VENV)/bin/python" && printf '%s' "$(GRAPHICS_VENV)/bin/python" || echo python3)
# The same choice as the scaler's environment (FONT_SCALER_PYTHON, above), for the same reason.
## The Python to build the generator's environment on; empty tries /usr/bin/python3, then python3
GRAPHICS_VENV_PYTHON ?=
## The container platform for graphics and preview; the tester image is amd64 only
PLATFORM ?= linux/amd64
GRAPHICS_TOOL_VERSION := 0.8.1
GRAPHICS_TOOL_REPO := https://github.com/wkusnierczyk/garmin-graphics-generator
GRAPHICS_PILLOW_VERSION := 11.3.0
# Prints the generator's version in $(1), a Python, or nothing.
graphics_tool_version = "$(1)" -c 'from importlib.metadata import version; print(version("garmin_graphics_generator"))' 2>/dev/null

define require_graphics_tool
@"$(GRAPHICS_PYTHON)" -c 'import sys; from importlib.metadata import version; \
  number = lambda v: tuple(int(part) for part in v.split(".")[:3]); \
  raise SystemExit(number(version("garmin_graphics_generator")) < number(sys.argv[1]))' \
  '$(GRAPHICS_TOOL_VERSION)' 2>/dev/null || { \
  echo "make $@ needs garmin-graphics-generator $(GRAPHICS_TOOL_VERSION) or newer, installed for"; \
  echo "GRAPHICS_PYTHON ($(GRAPHICS_PYTHON)). Install it into GRAPHICS_VENV with:"; \
  echo "  make install-garmin-graphics-generator"; exit 1; }
endef

## Check that GRAPHICS_PYTHON has garmin-graphics-generator, new enough for the icons and the images [GRAPHICS_PYTHON]
check-garmin-graphics-generator:
	$(require_graphics_tool)
	@echo "garmin-graphics-generator $$($(call graphics_tool_version,$(GRAPHICS_PYTHON))) for $(GRAPHICS_PYTHON)."

# The package with its dependencies (rembg, for the hero, among them) and Pillow at
# GRAPHICS_PILLOW_VERSION, in one resolve; then checked for the version, and for that Pillow.
## Install garmin-graphics-generator in its own environment, GRAPHICS_VENV [GRAPHICS_VENV GRAPHICS_VENV_PYTHON]
install-garmin-graphics-generator:
	@$(call make_venv,$(GRAPHICS_VENV),$(GRAPHICS_VENV_PYTHON),GRAPHICS_VENV_PYTHON); \
	echo "Installing garmin-graphics-generator $(GRAPHICS_TOOL_VERSION) and Pillow $(GRAPHICS_PILLOW_VERSION)..."; \
	"$$venv/bin/python" -m pip install --quiet --disable-pip-version-check \
	  "garmin-graphics-generator @ git+$(GRAPHICS_TOOL_REPO)@v$(GRAPHICS_TOOL_VERSION)" \
	  "Pillow==$(GRAPHICS_PILLOW_VERSION)" || { echo "pip install failed."; restore; exit 1; }; \
	got=$$($(call graphics_tool_version,$$venv/bin/python)); \
	$(call version_at_least,$$got,$(GRAPHICS_TOOL_VERSION)) || { \
	  echo "The installed garmin-graphics-generator is not $(GRAPHICS_TOOL_VERSION) or newer."; restore; exit 1; }; \
	"$$venv/bin/python" -c 'import garmin_graphics_generator.cli' || { \
	  echo "The installed garmin-graphics-generator does not import."; restore; exit 1; }; \
	pil=$$("$$venv/bin/python" -c 'import PIL; print(PIL.__version__)' 2>/dev/null); \
	test "$$pil" = "$(GRAPHICS_PILLOW_VERSION)" || { \
	  echo "The environment has Pillow $${pil:-none}, not $(GRAPHICS_PILLOW_VERSION)."; restore; exit 1; }; \
	trap - INT TERM; rm -rf "$$old"; \
	echo "Installed garmin-graphics-generator $$got, with Pillow $$pil, in $$venv."

# On the reference product, epix2pro47mm, whatever DEVICE says: the images show what CI
# builds and tests. Writes store/lite/graphics/ and store/premium/graphics/: <App>Capture.png,
# the first frame's raw screen; <App>1.png and on, the gallery at 200 px, which the README
# uses too; and <App>Hero-draft.png with its 900 x 450 banner. Never <App>Hero.png, the name a
# published hero takes (tools/hero-prompt.txt), nor <App>Cover.png, which make icons draws.
## Capture the store gallery and a draft hero into store/<edition>/graphics [PLATFORM GRAPHICS_PYTHON]
graphics:
	$(require_graphics_tool)
	@"$(GRAPHICS_PYTHON)" tools/make-graphics.py $(if $(PLATFORM),--platform $(PLATFORM),)

# The same frames as make graphics, at full size and on a labelled contact sheet, for
# review, and as the inputs of tools/hero-prompt.txt (the first five) and tools/hero-prompt-lite.txt
# (the first four). Writes nothing outside PREVIEW_DIR,
# which is gitignored.
PREVIEW_DIR := .dev/scratchpad/preview
## Capture the gallery's frames at full size, on a contact sheet in .dev/scratchpad/preview [DEVICE PLATFORM GRAPHICS_PYTHON]
preview:
	$(require_graphics_tool)
	@"$(GRAPHICS_PYTHON)" tools/make-graphics.py --preview $(PREVIEW_DIR) -d $(DEVICE) \
	  $(if $(PLATFORM),--platform $(PLATFORM),)
	@echo "Contact sheet: $(PREVIEW_DIR)/contact-sheet.png"

# The launcher icons (#20). Their size is a per-device property, not a per-family one, so
# the icons and the per-product jungle mapping that serves them are generated from the
# products manifest.xml names and the SDK's device definitions rather than kept by hand, by
# garmin-graphics-generator's icons command with the renderer tools/launcher_icon.py: the
# owner's pick, a heart of Ember bars, drawn at each size. The command writes
# resources-icon-<size>/, the fallback resources/drawables/launcher_icon.png (the largest
# size), the block between the markers in monkey.jungle, and the size table in
# docs/graphics.md that follows the sentence in ICONS_README. The store covers,
# store/lite/graphics/HeartrateTimeCover.png and store/premium/graphics/HeartrateTimePremiumCover.png,
# are the same drawing at 500 x 500, Premium's with a gold star (owner, 2026-12-04); the
# command knows nothing about them, so the renderer, run as a script, writes and checks them.
# The three manifests name the
# same products (check-manifests) and monkey.jungle serves all three builds, so Lite's
# manifest, the default, maps them all: after a change to the products, make icons is all
# it takes. --check needs no SDK: it cross-checks the mapping with the device definitions
# when they are there, and skips that when not (CI).
#
# Both go through GRAPHICS_PYTHON, not through the tool's own garmin-graphics-generator
# script, which may belong to another interpreter: so one Pillow draws the icons and the
# covers, and checks them.
ICONS_TOOL = "$(GRAPHICS_PYTHON)" -c 'import sys; from garmin_graphics_generator.cli import main; \
  sys.argv[0] = "garmin-graphics-generator"; sys.exit(main())'
ICONS_README := --readme docs/graphics.md --readme-anchor 'Each supported product is mapped to the icon its device asks for'

## Regenerate the launcher icons, their mapping in monkey.jungle, docs/graphics.md's table and the store covers [GRAPHICS_PYTHON]
icons:
	$(require_graphics_tool)
	@echo "Generating the launcher icons..."
	@$(ICONS_TOOL) icons -R tools/launcher_icon.py $(ICONS_README)
	@echo "Generating the store covers..."
	@"$(GRAPHICS_PYTHON)" tools/launcher_icon.py cover

# Not in make check, which needs Python alone: this needs the generator and its Pillow. CI
# runs it in the checks job, with both installed.
## Check the launcher icons, their mapping, docs/graphics.md's table and the store covers, and their pixels against the renderer [GRAPHICS_PYTHON]
check-icons:
	$(require_graphics_tool)
	@echo "Checking the launcher icons..."
	@$(ICONS_TOOL) icons $(ICONS_README) --check
	@echo "Checking the icons' and the store covers' pixels against the renderer..."
	@"$(GRAPHICS_PYTHON)" tools/launcher_icon.py check

## Remove build output, and the About page's build stamps
clean:
	@rm -Rf HeartrateTime*.prg HeartrateTime*-settings.json test_build* *.debug.xml gen/ internal-mir/ external-mir/ export/ $(FONT_STAGE)/ \
	  bin/ $(STAMP_DIRS)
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
