#!/bin/bash

set -e

cd "$(dirname "$0")"

osr=/etc/os-release; [ -r "$osr" ] || osr=/usr/lib/os-release
[ -r "$osr" ] || { echo "Unsupported OS"; exit 1; }
. "$osr"
case " ${ID:-} ${ID_LIKE:-} " in
  *opensuse*) ;;
  *) echo "Not on opensuse"; exit 1 ;;
esac

zypper -n --gpg-auto-import-keys install --no-recommends \
  git \
  gcc \
  meson \
  gtk3-devel \
  mate-panel-devel \
  rpm-build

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

RPM_TOPDIR=/tmp/mate-applet-nbfc.rpm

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

OUT_DIR="/root/$(basename "$0" .sh)/packages"

rm -rf "$OUT_DIR"

mkdir -p "$OUT_DIR"

PKG=$(find "$RPM_TOPDIR/RPMS" -name "mate-applet-nbfc-${VERSION}-1.*.rpm" | grep -v debug)

cp "$PKG" "$OUT_DIR"

zypper -n install --allow-unsigned-rpm "$OUT_DIR/$(basename "$PKG")"

test -n "$(ls /usr/lib/mate-panel/mate-applet-nbfc /usr/libexec/mate-panel/mate-applet-nbfc 2>/dev/null)"
