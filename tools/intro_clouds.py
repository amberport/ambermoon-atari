#!/usr/bin/env python3
"""intro_clouds.py -- the clouds before the menu as lists of what changes.

    python3 tools/intro_clouds.py        the colour ST: build/st_intro/
                                         intro_clouds.bin, intro_clouds.i
    (the mono intro: tools/intro_mo_data.py calls tables() with its dots)

Thalion's loop ($DD2-$F32) moves the clouds 249 times by one pixel, the left
one at x = 80 .. -169, the right one at 208 - x, each at y = 0 and y = 128,
with two screens: a screen holds the clouds two pixels nearer to the middle
when it is drawn again.  Most of a cloud is colour 15 and so is what lies
outside it, so most of the picture stays; what changes is known here:

  - per cloud, shift (0-15) and column of 16 pixels the groups that differ
    from the same cloud two pixels before, as vertical runs.  What the cloud
    leaves free comes from the menu picture;
  - per step while the clouds overlap (and for the first three, whose screens
    hold no clouds yet, or Thalion's text) the groups that are still wrong
    after both, the fixes.

Both follow from a model of the two screens; every step is checked against
the clouds put over the menu picture as Thalion does it.

The lists are read by intro_st/CLOUDS_ST.S (Cloud_runs).  A run: a word, the
jump into the unrolled code of its kind; a word, the offset of its first row
less the rows jumped over; the data.  Kinds: FULL (two longs a row), EDGE
(~mask and two longs a row, over the menu picture), MENU, SOLID (no data),
END (the first word only).

DEVIATION (goals 1 and 2) D3: precomputed graphics.
"""

import os
import struct
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CLOUDS, ROWS, WORDS = (0x1BF88, 0x1E288), 128, 7
FIRST, LAST = 80, -169          # x of the left cloud
COLUMNS = 9                     # of a cloud's list: left 0..8, right -1..7
LINE = 160
UNROLLED = 128                  # rows of each kind's code

FULL, EDGE, MENU, SOLID, SKIP = range(5)
CYCLES = {FULL: 48, EDGE: 116, MENU: 56, SOLID: 32, SKIP: 0}
CODE = {FULL: 8, EDGE: 24, MENU: 12, SOLID: 8}      # bytes of code a row
BIAS = 2                        # CL_BIAS in CLOUDS_ST.S
DATA = {FULL: 8, EDGE: 12, MENU: 0, SOLID: 0}
RUN = 76                        # cycles a run costs beside its rows
ALL = 0xFFFFFFFF


class Format:
    """Colour: a group is planes 0-1 and 2-3, 8 bytes apart; mono: upper and
    lower dots, the lower ones half a line on."""

    def __init__(self, mono):
        self.mono = mono
        self.solid = 0 if mono else ALL
        self.step = 4 if mono else 8
        # rows of the screen that are shown, and a cloud's rows cut where one
        # of its two places leaves them: (from, to, upper cloud, lower cloud)
        self.top, self.bottom = (24, 224) if mono else (0, 248)
        cuts = sorted({0, ROWS, *(c for y in (0, ROWS) for c in
                       (self.top - y, self.bottom - y) if 0 < c < ROWS)})
        self.parts = [(a, b, *(self.top <= y + a and y + b <= self.bottom for y in (0, ROWS)))
                      for a, b in zip(cuts, cuts[1:])]

    def wide(self, m):          # 16 pixels -> the mask of both longs
        if not self.mono:
            return m << 16 | m
        return int("".join(c * 2 for c in f"{m:016b}"), 2)


FREE = (0, 0, 0)                # a group: mask (long), two longs


def over(a, b):
    """group a put over b"""
    return a[0] | b[0], a[1] | b[1] & ~a[0], a[2] | b[2] & ~a[0]


def groups(rows, fmt, left):
    """per shift 0..15 and row the groups of the cloud (index -1 .. 8, colour
    15 outside it), from rows of (mask, long planes) as integers"""
    result = []
    for s in range(-2, 18):
        table = []
        for mask, data in rows:
            at = 160 - 16 - s - 16 * WORDS      # bits to the right of it
            field = (1 << 160) - 1
            outside = field & ~((1 << 160 - 16 - s) - 1) if left else (1 << at) - 1
            m = mask << at | outside
            line = []
            for g in range(10):
                cut = 144 - 16 * g
                mm = m >> cut & 0xFFFF
                wide = fmt.wide(mm)
                if fmt.mono:
                    v = [(d << 2 * at) >> 2 * cut & ALL for d in data]
                else:
                    p = [((d << at | outside) >> cut) & 0xFFFF for d in data]
                    v = [p[0] << 16 | p[1], p[2] << 16 | p[3]]
                line.append((wide, v[0] & wide, v[1] & wide))
            table.append(line)
        result.append(table)
    return result[2:], result[:2] + result[2:], result     # by s, by s + 2


