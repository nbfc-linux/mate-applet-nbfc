#!/usr/bin/env python3
"""Generate the applet icons: tray.ico + hicolor PNGs.

White three-blade fan on a transparent background, matching the
nbfc-xfce4-tray family look. Everything is rendered at 4x and downscaled
(LANCZOS) so edges stay smooth at small sizes.
"""
import math
import os
import struct
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)

SS = 4  # supersampling factor

ICO_SIZES = [16, 32, 48, 64, 128, 256]
PNG_SIZES = [16, 24, 32, 48]


def blade_polygon(cx, cy, angle, r0, r1, half_width, steps=64):
    """One fan blade: a leaf/petal shape from r0 to r1 around `angle`.

    The centreline sweeps outward (angular offset grows with radius), which
    gives the blades their curved, turbine-like look.
    """
    pts = []
    for edge in (1, -1):
        rng = range(steps + 1) if edge == 1 else range(steps, -1, -1)
        for i in rng:
            t = i / steps
            r = r0 + (r1 - r0) * t
            w = half_width * math.sin(math.pi * t)  # 0 at both ends
            a = angle + 0.4 * t                     # sweep grows outward
            x = cx + r * math.cos(a)
            y = cy + r * math.sin(a)
            # perpendicular offset for the blade width
            px, py = -math.sin(a), math.cos(a)
            pts.append((x + edge * px * w, y + edge * py * w))
    return pts


def render(size):
    s = size * SS
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    cx = cy = s / 2
    r0 = s * 0.10   # blade start (hub edge)
    r1 = s * 0.46   # blade tip
    half = s * 0.14  # blade half-width

    for k in range(3):
        angle = -math.pi / 2 + k * 2 * math.pi / 3  # first blade points up
        draw.polygon(blade_polygon(cx, cy, angle, r0, r1, half),
                     fill=(255, 255, 255, 255))

    hr = s * 0.14  # hub
    draw.ellipse([cx - hr, cy - hr, cx + hr, cy + hr],
                 fill=(255, 255, 255, 255))

    return img.resize((size, size), Image.LANCZOS)


def save_ico(path, images):
    """Pack RGBA images into a multi-size ICO with BMP (32bpp) entries."""
    entries = b""
    data = b""
    offset = 6 + 16 * len(images)
    for im in images:
        w, h = im.size
        pixels = im.tobytes("raw", "BGRA")
        # bottom-up rows
        row = w * 4
        rows = b""
        for y in range(h - 1, -1, -1):
            rows += pixels[y * row:(y + 1) * row]
        # AND mask: 1bpp, all zero (alpha carries transparency), rows padded to 4 bytes
        mask_row = ((w + 31) // 32) * 4
        mask = b"\x00" * (mask_row * h)
        header = struct.pack("<IiiHHIIiiII", 40, w, h * 2, 1, 32, 0, 0, 0, 0, 0, 0)
        blob = header + rows + mask
        entries += struct.pack("<BBBBHHII", w % 256, h % 256, 0, 0, 1, 32, len(blob), offset)
        data += blob
        offset += len(blob)
    header = struct.pack("<HHH", 0, 1, len(images))
    with open(path, "wb") as f:
        f.write(header + entries + data)


def main():
    ico_images = [render(s) for s in ICO_SIZES]
    save_ico(os.path.join(ROOT, "tray.ico"), ico_images)
    print("wrote tray.ico:", ICO_SIZES)

    render(256).save(os.path.join(ROOT, "tray.png"))
    print("wrote tray.png")

    for s in PNG_SIZES:
        d = os.path.join(ROOT, "icons", f"{s}x{s}", "apps")
        os.makedirs(d, exist_ok=True)
        render(s).save(os.path.join(d, "mate-applet-nbfc.png"))
        print(f"wrote icons/{s}x{s}/apps/mate-applet-nbfc.png")


if __name__ == "__main__":
    main()