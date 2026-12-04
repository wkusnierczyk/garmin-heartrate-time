#!/usr/bin/env python3
"""Capture the face's store and README images, or a contact sheet of them for review (#21).

Adapted from Climber Time's tools/make-graphics.py (wkusnierczyk/garmin-climber-time#7), itself
from Matrix Time's (wkusnierczyk/garmin-matrix-time#125). Capturing and composing are not this
project's work: `garmin-graphics-generator` runs the Connect IQ simulator in a container under
Xvfb -- no GUI, no desktop simulator, no macOS permission -- returns each frame as the device's
screen and as the SDK's watch render around it, and composes renders into a hero. What is here
is what is specific to this face: which screens, under which names, at which sizes, on which
product.

A moment and a day of heart rate, not a run of the clock. The simulator has no heart-rate
history, so the plot would be empty, and the time would be whatever the clock says. Each frame
is therefore a build of its own, compiled through graphics.jungle (layered before the edition's
jungle, which stays last), with capture/Frame.mc rewritten to name its moment, its heart rate
and whether it is always-on, and the edition's properties.xml rewritten to its settings' defaults;
all of them in one container, the tree copied and never written to. The face reads the clock,
the plot's input and the current heart rate through source/Now.mc, which the capture build
replaces with capture/Now.mc: a fixed moment, and a fixed, plausible day of heart rate,
capture/Day.mc, fed minute by minute into the face's own PlotBuilder. Everything drawn is the
face's own code in the real simulator, so the captures are deterministic.

  store/lite/graphics/
    HeartrateTimeCapture.png              the first frame's raw screen, nothing composited
    HeartrateTime1.png .. 3.png           watch renders at 200px, for the store gallery and
                                          the README
    HeartrateTimeCover.png                the first frame's screen on a 500x500 black square
    HeartrateTimeHero-draft.png           Lite's frames scattered across 1440x720
    HeartrateTimeHero-draft-small.png     the same composition at 900x450
  store/premium/graphics/
    HeartrateTimePremium...               the same for Premium's frames

The hero is a draft: its placement is random, so look at it and run again if it is poor. No
target writes <App>Hero.png, the name a published hero takes, so an adopted one survives a
capture run (wkusnierczyk/garmin-matrix-time#130). tools/hero-prompt.txt is the prompt for an
image model's hero, with the gallery's first five frames at full size as its inputs, in order
(make preview writes them).

--preview DIR writes no store image. It captures the same frames, keeps each watch render at
full size, and lays them out on DIR/contact-sheet.png for review.

--write-day writes capture/Day.mc from DAY_ANCHORS below, and captures nothing. Every run checks
that the file is what DAY_ANCHORS makes, so the day and its description cannot drift apart;
--check-day does only that (make check, with no generator and no Docker).

Usage:
  tools/make-graphics.py                       regenerate the images in store/<edition>/graphics
  tools/make-graphics.py --preview DIR         the contact sheet instead, into DIR
  tools/make-graphics.py --background none     keep the transparency instead of white
  tools/make-graphics.py --write-day           write capture/Day.mc
  tools/make-graphics.py --check-day           check capture/Day.mc, as make check does

Needs Docker running, the tester image CI uses (private: docker login ghcr.io), and
garmin-graphics-generator GENERATOR_VERSION or newer for the python3 running this.
"""
import argparse
import calendar
import datetime
import os
import random
import re
import shutil
import sys
import tempfile
from importlib.metadata import PackageNotFoundError, version
from itertools import takewhile
from typing import Dict, List, NamedTuple

PROJECT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

# The product every capture is taken on: the Makefile's DEVICE default, and the one CI
# compiles and tests, so the images show what is verified. Its screen is 416x416.
DEFAULT_DEVICE = "epix2pro47mm"

# The image CI builds and tests in (.github/workflows/build.yml): SDK 9.3.0 and the device
# definitions, pinned by digest. Bump the two together. It is built for amd64 only, so an
# arm64 machine runs it emulated (the Makefile's PLATFORM).
DEFAULT_IMAGE = (
    "ghcr.io/wkusnierczyk/connectiq-tester@sha256:"
    "43c0f915cf5dbb721c87dabf36bcb0109ce33d42414e05c9472b53bc0b14914e"
)

