#!/bin/sh

set -e

PROJECT=mate-applet-nbfc
FAMILY=opensuse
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
    *opensuse*) ;;
    *) die "not an opensuse-family system; use --no-os-check" ;;
  esac
fi

BUILD_DIR="${TMPDIR:-/tmp}/${PROJECT}.${FAMILY}.build"
rm -rf "$BUILD_DIR"
mkdir -p "$BUILD_DIR"

SRC="$BUILD_DIR/src"



zypper -n --gpg-auto-import-keys install --no-recommends \
  git \
  gcc \
  meson \
  gtk3-devel \
  mate-panel-devel \
  rpm-build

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

RPM_TOPDIR="$BUILD_DIR/mate-applet-nbfc.rpm"

rm -rf "$RPM_TOPDIR"

mkdir -p "$RPM_TOPDIR/SOURCES" "$RPM_TOPDIR/SPECS"

git archive --format=tar.gz --prefix="mate-applet-nbfc-$VERSION/" -o "$RPM_TOPDIR/SOURCES/mate-applet-nbfc-$VERSION.tar.gz" HEAD

cat > "$RPM_TOPDIR/SPECS/mate-applet-nbfc.spec" <<'EOF'
Name:           mate-applet-nbfc
Version:        @VERSION@
Release:        1
%define _build_id_links none
Summary:        MATE panel applet for NBFC-Linux
License:        GPL-3.0-or-later
URL:            https://github.com/nbfc-linux/mate-applet-nbfc
Packager:       Benjamin Abendroth <braph93@gmx.de>
Requires:       mate-panel
Source0:        mate-applet-nbfc-@VERSION@.tar.gz

%description
MATE panel applet for NBFC-Linux

%prep
%setup -q

%build
# fix: rpmlint W: position-independent-executable-suggested -- openSUSE's gcc
# does not enable PIE by default, so the applet ended up as ET_EXEC; force
# meson to build position-independent executables to satisfy openSUSE's
# hardening policy (verified: -Db_pie=true yields an ET_DYN binary).
meson setup build --prefix=/usr -Db_pie=true
meson compile -C build

%install
DESTDIR=%{buildroot} meson install -C build
# fix: rpmlint W: no-documentation -- also ship LICENSE/README.md in the
# standard docdir so the rpm carries a documentation payload.
install -d -m 755 %{buildroot}%{_docdir}/%{name}
install -m 644 LICENSE README.md %{buildroot}%{_docdir}/%{name}/

%files
%{_libexecdir}/mate-panel/mate-applet-nbfc
%{_datadir}/mate-panel/applets/*
%{_datadir}/dbus-1/services/*
%{_datadir}/mate-applet-nbfc/*
%{_datadir}/icons/hicolor/*/apps/mate-applet-nbfc.png
%{_docdir}/%{name}/*
EOF

sed -i \
  -e "s|@VERSION@|$VERSION|g" \
  "$RPM_TOPDIR/SPECS/mate-applet-nbfc.spec"

cat >> "$RPM_TOPDIR/SPECS/mate-applet-nbfc.spec" <<EOF
%changelog
* $(LC_ALL=C date '+%a %b %d %Y') Benjamin Abendroth <braph93@gmx.de> - $VERSION-1
- Update to $VERSION
EOF

rpmbuild -bb \
  --define "_topdir $RPM_TOPDIR" \
  "$RPM_TOPDIR/SPECS/mate-applet-nbfc.spec"



mkdir -p "$PACKAGE_DIR"
rm -f "$PACKAGE_DIR"/mate-applet-nbfc-*.rpm

PKG=$(find "$RPM_TOPDIR/RPMS" -name "mate-applet-nbfc-${VERSION}-1.*.rpm" | grep -v debug)

cp "$PKG" "$PACKAGE_DIR"

if [ -n "$INSTALL" ]; then
  zypper -n install --allow-unsigned-rpm "$PACKAGE_DIR/$(basename "$PKG")"
fi
if [ -n "$TEST" ]; then
  test -n "$(ls /usr/lib/mate-panel/mate-applet-nbfc /usr/libexec/mate-panel/mate-applet-nbfc 2>/dev/null)"
fi
