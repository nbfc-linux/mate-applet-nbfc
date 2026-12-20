#!/bin/bash

set -e

osr=/etc/os-release; [ -r "$osr" ] || osr=/usr/lib/os-release
[ -r "$osr" ] || { echo "Unsupported OS"; exit 1; }
. "$osr"
case " ${ID:-} ${ID_LIKE:-} " in
  *opensuse*) ;;
  *) echo "Not on opensuse"; exit 1 ;;
esac

zypper -n --gpg-auto-import-keys install --no-recommends \
  git \
  make \
  ruby \
  rpm-build \
  meson \
  ninja \
  pkgconf-pkg-config \
  gcc \
  gtk3-devel \
  mate-panel-devel

export PATH="$(ruby -r rubygems -e 'print Gem.user_dir')/bin:$PATH"

type fpm || {
  gem install --user-install fpm

  # Ruby 4.0 on openSUSE ships user executables suffixed with the ruby
  # flavor (fpm.ruby4.0); add a plain-named alias for PATH lookup.
  GEM_BIN="$(ruby -r rubygems -e 'print Gem.user_dir')/bin"
  SUFFIXED=$(ls "$GEM_BIN"/fpm.* 2>/dev/null | head -n1)
  if [ -n "$SUFFIXED" ]; then
    ln -sf "$SUFFIXED" "$GEM_BIN/fpm"
  fi
}

# With an argument, build that source tree instead of cloning from GitHub.
if [ $# -ge 1 ]; then
  [ -d "$1" ] || { echo "Not a directory: $1"; exit 1; }
  SRC="$1"
else
  rm -rf /tmp/mate-applet-nbfc-src

  git clone https://github.com/nbfc-linux/mate-applet-nbfc /tmp/mate-applet-nbfc-src

  SRC=/tmp/mate-applet-nbfc-src
fi

VERSION=$(cd "$SRC" && ./get_version.sh)

cd "$SRC"

rm -rf /tmp/mate-applet-nbfc.build

meson setup build --prefix=/usr
meson compile -C build
DESTDIR=/tmp/mate-applet-nbfc.build meson install -C build

fpm -s dir -t rpm \
  -n mate-applet-nbfc \
  -v "$VERSION" \
  -a x86_64 \
  --license "GPL-3.0-or-later" \
  --maintainer "Benjamin Abendroth (braph93@gmx.de)" \
  --description "MATE panel applet for NBFC-Linux" \
  --depends "mate-panel" \
  --prefix / \
  -C /tmp/mate-applet-nbfc.build \
  usr

OUT_DIR="/root/$(basename "$0" .sh)/packages"

mkdir -p "$OUT_DIR"

PKG=$(ls mate-applet-nbfc-*.rpm)

cp "$PKG" "$OUT_DIR"

zypper -n install --allow-unsigned-rpm "$OUT_DIR/$(basename "$PKG")"

test -n "$(ls /usr/lib/mate-panel/mate-applet-nbfc /usr/libexec/mate-panel/mate-applet-nbfc 2>/dev/null)"