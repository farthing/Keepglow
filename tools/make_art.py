"""Draws Keepglow's icon into Keepglow\\Media\\Icon.blp (and, with --logo, media\\logo.png).

An action button lit by a gold glow, in the colours of Keepnet's, Keepbag's and KeepBug's
icons. The way of drawing and the BLP writer are KeepBug's tools\\make_art.py (same author, MIT).
"""
import math
import pathlib
import struct
import sys
import zlib

ROOT = pathlib.Path(__file__).resolve().parent.parent
MEDIA = ROOT / "Keepglow" / "Media"
SAMPLES = 4

# Keepnet's icon colours (Keepnet\tools\make_art.py), as Keepbag's icon has them
WATER_TOP, WATER_BOTTOM = (0x1D, 0x38, 0x50), (0x0A, 0x11, 0x18)
CYAN = (0x4F, 0xC3, 0xF7)
RIM = (0xD8, 0xF1, 0xFD)
DEEP = (0x0C, 0x1A, 0x26)
GOLD = (0xFF, 0xD1, 0x00)
# Caught: the blue's place taken by a red of the same strength
RED = (0xF7, 0x4F, 0x4F)


def box(x, y, half, corner):
    """How far a point is outside a rounded square round the middle (negative inside)."""
    dx, dy = abs(x - 0.5) - half + corner, abs(y - 0.5) - half + corner
    return math.hypot(max(dx, 0), max(dy, 0)) + min(max(dx, dy), 0) - corner


BOLT = [(0.56, 0.27), (0.37, 0.54), (0.49, 0.54), (0.43, 0.74), (0.64, 0.45), (0.51, 0.45)]


def inside(x, y, points):
    hit, j = False, len(points) - 1
    for i, (xi, yi) in enumerate(points):
        xj, yj = points[j]
        if (yi > y) != (yj > y) and x < (xj - xi) * (y - yi) / (yj - yi) + xi:
            hit = not hit
        j = i
    return hit


def icon(_=False):
    def shade(x, y):
        out = box(x, y, 0.30, 0.07)
        if out <= -0.045:
            if inside(x, y, BOLT):
                return RIM
            light = max(0, 1 - math.hypot(x - 0.5, y - 0.45) / 0.45)
            return tuple(DEEP[i] + (CYAN[i] - DEEP[i]) * 0.75 * light for i in range(3))
        if out <= 0:
            return GOLD
        back = [WATER_TOP[i] + (WATER_BOTTOM[i] - WATER_TOP[i]) * y for i in range(3)]
        glow = max(0, 1 - out / 0.20) ** 1.6
        return tuple(back[i] + (GOLD[i] - back[i]) * glow for i in range(3))
    return shade


def render(shade, size):
    """Rows of (r, g, b) in 0..255, top row first."""
    rows = []
    for py in range(size):
        row = []
        for px in range(size):
            total = [0.0, 0.0, 0.0]
            for sy in range(SAMPLES):
                for sx in range(SAMPLES):
                    colour = shade((px + (sx + 0.5) / SAMPLES) / size, (py + (sy + 0.5) / SAMPLES) / size)
                    for i in range(3):
                        total[i] += colour[i]
            row.append(tuple(round(value / (SAMPLES * SAMPLES)) for value in total))
        rows.append(row)
    return rows


def write_tga(path, rows):
    """32-bit TGA, not compressed, top row first: every version of the game reads it."""
    size = len(rows)
    data = bytearray(struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, size, size, 32, 0x28))
    for row in rows:
        for r, g, b in row:
            data += bytes((b, g, r, 255))
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(bytes(data))


def write_png(path, rows):
    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data) & 0xffffffff)
    size = len(rows)
    raw = bytearray()
    for row in rows:
        raw.append(0)
        for r, g, b in row:
            raw += bytes((r, g, b))
    head = struct.pack(">IIBBBBB", size, size, 8, 2, 0, 0, 0)
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", head)
                     + chunk(b"IDAT", zlib.compress(bytes(raw), 9)) + chunk(b"IEND", b""))


# ------------------------------------------------------------------------------- the icon file
# The icon is a BLP, the game's own picture format, since 0.3.1, because a BLP carries
# smaller copies of itself (128, 64, 32 ... 1 dots across) and the game draws from the copy
# nearest the size on screen. A TGA has only the one size, and the game makes it smaller by
# picking dots, not averaging them: slanted lines come out in stair-steps, the more so the
# larger the file. Every copy here is averaged down from one large drawing (ICON_MASTER), so
# each is as smooth as its size allows. (Found by drawing the icon at 64 to 768 dots and
# modelling the game's drawing of each; the owner picked the averaged one: "that looks the
# best".) The layout is the plain one other addons' pictures use: "BLP2", type 1, colour kind 3
# (blue, green, red, alpha bytes, nothing packed), 8 bits of alpha, the copies one after
# another from byte 1172. The same code in Keepnet, Keepbag and KeepBug: same author.
ICON_MASTER = 512  # the drawing every copy is averaged from
ICON_BASE = 128    # the largest copy in the file


def shrink(rows, size):
    """`rows` of (red, green, blue, alpha) in 0..255, averaged down to `size` dots across."""
    step = len(rows) // size
    out = []
    for top in range(0, size * step, step):
        line = []
        for left in range(0, size * step, step):
            red = green = blue = alpha = 0.0
            for y in range(top, top + step):
                row = rows[y]
                for x in range(left, left + step):
                    r, g, b, a = row[x]
                    red += r * a
                    green += g * a
                    blue += b * a
                    alpha += a
            if alpha > 0:
                red, green, blue = red / alpha, green / alpha, blue / alpha
            line.append((round(red), round(green), round(blue), round(alpha / (step * step))))
        out.append(line)
    return out


def write_blp(path, rows, base=ICON_BASE):
    """Writes `rows` (red, green, blue, alpha in 0..255, top row first, a power of two across)
    as a BLP whose largest copy is `base` dots across, with every smaller copy down to 1."""
    copies = []
    size = base
    while size >= 1:
        body = bytearray()
        for row in shrink(rows, size):
            for red, green, blue, alpha in row:
                body += bytes((blue, green, red, alpha))
        copies.append(bytes(body))
        size //= 2
    offsets, sizes, place = [0] * 16, [0] * 16, 1172
    for index, body in enumerate(copies):
        offsets[index], sizes[index] = place, len(body)
        place += len(body)
    header = b"BLP2" + struct.pack("<I4BII", 1, 3, 8, 8, 1, base, base)
    header += struct.pack("<16I", *offsets) + struct.pack("<16I", *sizes) + bytes(1024)
    path.write_bytes(header + b"".join(copies))
    print("wrote", path, base, "x", base, "and", len(copies) - 1, "smaller copies,", place, "bytes")


def main():
    if "--logo" in sys.argv:
        write_png(ROOT / "media" / "logo.png", render(icon(False), 400))
        print("wrote", ROOT / "media" / "logo.png")
        return
    if "--preview" in sys.argv:
        out = pathlib.Path(sys.argv[sys.argv.index("--preview") + 1])
        for name, caught in (("Icon", False),):
            for size in (256, 18):
                write_png(out / f"{name}-{size}.png", render(icon(caught), size))
                print("wrote", out / f"{name}-{size}.png")
        return
    for name, caught in (("Icon", False),):
        master = [[tuple(pixel[:3]) + (pixel[3] if len(pixel) > 3 else 255,) for pixel in row]
                  for row in render(icon(caught), ICON_MASTER)]
        write_blp(MEDIA / f"{name}.blp", master)


if __name__ == "__main__":
    main()
