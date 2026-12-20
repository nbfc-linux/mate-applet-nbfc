#!/bin/bash

set -e
export DEBIAN_FRONTEND=noninteractive

osr=/etc/os-release; [ -r "$osr" ] || osr=/usr/lib/os-release
[ -r "$osr" ] || { echo "Unsupported OS"; exit 1; }
. "$osr"
case " ${ID:-} ${ID_LIKE:-} " in
  *debian*|*ubuntu*) ;;
  *) echo "Not on debian"; exit 1 ;;
esac

apt update

apt install -y \
  git \
  make \
  ruby \
  binutils \
  meson \
  ninja-build \
  pkg-config \
  gcc \
  libgtk-3-dev \
  libmate-panel-applet-dev

export PATH="$(ruby -r rubygems -e 'print Gem.user_dir')/bin:$PATH"

type fpm || {
  gem install --user-install fpm

  # Some distros (Ruby 4.0) ship user executables suffixed with the ruby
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

fpm -s dir -t deb \
  -n mate-applet-nbfc \
  -v "$VERSION" \
  -a "$(dpkg --print-architecture)" \
  --license "GPL-3.0-or-later" \
  --maintainer "Benjamin Abendroth (braph93@gmx.de)" \
  --description "MATE panel applet for NBFC-Linux" \
  --depends "mate-panel" \
  --prefix / \
  -C /tmp/mate-applet-nbfc.build \
  usr

OUT_DIR="/root/$(basename "$0" .sh)/packages"

mkdir -p "$OUT_DIR"

PKG=$(ls mate-applet-nbfc_*.deb)

cp "$PKG" "$OUT_DIR"

apt install -y "$OUT_DIR/$(basename "$PKG")"

test -n "$(ls /usr/lib/mate-panel/mate-applet-nbfc /usr/libexec/mate-panel/mate-applet-nbfc 2>/dev/null)"