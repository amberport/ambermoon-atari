#!/usr/bin/env python3
"""snow.py -- the logo in winter for AMBERCFG.PRG: a night picture with the
Ambermoon logo in white, a moon, fir trees, a little snow on the letters and
a small snowed-in house with a light in its window.  logo.py calls it with the logo's silhouette and
appends the result to build/ambercfg_logo.bin; everything but the logo is
drawn here.

    python3 tools/ambercfg/snow.py LOGO.BIN OUT.PNG    the picture four times
                                                       as large, to look at
                                                       (needs Pillow)
"""
import math
import struct
import sys

W, H = 272, 54              # the whole picture, 17 words a line
CUT_X, CUT_W = 64, 144      # the part of it where the columns are drawn
                            # twice (ST medium): words 4 to 12
LOGO_X, LOGO_Y = 71, 9      # the logo in it
GLOW_W, GLOW_H = 16, 5      # the window's own plane, its first pixel at
                            # the window's upper left corner

# The house: # white, b black, y the lit window (white, yellow on screens
# with sixteen colours or more), . nothing.
HOUSE_X, HOUSE_Y = 172, 36
HOUSE = """
......................####......
........#########.....#bb#......
......#############...#bb#......
....#################.#bb#......
...######################b#.....
..###########################...
.##############################.
.###bb####bbb#####bb####bbb####.
..#bbbbbbbbbbbbbbbbbbbbbbbbbb#..
...#bbyyybyyybbbbbbb#####bbb#...
...#bbyyybyyybbbbbbb#bbb#bbb#...
...#bbbbbbbbbbbbbbbb#bbb#bbb#...
...#bbyyybyyybbbbbbb#b#b#bbb#...
...#bbyyybyyybbbbbbb#bbb#bbb#...
"""
WINDOW_X, WINDOW_Y = HOUSE_X + 6, HOUSE_Y + 9      # GLOW_X, GLOW_Y in
                                                    # AMBERCFG.S

STARS = ((8, 6), (30, 3), (52, 9), (62, 20), (110, 4), (131, 7), (152, 3),
         (176, 6), (196, 3), (206, 12), (214, 26), (222, 6), (264, 30),
         (262, 5), (44, 22), (3, 24), (228, 33), (268, 14))
TREES = ((16, 8, 44), (38, 20, 33), (54, 30, 23), (230, 36, 17), (252, 26, 27))
MOON = (241, 15, 11)


def grid(w=W, h=H):
    return [[0] * w for _ in range(h)]


def ground(x):
    """-> the snow's first line at column x."""
    return int(round(50.5 + 1.3 * math.sin(x / 23.0) + 0.8 * math.sin(x / 9.0 + 1)))


def tree(scene, solid, cx, top, height):
    """A fir: three tiers, their lower rims white with snow, dots between."""
    tiers = 3
    for t in range(tiers):
        y0 = top + t * height // (tiers + 1)
        y1 = top + (t + 2) * height // (tiers + 1) - 1
        for y in range(y0, min(y1, H - 1) + 1):
            half = (y - y0) * (t + 2) * height // (9 * (y1 - y0 + 1)) + 0
            for x in range(cx - half, cx + half + 1):
                if not 0 <= x < W:
                    continue
                edge = abs(x - cx) >= half - 1 or y >= y1 - 1 - (x % 3 == 0)
                scene[y][x] = 1 if edge or (x + 2 * y) % 5 == 0 else 0
                solid[y][x] = 1 if edge else 0


def picture(logo):
    """logo: rows of 0/1 -> (scene, solid, glow): scene the white pixels,
    solid what falling snow stays on, glow the lit window (GLOW_W x
    GLOW_H)."""
    scene, solid = grid(), grid()
    glow = grid(GLOW_W, GLOW_H)
    for x, y in STARS:
        scene[y][x] = 1
    mx, my, r = MOON
    for y in range(my - r, my + r + 1):
        for x in range(mx - r, mx + r + 1):
            if (x - mx) ** 2 + (y - my) ** 2 <= r * r + 2 and \
                    (x - mx + 5) ** 2 + (y - my + 3) ** 2 > (r - 1) ** 2:
                scene[y][x] = 1
    for t in TREES:
        tree(scene, solid, *t)
    lw, lh = len(logo[0]), len(logo)
    for y in range(lh):
        for x in range(lw):
            if logo[y][x]:
                scene[LOGO_Y + y][LOGO_X + x] = solid[LOGO_Y + y][LOGO_X + x] = 1
    # A little snow on the letters: one pixel on every level piece of their
    # upper edge under the open sky, its ends left out.
    def top(x, y):
        return logo[y][x] and not any(logo[k][x] for k in range(y))
    for y in range(1, 26):
        x = 0
        while x < lw:
            n = 0
            while x + n < lw and top(x + n, y):
                n += 1
            if n >= 4:
                for i in range(1, n - 1):
                    scene[LOGO_Y + y - 1][LOGO_X + x + i] = 1
                    solid[LOGO_Y + y - 1][LOGO_X + x + i] = 1
            x += max(n, 1)
    for x in range(W):
        for y in range(ground(x), H):
            scene[y][x] = solid[y][x] = 1
    for dy, line in enumerate(HOUSE.strip().split("\n")):
        for dx, c in enumerate(line):
            if c == ".":
                continue
            x, y = HOUSE_X + dx, HOUSE_Y + dy
            scene[y][x] = 0 if c == "b" else 1
            solid[y][x] = 1 if c == "#" else 0
            if c == "y":
                glow[y - WINDOW_Y][x - WINDOW_X] = 1
    return scene, solid, glow


def words(rows):
    out = bytearray()
    for r in rows:
        for i in range(0, len(r), 16):
            v = 0
            for b in r[i:i + 16]:
                v = v << 1 | b
            out += struct.pack(">H", v)
    return bytes(out)


def binary(logo):
    """-> what AMBERCFG.S expects behind the logo: width, height, scene,
    solid, the lit window."""
    scene, solid, glow = picture(logo)
    return struct.pack(">2H", W, H) + words(scene) + words(solid) + words(glow)


def main():
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    from PIL import Image
    b = open(sys.argv[1], "rb").read()
    w, h, n = struct.unpack(">3H", b[:6])
    logo = [[b[6 + y * n * 2 + (x >> 3)] >> (7 - (x & 7)) & 1 for x in range(w)]
            for y in range(h)]
    scene, solid, glow = picture(logo)
    im = Image.new("RGB", (W, H))
    for y in range(H):
        for x in range(W):
            c = (255, 255, 255) if scene[y][x] else (0, 0, 0)
            if 0 <= y - WINDOW_Y < GLOW_H and 0 <= x - WINDOW_X < GLOW_W \
                    and glow[y - WINDOW_Y][x - WINDOW_X]:
                c = (255, 255, 0)
            im.putpixel((x, y), c)
    im.resize((W * 4, H * 4), Image.NEAREST).save(sys.argv[2])


if __name__ == "__main__":
    main()
