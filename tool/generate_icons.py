#!/usr/bin/env python3
"""Regenerate every app icon from the BrandLogo meeple drawing.

White meeple (same proportions as _MeeplePainter in
lib/core/components/app_header.dart) on terracotta #C05A2E.
Rendered at 4x and downscaled for clean edges.

Usage: python3 tool/generate_icons.py [--b64]   (needs Pillow)
Writes the PNGs only. Pass --b64 to also write .png.b64 siblings
for packages that cannot carry binary files (GitHub API push);
decode those with tool/decode_icons.py. Committed .png.b64
duplicates were removed in P3-04: the PNGs are the source.
"""
import base64
import sys
import json
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
TERRACOTTA = (0xC0, 0x5A, 0x2E, 255)
CREAM = (0xFF, 0xF9, 0xEE, 255)
SS = 4  # supersampling


def _quad(p0, p1, p2, steps=24):
    pts = []
    for i in range(steps + 1):
        t = i / steps
        x = (1 - t) ** 2 * p0[0] + 2 * (1 - t) * t * p1[0] + t**2 * p2[0]
        y = (1 - t) ** 2 * p0[1] + 2 * (1 - t) * t * p1[1] + t**2 * p2[1]
        pts.append((x, y))
    return pts


def draw_meeple(draw, box):
    """Meeple silhouette inside box=(x, y, w, h), BrandLogo proportions."""
    x, y, w, h = box

    def p(fx, fy):
        return (x + fx * w, y + fy * h)

    r = 0.16 * w
    cx, cy = p(0.5, 0.30)
    draw.ellipse([cx - r, cy - r, cx + r, cy + r], fill=CREAM)
    pts = [p(0.38, 0.44), p(0.20, 0.52)]
    pts += _quad(p(0.20, 0.52), p(0.14, 0.62), p(0.24, 0.66))
    pts += [p(0.32, 0.64), p(0.34, 0.84)]
    pts += _quad(p(0.34, 0.84), p(0.34, 0.90), p(0.42, 0.90))
    pts += [p(0.46, 0.90), p(0.50, 0.74), p(0.54, 0.90), p(0.58, 0.90)]
    pts += _quad(p(0.58, 0.90), p(0.66, 0.90), p(0.66, 0.84))
    pts += [p(0.68, 0.64), p(0.76, 0.66)]
    pts += _quad(p(0.76, 0.66), p(0.86, 0.62), p(0.80, 0.52))
    pts += [p(0.62, 0.44)]
    draw.polygon(pts, fill=CREAM)


def render(size, *, background=True, padding=0.10):
    """Icon of `size` px. padding = meeple inset fraction per side.
    background=False gives a transparent adaptive-icon foreground."""
    big = size * SS
    img = Image.new("RGBA", (big, big), TERRACOTTA if background else (0, 0, 0, 0))
    inset = big * padding
    draw_meeple(ImageDraw.Draw(img), (inset, inset, big - 2 * inset, big - 2 * inset))
    return img.resize((size, size), Image.LANCZOS)


WRITE_B64 = "--b64" in sys.argv


def save(img, rel):
    path = ROOT / rel
    path.parent.mkdir(parents=True, exist_ok=True)
    img.save(path, optimize=True)
    if not WRITE_B64:
        print(rel, img.size)
        return
    b64 = base64.b64encode(path.read_bytes()).decode()
    # AAPT compiles everything under android res/, so .b64 siblings of
    # res/ icons travel mirrored under tool/icon-b64/ instead.
    b64_path = Path(str(path) + ".b64")
    if "/res/" in rel:
        b64_path = ROOT / "tool" / "icon-b64" / (rel + ".b64")
        b64_path.parent.mkdir(parents=True, exist_ok=True)
    b64_path.write_text(
        "\n".join(b64[i : i + 76] for i in range(0, len(b64), 76)) + "\n"
    )
    print(rel, img.size)


def main():
    # Master / README
    save(render(1024), "assets/icon/ic_launcher.png")
    # Android legacy mipmaps
    for density, size in [
        ("mdpi", 48), ("hdpi", 72), ("xhdpi", 96),
        ("xxhdpi", 144), ("xxxhdpi", 192),
    ]:
        save(render(size), f"android/app/src/main/res/mipmap-{density}/ic_launcher.png")
        # Adaptive foreground is the vector in
        # res/drawable/ic_launcher_foreground.xml (text, travels in PRs);
        # PNG foregrounds only carried .b64 and broke the CI APK build.
    # iOS: every slot declared in Contents.json
    contents = json.loads(
        (ROOT / "ios/Runner/Assets.xcassets/AppIcon.appiconset/Contents.json")
        .read_text()
    )
    for entry in contents["images"]:
        w = float(entry["size"].split("x")[0])
        scale = float(entry["scale"].rstrip("x"))
        save(
            render(round(w * scale)).convert("RGB"),
            f"ios/Runner/Assets.xcassets/AppIcon.appiconset/{entry['filename']}",
        )
    # Web / PWA
    save(render(32), "web/favicon.png")
    save(render(192), "web/icons/Icon-192.png")
    save(render(512), "web/icons/Icon-512.png")
    save(render(192, padding=0.20), "web/icons/Icon-maskable-192.png")
    save(render(512, padding=0.20), "web/icons/Icon-maskable-512.png")


if __name__ == "__main__":
    main()
