# Development

How to build, test and release Heartrate Time: what the tools need, the three builds one source tree
makes, the store bundle, the development build, CI and the releases. The day of measurements on
the watch is [`measurements.md`](measurements.md).

## Building

Requirements: macOS or Linux, the [Connect IQ SDK](https://developer.garmin.com/connect-iq/sdk/) with
the device definitions of the products in `manifest.xml`, a developer key, `make` and Python 3; for
`make sideload`, `libmtp` (`brew install libmtp`); on Linux, for `make run` and `make test`, `pgrep`
and `nc` (Debian and Ubuntu: `procps`, `netcat-openbsd`), which macOS has. The SDK is the one selected in the SDK manager: its
path is read from the manager's `current-sdk.cfg`, and no version is written down in this repository.
That default is the macOS one. On Linux, pass `CIQ_HOME=/path/to/ConnectIQ`, the SDK manager's
directory there (the one holding `current-sdk.cfg` and `Devices/`): the SDK follows from it, and
`make sideload` looks the watch up in its `Devices/`. `SDK_BIN=/path/to/sdk/bin` alone picks another
SDK, and is enough for everything but `make sideload`. The key is expected at
`../garmin-keys/developer_key`, beside the checkout; pass `DEV_KEY=/path/to/developer_key` otherwise.

Images and fonts are stored with [Git LFS](https://git-lfs.com): install it (`brew install git-lfs`,
then `git lfs install`) before cloning.

```sh
make build      # the .prg for the epix Pro (Gen 2) 47 mm, or DEVICE=<product>
make run        # build, start the simulator and load the face into it
make test       # the unit tests, in the simulator
make sideload   # build for the watch connected by USB, as a release build (-r), and copy it over, with its device log
make check      # the consistency checks, which need no SDK
make fonts      # regenerate the bitmap fonts (needs ttf2bmp and garmin-font-scaler)
make icons      # regenerate the launcher icons, their mapping and the store covers (needs garmin-graphics-generator): docs/graphics.md
make check-icons  # check them, and their pixels against the renderer
make check-store  # build the three editions and check that the store ones hold nothing of the development build;
                  # then compile the capture builds of make graphics (make check-capture)
make export EDITION=lite  # the store bundle of an edition, lite or premium
make graphics   # the store and README images, captured in a container (needs Docker): docs/graphics.md
make preview    # the same frames at full size, on a contact sheet
make help       # every target and variable
make clean      # remove the build output and the build stamps
```

**The build stamp** (#66). Every target that compiles (`build`, `test`, `export`) first writes
the edition's manifest's version and the commit (seven hex digits, `-dirty` after them for a tree with
uncommitted changes) into `<edition>/resources-stamp/strings/stamp.xml`, which the edition's jungle
puts after its own resources, so that the settings menu's *About* page shows what is on the watch
(`design/DESIGN.md` §15.4). The directories are gitignored, and `make clean` removes them. A build
outside a git checkout fails; one that does not go through `make` shows `Unknown`, or the stamp the
last `make` build left. CI's export checks that `make export` wrote a fresh stamp with a clean commit.

`make run` and `make test` use a Connect IQ simulator that is already running, whoever started it,
and start one (`make sim`, `tools/sim.sh`) only when none runs; one that is starting is waited for.
The simulator listens on the first free port from 1234 up, so they look on 1234 to 1238, as
`monkeydo` does; they never stop it. A simulator started this way writes its output to
`$TMPDIR/connectiq-simulator.log` (`/tmp` without `TMPDIR`), not to the terminal.

## Editions in the build

One source tree builds three apps, each with its own manifest, application id and name. `EDITION`
picks one:

| `EDITION` | App | Output | What it is |
|:--|:--|:--|:--|
| `lite` | Heartrate Time | `HeartrateTime.prg` | the free edition |
| `premium` | Heartrate Time Premium | `HeartrateTimePremium.prg` | the paid edition |
| `dev` | Heartrate Time Dev | `HeartrateTimeDev.prg` | the development build, with a switch between Lite and Premium; no store listing |

**`dev` is the default**: `make build` and `make sideload` build the development build, and
`make build EDITION=lite` or `EDITION=premium` a store edition. Each edition has its own unit tests:
`make test EDITION=lite`, and so on, one at a time. The default stayed `dev` past the first release
(#22): it is the build the developer wears, and a slip cannot reach the store with it, since a bare
`make export` is refused and the release workflow names each edition.

The application id is what the store and the watch know an app by, and an upload publishes at once to
the app its bundle's id names. So each manifest's id is pinned, in `PINNED` in
[`tools/check-manifests.py`](../tools/check-manifests.py), and never changes. `make check-manifests`,
which is part of `make check` and which `make export` runs before it deletes or builds anything, fails
when a manifest carries any other id: Lite's and Premium's swapped, one regenerated, or one copied from
another manifest (#127). It fails too when an edition's jungle names another edition's manifest, which
would build the edition under the other's id. These are not the ids in the store listings' links, which the store assigns.

## The store bundle

`make export EDITION=lite` (or `EDITION=premium`) builds what the store takes: one signed `.iq` with a
build for every product in the edition's manifest, named by the manifest's version, as
`export/HeartrateTime-<version>.iq` or `export/HeartrateTimePremium-<version>.iq`. The development
build is not exported as an edition: `make export EDITION=dev`, and so a bare `make export` while `dev`
is the default, is refused. A refused export deletes nothing: the check comes before the previous
bundle is removed, so that bundle stays where it was, as when no SDK or key is found. An export is also
the only build of every product, so it is where a product without a device definition in the SDK
manager shows.

The name carries only the manifest's version, so an export on a branch lands on the path of the
released bundle. To try one, write it elsewhere: `make export EDITION=lite EXPORT_DIR=.dev/scratchpad/export`.
An `.iq` is a 7-zip archive: `tar -xOf <bundle>.iq manifest.xml` on macOS (`bsdtar` on Linux) shows the
id, the version and the builds in it, one for each part number.

## The development build

The development build is the face with three additions, none of which is in a store build
(`make check-store` builds the three editions and fails if a Lite or Premium binary holds any of it):

- the face's settings menu with two rows of its own after its last, *About*: the **Edition** switch
  (*Premium edition* in the simulator's settings),
  which makes the build behave as Lite or as Premium (as Lite, Premium's rows are marked
  `· Premium`, as in Lite itself), and the face shows `DEV Lite` or `DEV Premium` in its lower part, under
  everything else; the *About* page's *Edition* reads `Lite` or `Premium` as the switch selects; and **Measurements**, the page below;
- collectors that count, while the face is worn, what the design still has to measure on a watch:
  whether the heart-rate calls work in a watch face and in its background service, what the system's
  history holds, how often the face runs with the wrist down, what the storage costs, and what the
  recorder (#15) does: its runs, writes and rebuilds in the face and in the service; and what each
  update of the face costs, as a distribution of milliseconds per part (#79);
- a **measurements page** that shows the figures on the watch, one screen at a time. Its screens are
  data, not code (#78: the face's memory): `tools/dev-screens.py` writes them, from the collectors'
  enums, into `dev/resources-base/jsonData/screens.xml`, a resource per screen that the page loads for
  the screen shown. Edit the script and run it, never the file; `make check-dev-screens`, part of
  `make check`, fails when the two differ.

It records as the store builds do, with Premium's week whatever its edition switch says, so that
flipping the switch changes what is drawn, not what is kept; its service runs the recorder and then
measures.

[`measurements.md`](measurements.md) is the procedure for a day of wear: how to open the
page, what to do, and what to read off after each step. Its one-line summaries also go to the device
log, `GARMIN/Apps/LOGS/HeartrateTimeDev.TXT`, which the watch writes only if the file exists: `make
sideload` creates it, empty, after installing the development build when it is not on the watch, and
leaves one that is there as it is (`tools/sideload.sh log`, tested against a made-up watch by `make
test-sideload`, part of `make check`). The store editions keep no log.

## CI

Every push to `main` or a release branch (`dev-*`) and every pull request runs
[`.github/workflows/build.yml`](../.github/workflows/build.yml): `make check` and `make help` on a bare
runner, then, in a container with the SDK and the device definitions, `make build` of the three
editions for one product per screen family (`tools/ci-devices.py`: nine families, so 27 builds),
`make check-store`, `make export` for Lite and for Premium, which builds every product in their manifests, with the
bundles searched for anything of the development build, and `make test` for each edition on four
products: the epix Pro (Gen 2) 47 mm, the fēnix 7 (MIP, 260 px), the fēnix 7X (MIP, 280 px) and the
Venu Sq 2 (320x360). These run as parallel jobs: one per edition for the family builds, one per store
edition for the export, one for `make check-store`, and one per edition and product for the tests. A
run takes as long as its slowest job, the export, about 4 minutes. A pull request whose changes all lie
under `design/` or `docs/`, or are `*.md` files at the top, runs only the bare runner's checks (`make
check`, `make help`, `make check-icons`), which read the files of these that the tools check: its code
is the base's, which the push that moved the base built and tested. The container image is private, so
a pull request from a fork also runs only the bare runner's checks. CI signs with a
throwaway key, never the developer key.

## Devices

The three manifests list the same **69 products** (`make check-manifests`), option B260 of
[`design/devices.md`](../design/devices.md) §5, the owner's choice (#4): nine screen families, round
260, 280, 360, 390, 416, 454 and 466 px and rectangular 320x360 and 448x486. `make build` takes any of
them as `DEVICE`; the default is the epix Pro (Gen 2) 47 mm (`epix2pro47mm`), the reference. CI builds
the three editions for one product per family (`tools/ci-devices.py`), and `make export` builds every
product, 69 per store edition. Adding or removing a product means:

- the three manifests, the same list in each;
- the fonts, if the family is new: its target in `resources/fonts/resolutions.json`, then `make fonts`.
  `make check-fonts` holds the manifest's families to exactly those targets, and its fit checks (the
  line, the always-on block, the gauge's bottom line, low / avg / high, the plots' labels) to every
  family's screen;
- the launcher icons: `make icons`, which draws every size the products ask for (eight for these 69:
  38, 40, 54, 56, 60, 61, 65 and 70 px) and maps each product to its size in `monkey.jungle`
  ([Graphics](graphics.md));
- the CI image, if it lacks the product's device definition (`.github/workflows/build.yml`).

On a 64-colour MIP product (the fēnix 7 and 7X families, the fēnix 8 Solar and 9 Pro Solar, 47 and
51 mm, the Forerunner 255 and 955, the Enduro 3 and 4) the face is told it is MIP by the call it lacks (`System has :getDisplayMode`, `design/DESIGN.md`
§10.3) and asks only for palette colours. The simulator here runs on `epix2pro47mm` alone; MIP and the
other families are built locally and in CI, and the MIP look is checked on a watch.

## Always-on burn-in

[`tools/aod-burnin-sim.py`](../tools/aod-burnin-sim.py) reconstructs the always-on scene of every minute
of a day at 416 px, in 12 and 24 hours, and reports the lit share, the luminance and the longest any
pixel stays lit (`design/DESIGN.md` §14.2). It needs numpy and Pillow. It reads the face's always-on
fonts (by their ids in `fonts.xml`, so a rename of the files needs no change) and its mask bitmap, and
the measures the face takes of those fonts, with a few blocks as the face draws them, from
[`tools/aod-geometry-416.txt`](../tools/aod-geometry-416.txt). It works out every minute's block with a
port of `AlwaysOn.ops`, and stops unless the port gives those blocks exactly. That file is printed by a
one-off unit test, [`tools/aod-geometry-dump.mc`](../tools/aod-geometry-dump.mc), which is not compiled
where it is: its header says how to run it and refresh the file after a change to the block, the
fonts or the always-on drawing. The checks of record stay the Connect IQ simulator's heat
map and the wrist (`design/DESIGN.md` §20, item 16).

## Releases

A `v*` tag is a release of the repository: one tag, one draft GitHub release, one `CHANGELOG.md`
section. Each edition's version is the one in its manifest, `manifest.xml` for Lite and
`manifest-premium.xml` for Premium. Both editions are released (Premium since its first store release,
#99: its entry in [`tools/release-notes.py`](../tools/release-notes.py), `MANIFESTS`, `APPS`, `NAMES`):
every release carries a bundle of each, `HeartrateTime-<version>.iq` and
`HeartrateTimePremium-<version>.iq`, each at its own manifest's version. The owner decides which
editions get a new version, both, one or neither (a release of the tooling alone); one that does not
is carried over at its earlier version. The development build is never released.

Every release goes through a release branch `dev-<version>`. Its last PR, `[DOCS] Release as X.Y.Z`,
sets the version of each edition that gets one and adds the `CHANGELOG.md` section, headed
`## X.Y.Z -- YYYY-MM-DD` (two hyphens, and the date the tag is pushed), and the store's *What's New*
of each of those editions, `store/lite/whats-new-<version>.txt`, `store/premium/whats-new-<version>.txt`.
Before tagging, check that the tag will be accepted:

```sh
make check-release VERSION=X.Y.Z
```

It refuses, naming everything that is missing, unless neither manifest is ahead of `X.Y.Z`,
`CHANGELOG.md` has a dated, non-empty section for it, and each of `store/lite/` and `store/premium/` has
a non-empty `description.txt` and, when `X.Y.Z` is that edition's manifest's version,
`whats-new-X.Y.Z.txt`. A *What's New* for `X.Y.Z` in an edition whose manifest is not at it is refused
too, as a forgotten bump. Otherwise it prints the release's notes, which end with both bundles, each
marked a new version or carried over. `make check` tests those refusals, in made-up trees, for each
edition and for releases where one edition moves alone (`make test-release`); it does not run
`check-release` on the repository itself. Then, once `main` has been fast-forwarded to the release
branch:

```sh
git switch main && git pull --ff-only
git log -1 --oneline                # the release PR's commit
make check-release VERSION=X.Y.Z    # and the CHANGELOG.md heading's date is today's
git tag -s vX.Y.Z -m X.Y.Z
git rev-parse 'vX.Y.Z^{commit}'     # that same commit
git push origin vX.Y.Z              # only now: the push starts the signed release
```

The checks come before the push, since one made after it prevents nothing.

The push runs [`.github/workflows/release.yml`](../.github/workflows/release.yml):

| Job | What it does |
| :-- | :-- |
| `version check` | refuses a tag that is not on `main`, then runs the check above, with no SDK, and writes the notes |
| `signed bundle` | `make export` for each released edition, Lite and Premium, in the CI image, signed with the developer key; each bundle's name is checked against its manifest's version, its build stamp against the version and the tagged commit, and the bundle is searched for anything of the development build |
| `draft release` | checks that the bundles are exactly the released editions', one each at its manifest's version, then a **draft** release for the tag, with that `CHANGELOG.md` section as its notes and both bundles attached |

Nothing is uploaded to the store: publishing the draft and uploading the bundles are done by hand,
each edition's to its own listing, and only an edition with a new version is uploaded. The store
publishes on upload, and its version field is free text, so type that edition's manifest's version
exactly and paste its *What's New*. The store texts in `store/` are plain text, since the store renders no
Markdown. The form's "Does your app collect user data?" is answered yes, with the privacy page on
`main` as the privacy-policy URL,
<https://github.com/wkusnierczyk/garmin-heartrate-time/blob/main/docs/privacy.md> (owner, 2026-12-05,
#21); it is there once `main` has been fast-forwarded to the release.

The developer key is a secret of the `release` environment, `DEVELOPER_KEY`: the DER key
(`developer_key`, not the PEM), base64-encoded. It is never a repository secret. The environment's
only deployment rule admits `v*` tags, with no branch rule beside it, so GitHub refuses the secret to
a job on any other ref, whatever workflow asks. Set up once, before the first tag, from the main
checkout or a worktree (the key is beside the main checkout):

```sh
gh api -X PUT repos/wkusnierczyk/garmin-heartrate-time/environments/release --input - <<'JSON'
{"deployment_branch_policy": {"protected_branches": false, "custom_branch_policies": true}}
JSON
gh api -X POST repos/wkusnierczyk/garmin-heartrate-time/environments/release/deployment-branch-policies --input - <<'JSON'
{"name": "v*", "type": "tag"}
JSON
key="$(dirname "$(git rev-parse --path-format=absolute --git-common-dir)")/../garmin-keys/developer_key"
base64 < "$key" | gh secret set DEVELOPER_KEY --env release
gh api repos/wkusnierczyk/garmin-heartrate-time/environments/release/deployment-branch-policies \
  --jq '.branch_policies[] | .type + " " + .name'   # exactly one line: tag v*
gh secret list --env release   # names DEVELOPER_KEY
gh secret list                 # stays empty
```

Who can push a `v*` tag can sign a release. The workflow's own check that the tag is on `main` guards
against a mistake, not against intent: it lives in the tagged commit's workflow file, which whoever
pushes the tag also writes. With one account able to push, that is enough. Two ways to harden it,
either or both, to be chosen at the latest before adding a collaborator:

- a **required reviewer** on the `release` environment (*Settings*, *Environments*, `release`): the
  `signed bundle` job then waits for an approval before it gets the key, at every release;
- a **tag ruleset** restricting who may create `v*` tags (*Settings*, *Rules*, *Rulesets*).
