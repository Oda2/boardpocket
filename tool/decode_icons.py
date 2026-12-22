#!/usr/bin/env python3
"""Decode every *.png.b64 in the repo back to its PNG.

Only needed for packages generated with generate_icons.py --b64
(binary cannot go through the GitHub API push); committed icons
are plain PNGs since P3-04. After merging such a package, run:
    python3 tool/decode_icons.py
then commit the decoded PNGs. Regenerating from scratch instead:
    python3 tool/generate_icons.py
"""
import base64
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def main():
    count = 0
    for b64_path in sorted(ROOT.rglob("*.png.b64")):
        if "build" in b64_path.parts:
            continue
        # Android res/ cannot hold .b64 files (AAPT compiles everything
        # under res/), so those travel mirrored under tool/icon-b64/.
        mirror = ROOT / "tool" / "icon-b64"
        if mirror in b64_path.parents:
            png_path = ROOT / b64_path.relative_to(mirror)
            png_path = Path(str(png_path)[: -len(".b64")])
            png_path.parent.mkdir(parents=True, exist_ok=True)
        else:
            png_path = Path(str(b64_path)[: -len(".b64")])
        png_path.write_bytes(base64.b64decode(b64_path.read_text()))
        print(png_path.relative_to(ROOT))
        count += 1
    print(f"{count} icons decoded")


if __name__ == "__main__":
    main()
