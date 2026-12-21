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

## Fake daemon

The fake daemon `fake_nbfc_server.py` lives in the
[nbfc-lib](https://github.com/nbfc-linux/nbfc-lib) repository:

    python3 fake_nbfc_server.py --fan=cpu --fan=gpu

The applet repo additionally ships a minimal stub in `test/`
(`fake-nbfc`, `nbfc-stub.py`) used by `test/podman-test.sh`.
