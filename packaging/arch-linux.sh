#!/bin/bash

set -e

osr=/etc/os-release; [ -r "$osr" ] || osr=/usr/lib/os-release
[ -r "$osr" ] || { echo "Unsupported OS"; exit 1; }
. "$osr"
case " ${ID:-} ${ID_LIKE:-} " in
  *arch*) ;;
  *) echo "Not on arch"; exit 1 ;;
esac

pacman -Sy

pacman -S --noconfirm --needed git base-devel meson ninja gcc mate-panel

# makepkg refuses root, so everything runs as nobody. The upstream repo has
# no pkgbuilds/ directory, so generate the PKGBUILD here; it fetches the
# source from the local tree via git+file://.
rm -rf /tmp/mate-applet-nbfc-pkgbuild

# With an argument, build that source tree instead of cloning from GitHub.
if [ $# -ge 1 ]; then
  [ -d "$1" ] || { echo "Not a directory: $1"; exit 1; }
  SRC="$1"
  # makepkg runs as nobody and fetches the git+ source itself, so let nobody
  # own the tree. Note that git only sees the tree's committed HEAD.
  chown -R nobody "$SRC"
else
  rm -rf /tmp/mate-applet-nbfc-src

  runuser -u nobody -- git clone https://github.com/nbfc-linux/mate-applet-nbfc /tmp/mate-applet-nbfc-src

  SRC=/tmp/mate-applet-nbfc-src
fi

VERSION=$(cd "$SRC" && ./get_version.sh)

mkdir -p /tmp/mate-applet-nbfc-pkgbuild

chown nobody /tmp/mate-applet-nbfc-pkgbuild

cat > /tmp/mate-applet-nbfc-pkgbuild/PKGBUILD <<EOF
pkgname=mate-applet-nbfc-git
pkgver=$VERSION
pkgrel=1
pkgdesc="MATE panel applet for NBFC-Linux"
arch=(x86_64)
url="https://github.com/nbfc-linux/mate-applet-nbfc"
license=(GPL-3.0-or-later)
depends=(mate-panel)
makedepends=(meson ninja gcc)
source=(mate-applet-nbfc::git+file://$SRC)
sha256sums=(SKIP)

build() {
  meson setup build --prefix=/usr mate-applet-nbfc
  meson compile -C build
}

package() {
  DESTDIR="\$pkgdir" meson install -C build
}
EOF

# makepkg runs as nobody and updates pkgver in the PKGBUILD itself; without
# write access it warns and keeps the static pkgver=0.
chmod 666 /tmp/mate-applet-nbfc-pkgbuild/PKGBUILD

cd /tmp/mate-applet-nbfc-pkgbuild

runuser -u nobody -- makepkg -f

PACKAGE=$(ls | grep pkg.tar.zst | grep -v debug)

OUT_DIR="/root/$(basename "$0" .sh)/packages"

mkdir -p "$OUT_DIR"

cp "$PACKAGE" "$OUT_DIR"

pacman -U --noconfirm "$OUT_DIR/$(basename "$PACKAGE")"

test -n "$(ls /usr/lib/mate-panel/mate-applet-nbfc /usr/libexec/mate-panel/mate-applet-nbfc 2>/dev/null)"