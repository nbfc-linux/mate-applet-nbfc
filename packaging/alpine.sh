#!/bin/sh

set -e

cd "$(dirname "$0")"

osr=/etc/os-release; [ -r "$osr" ] || osr=/usr/lib/os-release
[ -r "$osr" ] || { echo "Unsupported OS"; exit 1; }
. "$osr"
case " ${ID:-} ${ID_LIKE:-} " in
  *alpine*) ;;
  *) echo "Not on alpine"; exit 1 ;;
esac

# MATE panel applet. gtk+3.0-dev provides the pkg-config metadata and
# headers; mate-panel-dev provides libmatepanelapplet-4.0.pc, which meson's
# dependency() lookup resolves. The applet binary itself lives in the
# mate-panel package (libmate-panel-applet-4.so.1).
DEPENDS="mate-panel gtk+3.0 glib gdk-pixbuf hicolor-icon-theme"
MAKEDEPS="meson pkgconf gtk+3.0-dev mate-panel-dev"
apk add abuild build-base git $MAKEDEPS $DEPENDS

# With an argument, build that source tree instead of cloning from GitHub.
if [ $# -ge 1 ]; then
  [ -d "$1" ] || { echo "Not a directory: $1"; exit 1; }
  SRC="$1"
else
  rm -rf mate-applet-nbfc
  git clone https://github.com/nbfc-linux/mate-applet-nbfc
  SRC=mate-applet-nbfc
fi

# busybox sed's BRE only captures correctly when the capture group is
# followed by .* in the pattern (a pattern ending in a literal quote
# captures to end of line, trailing comma included). The first "version:"
# line of meson.build is the project version; the meson_version line
# below it also matches the pattern but head -1 picks the first one.
VERSION=$(sed -n "s/.*version: *'\([^']*\).*/\1/p" "$SRC/meson.build" | head -1)

# abuild builds in place: APKBUILD, source tarball and the generated src/pkg
# trees all live in the working directory. Stage the source tree as a tarball
# named like an upstream release, so the APKBUILD's source/sha512sums
# machinery works unchanged.
rm -rf apkbuild
mkdir -p "apkbuild/work/mate-applet-nbfc-$VERSION"
cp -a "$SRC/." "apkbuild/work/mate-applet-nbfc-$VERSION/"
# Drop leftover out-of-tree build directories from the source tree: a stale
# meson build dir would be unpacked into the APKBUILD build and its recorded
# install paths (pointing at the old source root) would break package().
find "apkbuild/work/mate-applet-nbfc-$VERSION" -type d -name build -exec rm -rf {} \; 2>/dev/null
tar -C apkbuild/work -czf "apkbuild/mate-applet-nbfc-$VERSION.tar.gz" "mate-applet-nbfc-$VERSION"
SHA512=$(sha512sum "apkbuild/mate-applet-nbfc-$VERSION.tar.gz" | cut -d' ' -f1)
cd apkbuild

# The APKBUILD, written inplace: version, arch, deps and checksum are
# substituted below, everything else is fixed.
cat > APKBUILD <<'EOF'
pkgname=mate-applet-nbfc
pkgver=@VERSION@
pkgrel=0
pkgdesc="NBFC fan control applet for the MATE panel"
maintainer="Benjamin Abendroth <braph93@gmx.de>"
url="https://github.com/nbfc-linux/mate-applet-nbfc"
arch="@ARCH@"
license="GPL-3.0-or-later"
depends="@DEPENDS@"
makedepends="@MAKEDEPS@"
options="!check"
source="$pkgname-$pkgver.tar.gz"
sha512sums="@SHA512@  $pkgname-$pkgver.tar.gz"

prepare() {
  cd "$builddir"
  # Nothing to generate: meson handles everything.
  true
}

build() {
  cd "$builddir"
  # Meson's defaults with prefix=/usr are FHS correct: bindir=bin,
  # libdir=lib, sysconfdir=/etc (absolute).
  meson setup build --prefix=/usr
  meson compile -C build
}

package() {
  cd "$builddir"
  # meson install honours the DESTDIR environment variable.
  DESTDIR="$pkgdir" meson install -C build
}
EOF
sed -i -e "s|@VERSION@|$VERSION|g" -e "s|@ARCH@|$(uname -m)|g" \
  -e "s|@DEPENDS@|$DEPENDS|g" -e "s|@MAKEDEPS@|$MAKEDEPS|g" \
  -e "s|@SHA512@|$SHA512|g" APKBUILD

# abuild refuses to run as root without -F; the build happens inside a
# throwaway podman container, so that is fine here. The generated signing key
# must be trusted system-wide, or abuild's own repository index step fails
# with "UNTRUSTED signature".
abuild-keygen -a -n
cp /root/.config/abuild/*.rsa.pub /etc/apk/keys/
abuild -F

# Move the built package where build.py picks it up. abuild writes it under
# REPODEST (/root/.local/share/abuild/<repo>/<arch>/ by default).
mkdir -p /root/alpine/packages
rm -f /root/alpine/packages/*.apk
find /root/.local/share/abuild -name "mate-applet-nbfc-$VERSION-r0.apk" -exec cp -a {} /root/alpine/packages/ \;

# Prove the package is installable: apk installs a local .apk file with
# --allow-untrusted (the signing key is not in the target's trust store).
apk add --allow-untrusted /root/alpine/packages/mate-applet-nbfc-*.apk
# The applet is a panel binary, there is no --version flag: check that the
# binary, its desktop file and the D-Bus service file landed correctly.
[ -n "$(find /usr -name 'mate-applet-nbfc' -type f 2>/dev/null)" ] || { echo "applet binary missing"; exit 1; }
[ -f /usr/share/mate-panel/applets/org.mate.panel.NbfcApplet.mate-panel-applet ] || { echo "desktop file missing"; exit 1; }
[ -f /usr/share/dbus-1/services/org.mate.panel.applet.NbfcAppletFactory.service ] || { echo "dbus service missing"; exit 1; }
echo "mate-applet-nbfc: installed OK"