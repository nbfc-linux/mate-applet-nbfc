#!/bin/bash

set -e

cd "$(dirname "$0")"

osr=/etc/os-release; [ -r "$osr" ] || osr=/usr/lib/os-release
[ -r "$osr" ] || { echo "Unsupported OS"; exit 1; }
. "$osr"
case " ${ID:-} ${ID_LIKE:-} " in
  *arch*) ;;
  *) echo "Not on arch"; exit 1 ;;
esac

pacman -Sy

pacman -S --noconfirm --needed git base-devel meson ninja gcc mate-panel

# With an argument, build that source tree instead of cloning from GitHub.
if [ $# -ge 1 ]; then
  [ -d "$1" ] || { echo "Not a directory: $1"; exit 1; }
  SRC="$1"
  # makepkg runs as nobody and fetches the PKGBUILD's git+ source itself, so
  # hand it the local tree via git+file:// and let nobody own it. Note that
  # git only sees the tree's committed HEAD, not uncommitted changes.
  chown -R nobody "$SRC"
  sed -i "s|git+\${url}\.git|git+file://$SRC|" "$SRC/pkgbuilds/mate-applet-nbfc-git/PKGBUILD"
else
  rm -rf /tmp/mate-applet-nbfc-src

  runuser -u nobody -- git clone https://github.com/nbfc-linux/mate-applet-nbfc /tmp/mate-applet-nbfc-src

  SRC=/tmp/mate-applet-nbfc-src
fi

chmod -R a+rX "$SRC"

rm -rf /tmp/mate-applet-nbfc-pkgbuild

BUILD_DIR=/tmp/mate-applet-nbfc-pkgbuild

mkdir -p "$BUILD_DIR"

# makepkg refuses to run as root and runs as nobody here; nobody needs an
# accessible cwd and must not be locked out of a root-only directory like
# /root, so the build happens under /tmp with world-accessible permissions.
chmod 777 "$BUILD_DIR"

cp "$SRC/pkgbuilds/mate-applet-nbfc-git/PKGBUILD" "$BUILD_DIR/PKGBUILD"

# makepkg runs as nobody and updates pkgver in the PKGBUILD itself; without
# write access it warns and keeps the static pkgver=0.
chmod 666 "$BUILD_DIR/PKGBUILD"

cd "$BUILD_DIR"

runuser -u nobody -- makepkg -d

PACKAGE=$(ls | grep pkg.tar.zst | grep -v debug)

OUT_DIR="/root/$(basename "$0" .sh)/packages"

mkdir -p "$OUT_DIR"

cp "$PACKAGE" "$OUT_DIR"

pacman -U --noconfirm "$OUT_DIR/$PACKAGE"

test -n "$(ls /usr/lib/mate-panel/mate-applet-nbfc /usr/libexec/mate-panel/mate-applet-nbfc 2>/dev/null)"
