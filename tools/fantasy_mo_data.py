#!/usr/bin/env python3
"""
fantasy_mo_data.py -- the graphics of the mono fantasy intro (FANTSYMO.TOS,
the SM124 in ST high), at build time (docs/12a section 11).

Reads what tools/fantasy_auszug.py wrote from Thalion's `Fantasy_intro` and
tables of `FAIRY.S`, through the readers of fantasy_st_data.py.  Writes to
build/mo_fantasy/, never into the repository, under the names the colour
ST's files have (FANTASY_ST.S and STARS_ST.S include them):

    fantasy_st_background.bin  Amiga rows 22..255, two rows of 80 bytes each,
                               1 = white; the screen shows the first 200, the
                               colour ST's picture with LOWER_BORDER=CLOSED
    fantasy_st_logo.bin        the "Fantasy" lettering, per row 13 groups
                               upper dots, 13 lower (a group: 16 points, a long)
    fantasy_st_fairy.bin       the fairy, 23 frames x 144 dot rows x 5 groups of
                               mask and dots (longs), unshifted, two dots in
    fantasy_st_data.i          incbins, sizes, fade masks, dust patterns
    fantasy_st_stars.i         the stars as code, one routine an image and shift

What it looks like (the user's choices, 2026-12-21, from Falcon Tempo's
probes; an Amiga point is always 2x2 dots):

    background     material hatching (mono_hatch.py)
    THALION        a layer of its own: strokes solid white, Thalion's gold to
                   red as line patterns in the seam beside them, a black rim
    Fantasy        Thalion's shading, error diffusion inside the letters only,
                   a white top edge, a black halo of three dots
    fairy          error diffusion inside her outline, lighter, a black rim
    stars, dust    white, drawn to the dot, a black rim

DEVIATION (goals 1 and 2) D3: precomputed graphics, black and white.
"""

import os
import sys

import fantasy_st_data as fd
import mono_hatch as mh

OUT = os.path.join(fd.BUILD, "mo_fantasy")
FIRST, ROWS = fd.FIRST, fd.ST_LINES     # 22, 234: the colour ST's buffers
W, H = 640, 2 * ROWS
THALION = (79, 134)                     # Amiga rows of the lettering
STROKES = {20, 21, 23, 30, 31}          # its bright colours
LETTER = 14                             # the logo: letters from this colour on
LOGO_X, LOGO_Y = 64, 146                # make_magic: background+8+146*200
FAIRY_DOT_ROWS = 2 * fd.FAIRY_ROWS + 2  # one row of rim above and below
FAIRY_GROUPS = 5                        # longs a row, all shifts fit
EIGHT = [(-1, 0), (1, 0), (0, -1), (0, 1), (1, 1), (-1, -1), (1, -1), (-1, 1)]


def quiet(v):
    """The picture's levels: darker than mono_hatch's, the stones around the
    crystal stay a hint, letters, fairy and stars stand out."""
    return min(1, max(0, (v - 0.085) / 0.78)) ** 0.9


# ---- pictures -------------------------------------------------------------

def bicubic2(rows):
    """Twice as wide and high (Catmull-Rom)."""
    def line(v):
        n, out = len(v), []
        for i in range(n):
            for k in ((-0.0234375, 0.2265625, 0.8671875, -0.0703125, 0),
                      (0, -0.0703125, 0.8671875, 0.2265625, -0.0234375)):
                out.append(sum(f * v[min(n - 1, max(0, i + j - 2))]
                               for j, f in enumerate(k) if f))
        return out
    rows = [line(r) for r in rows]
    return [list(c) for c in zip(*[line(c) for c in zip(*rows)])]


def soft(rows, r):
    """Two boxes of radius r each way."""
    for _ in range(2):
        for _ in range(2):
            rows = [mh._box(line, r) for line in rows]
        rows = [list(c) for c in zip(*rows)]
    return rows


def diffused(rows):
    """Error diffusion (Floyd and Steinberg, back and forth) -> 0/1."""
    m = [list(r) for r in rows]
    h, w = len(m), len(m[0])
    out = [[0] * w for _ in range(h)]
    for y in range(h):
        s = 1 if y % 2 == 0 else -1
        for x in range(w) if s == 1 else range(w - 1, -1, -1):
            n = 1 if m[y][x] >= 0.5 else 0
            out[y][x], e = n, m[y][x] - n
            for dx, dy, k in ((s, 0, 7), (-s, 1, 3), (0, 1, 5), (s, 1, 1)):
                if 0 <= x + dx < w and y + dy < h:
                    m[y + dy][x + dx] += e * k / 16
    return out


