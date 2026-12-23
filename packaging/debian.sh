#!/bin/sh

set -e

PROJECT=mate-applet-nbfc
FAMILY=debian
REPO=https://github.com/nbfc-linux/mate-applet-nbfc

die() {
  echo "$0: $1" >&2
  exit 1
}

usage() {
  cat <<EOF
Usage: $0 [OPTION]...

Builds the $PROJECT package for the $FAMILY family.

Options:
  --source <DIR>       Build the source tree in <DIR> instead of cloning
                       $REPO. The tree is copied into the build directory;
                       the original is never modified.
  --package-dir <DIR>  Copy the built package to <DIR>
                       (default: current working directory).
  --no-os-check        Build even when the OS is not of the $FAMILY family.
  --install            Install the built package after building.
  --test               Test the installed package (requires --install).
  --help               Show this help and exit.
EOF
}

SOURCE=
PACKAGE_DIR=$(pwd)
OS_CHECK=yes
INSTALL=
TEST=

while [ $# -gt 0 ]; do
  case "$1" in
    --help)
      usage
      exit 0
      ;;
    --source=*)
      SOURCE=${1#--source=}
      ;;
    --source)
      [ $# -ge 2 ] || die "--source needs a value"
      SOURCE=$2
      shift
      ;;
    --package-dir=*)
      PACKAGE_DIR=${1#--package-dir=}
      ;;
    --package-dir)
      [ $# -ge 2 ] || die "--package-dir needs a value"
      PACKAGE_DIR=$2
      shift
      ;;
    --no-os-check)
      OS_CHECK=no
      ;;
    --install)
      INSTALL=yes
      ;;
    --test)
      TEST=yes
      ;;
    *)
      die "unknown option: $1 (see --help)"
      ;;
  esac
  shift
done

if [ -n "$TEST" ] && [ -z "$INSTALL" ]; then
  die "--test requires --install"
fi

# A relative --package-dir must resolve against the caller's cwd; the script
# cd's into the build directory before delivering, so normalize here.
case "$PACKAGE_DIR" in
  /*) ;;
  *) PACKAGE_DIR="$(pwd)/$PACKAGE_DIR" ;;
esac

if [ "$(id -u)" -ne 0 ]; then
  die "must run as root"
fi

if [ "$OS_CHECK" = yes ]; then
  osr=/etc/os-release
  [ -r "$osr" ] || osr=/usr/lib/os-release
  [ -r "$osr" ] || die "cannot read os-release; use --no-os-check"
  . "$osr"
  case " ${ID:-} ${ID_LIKE:-} " in
    *debian*|*ubuntu*) ;;  # Mint 21: ID_LIKE=ubuntu without debian
    *) die "not a debian-family system; use --no-os-check" ;;
  esac
fi

BUILD_DIR="${TMPDIR:-/tmp}/${PROJECT}.${FAMILY}.build"
rm -rf "$BUILD_DIR"
mkdir -p "$BUILD_DIR"

SRC="$BUILD_DIR/src"
export DEBIAN_FRONTEND=noninteractive



apt update

apt install -y --no-install-recommends \
  ca-certificates \
  git \
  gcc \
  meson \
  libgtk-3-dev \
  libmate-panel-applet-dev

# Source tree: --source copies it into the build directory (the original is
# never modified); without --source the project is cloned from GitHub.
if [ -n "$SOURCE" ]; then
  [ -d "$SOURCE" ] || die "not a directory: $SOURCE"
  cp -a "$SOURCE" "$SRC"
else
  git clone "$REPO" "$SRC"
fi

cd "$SRC"

VERSION=$(./get_version.sh)

meson setup build --prefix=/usr
meson compile -C build

DEST_DIR="$BUILD_DIR/mate-applet-nbfc.deb"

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



mkdir -p "$PACKAGE_DIR"
rm -f "$PACKAGE_DIR"/mate-applet-nbfc_*.deb

PKG="$PACKAGE_DIR/mate-applet-nbfc_${VERSION}_${ARCH}.deb"

dpkg-deb --build --root-owner-group -Zgzip "$DEST_DIR" "$PKG"

if [ -n "$INSTALL" ]; then
  apt install -y "$PKG"
fi

if [ -n "$TEST" ]; then
  test -n "$(ls /usr/lib/mate-panel/mate-applet-nbfc /usr/libexec/mate-panel/mate-applet-nbfc 2>/dev/null)"
fi
