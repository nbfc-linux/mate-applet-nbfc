#!/bin/bash

set -e
export DEBIAN_FRONTEND=noninteractive

cd "$(dirname "$0")"

osr=/etc/os-release; [ -r "$osr" ] || osr=/usr/lib/os-release
[ -r "$osr" ] || { echo "Unsupported OS"; exit 1; }
. "$osr"
case " ${ID:-} ${ID_LIKE:-} " in
  *debian*|*ubuntu*) ;;  # Mint 21: ID_LIKE=ubuntu without debian
  *) echo "Not on debian"; exit 1 ;;
esac

apt update

apt install -y --no-install-recommends \
  ca-certificates \
  git \
  gcc \
  meson \
  libgtk-3-dev \
  libmate-panel-applet-dev

# With an argument, build that source tree instead of cloning from GitHub.
if [ $# -ge 1 ]; then
  [ -d "$1" ] || { echo "Not a directory: $1"; exit 1; }
  SRC="$1"
else
  rm -rf mate-applet-nbfc
  git clone https://github.com/nbfc-linux/mate-applet-nbfc
  SRC=mate-applet-nbfc
fi

cd "$SRC"

VERSION=$(./get_version.sh)

meson setup build --prefix=/usr
meson compile -C build

DEST_DIR=/tmp/mate-applet-nbfc.deb

rm -rf "$DEST_DIR"

mkdir -p "$DEST_DIR/DEBIAN"

DESTDIR="$DEST_DIR" meson install -C build

# fix: lintian E: unstripped-binary-or-object -- strip ELF binaries; strip refuses non-ELF files on its own.
find "$DEST_DIR" -type f -exec strip --strip-unneeded {} + 2>/dev/null || true

# fpm parity: Installed-Size = int(bytes/1024)
INSTALLED_SIZE=$(find "$DEST_DIR" -type f -not -path "$DEST_DIR/DEBIAN/*" -printf '%s\n' | awk '{s+=$1} END {printf "%d\n", s/1024}')

ARCH=$(dpkg --print-architecture)

# fix: lintian E: missing-dependency-on-libc -- the applet binary links
# libc.so.6 and libgtk-3 directly, so list them explicitly (same convention
# as the sibling nbfc projects). fix: lintian E:
# extended-description-is-empty -- add an extended description.
cat > "$DEST_DIR/DEBIAN/control" <<'EOF'
Package: mate-applet-nbfc
Version: @VERSION@
Architecture: @ARCH@
Maintainer: Benjamin Abendroth <braph93@gmx.de>
Installed-Size: @INSTALLED_SIZE@
Depends: libc6, libgtk-3-0 | libgtk-3-0t64, mate-panel
Section: x11
Priority: optional
Homepage: https://github.com/nbfc-linux/mate-applet-nbfc
Description: MATE panel applet for NBFC-Linux
 Applet for the MATE panel that displays and controls the
 fan speeds of the NBFC-Linux daemon.
EOF

sed -i \
  -e "s|@VERSION@|$VERSION|g" \
  -e "s|@ARCH@|$ARCH|g" \
  -e "s|@INSTALLED_SIZE@|$INSTALLED_SIZE|g" \
  "$DEST_DIR/DEBIAN/control"

mkdir -p "$DEST_DIR/usr/share/doc/mate-applet-nbfc"
cat > "$DEST_DIR/usr/share/doc/mate-applet-nbfc/copyright" <<'EOF'
Format: https://www.debian.org/doc/packaging-manuals/copyright-format/1.0/
Upstream-Name: mate-applet-nbfc
Source: https://github.com/nbfc-linux/mate-applet-nbfc

Files: *
Copyright: 2026 Benjamin Abendroth
License: GPL-3+
EOF

BUILD_DATE=$(date +%F)
cat > "$DEST_DIR/usr/share/doc/mate-applet-nbfc/changelog" <<EOF
mate-applet-nbfc ($VERSION) stable; urgency=medium

  * Package built on $BUILD_DATE.

 -- Benjamin Abendroth <braph93@gmx.de>  $(date -R)
EOF
gzip -9 -n -f "$DEST_DIR/usr/share/doc/mate-applet-nbfc/changelog"

# md5sums sorted bytewise (LC_ALL=C) like fpm/Ruby.
(cd "$DEST_DIR" && find . -type f -not -path './DEBIAN/*' -printf '%P\n' | LC_ALL=C sort | while IFS= read -r f; do md5sum "$f"; done) > "$DEST_DIR/DEBIAN/md5sums"

OUT_DIR="/root/$(basename "$0" .sh)/packages"

rm -rf "$OUT_DIR"

mkdir -p "$OUT_DIR"

PKG="$OUT_DIR/mate-applet-nbfc_${VERSION}_${ARCH}.deb"

dpkg-deb --build --root-owner-group -Zgzip "$DEST_DIR" "$PKG"

apt install -y "$PKG"

test -n "$(ls /usr/lib/mate-panel/mate-applet-nbfc /usr/libexec/mate-panel/mate-applet-nbfc 2>/dev/null)"
