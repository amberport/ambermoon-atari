#!/usr/bin/env python3
"""
mono_hatch.py -- Thalion's pictures for the SM124: material hatching.

Used by the mono intros' data tools (extro_mo_data.py, fantasy_mo_data.py);
no program of its own.  The user's choice, 2026-12-21, from Falcon Tempo's probes
(docs/05b, "Wishes to other sessions"): every Amiga pixel is exactly 2x2
dots, five levels; the pattern follows the colour's hue, so that materials
differ where the brightness does not:

    blue (water, sky)        level lines
    green                    upright lines
    the rest, and greys      a checker

The picture is sharpened a little first (an unsharp mask on the
brightness).  From Thalion's own 32 colours, not from the ST's 16.  Only
the standard library: the build must not need PIL.
"""

import colorsys

CHECK = {1: (1, 0, 0, 0), 2: (1, 0, 0, 1), 3: (1, 1, 0, 1)}
LEVEL = {1: (1, 0, 0, 0), 2: (1, 1, 0, 0), 3: (1, 1, 1, 0)}
UPRIGHT = {1: (1, 0, 0, 0), 2: (1, 0, 1, 0), 3: (1, 1, 1, 0)}
BLACK, WHITE = (0, 0, 0, 0), (1, 1, 1, 1)   # top left, top right, bottom ...
BAYER4 = ((0, 8, 2, 10), (12, 4, 14, 6), (3, 11, 1, 9), (15, 7, 13, 5))


def channels(word):
    """Amiga $0RGB -> three values 0..1."""
    return tuple((word >> s & 15) / 15 for s in (8, 4, 0))


def brightness(word):
    r, g, b = (k ** 2.2 for k in channels(word))
    return (0.2126 * r + 0.7152 * g + 0.0722 * b) ** (1 / 2.2)


def tone(v):
    """The levels spread: the pictures are dark, five levels are few."""
    return min(1, max(0, (v - 0.04) / 0.8)) ** 0.75


def family(word):
    h, _, s = colorsys.rgb_to_hls(*channels(word))
    if s < 0.18:
        return CHECK
    if 0.45 < h < 0.75:
        return LEVEL
    if 0.17 < h < 0.45:
        return UPRIGHT
    return CHECK


def _box(line, r):
    n = len(line)
    s = line[0] * (r + 1) + sum(line[min(i, n - 1)] for i in range(1, r + 1))
    out = []
    for i in range(n):
        out.append(s / (2 * r + 1))
        s += line[min(i + r + 1, n - 1)] - line[max(i - r, 0)]
    return out


def blurred(rows):
    """Three boxes each way: near a Gauss curve of three pixels."""
    for _ in range(2):
        for r in (2, 3, 3):
            rows = [_box(line, r) for line in rows]
        rows = [list(c) for c in zip(*rows)]
    return rows


def sharpened(rows, amount):
    soft = blurred(rows)
    return [[min(1, max(0, v + amount * (v - s))) for v, s in zip(a, b)]
            for a, b in zip(rows, soft)]


def hatch(rows, pal, amount=0.8, tone=tone):
    """rows of colour numbers, pal of Amiga words -> two rows of dots each."""
    light = [tone(brightness(w)) for w in pal]
    fam = [family(w) for w in pal]
    level = sharpened([[light[c] for c in row] for row in rows], amount)
    out = []
    for row, lv in zip(rows, level):
        top, low = [], []
        for c, v in zip(row, lv):
            n = int(v * 4 + 0.5)
            p = BLACK if n <= 0 else WHITE if n >= 4 else fam[c][n]
            top += p[:2]
            low += p[2:]
        out += [top, low]
    return out


def packed(dots):
    """Rows of dots (1 = white) -> bytes, the left dot in bit 7."""
    out = bytearray()
    for row in dots:
        for i in range(0, len(row), 8):
            v = 0
            for d in row[i:i + 8]:
                v = v << 1 | d
            out.append(v)
    return bytes(out)


def fade_masks():
    """Per level 0..16 four longs (Amiga row & 3): the dots that show, in
    cells of 2x2 dots.  A mask on the dots themselves would not fade a
    hatched picture evenly; a cell keeps or drops a whole Amiga pixel."""
    return [[sum(3 << (30 - 2 * x) for x in range(16) if BAYER4[y][x & 3] < n)
             for y in range(4)] for n in range(17)]


def save_png(path, dots):
    """To look at; without PIL nothing."""
    try:
        from PIL import Image
        im = Image.new("1", (len(dots[0]), len(dots)))
        im.putdata([255 * d for row in dots for d in row])
        im.save(path)
    except Exception:                       # noqa: BLE001 (only to look at)
        pass
