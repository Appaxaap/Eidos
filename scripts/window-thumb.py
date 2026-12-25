#!/usr/bin/python3
"""Small preview pictures of windows, for the dock's hover previews.

Usage:
    window-thumb.py <out-dir> <window-id>...

Each window id is KWin's internalId, e.g. {0babd4de-...}. For every window that
KWin hands back, writes <out-dir>/<id without braces>.png, at most MAX_W pixels
wide, and prints "ok <id>". Minimized windows still come back with their last
frame. Uses KWin's ScreenShot2 CaptureWindow through capture.py.
"""
import math
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import capture as cap  # noqa: E402

MAX_W = 480
VALID = re.compile(r"^\{[0-9a-f-]+\}$")

_full_png = cap.write_png
_size = {}


def small_rgb(data, width, height, stride, fmt):
    """Like capture.to_rgb, but keeps only every step-th pixel and row."""
    step = max(1, math.ceil(width / MAX_W))
    out_w = len(range(0, width, step))
    rows = []
    for y in range(0, height, step):
        line = data[y * stride: y * stride + width * 4]
        out = bytearray(out_w * 3)
        if fmt in cap.THREE_BYTE:
            px = 3
        elif fmt in cap.FOUR_BYTE:
            px = 4
        else:
            raise SystemExit(f"unsupported image format {fmt}")
        out[0::3] = line[0::px * step][:out_w]
        out[1::3] = line[1::px * step][:out_w]
        out[2::3] = line[2::px * step][:out_w]
        rows.append(bytes(out))
    _size["w"], _size["h"] = out_w, len(rows)
    return rows


def small_png(path, _width, _height, rows):
    _full_png(path, _size["w"], _size["h"], rows)


cap.to_rgb = small_rgb
cap.write_png = small_png


def main():
    if len(sys.argv) < 3:
        print(__doc__, file=sys.stderr)
        return 2
    out_dir = sys.argv[1]
    os.makedirs(out_dir, exist_ok=True)
    failed = 0
    for wid in sys.argv[2:]:
        if not VALID.match(wid):
            failed += 1
            continue
        name = wid.strip("{}")
        final = os.path.join(out_dir, name + ".png")
        tmp = final + ".part"
        if cap.capture("CaptureWindow", ("(sa{sv}h)", (wid, {})), tmp) == 0:
            # Rename so the dock never loads a half-written picture.
            os.replace(tmp, final)
            print("ok " + wid, flush=True)
        else:
            failed += 1
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
