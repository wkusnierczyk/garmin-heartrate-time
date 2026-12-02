# Adapted from Climber Time's, with Matrix Time's editions: build, sim, run, test,
# sideload, check, clean and help. CI runs them from .github/workflows/build.yml (#11).
# The fonts, the icons (#20), the store images and the export (#12) come with their own
# issues.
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

# -w: warn, -y: private key, -d: device, -f: jungle files, -o: output.
BUILD_FLAGS := -w -y "$(DEV_KEY)" -d $(DEVICE) -f "$(JUNGLES)"
TEST_FLAGS  := $(BUILD_FLAGS) --unit-test

.PHONY: all build sim run test sideload check check-manifests check-dev-leak check-store clean help check-help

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

# The three manifests duplicate the product list, and everything else but the application
# id and version. Checked rather than generated, as in Matrix Time. Pure Python, no SDK.
## Check that the three manifests agree
check-manifests:
	@echo "Checking the manifests against each other..."
	@python3 tools/check-manifests.py

# Nothing of the development build (#29: the switch, the menu, the collectors, the service,
# the measurements page) may be in a store build. tools/check-dev-leak.py checks the
# jungles, and searches every Lite and Premium .prg it finds here, and the .prg inside each
# export/*.iq, for the development build's strings, which it reads from dev/. Pure Python:
# it checks what is built and says what is not.
## Check that no store build here holds anything of the development build
check-dev-leak:
	@echo "Checking the store builds for the development build..."
	@python3 tools/check-dev-leak.py

# The same check with the three builds made first, so that none is missing or stale.
## Build Lite, Premium and the development build for DEVICE, then check-dev-leak [DEVICE DEV_KEY]
check-store:
	@$(SUBMAKE) --no-print-directory build EDITION=lite
	@$(SUBMAKE) --no-print-directory build EDITION=premium
	@$(SUBMAKE) --no-print-directory build EDITION=dev
	@python3 tools/check-dev-leak.py --require

# Every check that needs no SDK, so it runs on a bare clone. check-dev-leak fails a Lite or
# Premium build that holds anything of the development build; on a tree with no build it
# checks the jungles alone, and check-store is the one that builds first.
## Run the consistency checks: the manifests, the store builds and the help
check: check-manifests check-dev-leak check-help

## Remove build output
clean:
	@rm -Rf HeartrateTime*.prg HeartrateTime*-settings.json test_build* *.debug.xml gen/ internal-mir/ external-mir/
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