def runs(new, old, fmt):
    """the cheapest runs (kind, first row, rows) that turn the groups old of a
    column into new; None in old: not known"""
    solid = (ALL, fmt.solid, fmt.solid)
    n = len(new)
    best = [{SKIP: (0, None)}]
    for y in range(n):
        g = new[y]
        kinds = [EDGE]
        if g[0] == ALL:
            kinds.append(FULL)
        if g == solid:
            kinds.append(SOLID)
        if g[0] == 0:
            kinds.append(MENU)
        if g == old[y]:
            kinds.append(SKIP)
        row = {}
        for k in kinds:
            cost = CYCLES[k] + DATA.get(k, 0) * .5
            row[k] = min((c + cost + (0 if p == k or k == SKIP else RUN), p)
                         for p, (c, _) in best[-1].items())
        best.append(row)
    k = min(best[-1], key=lambda k: best[-1][k][0])
    kinds = []
    for y in range(n, 0, -1):
        kinds.append(k)
        k = best[y][k][1]
    kinds.reverse()
    result = []
    for y, k in enumerate(kinds):
        if k == SKIP:
            continue
        if result and result[-1][0] == k and sum(result[-1][1:]) == y:
            result[-1][2] += 1
        else:
            result.append([k, y, 1])
    return result


class Tables:
    def __init__(self, fmt):
        self.fmt, self.words = fmt, bytearray()
        self.known = {}
        self.cycles = 0

    def column(self, new, old, first=0):
        """a column's list; first: the row (of its base) of new[0].
        Returns the offset of the list and its runs"""
        found = runs(new, old, self.fmt)
        out = bytearray()
        for kind, y, n in found:
            skipped = UNROLLED - n
            out += struct.pack(">Hh", self.jump(kind, skipped), (first + y - skipped) * LINE - BIAS)
            for g in new[y:y + n]:
                if kind == EDGE:
                    out += struct.pack(">3I", g[0] ^ ALL, g[1], g[2])
                elif kind == FULL:
                    out += struct.pack(">2I", g[1], g[2])
        out += struct.pack(">H", 0)
        out = bytes(out)
        if out not in self.known:
            self.known[out] = len(self.words)
            self.words += out
        return self.known[out], found

    @staticmethod
    def jump(kind, skipped):
        """the place in the unrolled code, from Cloud_end on (rts, then the
        kinds in this order, each followed by a bra.w)"""
        at = 2
        for k in (FULL, EDGE, MENU, SOLID):
            if k == kind:
                return at + skipped * CODE[k]
            at += UNROLLED * CODE[k] + 4