# The capture build, before the edition's jungle, which is always last (monkey.jungle), and
# the files each frame rewrites (see the module docstring).
JUNGLE = "monkey.jungle;graphics.jungle;{edition}.jungle"
FRAME_SOURCE = "capture/Frame.mc"
DAY_SOURCE = "capture/Day.mc"
PROPERTIES = {
    "lite": ("resources/properties/properties.xml",),
    "premium": (
        "resources/properties/properties.xml",
        "premium/resources-base/properties/properties.xml",
    ),
}

# The simulator's zone: the moment is a UTC instant, and at UTC its wall-clock time is the
# one the face shows. Asked for explicitly, so that a later tester image with a zone of its
# own changes nothing.
TIMEZONE = "UTC"

# The moment every frame shows: Thursday 3 December 2026, 10:08, on a 12-hour watch (the
# owner's), so the line reads 10:08 with AM under it.
MOMENT = datetime.datetime(2026, 12, 3, 10, 8, 0)
IS_24_HOUR = False

# The plot's data and the face's needs settle within a second; this covers the face's first
# update deferring the plot's redraw by one (Plot.draw, BIG_BUILD) with room to spare.
SETTLE = 4.0

# A plausible day of heart rate, as (time of day, bpm) anchors, joined by straight lines and
# roughened by NOISE: asleep from 23:00 to 06:40 with two REM rises, a 45-minute run with
# intervals from 07:00, a walk to work, a desk day with a lunch walk and an afternoon meeting,
# a ride home at 17:40, and the watch off the wrist to charge from 20:40 to 21:10 (a gap). The
# same day repeats, so the last 24 hours at 10:08 run from yesterday's late morning through the
# night to this morning's run. None means no reading.
DAY_ANCHORS = (
    ("00:00", 57), ("00:40", 54), ("01:30", 51), ("02:30", 49), ("03:10", 52),
    ("03:30", 60), ("03:50", 52), ("04:40", 50), ("05:30", 53), ("05:50", 62),
    ("06:10", 54), ("06:40", 58), ("06:50", 72), ("07:00", 88), ("07:06", 118),
    ("07:12", 138), ("07:20", 146), ("07:28", 150), ("07:32", 163), ("07:36", 150),
    ("07:40", 164), ("07:44", 151), ("07:48", 166), ("07:52", 154), ("07:56", 128),
    ("08:02", 104), ("08:12", 88), ("08:40", 82), ("08:48", 99), ("09:08", 101),
    ("09:15", 82), ("09:40", 72), ("10:30", 74), ("11:30", 77), ("12:10", 80),
    ("12:15", 101), ("12:45", 97), ("12:55", 84), ("13:30", 79), ("14:30", 71),
    ("15:00", 86), ("15:40", 83), ("15:50", 73), ("17:30", 74), ("17:40", 118),
    ("17:50", 131), ("18:15", 128), ("18:25", 96), ("18:40", 86), ("19:30", 80),
    ("20:00", 72), ("20:40", 70), ("20:41", None), ("21:10", None), ("21:11", 68),
    ("22:00", 66), ("22:40", 62), ("23:00", 58), ("24:00", 57),
)
# The roughness: a slow wander and a minute-to-minute jitter, each in bpm, larger with the
# heart rate, from a fixed seed so the day is the same on every machine.
NOISE_SEED = 21
WANDER = 0.035
JITTER = 0.025


class Shot(NamedTuple):
    """One image of the inventory: an edition, its settings, and whether it is always-on."""

    label: str
    edition: str
    settings: Dict[str, str]
    always_on: bool = False


# The gallery of each edition, in the order the files are numbered (#21). Lite: the timeline as
# the gauge, the distribution in the centre (10 bpm bands), always-on. Premium: the timeline in
# the centre with the date and low / avg / high, the distribution by zones, always-on, all in
# Ember, the default colours: in the Zones colours a heart rate under zone 1 (72 is, for the
# simulator's profile) turns the heart grey, which reads as no reading. The first five, in this
# order, are the inputs of tools/hero-prompt.txt.
SHOTS = (
    Shot("Lite, the timeline as the gauge", "lite", {"plot": "0"}),
    Shot("Lite, the distribution, 10 bpm", "lite", {"plot": "1", "bands": "0"}),
    Shot("Lite, always-on", "lite", {"plot": "0"}, always_on=True),
    Shot(
        "Premium, the timeline in the centre, date, low / avg / high",
        "premium",
        {"plot": "0", "layout": "0", "showDate": "true", "showStats": "true"},
    ),
    Shot(
        "Premium, the distribution by zones",
        "premium",
        {"plot": "1", "bands": "1", "showDate": "true", "showStats": "true"},
    ),
    Shot("Premium, always-on", "premium", {"plot": "0", "layout": "0"}, always_on=True),
)