def smooth(points):
    """A set of Amiga points -> dots, the outer corners of diagonals cut
    (EPX)."""
    out = set()
    for x, y in points:
        a, b = (x, y - 1) in points, (x + 1, y) in points
        c, d = (x - 1, y) in points, (x, y + 1) in points
        keep = (a or c or not (d and b), a or b or not (c and d),
                d or c or not (a and b), d or b or not (a and c))
        for i, k in enumerate(keep):
            if k:
                out.add((2 * x + (i & 1), 2 * y + (i >> 1)))
    return out


def thalion(dots, bg):
    """The lettering THALION over the hatched picture."""
    rows = range(THALION[0] - FIRST, THALION[1] - FIRST)

    def at(x, y):
        return bg[y][x] if 0 <= x < 320 and 0 <= y < ROWS else 0
    points = [(x, y) for y in rows for x in range(320)]
    stroke = {p for p in points if at(*p) in STROKES}
    todo = list(stroke)                 # the blue-white top edge (16) with it
    while todo:
        x, y = todo.pop()
        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1):
                q = (x + dx, y + dy)
                if (q not in stroke and 79 <= q[1] + FIRST <= 96
                        and at(*q) == 16):
                    stroke.add(q)
                    todo.append(q)
    # dark red (29) is the stroke itself at the foot, else its smoothing
    stroke |= {(x, y) for x, y in points if at(x, y) == 29 and not any(
        (x + dx, y + dy) in stroke for dx, dy in EIGHT[:4])}
    body = smooth({p for p in points if p in stroke or at(*p) in (22, 29)})
    white = smooth(stroke)
    for x, y in body:
        for dx, dy in EIGHT:
            q = (x + dx, y + dy)
            if q not in body and 0 <= q[0] < W and 0 <= q[1] < H:
                dots[q[1]][q[0]] = 0
    top, foot = min(y for _, y in white), max(y for _, y in white)
    order = (0, 4, 2, 6, 1, 5, 3, 7)
    for x, y in body:
        v = 0.75 * (1 - (y - top) / (foot - top)) - 0.05
        dots[y][x] = int((x, y) in white or
                         v * 8 > order[(y + (4 if x & 1 else 0)) & 7] + 0.5)


def fantasy(dots, bg, g, base, light):
    """The lettering "Fantasy" over dots."""
    letters, shadow, same = {}, set(), {}
    for r in range(fd.LOGO_ROWS):
        o = base + r * fd.PLANES * fd.LOGO_WIDTH
        for x in range(8 * fd.LOGO_WIDTH):
            v = sum(1 << p for p in range(fd.PLANES)
                    if g[o + p * fd.LOGO_WIDTH + (x >> 3)] & 0x80 >> (x & 7))
            q = (LOGO_X + x, LOGO_Y - FIRST + r)
            if v != bg[q[1]][q[0]]:
                if v >= LETTER:
                    letters[q] = v
                else:
                    shadow.add(q)
            elif v >= LETTER:
                same[q] = v
    # where the letter has the colour of the crystal behind it (the t):
    # points between two letter points of their row belong to it
    for x, y in sorted(same):
        n = next((i for i in range(5) if (x + i, y) not in same), 0)
        if n and (x - 1, y) in letters and (x + n, y) in letters:
            letters.update({(x + i, y): same[(x + i, y)] for i in range(n)})
    for x, y in shadow:
        for k in range(4):
            dots[2 * y + (k >> 1)][2 * x + (k & 1)] = 0
    ink = smooth(set(letters))
    y0 = LOGO_Y - FIRST
    big = bicubic2([[light[letters[(x, y)]] if (x, y) in letters else 0
                     for x in range(320)] for y in range(y0, ROWS)])
    big = [[v + 1.5 * (v - s) for v, s in zip(a, b)]
           for a, b in zip(big, soft(big, 1))]
    tone = diffused([[min(1, max(0, 1.35 * v)) if (x, y + 2 * y0) in ink else 0
                      for x, v in enumerate(row)] for y, row in enumerate(big)])
    for x, y in ink:
        for dx in range(-3, 4):
            for dy in range(-3, 4):
                q = (x + dx, y + dy)
                if (dx * dx + dy * dy <= 9 and q not in ink
                        and 0 <= q[0] < W and 0 <= q[1] < H):
                    dots[q[1]][q[0]] = 0
    for x, y in ink:
        dots[y][x] = 1 if (x, y - 1) not in ink else tone[y - 2 * y0][x]