def tables(rows, mono):
    """rows: per cloud 128 x (mask, planes) -> the lists (bytes), the
    assembler text of the index, and a line for the build"""
    fmt = Format(mono)
    out = Tables(fmt)
    cost = {}
    drawn = {}
    index = []
    shape = {}
    for c, name in enumerate(("left", "right")):
        by_shift, _, wider = groups(rows[c], fmt, c == 0)
        shape[c] = by_shift
        for s in range(16):
            new, old = by_shift[s], wider[s + 2 + (2 if c == 0 else -2)]
            for k in range(COLUMNS):
                g = k + 1 - c
                line, total = [], []
                for a, b, *_ in fmt.parts:
                    at, found = out.column([r[g] for r in new[a:b]],
                                           [r[g] for r in old[a:b]], a)
                    line.append(at)
                    total += [[kind, a + y, n] for kind, y, n in found]
                index.append((name, s, k, line))
                drawn[c, s, k] = total
    size = len(out.words)

    # the two screens: a group (mask, longs), None: not known
    solid = (ALL, fmt.solid, fmt.solid)
    height = fmt.bottom - fmt.top
    screens = [[[solid] * height for _ in range(20)] for _ in range(2)]
    fixes, worst, total = [], 0, 0
    for step, x in enumerate(range(FIRST, LAST - 1, -1)):
        screen = screens[step & 1]
        if step == 2:                   # Thalion's text lies in it
            screen[:] = [[None] * height for _ in range(20)]
        want = [[FREE] * height for _ in range(20)]
        work = 0
        for c, place in enumerate((x, 208 - x)):
            s, first = place & 15, (place >> 4) - 1
            for g in range(20):         # the outside: colour 15
                if g < first + 1 if c == 0 else g > first + 8:
                    for y in range(height):
                        want[g][y] = solid
            for y0 in (0, ROWS):
                for g in range(10):
                    if 0 <= first + g < 20:
                        for y in range(ROWS):
                            if 0 <= y0 + y - fmt.top < height:
                                t = want[first + g]
                                t[y0 + y - fmt.top] = over(shape[c][s][y][g], t[y0 + y - fmt.top])
                for k in range(COLUMNS):
                    g = k + 1 - c
                    if not 0 <= first + g < 20:
                        continue
                    for kind, y, n in drawn[c, s, k]:
                        a, b = max(y, fmt.top - y0), min(y + n, fmt.bottom - y0)
                        if a >= b:
                            continue
                        assert (a, b) == (y, y + n)
                        work += RUN + n * CYCLES[kind]
                        for r in range(a, b):
                            screen[first + g][y0 + r - fmt.top] = shape[c][s][r][g]
        fix = []
        if screen != want:
            for half in (0, ROWS):
                a, b = max(half, fmt.top), min(half + ROWS, fmt.bottom)
                for g in range(20):
                    new = want[g][a - fmt.top:b - fmt.top]
                    old = screen[g][a - fmt.top:b - fmt.top]
                    if new != old:
                        at, found = out.column(new, old, a - half)
                        fix.append((half * LINE + g * fmt.step, at))
                        work += sum(RUN + n * CYCLES[k] for k, _, n in found)
                        screen[g][a - fmt.top:b - fmt.top] = new
        assert screen == want, x
        fixes.append(fix)
        cost[x] = work
    while fixes and not fixes[-1]:
        fixes.pop()
    assert all(m == FREE for s in screens for col in s for m in col), "the end: menu only"
    text = [f"CLOUD_PARTS\tequ\t{len(fmt.parts)}",
            f"CLOUD_FIXED\tequ\t{len(fixes)}\t\t; steps with fixes", "Cloud_lists:"]
    for name, s, k, line in index:
        text.append("\tdc.l\t" + ",".join(map(str, line)) + (f"\t; {name}, shift {s}" if k == 0 else ""))
    text.append("Cloud_fixes:")
    text += [f"\tdc.l\tCloud_fix_{i}" for i in range(len(fixes))]
    for i, fix in enumerate(fixes):
        text.append(f"Cloud_fix_{i}:")
        text += [f"\tdc.l\t{to},{at}" for to, at in fix] + ["\tdc.l\t-1"]
    v = list(cost.values())
    note = (f"clouds {len(out.words) // 1024} KB ({len(out.words) - size} bytes for {len(fixes)} steps' fixes), "
            f"reckoned a step at most {max(v[3:]) / 8021:.0f} ms, the first three {max(v[:3]) / 8021:.0f}, "
            f"mean {sum(v) / len(v) / 8021:.0f}")
    return bytes(out.words), "\n".join(text) + "\n", note


def write(out, rows, mono):
    """the lists into the folder out; returns the line for the build"""
    data, text, note = tables(rows, mono)
    with open(os.path.join(out, "intro_clouds.bin"), "wb") as f:
        f.write(data)
    with open(os.path.join(out, "intro_clouds.i"), "w") as f:
        f.write("; written by tools/intro_clouds.py; do not edit, not for the "
                "repository.\n\n\tSECTION\tIntro_data,data\n\tcnop\t0,4\n" + text +
                "Cloud_data:\n\tincbin\t\"intro_clouds.bin\"\n\teven\n")
    return note


def main():
    import amiga_places
    import amiga_programm as ap
    p = ap.PROGRAMME["intro"]
    try:
        d = open(os.path.join(ap.AMBERFILES, p["datei"]), "rb").read()
        hunks = ap.hunks_lesen(d)
        p = amiga_places.for_version("intro", d, hunks, p)
        ap.aufbau_pruefen(p, hunks)
        h4 = hunks[4]["daten"]
        line = 10 * WORDS               # 4 planes and the mask
        at = [p["places"].piece_range(4, o, o + ROWS * line)[0] for o in CLOUDS]
    except (OSError, ap.Fehler, amiga_places.PlacesError) as e:
        sys.exit(f"intro_clouds: {p['datei']}: {e}")
    rows = []
    for o in at:
        rows.append([])
        for y in range(ROWS):
            five = [int.from_bytes(h4[o + y * line + k * 2 * WORDS:][:2 * WORDS], "big")
                    for k in range(5)]
            rows[-1].append((five[4], [v & five[4] for v in five[:4]]))
    out = os.path.join(ROOT, "build", "st_intro")
    os.makedirs(out, exist_ok=True)
    print("  " + write(out, rows, False))


if __name__ == "__main__":
    main()