GRAPHICS = {
    "lite": os.path.join(PROJECT, "store", "lite", "graphics"),
    "premium": os.path.join(PROJECT, "store", "premium", "graphics"),
}
APP = {"lite": "HeartrateTime", "premium": "HeartrateTimePremium"}
# Not <App>Hero.png: that is the published hero's name, which this never writes.
CAPTURE_NAME = "{app}Capture.png"
GALLERY_NAME = "{app}{index}.png"
COVER_NAME = "{app}Cover.png"
HERO_NAME = "{app}Hero-draft.png"
HERO_SMALL_NAME = "{app}Hero-draft-small.png"

# The family's sizes. The gallery's 200px is the width of Matrix Time's and Climber Time's
# listings; the hero's 1440x720 is the only size the store takes; the cover is 500x500, at
# most 300 KB (playbook, reference/graphics.md, Store imagery).
GALLERY_WIDTH = 200
COVER_SIZE = 500
COVER_LIMIT = 300 * 1024
HERO_SIZE = (1440, 720)
HERO_SMALL_SIZE = (900, 450)
SIZE_VARIATION = 5
ORIENTATION_VARIATION = 20
MAX_OVERLAP = 20

SHEET_NAME = "contact-sheet.png"
SHEET_COLUMNS = 3

# 0.6.0 brought several builds in one container, each with files laid over a copy of the
# tree, and the contact sheet; 0.8.1 is the release this was written and run against, and
# the minimum, as for the family's other faces. The Makefile checks the same version.
GENERATOR = "garmin_graphics_generator"
GENERATOR_VERSION = "0.8.1"
INSTALL_HINT = """garmin-graphics-generator {version} or newer is needed, and {problem}.

    make install-garmin-graphics-generator

installs it, with the pinned Pillow, in its own environment, which make then runs this in;
this run used {python}. Or pass make GRAPHICS_PYTHON=/path/to/python3."""

FRAME_TEMPLATE = """import Toybox.Lang;

// Written by tools/make-graphics.py for one capture build: {label}.
module Frame {{
    const MOMENT = {epoch};
    const IS_24_HOUR = {is24};
    const ALWAYS_ON = {always_on};
    const HEART_RATE = {heart_rate};
}}
"""

DAY_TEMPLATE = """import Toybox.Lang;

// The capture build's day of heart rate (#21): one value a minute from 00:00 to 23:59, 0 for no
// reading, the same every day, an hour to an array (HOURS[h][m] is h:m). Written by
// tools/make-graphics.py --write-day from its DAY_ANCHORS, which say what the day is; do not edit
// it here. Compiled only through graphics.jungle, and never shipped.
//
// Not one array of 1440: the compiler checks a constant array's type element by element,
// recursively, and the tester image's compiler overflows its stack on one that long.
module Day {{

    const MINUTES = 1440;

{hours}

    const HOURS = [{names}] as Array<ByteArray>;

}}
"""


def as_numbers(text: str):
    """A version as a tuple of integers, for comparing one release with another."""
    numbers = []
    for part in text.split("."):
        digits = "".join(takewhile(str.isdigit, part))
        if not digits:
            break
        numbers.append(int(digits))
    return tuple(numbers)


def load_generator():
    """Checks the shared generator is new enough, and returns what this uses of it."""

    def fail(problem):
        sys.exit(
            INSTALL_HINT.format(
                version=GENERATOR_VERSION, problem=problem, python=sys.executable
            )
        )

    try:
        installed = version(GENERATOR)
    except PackageNotFoundError:
        fail("it is not installed")
    if as_numbers(installed) < as_numbers(GENERATOR_VERSION):
        fail(f"{installed} is installed")
    try:
        from garmin_graphics_generator import sheet, variants
        from garmin_graphics_generator.capture import CaptureError
        from garmin_graphics_generator.core import WatchHeroGenerator
        from garmin_graphics_generator.shots import Build, ShotsError, take_builds
    except ImportError as error:
        fail(f"importing it failed: {error}")
    return {
        "Build": Build,
        "take_builds": take_builds,
        # Both: cutting the frames raises CaptureError, which is no ShotsError.
        "errors": (ShotsError, CaptureError),
        "hero": WatchHeroGenerator,
        "sheet": sheet,
        "variants": variants,
    }


