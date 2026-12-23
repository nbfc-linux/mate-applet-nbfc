#!/bin/sh

set -e

PROJECT=mate-applet-nbfc
FAMILY=arch-linux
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
    *arch*) ;;
    *) die "not an arch-family system; use --no-os-check" ;;
  esac
fi

BUILD_DIR="${TMPDIR:-/tmp}/${PROJECT}.${FAMILY}.build"
rm -rf "$BUILD_DIR"
mkdir -p "$BUILD_DIR"

SRC="$BUILD_DIR/src"



pacman -Sy

pacman -S --noconfirm --needed git base-devel meson ninja gcc mate-panel

# Source tree: --source copies it into the build directory (the original is
# never modified); without --source the project is cloned from GitHub.
if [ -n "$SOURCE" ]; then
  [ -d "$SOURCE" ] || die "not a directory: $SOURCE"
  cp -a "$SOURCE" "${SRC}"
  # makepkg runs as nobody and fetches the PKGBUILD's git+ source itself, so
  # hand it the local tree via git+file:// and let nobody own it. Note that
  # git only sees the tree's committed HEAD, not uncommitted changes.
  chown -R nobody "${SRC}"
  sed -i "s|git+\${url}\.git|git+file://${SRC}|" "${SRC}/pkgbuilds/mate-applet-nbfc-git/PKGBUILD"
else
  rm -rf "${SRC}"
  git clone "$REPO" "${SRC}"
  chown -R nobody "${SRC}"
fi

chmod -R a+rX "$SRC"

rm -rf "$BUILD_DIR/mate-applet-nbfc-pkgbuild"

BUILD_DIR="$BUILD_DIR/mate-applet-nbfc-pkgbuild"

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


mkdir -p "$PACKAGE_DIR"
rm -f "$PACKAGE_DIR"/mate-applet-nbfc-git-*.pkg.tar.zst

cp "$PACKAGE" "$PACKAGE_DIR"

if [ -n "$INSTALL" ]; then
  pacman -U --noconfirm "$PACKAGE_DIR/$PACKAGE"
fi
if [ -n "$TEST" ]; then
  test -n "$(ls /usr/lib/mate-panel/mate-applet-nbfc /usr/libexec/mate-panel/mate-applet-nbfc 2>/dev/null)"
fi
