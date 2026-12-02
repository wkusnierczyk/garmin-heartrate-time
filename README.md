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
make help       # every target and variable
```

### Editions

One source tree builds three apps, each with its own manifest, application id and name. `EDITION`
picks one:

| `EDITION` | App | Output | What it is |
|:--|:--|:--|:--|
| `lite` | Heartrate Time | `HeartrateTime.prg` | the free edition |
| `premium` | Heartrate Time Premium | `HeartrateTimePremium.prg` | the paid edition |
| `dev` | Heartrate Time Dev | `HeartrateTimeDev.prg` | the development build, with a switch between Lite and Premium; never in the store |

**`dev` is the default while the face is in development**: `make build` and `make sideload` build
the development build, and `make build EDITION=lite` or `EDITION=premium` a store edition. Each
edition has its own unit tests: `make test EDITION=lite`, and so on, one at a time. The default
becomes `lite` before the first release.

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

### CI

Every push to `main` or a release branch (`dev-*`) and every pull request runs
[`.github/workflows/build.yml`](.github/workflows/build.yml): `make check` and `make help` on a bare
runner, then, in a container with the SDK and the device definitions, `make build` of the three
editions for one product per screen family (`tools/ci-devices.py`), `make check-store`, and
`make test` for each edition. The container image is private, so a pull
request from a fork runs `make check` and `make help` only. CI signs with a throwaway key, never the
developer key.

The supported products (69, in `manifest.xml`) and the permissions the manifests ask for are
provisional until the design settles. The launcher icon is a placeholder.

Tracked in this repository, and in the family's umbrella as
[`wkusnierczyk/garmin-watch-faces#47`](https://github.com/wkusnierczyk/garmin-watch-faces/issues/47).
