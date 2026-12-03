# The store beta of the development build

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

[`tools/export-beta.sh`](../tools/export-beta.sh) copies the tree (what git would commit), puts the beta
id into the copy's `manifest-dev.xml`, exports the development build there with `make export`'s flags,
for every product in `manifest-dev.xml` (69 until #38 narrows it), and checks the id inside the
finished bundle; the tracked manifests keep their ids throughout, even if the run is interrupted. A
copy rather than a jungle setting, because `monkeyc` will not let a second jungle set
`project.manifest` again, nor take `-m` together with `-f`. The bundle is then searched as
`make check-dev-leak` searches: under the beta id it must hold every string of the development build,
being that build, and its name must match its id. It is checked under `export/.stage/` and moved to
its upload path only once every check has passed, so an interrupted run leaves nothing there.

Uncommitted changes go into the beta too: `make beta` warns about them and lists them, but does not
refuse, since trying work in progress is what a beta is for. Its last lines name the commit the bundle
was built from, with `-dirty` after it when the tree had such changes, and the version to type; both
are also written beside the bundle, in `export/HeartrateTimeDev-<version>-beta.txt`.

Refused: a `BETA_ID` that any manifest carries, and `EDITION=lite` or `premium`. `make
check-manifests` fails a manifest that carries the beta id. `make check-dev-leak` holds each bundle's
name to its id, both ways: a name ending `-beta.iq` must carry the beta id, `HeartrateTime-<version>.iq`
Lite's and `HeartrateTimePremium-<version>.iq` Premium's, and any other name or id fails, so a bundle
copied or renamed to the wrong upload name is caught. Every tool reads a manifest's id through
[`tools/manifest_id.py`](../tools/manifest_id.py) (the first `<iq:application`, its `id` in either quotes),
and ids are compared as a bundle writes them, lower case without hyphens; `make test-checks` (part of
`make check`) tests the parser and the names. `make beta` needs the developer key, so CI never builds
it: upload only a bundle built locally.

**The version.** What the store requires: at each upload a version string not used before for that
app, typed by hand. The store reads no version from the bundle and checks the string against nothing
(playbook, `reference/store.md`). Our convention: type exactly `manifest-dev.xml`'s `version`, so that
what is typed matches the bundle's name and the `.txt` beside it. So before each upload after the
first, raise `manifest-dev.xml`'s version (`make check-manifests` lets it differ from the editions')
through a small PR into `dev-0.1.0`, then `make beta` from that merged commit, rather than from a tree
with the change uncommitted, whose bundle would be recorded as `-dirty`.

The owner's steps. **None of steps 2 to 5 has been done yet**: they say what is expected, from the
family's betas and Garmin's documentation, and are to be confirmed at the first upload.

1. `make beta`, from the commit to try.
2. In the [developer dashboard](https://apps.garmin.com/developer/dashboard), upload a new app: the
   `.iq` from `export/`, marked as a **beta app** (as expected; confirm at the first upload). Name it
   *Heartrate Time Dev (beta)*, give it a cover, and type the version the `.txt` names. A beta app is
   expected to be visible to the developer's own account only (confirm at the first upload).
3. On the phone, in the Connect IQ app signed in with the developer account, find *Heartrate Time Dev
   (beta)* and install it on the epix Pro (Gen 2) 47 mm (as expected; confirm how the beta is found).
   Whether the store asks to accept the permission prompt at this point is the check of
   `design/user-data.md`'s procedure 1.
4. On the watch, select it as the watch face. It is expected to be listed as *Heartrate Time Dev*,
   the app's own name, not the listing's (confirm at the first install).
5. Its settings, as expected: in the Connect IQ app, the watch, *My Watch Faces*, *Heartrate Time
   Dev*, *Settings* (the menu names vary between versions of the app; confirm).

**Owner: please report what the dashboard and the phone app actually show** at each of steps 2 to 5
(the upload form's beta option, how the beta is found, its name on the watch, the settings path), so
that this section, `docs/measurements.md` and the family's playbook can be corrected.

Each later upload updates the same beta app: raise the version as above, `make beta` from that commit,
and upload the new bundle to the beta app with that version. **Delete the beta app when it has
served**, at the latest when the store editions get their own betas.

The beta and the sideloaded development build are **two apps on the watch**: the beta has its own id.
Remove the sideloaded one (or leave it unselected), so that the face worn is the one meant. Each
keeps its own measurements: the figures of one are not the other's.
