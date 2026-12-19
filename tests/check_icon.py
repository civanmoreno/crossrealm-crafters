#!/usr/bin/env python3
"""Checks that Media/icon.tga is a valid 64x64 32-bit TGA with real transparency and that every
texture path in the addon points to it.  Usage: python3 -I tests/check_icon.py <addon folder> [preview.png]"""
import re
import struct
import sys
import zlib

addon = sys.argv[1]
tga = open(addon + "/Media/icon.tga", "rb").read()
idlen, cmap, itype, _, _, _, _, _, w, h, bpp, desc = struct.unpack("<BBBHHBHHHHBB", tga[:18])
ok = True


def check(cond, msg):
    global ok
    print(("OK   " if cond else "FAIL ") + msg)
    ok = ok and cond


check(itype == 2 and cmap == 0, "TGA uncompressed true colour")
check((w, h) == (64, 64), "size 64x64 (%dx%d)" % (w, h))
check(bpp == 32 and (desc & 0x0f) == 8, "32 bpp with 8 alpha bits")
body = tga[18 + idlen:]
check(len(body) == w * h * 4, "pixel data complete (%d bytes)" % len(body))
alpha = body[3::4]
check(alpha[0] == 0 and alpha[-1] == 0, "corners transparent")
check(alpha[(32 * 64 + 32)] == 255, "centre opaque")
check(len(set(alpha)) > 10, "soft anti-aliased edge")

paths = {
    "Minimap.lua": r'ICON = "([^"]+)"',
    "UI.lua": r'ADDON_ICON = "([^"]+)"',
    "CrossRealmCrafters.toc": r"## IconTexture: (\S+)",
}
want = r"Interface\AddOns\CrossRealmCrafters\Media\icon.tga"
for name, rx in paths.items():
    m = re.search(rx, open(addon + "/" + name, encoding="utf-8").read())
    p = m.group(1).replace("\\\\", "\\") if m else None
    check(p == want, "%s -> %s" % (name, p))
src = open(addon + "/UI.lua", encoding="utf-8").read() + open(addon + "/Minimap.lua", encoding="utf-8").read()
check("Trade_BlackSmithing" not in src, "no leftover game blacksmithing icon")

if len(sys.argv) > 2:  # 256x256 preview over a grey background
    S = 4
    rows = []
    for y in range(h * S):
        row = bytearray([0])
        for x in range(w * S):
            i = ((y // S) * w + x // S) * 4
            b, g, r, a = body[i:i + 4]
            for c in (r, g, b):
                row.append((c * a + 90 * (255 - a)) // 255)
        rows.append(bytes(row))
    def ch(t, d):
        c = struct.pack(">I", len(d)) + t + d
        return c + struct.pack(">I", zlib.crc32(t + d) & 0xffffffff)
    png = (b"\x89PNG\r\n\x1a\n" + ch(b"IHDR", struct.pack(">IIBBBBB", w * S, h * S, 8, 2, 0, 0, 0))
           + ch(b"IDAT", zlib.compress(b"".join(rows))) + ch(b"IEND", b""))
    open(sys.argv[2], "wb").write(png)
sys.exit(0 if ok else 1)