def fairy(g, where, light):
    """Per frame (mask, dots), FAIRY_DOT_ROWS rows of 160, the figure two
    dots in and one down, and the groups its rows need once shifted by up
    to 14 dots."""
    frames = []
    for f in range(fd.FAIRY_FRAMES):
        points = {}
        for r in range(fd.FAIRY_ROWS):
            for n in range(4):
                even = where["elfe"] + f * fd.FAIRY_FRAME + 2 * n * 73 * 4
                odd = even + 73 * 4
                d = [fd.word(g, o + 4 + 4 * r + k)
                     for o in (even, odd) for k in (0, 2)]
                for x in range(16):
                    v = sum(1 << b for b in range(4) if d[b] & 0x8000 >> x)
                    if v:
                        points[(16 * n + x, r)] = 16 + v
        big = bicubic2([[light[points[(x, r)]] if (x, r) in points else 0
                         for x in range(64)] for r in range(fd.FAIRY_ROWS)])
        tone = diffused([[min(1, max(0, 1.3 * mh.tone(v)))
                          if (x // 2, y // 2) in points else 0
                          for x, v in enumerate(row)]
                         for y, row in enumerate(big)])
        mask = [[0] * 160 for _ in range(FAIRY_DOT_ROWS)]
        dots = [[0] * 160 for _ in range(FAIRY_DOT_ROWS)]
        for x, y in points:
            for k in range(4):
                dx, dy = 2 * x + (k & 1), 2 * y + (k >> 1)
                dots[dy + 1][dx + 2] = tone[dy][dx]
                mask[dy + 1][dx + 2] = 1
                for ox, oy in EIGHT:
                    mask[dy + 1 + oy][dx + 2 + ox] = 1
        right = max(i for row in mask for i, m in enumerate(row) if m)
        frames.append((mask, dots, (right + 14) // 32 + 1))
    return frames


# ---- stars and dust -------------------------------------------------------

def star_dots(pixels, light):
    """An Amiga star -> the white dots: full at its middle, lines of one dot
    along its arms, single dots at their ends; the brightest point counts
    as white, so Thalion's dark blue stars show too."""
    points = {(x, y): light[c] for y, row in enumerate(pixels)
              for x, c in enumerate(row) if c is not None}
    if not points:
        return set()
    best = max(points.values())
    # the middle: the row and the column with the most points
    ys, xs = [y for _, y in points], [x for x, _ in points]
    my, mx = max(set(ys), key=ys.count), max(set(xs), key=xs.count)
    out = set()
    for (x, y), v in points.items():
        n = max(1, min(4, int(4 * v / best + 0.5)))
        if n >= 3:
            shape = ((0, 0), (1, 0), (0, 1), (1, 1))[:n]
        elif n == 2:
            shape = ((0, 0), (0, 1)) if x == mx and y != my else ((0, 0), (1, 0))
        else:
            shape = ((0, 0),)
        out |= {(2 * x + dx, 2 * y + dy) for dx, dy in shape}
    return out


def star_code(name, white, s):
    """One star at Amiga shift s: a0 = the group (16 points, a long) of its
    top row, the rim a dot row above it."""
    lines, cycles = [f"{name}:"], 16
    rim = {(x + dx, y + dy) for x, y in white for dx in (-1, 0, 1)
           for dy in (-1, 0, 1)}
    if any(x + 2 * s < 0 for x, _ in rim):
        rim = {(x, y) for x, y in rim if x + 2 * s >= 0}
    for y in sorted({y for _, y in rim}):
        words = {}
        for i, dots in enumerate((rim, white)):
            for x, yy in dots:
                if yy == y:
                    x2 = x + 2 * s
                    words.setdefault(x2 >> 4, [0, 0])[i] |= 0x8000 >> (x2 & 15)
        n = 0
        while n < 4:
            if n not in words:
                n += 1
                continue
            offset = y * 80 + 2 * n
            at = f"{offset}(a0)" if offset else "(a0)"
            extra = 4 if offset else 0
            m, d = words[n]
            size, mask, clocks = "w", 0xFFFF, 16
            if n + 1 in words:          # two words side by side: one long
                m, d = m << 16 | words[n + 1][0], d << 16 | words[n + 1][1]
                size, mask, clocks = "l", 0xFFFFFFFF, 28
                n += 1
            digits = 8 if size == "l" else 4
            if m != d:
                lines.append(f"\tand.{size}\t#${~m & mask:0{digits}X},{at}")
                cycles += clocks + extra
            if d:
                lines.append(f"\tor.{size}\t#${d:0{digits}X},{at}")
                cycles += clocks + extra
            n += 1
    lines.append("\trts")
    return lines, cycles


def stars_i(g, where, light):
    images = [(f"St_big{i}", fd.star_pixels(
        g, where["overfunkel"] + i * fd.BIG_IMAGE, 9))
        for i in range(fd.BIG_IMAGES)]
    images += [(f"St_small{i}", fd.star_pixels(
        g, where["stars"] + i * fd.SMALL_IMAGE, 5))
        for i in range(fd.SMALL_IMAGES)]
    code, names, cycles = [], [], {}
    for name, pixels in images:
        white = star_dots(pixels, light)
        for s in range(16):
            z, t = star_code(f"{name}_{s}", white, s)
            code += z
            names.append(f"{name}_{s}")
            cycles.setdefault(name, []).append(t)
    text = ["; generated by tools/fantasy_mo_data.py -- do not edit",
            "; the stars of FAIRY.S (overfunkel, stars) as code, SM124", "",
            "\tSECTION\tFee_code,code", "Star_routines:"]
    for i in range(0, len(names), 4):
        text.append("\tdc.l\t" + ",".join(names[i:i + 4]))
    return "\n".join(text + code) + "\n", cycles


def dust_level(v):
    """Brightness -> 0..3: one dot of the point, two, three, four."""
    return 0 if v < 0.3 else 1 if v < 0.45 else 2 if v < 0.65 else 3


DUST = ((1, 0, 0, 0), (1, 0, 0, 1), (1, 1, 1, 0), (1, 1, 1, 1))


def dust_table():
    """Per level and point (x & 7) four longs: what stays under the rim, the
    upper and the lower row's white dots, 0.  Points 0..3 lie in the long
    that starts a word before theirs, 4..7 in the one from their word on."""
    out = []
    for shape in DUST:
        for x in range(8):
            left = 2 * x + (16 if x < 4 else 0)
            keep = 0xFFFFFFFF & ~(0xF << (32 - (left + 3)))
            row = [sum(shape[2 * r + c] << (31 - left - c) for c in (0, 1))
                   for r in (0, 1)]
            out.append((keep, *row, 0))
    return out


# ---- all of it ------------------------------------------------------------

def longs(f, name, rows):
    f.write(f"{name}:\n")
    for r in rows:
        f.write("\tdc.l\t" + ",".join(f"${v:08X}" for v in r) + "\n")


def main():
    where, changes = fd.read_data()
    g = open(os.path.join(fd.BUILD, "fantasy_grafik.bin"), "rb").read()
    upper = [fd.word(g, where["Palette_oben_quelle"] + 2 * i) & 0xFFF
             for i in range(32)]
    lower = [fd.word(g, where["Palette_unten_quelle"] + 2 * i) & 0xFFF
             if i in changes else upper[i] for i in range(32)]
    light = [mh.brightness(w) for w in lower]
    fd.check_flight_path(g, where)

    # both bands in one picture: the lower one's colours count from 32 on
    bg = [fd.amiga_pixels(g, where["background"], y)
          for y in range(FIRST, fd.AMIGA_ROWS)]
    split = fd.SPLIT - FIRST
    dots = mh.hatch([[c + (32 if y >= split else 0) for c in row]
                     for y, row in enumerate(bg)], upper + lower, 0.8, quiet)
    thalion(dots, bg)
    with_logo = [list(r) for r in dots]
    fantasy(with_logo, bg, g, where["flogo"], light)

    os.makedirs(OUT, exist_ok=True)

    def out(name, data):
        with open(os.path.join(OUT, name), "wb") as f:
            f.write(data)
        return len(data)
    n_bg = out("fantasy_st_background.bin", mh.packed(dots))
    y0 = 2 * (LOGO_Y - FIRST)
    n_logo = out("fantasy_st_logo.bin", mh.packed(
        [r[2 * LOGO_X:2 * (LOGO_X + 8 * fd.LOGO_WIDTH)]
         for r in with_logo[y0:y0 + 2 * fd.LOGO_ROWS]]))
    frames = fairy(g, where, light)
    blob = bytearray()
    for mask, fdots, _ in frames:
        for m, d in zip(mask, fdots):
            m, d = mh.packed([m]), mh.packed([d])
            for i in range(0, 20, 4):
                blob += m[i:i + 4] + d[i:i + 4]
    n_fairy = out("fantasy_st_fairy.bin", blob)
    stars, cycles = stars_i(g, where, light)
    out("fantasy_st_stars.i", stars.encode())
    buffer = sum(gr for _, _, gr in frames) * FAIRY_DOT_ROWS * 8 * 8

    with open(os.path.join(OUT, "fantasy_st_data.i"), "w") as f:
        f.write("; generated by tools/fantasy_mo_data.py -- do not edit\n"
                "; source: Fantasy_intro (Thalion), unpacked at build time\n\n")
        for name, v in (("ST_DATA_FIRST", FIRST), ("ST_DATA_LINES", ROWS),
                        ("ST_DATA_SPLIT", fd.SPLIT),
                        ("ST_FAIRY_FRAMES", fd.FAIRY_FRAMES),
                        ("ST_FAIRY_FRAME", fd.FAIRY_FRAME),
                        ("ST_FAIRY_ROWS", FAIRY_DOT_ROWS),
                        ("ST_FAIRY_GROUPS", FAIRY_GROUPS),
                        ("ST_FAIRY_BUFFER", buffer),
                        ("ST_LOGO_GROUPS", fd.LOGO_WIDTH // 2),
                        ("ST_LOGO_ROWS", fd.LOGO_ROWS),
                        ("ST_STARS_BIG", fd.BIG_IMAGES),
                        ("ST_STARS_SMALL", fd.SMALL_IMAGES),
                        ("ST_BIG_IMAGE", fd.BIG_IMAGE),
                        ("ST_SMALL_IMAGE", fd.SMALL_IMAGE),
                        ("ST_BIG_RECIP",
                         fd.reciprocal(fd.BIG_IMAGE, fd.BIG_IMAGES)),
                        ("ST_SMALL_RECIP",
                         fd.reciprocal(fd.SMALL_IMAGE, fd.SMALL_IMAGES))):
            f.write(f"{name}\tequ\t{v}\n")
        f.write("\n\tSECTION\tFee_daten,data\n")
        f.write("St_background:\n\tincbin\t\"fantasy_st_background.bin\"\n")
        f.write("St_logo:\n\tincbin\t\"fantasy_st_logo.bin\"\n")
        f.write("St_fairy:\n\tincbin\t\"fantasy_st_fairy.bin\"\n")
        fd.dc_b(f, "St_fairy_groups", [gr for _, _, gr in frames])
        fd.dc_b(f, "Dust_levels", [dust_level(v) for v in light])
        f.write("\teven\n; per level and point: what stays, upper dots, "
                "lower dots, 0\n")
        longs(f, "Dust_table", dust_table())
        f.write("; per level 0..16 the dots that show, for Amiga row & 3\n")
        longs(f, "Fade_masks", mh.fade_masks())
        f.write("; byte -> each bit twice\nDouble_table:\n")
        for i in range(0, 256, 8):
            f.write("\tdc.w\t" + ",".join(
                f"${sum(3 << 2 * b for b in range(8) if v >> b & 1):04X}"
                for v in range(i, i + 8)) + "\n")

    # to look at: the shown window with the logo and one frame of the fairy
    look = [list(r) for r in with_logo[:400]]
    mask, fdots, _ = frames[6]
    for y in range(FAIRY_DOT_ROWS):
        for x in range(132):
            if mask[y][x] and 2 * (140 - FIRST) + y - 1 < 400:
                look[2 * (140 - FIRST) + y - 1][2 * 240 + x - 2] = fdots[y][x]
    mh.save_png(os.path.join(OUT, "fantasy_mono.png"), look)
    big = [sum(t) / 16 for n, t in cycles.items() if "big" in n]
    print(f"  Mono fairy: background {n_bg} bytes, logo {n_logo}, fairy "
          f"{n_fairy}, {buffer} once preshifted; big stars "
          f"{min(big):.0f}-{max(big):.0f} cycles")


if __name__ == "__main__":
    try:
        main()
    except (fd.Error, OSError) as e:
        sys.exit("fantasy_mo_data.py: " + str(e))
