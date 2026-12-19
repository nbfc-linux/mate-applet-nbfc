#!/bin/sh
# Run the full applet test in a disposable Debian trixie container.
set -e
cd "$(dirname "$0")/.."
mkdir -p test-artifacts
rm -f test-artifacts/*.png
podman run --rm \
    -v "$PWD":/src:ro \
    -v "$PWD/test-artifacts":/artifacts \
    debian:trixie bash -e /src/test/inside-container.sh

# Host-side screenshot assertions
python3 - <<'EOF'
from PIL import Image

panel = Image.open("test-artifacts/panel.png").convert("RGB")
popup = Image.open("test-artifacts/popup.png").convert("RGB")
pp, pu = panel.load(), popup.load()
w, h = panel.size

white = sum(1 for y in range(h) for x in range(w) if pp[x, y] == (255, 255, 255))
diff = sum(1 for y in range(h) for x in range(w) if pp[x, y] != pu[x, y])
print(f"white icon pixels in panel.png: {white}")
print(f"pixels changed by the click:    {diff}")
assert white > 0, "no icon rendered in the panel"
assert diff > 500, "the click changed nothing on screen"
print("screenshot assertions OK")
EOF