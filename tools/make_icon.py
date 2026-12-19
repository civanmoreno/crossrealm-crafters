#!/usr/bin/env python3
"""Generates the CrossRealm Crafters icon (pure Python, no Pillow needed).

Design: a round badge. Gold anvil (the crafter) inside a ring made of two
halves, teal on the left and violet on the right (two realms), joined at the
top and bottom by gold diamonds (the bridge / portal).

Outputs:
  CrossRealmCrafters/Media/icon.tga   64x64, 32-bit uncompressed with alpha
  <png path> (optional)               400x400 PNG, for the CurseForge logo

Usage: python3 -I tools/make_icon.py [path/to/logo-400.png]
"""
import math
import os
import struct
import sys
import zlib

GOLD = (236, 192, 92)
GOLD_HI = (255, 228, 150)
GOLD_LO = (190, 140, 52)
TEAL = (38, 214, 200)
VIOLET = (176, 92, 244)
NAVY_IN = (30, 34, 66)
NAVY_OUT = (12, 13, 28)

# anvil outline (x, y) in unit coordinates, shifted up a bit to centre it
_ANVIL = [(.23, .43), (.33, .405), (.735, .405), (.735, .475), (.63, .50),
          (.605, .60), (.685, .64), (.685, .695), (.315, .695), (.315, .64),
          (.395, .60), (.395, .505), (.33, .495)]
ANVIL = [(x, y - 0.045) for x, y in _ANVIL]
ANVIL_TOP = 0.405 - 0.045 + 0.038     # lighter strip along the top face


def inside(poly, x, y):
    c = False
    j = len(poly) - 1
    for i in range(len(poly)):
        xi, yi = poly[i]
        xj, yj = poly[j]
        if (yi > y) != (yj > y) and x < (xj - xi) * (y - yi) / (yj - yi) + xi:
            c = not c
        j = i
    return c


def mix(a, b, t):
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))


def colour_at(u, v):
    """RGB tuple or None (transparent) for a point of the unit square."""
    dx, dy = u - .5, v - .5
    d = math.hypot(dx, dy)
    if d > .47:
        return None
    if d > .425:                                   # outer gold rim
        return mix(GOLD_HI, GOLD_LO, (v - .03) / .94)
    base = mix(NAVY_IN, NAVY_OUT, min(1.0, d / .43))
    if .315 < d <= .385:                           # the two realms
        if abs(dx) < .035 and abs(dy) > .25:       # diamonds = bridge
            return GOLD_HI
        if abs(dx) < .02:                          # small gap at top/bottom
            return base
        side = TEAL if dx < 0 else VIOLET
        return mix(side, (255, 255, 255), .30 * (1 - abs(dy) / .39))
    if .385 < d <= .40:                            # soft dark line outside the ring
        return mix(base, (0, 0, 0), .4)
    if inside(ANVIL, u, v):
        return GOLD_HI if v < ANVIL_TOP else mix(GOLD, GOLD_LO, (v - ANVIL_TOP) / .27)
    return base


def render(size, ss):
    """size x size RGBA bytes (rows top to bottom, not premultiplied)."""
    out = bytearray()
    n = ss * ss
    for py in range(size):
        for px in range(size):
            r = g = b = cov = 0
            for sy in range(ss):
                for sx in range(ss):
                    c = colour_at((px + (sx + .5) / ss) / size, (py + (sy + .5) / ss) / size)
                    if c:
                        r += c[0]; g += c[1]; b += c[2]; cov += 1
            if cov:
                out += bytes((round(r / cov), round(g / cov), round(b / cov), round(255 * cov / n)))
            else:
                out += bytes((0, 0, 0, 0))
    return bytes(out)


def write_tga(path, size, rgba):
    px = bytearray()
    for i in range(0, len(rgba), 4):
        px += bytes((rgba[i + 2], rgba[i + 1], rgba[i], rgba[i + 3]))   # BGRA
    # type 2 = uncompressed true colour, 32 bpp, descriptor 0x28 = 8 alpha bits + top-left origin
    head = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, size, size, 32, 0x28)
    with open(path, "wb") as f:
        f.write(head + bytes(px))


def write_png(path, size, rgba):
    raw = b"".join(b"\x00" + rgba[y * size * 4:(y + 1) * size * 4] for y in range(size))

    def chunk(tag, data):
        c = struct.pack(">I", len(data)) + tag + data
        return c + struct.pack(">I", zlib.crc32(tag + data) & 0xffffffff)

    png = (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", size, size, 8, 6, 0, 0, 0))
           + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))
    with open(path, "wb") as f:
        f.write(png)


if __name__ == "__main__":
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    media = os.path.join(root, "CrossRealmCrafters", "Media")
    os.makedirs(media, exist_ok=True)
    write_tga(os.path.join(media, "icon.tga"), 64, render(64, 8))
    print("wrote", os.path.join(media, "icon.tga"))
    if len(sys.argv) > 1:
        write_png(sys.argv[1], 400, render(400, 3))
        print("wrote", sys.argv[1])