def minute_of(text: str) -> int:
    hours, minutes = text.split(":")
    return int(hours) * 60 + int(minutes)


def day() -> List[int]:
    """The day of heart rate DAY_ANCHORS describes, 1440 values, 0 for no reading."""
    anchors = [(minute_of(t), v) for t, v in DAY_ANCHORS]
    rng = random.Random(NOISE_SEED)
    values = []
    wander = 0.0
    for m in range(1440):
        after = next(i for i, (t, _) in enumerate(anchors) if t > m)
        (t0, v0), (t1, v1) = anchors[after - 1], anchors[after]
        if v0 is None or v1 is None:
            values.append(0)
            continue
        level = v0 + (v1 - v0) * (m - t0) / (t1 - t0)
        wander = 0.9 * wander + rng.gauss(0, 1)
        value = level * (1 + WANDER * wander / 2.3 + JITTER * rng.gauss(0, 1))
        values.append(max(40, min(200, round(value))))
    return values


def day_source() -> str:
    values = day()
    hours = []
    for hour in range(24):
        chunk = values[hour * 60:(hour + 1) * 60]
        halves = [", ".join(str(v) for v in chunk[half:half + 30]) for half in (0, 30)]
        hours.append(
            f"    // {hour:02d}:00 to {hour:02d}:59\n"
            f"    const H{hour:02d} = [\n        {halves[0]},\n        {halves[1]}\n    ]b;"
        )
    names = ", ".join(f"H{hour:02d}" for hour in range(24))
    return DAY_TEMPLATE.format(hours="\n\n".join(hours), names=names)


def check_day() -> None:
    """Stops unless capture/Day.mc is what DAY_ANCHORS makes."""
    path = os.path.join(PROJECT, DAY_SOURCE)
    try:
        with open(path, encoding="utf-8") as handle:
            current = handle.read()
    except OSError:
        current = None
    if current != day_source():
        sys.exit(
            f"{DAY_SOURCE} is not the day DAY_ANCHORS describes: run "
            "tools/make-graphics.py --write-day, and commit it."
        )


def epoch() -> int:
    """The moment, seconds since the epoch, as a UTC instant."""
    return calendar.timegm(MOMENT.timetuple())


def heart_rate() -> int:
    """The line's current heart rate: the day's value at the moment."""
    return day()[MOMENT.hour * 60 + MOMENT.minute]


def frame_source(shot: Shot) -> str:
    """capture/Frame.mc for one shot's build."""
    return FRAME_TEMPLATE.format(
        label=f"{shot.label}, {MOMENT.isoformat(sep=' ', timespec='minutes')}",
        epoch=epoch(),
        is24="true" if IS_24_HOUR else "false",
        always_on="true" if shot.always_on else "false",
        heart_rate=heart_rate(),
    )


def properties(shot: Shot) -> Dict[str, str]:
    """The edition's properties files with the shot's settings as their defaults."""
    files = {}
    left = dict(shot.settings)
    for path in PROPERTIES[shot.edition]:
        with open(os.path.join(PROJECT, path), encoding="utf-8") as handle:
            text = handle.read()
        for key in list(left):
            pattern = re.compile(
                rf'(<property id="{re.escape(key)}" type="[a-z]+">)[^<]*(</property>)'
            )
            text, count = pattern.subn(rf"\g<1>{left[key]}\g<2>", text)
            if count:
                del left[key]
        files[path] = text
    if left:
        sys.exit(f"{shot.label}: no property {', '.join(sorted(left))} in {shot.edition}")
    return files


