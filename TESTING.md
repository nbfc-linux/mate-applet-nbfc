# Testing

## Distributions

Test on every distribution nbfc-linux ships packages for:

- Arch Linux
- Debian Bookworm
- Debian Trixie
- Ubuntu Jammy
- Ubuntu Noble
- Ubuntu Resolute
- Linux Mint 21
- Linux Mint 22
- Fedora 43
- Fedora 44
- Fedora 45
- openSUSE Tumbleweed
- Void Linux
- Alpine Linux

Build each with `packaging/build.py --os <distro> --local ...`; each family
script installs the package it built inside the container as a dependency
test.

## Functional tests

- Fan control: add the applet to the panel, verify one slider per fan;
  moving a slider or toggling auto issues exactly one `nbfc set` command
  per user action; a stopped daemon surfaces an error instead of failing
  silently.
- Session types: the MATE panel is an X11 application; on Wayland sessions
  it runs through XWayland, so test both where practical. The existing
  headless test (`test/podman-test.sh`) covers the X11 case: it builds and
  installs the applet in a `debian:trixie` container, starts Xvfb + a
  session bus + a stub daemon, puts the applet on a test panel, clicks it
  and asserts on the screenshots.

## Fake NBFC

If no "real" nbfc is installed (or the machine has no supported hardware),
use the fake client/server stack from the
[nbfc-lib](https://github.com/nbfc-linux/nbfc-lib) repository (`fake/`).
Its Makefile installs it into PATH under the real names:

    git clone https://github.com/nbfc-linux/nbfc-lib.git
    make -C nbfc-lib install-fake   # installs `nbfc` + `nbfc_service`; honors PREFIX/DESTDIR

Afterwards `nbfc start`, `nbfc status` and `nbfc set ...` work without
hardware or root, and this frontend finds them exactly like the real
package. Usage and deliberate deviations: docstring of `fake/nbfc.py`.

The applet repo additionally ships a minimal stub in `test/`
(`fake-nbfc`, `nbfc-stub.py`) used by `test/podman-test.sh`.
