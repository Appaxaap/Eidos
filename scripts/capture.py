#!/usr/bin/python3
"""Take a screenshot through KWin's own ScreenShot2 D-Bus API.

Usage:
    capture.py screen <out.png> [screen-name]
    capture.py window <out.png>
    capture.py area   <out.png> <x> <y> <w> <h>

Writes a PNG and exits 0, or prints a reason and exits 1.
"""
import os
import select
import struct
import sys
import threading
import zlib

from gi.repository import Gio, GLib

BUS_NAME = "org.kde.KWin.ScreenShot2"
OBJECT = "/org/kde/KWin/ScreenShot2"
IFACE = "org.kde.KWin.ScreenShot2"

# QImage::Format values KWin can hand back.
FOUR_BYTE = {16, 17, 18, 4, 5, 6}   # RGBX8888, RGBA8888(_Premultiplied), RGB32, ARGB32(_Premultiplied)
THREE_BYTE = {13}                    # RGB888


def write_png(path, width, height, rows):
    """rows: list of bytes, each width*3 bytes of RGB."""
    raw = b"".join(b"\x00" + r for r in rows)

    def chunk(tag, data):
        return (struct.pack(">I", len(data)) + tag + data
                + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF))

    png = b"\x89PNG\r\n\x1a\n"
    png += chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(raw, 6))
    png += chunk(b"IEND", b"")
    with open(path, "wb") as handle:
        handle.write(png)


def to_rgb(data, width, height, stride, fmt):
    rows = []
    for y in range(height):
        line = data[y * stride: y * stride + width * 4]
        if fmt in THREE_BYTE:
            rows.append(bytes(line[:width * 3]))
        elif fmt in FOUR_BYTE:
            out = bytearray(width * 3)
            out[0::3] = line[0::4]
            out[1::3] = line[1::4]
            out[2::3] = line[2::4]
            rows.append(bytes(out))
        else:
            raise SystemExit(f"unsupported image format {fmt}")
    return rows


def capture(method, args, out):
    bus = Gio.bus_get_sync(Gio.BusType.SESSION)
    read_fd, write_fd = os.pipe()
    fdlist = Gio.UnixFDList.new()
    index = fdlist.append(write_fd)
    chunks = []
    error = []
    wanted = [0]          # set once KWin tells us how many bytes to expect

    def reader():
        idle = 0
        try:
            while True:
                if wanted[0] and sum(len(c) for c in chunks) >= wanted[0]:
                    break
                ready, _, _ = select.select([read_fd], [], [], 0.2)
                if not ready:
                    idle += 1
                    # KWin never closes its end of the pipe, so give up after a
                    # second of silence once we know how much to expect.
                    if wanted[0] and idle >= 5:
                        break
                    continue
                idle = 0
                block = os.read(read_fd, 1 << 20)
                if not block:
                    break
                chunks.append(block)
        except OSError as exc:
            error.append(exc)

    thread = threading.Thread(target=reader, daemon=True)
    thread.start()
    try:
        ret, _ = bus.call_with_unix_fd_list_sync(
            BUS_NAME, OBJECT, IFACE, method,
            GLib.Variant(args[0], args[1] + (index,)),
            None, 0, -1, fdlist, None)
    except GLib.Error as exc:
        os.close(write_fd)
        os.close(read_fd)
        print(f"KWin refused {method}: {exc.message}", file=sys.stderr)
        return 1
    os.close(write_fd)
    results = ret.unpack()[0]
    # KWin does not always close its end of the pipe, so stop at the byte count
    # it reported rather than waiting for EOF.
    wanted[0] = int(results.get("stride", 0)) * int(results.get("height", 0))
    thread.join(timeout=20)
    os.close(read_fd)
    if error:
        print(f"pipe read failed: {error[0]}", file=sys.stderr)
        return 1
    data = b"".join(chunks)
    width = int(results.get("width", 0))
    height = int(results.get("height", 0))
    stride = int(results.get("stride", 0))
    fmt = int(results.get("format", 0))
    if not width or not height or not data:
        print(f"KWin returned no picture ({results})", file=sys.stderr)
        return 1
    if len(data) < stride * height:
        print(f"short read: {len(data)} of {stride * height} bytes", file=sys.stderr)
        return 1
    write_png(out, width, height, to_rgb(data, width, height, stride, fmt))
    return 0


def main():
    if len(sys.argv) < 3:
        print(__doc__, file=sys.stderr)
        return 2
    mode, out = sys.argv[1], sys.argv[2]
    if mode == "screen":
        name = sys.argv[3] if len(sys.argv) > 3 else ""
        if not name:
            name = os.popen("qdbus6 org.kde.KWin /KWin org.kde.KWin.activeOutputName").read().strip()
        if not name:
            print("no active output name", file=sys.stderr)
            return 1
        return capture("CaptureScreen", ("(sa{sv}h)", (name, {})), out)
    if mode == "window":
        return capture("CaptureActiveWindow", ("(a{sv}h)", ({},)), out)
    if mode == "area":
        if len(sys.argv) < 7:
            print("area needs x y w h", file=sys.stderr)
            return 2
        x, y, w, h = (int(v) for v in sys.argv[3:7])
        return capture("CaptureArea", ("(iiiia{sv}h)", (x, y, w, h, {})), out)
    print(f"unknown mode {mode}", file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.exit(main())
