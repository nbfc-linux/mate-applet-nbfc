#!/bin/bash
# Build, install and run the applet test inside a Debian trixie container.
set -eux
export DEBIAN_FRONTEND=noninteractive

apt-get update
apt-get install -y --no-install-recommends \
    build-essential meson ninja-build pkg-config \
    libgtk-3-dev libmate-panel-applet-dev \
    mate-panel dbus-x11 xvfb xdotool scrot \
    python3-gi

# Build + install
cp -a /src /tmp/src
cd /tmp/src
meson setup build --prefix=/usr
meson compile -C build
meson install -C build

# Verify the installed layout
ls -l /usr/libexec/mate-panel/mate-applet-nbfc
ls -l /usr/share/mate-panel/applets/
ls -l /usr/share/dbus-1/services/
ls -l /usr/share/mate-applet-nbfc/
ls -l /usr/share/icons/hicolor/*/apps/mate-applet-nbfc.png

# Fake nbfc CLI + stub daemon
install -m 755 /src/test/fake-nbfc /usr/local/bin/nbfc
export NBFC_TEST_SOCKET=/tmp/nbfc-test-stub.sock
export NBFC_TEST_FANS=2
python3 /src/test/nbfc-stub.py > /tmp/stub.log 2>&1 &
sleep 1

# X + session bus
Xvfb :99 -screen 0 1024x768x24 &
sleep 1
export DISPLAY=:99
eval "$(dbus-launch --sh-syntax)"

# Panel profile: one bottom panel with our applet
python3 /src/test/setup-panel-profile.py

mate-panel &
sleep 5

# The applet process should have been D-Bus-activated by the panel
pgrep -af mate-applet-nbfc || { echo "APPLET NOT RUNNING" >&2; exit 1; }

# Click the applet (bottom panel, leftmost object) -> popup
scrot /artifacts/panel.png
xdotool mousemove 20 748 click 1
sleep 1
scrot /artifacts/popup.png

# Opening the popup must have produced a status request at the stub
grep -q "request:" /tmp/stub.log || { echo "NO STATUS REQUEST — popup never opened" >&2; exit 1; }

echo "--- stub log ---"
cat /tmp/stub.log