# Graphics

The face's images, and how each is made. For now the launcher icon; the store and README images come
with #21. All of them are generated, never edited by hand.

## Launcher icon

A heart cut into the face's vertical bars, on black: each bar coloured from the face's Ember by its own
height, and some of them stopping short of the outline, so that the heart's top is ragged like a plot.
It is the owner's pick on #20, candidate F of the icon mock ("a chipped heart of bars", 2026-12-03),
drawn with the mock's numbers exactly by
[`tools/launcher_icon.py`](../tools/launcher_icon.py): seven bars show from 60 x 60 and five below,
so they stay apart at the small sizes. The mock lays out nine bars, or seven, across the box; the
outer two fall outside the heart and are clipped away. Its docstring says how the drawing matches the mock's canvas (the Bezier
heart, the probe for its top, the anti-aliasing).

The launcher icon's size is set per device, from 38 x 38 to 70 x 70 across the production products,
and not per screen, so each size is drawn on its own (never scaled from one image) into
`resources-icon-<size>/`, and `monkey.jungle` maps each product to its own; the fallback,
`resources/drawables/launcher_icon.png`, is the largest size. The sizes and the mapping come from the
products the manifests name and the SDK's device definitions: until production builds start the
manifests name the epix Pro (Gen 2) 47 mm alone, so there is one icon, 60 x 60. When the production
list returns (#42), `make icons` is all it takes to draw every size it needs and map every product.

`make icons` regenerates all of it, this table included, after a change to the products or the
drawing, and `make check-icons` checks it with no SDK (in CI too): the mapping, this table, and
every icon's pixels against the renderer. It checks the sizes against the devices only where the
SDK's device definitions are installed; in CI, which has none, it checks each PNG against its
directory's size. Both need
[`garmin-graphics-generator`](https://github.com/wkusnierczyk/garmin-graphics-generator) 0.8.1 or
newer for `GRAPHICS_PYTHON`: `make install-garmin-graphics-generator` installs it from its tag, with
Pillow 11.3.0, in a virtual environment of its own
(`~/.local/share/venvs/garmin-graphics-generator`, `GRAPHICS_VENV`), whose Python the icon targets then
run in (`GRAPHICS_PYTHON`, which defaults to it when it exists, else to `python3`); `make
check-garmin-graphics-generator` checks it. It needs `git` and a Python 3 that can make a virtual
environment with `pip`; pick one with `GRAPHICS_VENV_PYTHON=/path/to/python3`. Pillow is pinned
because `make check-icons` compares the icons' pixels, which only the Pillow they were drawn with
reproduces.

Each supported product is mapped to the icon its device asks for:

| Product      |    Icon |
| :----------- | ------: |
| epix2pro47mm | 60 x 60 |
