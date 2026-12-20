# mate-applet-nbfc

**mate-applet-nbfc** is a simple Gtk-based MATE panel applet for
[nbfc-linux](https://github.com/nbfc-linux/nbfc-linux).

It is written in C.

## Installation

_No prebuilt packages yet. This table is generated into README.md from_
_README.md.in by `tools/update_readme.py` once the repository has a GitHub_
_release; see the note at the bottom of this file._

### From source

```sh
meson setup build --prefix=/usr
meson compile -C build
sudo meson install -C build
```

## Usage

After installing the applet, restart the MATE panel so it picks up the new
applet:

```sh
killall mate-panel
mate-panel &
```

Then right-click the panel and choose *Add to Panel* (or open the panel
preferences and switch to the *Items* tab), then add *NBFC*.

## Updating the nbfc library

The client library (`nbfc.h`/`nbfc.c`, `nxjson.c`/`nxjson.h`) is vendored
from [nbfc-linux/nbfc-lib](https://github.com/nbfc-linux/nbfc-lib) into
`src/`. `./update_nbfc_lib.sh` clones or pulls the library into `nbfc-lib/`
(gitignored) and refreshes the vendored copies in `src/`.

## Testing

The whole applet can be tested headlessly in a disposable Debian container:

```sh
test/podman-test.sh
```

That builds and installs the applet in a `debian:trixie` container, starts
Xvfb + a session bus + a stub nbfc daemon, puts the applet on a test panel
and takes screenshots into `test-artifacts/`. See `TESTING.md` for the
per-distribution test matrix.

## Packaging

`packaging/build.py` builds packages for 12 distributions via podman; each
family script installs the package it built inside the container as a
dependency test. The AUR release PKGBUILD is generated inline by
`packaging/arch-linux.sh`; `README.md` from `README.md.in` by
`tools/update_readme.py`, which fills in the values of the latest GitHub
release (tag, package download links). Run `make` to regenerate `README.md`
— this works once the repository has a release.

## License

GPL-3.0-or-later, see LICENSE.

The package tables and download links in this file are generated from
README.md.in by `tools/update_readme.py`, which fills in the values of the
latest GitHub release (tag, package download links). Run `make` to regenerate
README.md — this works once the repository has a release.
