# Heartrate Time

[![build](https://github.com/wkusnierczyk/garmin-heartrate-time/actions/workflows/build.yml/badge.svg)](https://github.com/wkusnierczyk/garmin-heartrate-time/actions/workflows/build.yml)

A Garmin Connect IQ watch face that shows your heart rate over time, not only its current value: the
time and date, the current heart rate, and a plot of the heart rate the face has recorded over the
last hour, the day, the last 24 hours or the week.

Status: in development, not released. The project builds and shows the time; the face itself follows.
The design record is [`design/DESIGN.md`](design/DESIGN.md).

The interactive browser mock is [`design/heartrate-time-simulator.html`](design/heartrate-time-simulator.html):
one file with no build step, opened from disk in a browser, that draws the face from synthetic heart-rate
data with a switch for every setting. Its fonts come from Google Fonts, with a system fallback offline.

What was considered, what is decided and what is still open: [`docs/considerations.md`](docs/considerations.md).

Images and fonts are stored with [Git LFS](https://git-lfs.com): install it (`brew install git-lfs`,
then `git lfs install`) before cloning.

## Building

Requirements: macOS or Linux, the [Connect IQ SDK](https://developer.garmin.com/connect-iq/sdk/) with
the device definitions of the products in `manifest.xml`, a developer key, `make` and Python 3; for
`make sideload`, `libmtp` (`brew install libmtp`). The SDK is the one selected in the SDK manager: its
path is read from the manager's `current-sdk.cfg`, and no version is written down in this repository.
That default is the macOS one. On Linux, pass `CIQ_HOME=/path/to/ConnectIQ`, the SDK manager's
directory there (the one holding `current-sdk.cfg` and `Devices/`): the SDK follows from it, and
`make sideload` looks the watch up in its `Devices/`. `SDK_BIN=/path/to/sdk/bin` alone picks another
SDK, and is enough for everything but `make sideload`. The key is expected at
`../garmin-keys/developer_key`, beside the checkout; pass `DEV_KEY=/path/to/developer_key` otherwise.

```sh
make build      # the .prg for the epix Pro (Gen 2) 47 mm, or DEVICE=<product>
make run        # build, start the simulator and load the face into it
make test       # the unit tests, in the simulator
make sideload   # build for the watch connected by USB and copy it over
make check      # the consistency checks, which need no SDK
make check-store  # build the three editions and check that the store ones hold nothing of the development build
make export EDITION=lite  # the store bundle of an edition, lite or premium
make beta       # the development build's bundle for its store beta, under the beta's own id
make help       # every target and variable
```

### Editions

One source tree builds three apps, each with its own manifest, application id and name. `EDITION`
picks one:

| `EDITION` | App | Output | What it is |
|:--|:--|:--|:--|
| `lite` | Heartrate Time | `HeartrateTime.prg` | the free edition |
| `premium` | Heartrate Time Premium | `HeartrateTimePremium.prg` | the paid edition |
| `dev` | Heartrate Time Dev | `HeartrateTimeDev.prg` | the development build, with a switch between Lite and Premium; no store listing, only a store beta (`make beta`) |

**`dev` is the default while the face is in development**: `make build` and `make sideload` build
the development build, and `make build EDITION=lite` or `EDITION=premium` a store edition. Each
edition has its own unit tests: `make test EDITION=lite`, and so on, one at a time. The default
becomes `lite` before the first release.

### The store bundle

`make export EDITION=lite` (or `EDITION=premium`) builds what the store takes: one signed `.iq` with a
build for every product in the edition's manifest, named by the manifest's version, as
`export/HeartrateTime-<version>.iq` or `export/HeartrateTimePremium-<version>.iq`. The development
build is not exported as an edition: `make export EDITION=dev`, and so a bare `make export` while
`dev` is the default, is refused; its one way to the store is its beta, below. An export of an
edition whose manifest, or any manifest here, carries the beta's id is refused too. An export is also the only build of every product, so it is where a product
without a device definition in the SDK manager shows.

The name carries only the manifest's version, so an export on a branch lands on the path of the
released bundle. To try one, write it elsewhere: `make export EDITION=lite EXPORT_DIR=.dev/scratchpad/export`.
An `.iq` is a 7-zip archive: `tar -xOf <bundle>.iq manifest.xml` on macOS (`bsdtar` on Linux) shows the
id, the version and the builds in it, one for each part number.

### The development build

The development build is the face with three additions, none of which is in a store build
(`make check-store` builds the three editions and fails if a Lite or Premium binary holds any of it):

- an on-watch menu with the **Edition** switch, which makes the build behave as Lite or as Premium;
  the face shows `DEV Lite` or `DEV Premium` under the time;
- collectors that count, while the face is worn, what the design still has to measure on a watch:
  whether the heart-rate calls work in a watch face and in its background service, what the system's
  history holds, how often the face runs with the wrist down, what the storage costs;
- a **measurements page** that shows the figures on the watch.

[`docs/measurements.md`](docs/measurements.md) is the procedure for a day of wear: how to open the
page, what to do, and what to read off after each step.

### The store beta of the development build

A sideloaded face has no settings in the Connect IQ phone app; one installed from the store has. So
the development build also goes to the store as a **beta**, *Heartrate Time Dev (beta)*: one install
whose **Edition** switch shows both editions' settings, in the phone app as on the watch, with the
measurements page. The store editions get betas of their own when their production builds start.

A Connect IQ store beta is a separate app with its own application id, and a bundle uploaded under
another app's id publishes to that app at once. So the beta's id is in no manifest: it is `BETA_ID`
in the `Makefile`, the same for every upload, so that each upload updates the one beta app (as
Matrix Time keeps its Premium beta's). `make beta` builds the bundle:

```sh
make beta       # export/HeartrateTimeDev-<version>-beta.iq
```

[`tools/export-beta.sh`](tools/export-beta.sh) copies the tree (what git would commit), puts the beta
id into the copy's `manifest-dev.xml`, exports the development build there with `make export`'s flags,
for every product in `manifest-dev.xml`, and checks the id inside the finished bundle; the tracked
manifests keep their ids throughout, even if the run is interrupted. A copy rather than a jungle
setting, because `monkeyc` will not let a second jungle set `project.manifest` again, nor take `-m`
together with `-f`. The bundle is then searched as `make check-dev-leak` searches: under the beta id it
must hold every string of the development build, being that build. Refused: a `BETA_ID` that any
manifest carries (ids compared as the bundle writes them, lower case without hyphens), and
`EDITION=lite` or `premium`. `make check-manifests` fails a manifest that carries the beta id, and
`make check-dev-leak` takes a bundle under the beta id for the development build and every other
bundle, whatever its name, for a store edition's. `make beta` needs the developer key, so CI never
builds it: upload only a bundle built locally.

The **version** to type at upload is `manifest-dev.xml`'s `version`, which is also in the bundle's
name and in the last line `make beta` prints. The store's version field is free text, nothing checks
it, and it refuses a version already used: for every later beta upload, raise `manifest-dev.xml`'s
version first (`make check-manifests` lets it differ from the editions').

The owner's steps, once, in the [developer dashboard](https://apps.garmin.com/developer/dashboard):

1. `make beta`, from the branch to try.
2. Upload a new app: the `.iq` from `export/`, ticking it as a **beta app**. Name it *Heartrate Time
   Dev (beta)*, give it a cover and type the version as above. A beta app is listed for the
   developer's own account only.
3. On the phone, in the Connect IQ app signed in with the developer account: find *Heartrate Time
   Dev (beta)* in the store and install it on the epix Pro (Gen 2) 47 mm. Whether the store asks to accept
   the permission prompt at this point is the check of `design/user-data.md`'s procedure 1.
4. On the watch, select *Heartrate Time Dev* as the watch face.
5. Its settings: in the Connect IQ app, the watch, *My Watch Faces* (the menu names vary between
   versions of the app), *Heartrate Time Dev*, *Settings*.

Each later upload is the same app's update: `make beta`, raise the version as above, and upload the
new bundle to the beta app, with its version. **Delete the beta app when it has served**, at the
latest when the store editions get their own betas.

The beta and the sideloaded development build are **two apps on the watch**: the beta has its own id.
Remove the sideloaded one (or leave it unselected), so that the face worn is the one meant. Each
keeps its own measurements: the figures of one are not the other's.

### CI

Every push to `main` or a release branch (`dev-*`) and every pull request runs
[`.github/workflows/build.yml`](.github/workflows/build.yml): `make check` and `make help` on a bare
runner, then, in a container with the SDK and the device definitions, `make build` of the three
editions for one product per screen family (`tools/ci-devices.py`), `make check-store`,
`make export` for Lite and for Premium, which builds every product in their manifests, with the
bundles searched for anything of the development build, and `make test` for each edition. `make beta`
is not in CI: it signs with the developer key, which CI never has. The container image is private, so a pull
request from a fork runs `make check` and `make help` only. CI signs with a throwaway key, never the
developer key.

The supported products (69, in `manifest.xml`) and the permissions the manifests ask for are
provisional until the design settles. The launcher icon is a placeholder.

Tracked in this repository, and in the family's umbrella as
[`wkusnierczyk/garmin-watch-faces#47`](https://github.com/wkusnierczyk/garmin-watch-faces/issues/47).

## Releases

A `v*` tag is a release of the repository: one tag, one draft GitHub release, one `CHANGELOG.md`
section. Each edition's version is the one in its manifest. Lite is the only edition released so far;
Premium joins [`tools/release-notes.py`](tools/release-notes.py) (`MANIFESTS`, `APPS`, `NAMES`) with
its first release, and the development build never does.

Every release goes through a release branch `dev-<version>`. Its last PR, `[DOCS] Release as X.Y.Z`,
sets the manifest's version and adds the `CHANGELOG.md` section, headed `## X.Y.Z -- YYYY-MM-DD` (two
hyphens, and the date the tag is pushed), and the store's *What's New*,
`store/lite/whats-new-<version>.txt`. Before tagging, check that the tag will be accepted:

```sh
make check-release VERSION=X.Y.Z
```

It refuses, naming everything that is missing, unless `manifest.xml` is not ahead of `X.Y.Z`,
`CHANGELOG.md` has a dated, non-empty section for it, and `store/lite/` has a non-empty
`description.txt` and, when `X.Y.Z` is the manifest's version, `whats-new-X.Y.Z.txt`; otherwise it
prints the release's notes. `make check` tests those refusals (`make test-release`). Then, once `main`
has been fast-forwarded to the release branch:

```sh
git switch main && git pull --ff-only
git log -1 --oneline                # the release PR's commit
make check-release VERSION=X.Y.Z    # and the CHANGELOG.md heading's date is today's
git tag -s vX.Y.Z -m X.Y.Z
git rev-parse 'vX.Y.Z^{commit}'     # that same commit
git push origin vX.Y.Z              # only now: the push starts the signed release
```

The checks come before the push, since one made after it prevents nothing.

The push runs [`.github/workflows/release.yml`](.github/workflows/release.yml):

| Job | What it does |
| :-- | :-- |
| `version check` | refuses a tag that is not on `main`, then runs the check above, with no SDK, and writes the notes |
| `signed bundle` | `make export` for each released edition in the CI image, signed with the developer key; the bundle's name is checked against the manifest's version, and the bundle is searched for anything of the development build |
| `draft release` | a **draft** release for the tag, with that `CHANGELOG.md` section as its notes and the bundle attached |

Nothing is uploaded to the store: publishing the draft and uploading the bundle are done by hand. The
store publishes on upload, and its version field is free text, so type the manifest's version exactly
and paste the *What's New*. The store texts in `store/` are plain text, since the store renders no
Markdown.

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
either or both, for the owner to choose, and at the latest before adding a collaborator:

- a **required reviewer** on the `release` environment (*Settings*, *Environments*, `release`): the
  `signed bundle` job then waits for an approval before it gets the key, at every release;
- a **tag ruleset** restricting who may create `v*` tags (*Settings*, *Rules*, *Rulesets*).