def capture(tools, shots: List[Shot], arguments, work: str):
    """Every shot a build, in one container; returns each one's frame, in order."""
    builds = []
    for index, shot in enumerate(shots, start=1):
        files = properties(shot)
        files[FRAME_SOURCE] = frame_source(shot)
        builds.append(
            tools["Build"](f"{index:02d}", JUNGLE.format(edition=shot.edition), files)
        )
    if not arguments.silent:
        print(
            f"Capturing {len(builds)} screens of {arguments.device} at "
            f"{MOMENT.strftime('%H:%M')} ({'24' if IS_24_HOUR else '12'}-hour), "
            f"heart rate {heart_rate()}:"
        )
        for shot in shots:
            print(f"  {shot.label}")
    try:
        captured = tools["take_builds"](
            project=PROJECT,
            product=arguments.device,
            output_directory=os.path.join(work, "shots"),
            work_directory=os.path.join(work, "work"),
            builds=builds,
            count=1,
            settle=SETTLE,
            image=arguments.image,
            platform=arguments.platform or None,
            timezone=TIMEZONE,
        )
    except tools["errors"] as error:
        sys.exit(f"capture failed: {error}")
    return [frames[0] for frames in captured]


def flatten(image, background):
    """Puts an image on a solid background, or leaves its transparency alone."""
    if background == "none":
        return image
    from PIL import Image

    flattened = Image.new("RGBA", image.size, background)
    flattened.alpha_composite(image.convert("RGBA"))
    return flattened.convert("RGB")


def report(path: str, quiet: bool) -> None:
    """Says what was written, relative to the project where it is inside it."""
    if not quiet:
        relative = os.path.relpath(path, PROJECT)
        print(f"  {path if relative.startswith(os.pardir) else relative}")


