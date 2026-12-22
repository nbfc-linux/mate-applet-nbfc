# mate-applet-nbfc

**mate-applet-nbfc** is a simple Gtk-based MATE panel applet for
[nbfc-linux](https://github.com/nbfc-linux/nbfc-linux).

It is written in C.

## Installation

| Operating System        | Download                       | Command                                                                            |
|-------------------------|--------------------------------|------------------------------------------------------------------------------------
| Arch Linux              | [1.0.0](https://github.com/nbfc-linux/mate-applet-nbfc/releases/download/1.0.0/arch-linux-mate-applet-nbfc-git-1.0.0-1-x86_64.pkg.tar.zst)       | `sudo pacman -U ./arch-linux-mate-applet-nbfc-git-1.0.0-1-x86_64.pkg.tar.zst`                                             |
| Debian Trixie           | [1.0.0](https://github.com/nbfc-linux/mate-applet-nbfc/releases/download/1.0.0/debian-trixie-mate-applet-nbfc_1.0.0_amd64.deb)   | `sudo apt install ./debian-trixie-mate-applet-nbfc_1.0.0_amd64.deb`                                       |
| Debian Bookworm         | [1.0.0](https://github.com/nbfc-linux/mate-applet-nbfc/releases/download/1.0.0/debian-bookworm-mate-applet-nbfc_1.0.0_amd64.deb) | `sudo apt install ./debian-bookworm-mate-applet-nbfc_1.0.0_amd64.deb`                                     |
| Ubuntu Resolute         | [1.0.0](https://github.com/nbfc-linux/mate-applet-nbfc/releases/download/1.0.0/ubuntu-resolute-mate-applet-nbfc_1.0.0_amd64.deb) | `sudo apt install ./ubuntu-resolute-mate-applet-nbfc_1.0.0_amd64.deb`                                     |
| Ubuntu Noble            | [1.0.0](https://github.com/nbfc-linux/mate-applet-nbfc/releases/download/1.0.0/ubuntu-noble-mate-applet-nbfc_1.0.0_amd64.deb)    | `sudo apt install ./ubuntu-noble-mate-applet-nbfc_1.0.0_amd64.deb`                                        |
| Ubuntu Jammy            | [1.0.0](https://github.com/nbfc-linux/mate-applet-nbfc/releases/download/1.0.0/ubuntu-jammy-mate-applet-nbfc_1.0.0_amd64.deb)    | `sudo apt install ./ubuntu-jammy-mate-applet-nbfc_1.0.0_amd64.deb`                                        |
| Linux Mint 22 (Wilma)   | [1.0.0](https://github.com/nbfc-linux/mate-applet-nbfc/releases/download/1.0.0/linux-mint-22-mate-applet-nbfc_1.0.0_amd64.deb)   | `sudo apt install ./linux-mint-22-mate-applet-nbfc_1.0.0_amd64.deb`                                       |
| Linux Mint 21 (Vanessa) | [1.0.0](https://github.com/nbfc-linux/mate-applet-nbfc/releases/download/1.0.0/linux-mint-21-mate-applet-nbfc_1.0.0_amd64.deb)   | `sudo apt install ./linux-mint-21-mate-applet-nbfc_1.0.0_amd64.deb`                                       |
| Fedora 45               | [1.0.0](https://github.com/nbfc-linux/mate-applet-nbfc/releases/download/1.0.0/fedora-45-mate-applet-nbfc-1.0.0-1.x86_64.rpm)       | `sudo dnf install ./fedora-45-mate-applet-nbfc-1.0.0-1.x86_64.rpm`                                           |
| Fedora 44               | [1.0.0](https://github.com/nbfc-linux/mate-applet-nbfc/releases/download/1.0.0/fedora-44-mate-applet-nbfc-1.0.0-1.x86_64.rpm)       | `sudo dnf install ./fedora-44-mate-applet-nbfc-1.0.0-1.x86_64.rpm`                                           |
| Fedora 43               | [1.0.0](https://github.com/nbfc-linux/mate-applet-nbfc/releases/download/1.0.0/fedora-43-mate-applet-nbfc-1.0.0-1.x86_64.rpm)       | `sudo dnf install ./fedora-43-mate-applet-nbfc-1.0.0-1.x86_64.rpm`                                           |
| OpenSuse (Tumbleweed)   | [1.0.0](https://github.com/nbfc-linux/mate-applet-nbfc/releases/download/1.0.0/opensuse-mate-applet-nbfc-1.0.0-1.x86_64.rpm)        | `sudo zypper install ./opensuse-mate-applet-nbfc-1.0.0-1.x86_64.rpm`                                         |
| Void Linux              | [1.0.0](https://github.com/nbfc-linux/mate-applet-nbfc/releases/download/1.0.0/void-mate-applet-nbfc-1.0.0_1.x86_64.xbps)            | `sudo xbps-rindex -a ./void-mate-applet-nbfc-1.0.0_1.x86_64.xbps && sudo xbps-install -y -R . void-mate-applet-nbfc-1.0.0_1.x86_64.xbps` |
| Alpine Linux            | [1.0.0](https://github.com/nbfc-linux/mate-applet-nbfc/releases/download/1.0.0/alpine-mate-applet-nbfc-1.0.0-r0.apk)          | `sudo apk add --allow-untrusted ./alpine-mate-applet-nbfc-1.0.0-r0.apk`                                |

Arch Linux users can also install the applet from the Arch User Repository:

```sh
yay -S mate-applet-nbfc
```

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
