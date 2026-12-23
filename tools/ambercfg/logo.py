#!/usr/bin/env python3
"""logo.py -- the Ambermoon logo for AMBERCFG.PRG, out of Thalion's intro.

The logo lies in Thalion's intro program (Amberfiles/Ambermoon_intro),
hunk 4 from $1480: 262 x 87 pixels used of 272, four planes, line after
line (34 bytes a plane line).  The same bytes in every game version (1.01
to 1.22, all languages), checked by SHA-256, so a different intro gives no
logo instead of a wrong one.

The logo is scaled to half its size (131 x 44), in black and white like
the dialog: black where at least half of a new pixel's area was not white
(the mean of the old pixels whose centres lie in it, a box filter,
Pillow's to the bit).

Output, for incbin in AMBERCFG.S (big-endian words):
  width, height, words per plane line
  one plane in GEM's standard form: black pixels set, height lines of
  words, the leftmost pixel in bit 15
  then the logo in winter: width, height and three planes (snow.py)

    python3 tools/ambercfg/logo.py OUT      exit 0: OUT written
                                            exit 1: no logo, the reason on
                                            stdout, OUT removed
Only into build/: the result is Thalion's graphic and never goes into the
repository.
"""
import hashlib
import os
import struct
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import snow                 # beside this file

LOGO_AT = 0x1480            # hunk 4
LOGO_W, LOGO_H = 262, 87
PLANE_LINE = 34             # bytes
LOGO_SHA256 = "62f7b8c790cb2b011947b96165c61c07e584609103f91245f93d86bb8e73f2d7"
OUT_W, OUT_H = 131, 44


class NoLogo(Exception):
    pass


def read_pieces():
    """-> the logo's bytes out of Thalion's intro, checked."""
    import amiga_programm as ap
    p = ap.PROGRAMME["intro"]
    path = os.path.join(ap.AMBERFILES, p["datei"])
    if not os.path.isfile(path):
        raise NoLogo("no %s" % path)
    try:
        hunks = ap.read_program(open(path, "rb").read(), p)
        logo = hunks[4]["daten"][LOGO_AT:LOGO_AT + LOGO_H * 4 * PLANE_LINE]
    except Exception as e:          # any other program: no logo
        raise NoLogo("%s not read: %s" % (p["datei"], e))
    if hashlib.sha256(logo).hexdigest() != LOGO_SHA256:
        raise NoLogo("%s: the logo is not the known one" % p["datei"])
    return logo


def decode(logo):
    """-> rows of colour numbers, LOGO_W x LOGO_H."""
    rows = []
    for y in range(LOGO_H):
        row = [0] * LOGO_W
        for plane in range(4):
            line = logo[(y * 4 + plane) * PLANE_LINE:(y * 4 + plane + 1) * PLANE_LINE]
            for x in range(LOGO_W):
                if line[x >> 3] & (0x80 >> (x & 7)):
                    row[x] |= 1 << plane
        rows.append(row)
    return rows


PRECISION = 22             # fixed point of the averages, as in Pillow


def box_weights(n_in, n_out):
    """-> per output pixel (first input pixel, fixed-point weights): the
    input pixels whose centres lie in the output pixel's area, equal
    weights.  The box filter of Pillow's resize, to the bit, so the logo is
    the one of the previews the user chose."""
    scale = n_in / n_out
    out = []
    for i in range(n_out):
        centre = (i + 0.5) * scale
        lo = max(int(centre - scale / 2 + 0.5), 0)
        hi = min(int(centre + scale / 2 + 0.5), n_in)
        w = [1.0 if -0.5 < (k - centre + 0.5) / scale <= 0.5 else 0.0
             for k in range(lo, hi)]
        out.append((lo, [int(0.5 + v / sum(w) * (1 << PRECISION)) for v in w]))
    return out


def average(values, lo, weights):
    s = 1 << (PRECISION - 1)
    for j, k in enumerate(weights):
        s += values[lo + j] * k
    return max(0, min(255, s >> PRECISION))


def scale_grey(values):
    """values: rows of 0..255 -> their means at OUT_W x OUT_H, across first,
    then down, each pass rounded to 8 bits (Pillow's BOX on an L image)."""
    across = [[average(r, lo, w) for lo, w in box_weights(LOGO_W, OUT_W)]
              for r in values]
    return [[average([across[y][x] for y in range(LOGO_H)], lo, w)
             for x in range(OUT_W)] for lo, w in box_weights(LOGO_H, OUT_H)]


def silhouette(rows):
    """-> OUT_W x OUT_H rows of 0 white, 1 black."""
    cover = scale_grey([[0 if v == 0 else 255 for v in r] for r in rows])
    return [[1 if c >= 128 else 0 for c in r] for r in cover]


def standard_form(rows):
    """-> words a line, lines of words, leftmost pixel in bit 15."""
    words = (OUT_W + 15) // 16
    data = bytearray()
    for r in rows:
        for wi in range(words):
            v = 0
            for b in range(16):
                x = wi * 16 + b
                if x < OUT_W and r[x]:
                    v |= 0x8000 >> b
            data += struct.pack(">H", v)
    return words, bytes(data)


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__.split("Output")[0].rstrip() + "\n\nUsage: logo.py OUT")
    out = sys.argv[1]
    try:
        logo = read_pieces()
    except NoLogo as e:
        if os.path.exists(out):
            os.remove(out)
        print("AMBERCFG without the logo: %s" % e)
        sys.exit(1)
    rows = silhouette(decode(logo))
    words, plane = standard_form(rows)
    os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
    with open(out, "wb") as f:
        f.write(struct.pack(">3H", OUT_W, OUT_H, words) + plane + snow.binary(rows))


if __name__ == "__main__":
    main()