def write_edition(tools, edition, frames, arguments):
    """One edition's raw capture, gallery, cover and draft hero, into its graphics."""
    from PIL import Image

    directory = GRAPHICS[edition]
    app = APP[edition]
    os.makedirs(directory, exist_ok=True)
    quiet = arguments.silent
    # A gallery image left from a longer SHOTS would otherwise survive beside the new ones.
    # Only the numbered ones: a published hero lives here too.
    numbered = re.compile(re.escape(app) + r"[0-9]+\.png$")
    for name in os.listdir(directory):
        if numbered.match(name):
            os.remove(os.path.join(directory, name))
    if not quiet:
        print(f"Writing {os.path.relpath(directory, PROJECT)}:")

    with Image.open(frames[0].screen_path) as screen:
        raw = screen.convert("RGB")
    path = os.path.join(directory, CAPTURE_NAME.format(app=app))
    raw.save(path)
    report(path, quiet)

    for index, frame in enumerate(frames, start=1):
        path = os.path.join(directory, GALLERY_NAME.format(app=app, index=index))
        with Image.open(frame.watch_path) as watch:
            height = round(GALLERY_WIDTH * watch.height / watch.width)
            resized = watch.convert("RGBA").resize(
                (GALLERY_WIDTH, height), Image.LANCZOS
            )
        flatten(resized, arguments.background).save(path)
        report(path, quiet)

    # The cover until the launcher icon (#20) gives the face a drawing of its own: the first
    # frame's screen, its own pixels unscaled, centred on black.
    cover = Image.new("RGB", (COVER_SIZE, COVER_SIZE), "black")
    cover.paste(raw, ((COVER_SIZE - raw.width) // 2, (COVER_SIZE - raw.height) // 2))
    path = os.path.join(directory, COVER_NAME.format(app=app))
    cover.save(path, optimize=True)
    if os.path.getsize(path) > COVER_LIMIT:
        sys.exit(f"{path} is over the store's {COVER_LIMIT // 1024} KB")
    report(path, quiet)

    # The banner is the hero scaled, not composed again: the placement is random, and
    # the banner is meant to be the same picture, smaller. generate_resized_files is not
    # called, as it would write a copy of each input under the input's own name.
    hero_name = HERO_NAME.format(app=app)
    (
        tools["hero"]()
        .set_input_paths([frame.watch_path for frame in frames])
        .set_output_directory(directory)
        .set_hero_filename(hero_name)
        .set_hero_size(*HERO_SIZE)
        .set_variations(SIZE_VARIATION, ORIENTATION_VARIATION)
        .set_max_overlap(MAX_OVERLAP)
        .prepare_output_directory()
        .process_input_images()
        .generate_hero_composition()
    )
    path = os.path.join(directory, hero_name)
    with Image.open(path) as hero:
        composed = hero.convert("RGBA")
    flatten(composed, arguments.background).save(path)
    report(path, quiet)
    path = os.path.join(directory, HERO_SMALL_NAME.format(app=app))
    flatten(composed.resize(HERO_SMALL_SIZE, Image.LANCZOS), arguments.background).save(
        path
    )
    report(path, quiet)


def write_graphics(tools, shots, frames, arguments):
    """Each edition's images, from its own frames."""
    for edition in GRAPHICS:
        mine = [frame for shot, frame in zip(shots, frames) if shot.edition == edition]
        write_edition(tools, edition, mine, arguments)


def write_preview(tools, shots, frames, arguments):
    """Each watch render at full size, and the contact sheet, into the preview directory."""
    variants, sheet = tools["variants"], tools["sheet"]
    directory = os.path.abspath(arguments.preview)
    # Only what an earlier preview wrote is removed, so a shorter run leaves no stale frame.
    if os.path.isdir(directory):
        for name in os.listdir(directory):
            if re.fullmatch(r"frame-\d+-.*\.png", name) or name == SHEET_NAME:
                os.remove(os.path.join(directory, name))
    os.makedirs(directory, exist_ok=True)
    quiet = arguments.silent
    if not quiet:
        print(f"Writing {directory}:")

    images = []
    for index, (shot, frame) in enumerate(zip(shots, frames), start=1):
        slug = re.sub(r"[^a-z0-9]+", "-", shot.label.lower()).strip("-")
        path = os.path.join(directory, f"frame-{index:02d}-{slug}.png")
        shutil.copyfile(frame.watch_path, path)
        report(path, quiet)
        images.append(path)

    labels = [f"{index}. {shot.label}" for index, shot in enumerate(shots, start=1)]
    rows = tuple(
        variants.Row(
            "",
            tuple(
                variants.Tile(i, labels[i])
                for i in range(start, min(start + SHEET_COLUMNS, len(labels)))
            ),
        )
        for start in range(0, len(labels), SHEET_COLUMNS)
    )
    plan = variants.Plan("cases", (), tuple({} for _ in labels), rows)
    path = sheet.compose(
        [sheet.Block("Gallery (make graphics)", plan, images)],
        os.path.join(directory, SHEET_NAME),
        title=f"Heartrate Time on {arguments.device}, {MOMENT.isoformat(sep=' ', timespec='minutes')}",
    )
    report(path, quiet)


def main():
    parser = argparse.ArgumentParser(
        description="Capture Heartrate Time's store and README images into "
        "store/<edition>/graphics, or with --preview a contact sheet of them for review."
    )
    parser.add_argument(
        "-d",
        "--device",
        default=DEFAULT_DEVICE,
        help=f"Product to capture on (default: {DEFAULT_DEVICE})",
    )
    parser.add_argument(
        "--preview",
        metavar="DIR",
        help="Write the frames at full size and a contact sheet into DIR, and no "
        "store image",
    )
    parser.add_argument(
        "--write-day",
        action="store_true",
        help=f"Write {DAY_SOURCE} from DAY_ANCHORS, and capture nothing",
    )
    parser.add_argument(
        "--check-day",
        action="store_true",
        help=f"Check that {DAY_SOURCE} is what DAY_ANCHORS makes, and capture nothing",
    )
    parser.add_argument(
        "--background",
        default="white",
        help="Background for the gallery and hero images, or 'none' to keep them "
        "transparent (default: white)",
    )
    parser.add_argument(
        "--platform",
        help="Container platform; linux/amd64 on an arm64 machine",
    )
    parser.add_argument(
        "--image",
        default=DEFAULT_IMAGE,
        help="Container image carrying the SDK and the device definitions "
        "(default: CI's)",
    )
    parser.add_argument(
        "-q", "--silent", action="store_true", help="Print nothing but errors"
    )
    arguments = parser.parse_args()

    if arguments.write_day:
        with open(os.path.join(PROJECT, DAY_SOURCE), "w", encoding="utf-8") as handle:
            handle.write(day_source())
        if not arguments.silent:
            print(f"Wrote {DAY_SOURCE}; the heart rate at {MOMENT:%H:%M} is {heart_rate()}.")
        return 0
    check_day()
    if arguments.check_day:
        return 0

    tools = load_generator()
    shots = list(SHOTS)
    with tempfile.TemporaryDirectory(prefix="heartrate-graphics-") as work:
        frames = capture(tools, shots, arguments, work)
        if arguments.preview:
            write_preview(tools, shots, frames, arguments)
        else:
            write_graphics(tools, shots, frames, arguments)
    return 0


if __name__ == "__main__":
    sys.exit(main())
