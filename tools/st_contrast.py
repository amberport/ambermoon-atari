#!/usr/bin/env python3
"""
st_contrast.py -- the two OKLab calibration methods of the ST palettes

  weighted oklab contrast         both hardware grids searched together
  weighted oklab contrast accent  the same, rare saturated colours count more
                                  and vivid own groups keep their RGB mean

The search starts from five groupings of st_palettes.py (the SEEDS), improves
the register values of the STE (4096 colours) and the plain ST (512) in
OKLab, moves colours that are free to move from one register to another, and
keeps the start with the least error.  The error is

    E = sum_i w_i |e_i|^2  +  0.72 sum_(i<j) A_ij |e_i - e_j|^2

e_i the distance of colour i's register value from Thalion's colour (scaled
OKLab), w_i its weight (how often the game shows it, how often the pictures
of the palette editor show it, the UI ramp 1.5 times), A_ij how often colours
i and j touch in those pictures.  The second term keeps edges, joints and
shadows apart.  No random numbers: the same input gives the same result.

This file is a line by line port of the palette editor's contrast.js (CAL.solve),
and `palette_sheet.py` checks the two against each other in node.  The
statistics (palette_sheet.picture_statistics) are the input both read.  No
game data and no input or output here: st_palettes.py's Entry calls
`solve` with its own grouping function, the editor page calls contrast.js.
"""
import math

METHODS = ("weighted oklab contrast", "weighted oklab contrast accent")
SEEDS = ("weighted 1 oklab", "weighted 1", "unweighted oklab", "unweighted", "weighted 3")

COUNT_SHARE, PICTURE_SHARE, FLOOR_SHARE = 0.52, 0.38, 0.10 / 31
UI_FIRST, UI_FACTOR = 26, 1.5
DIMMED_LAST = 15                # a 3D map's palette: 1..15 dimmed, apart from 16..31
EDGE_FACTOR = 0.72
ACCENT_CHROMA = 23              # an own group with a colour this vivid is protected
PASSES = 4
GAIN = 1e-8                     # a colour changes register only for more than this


def srgb_linear(x):
    return x / 12.92 if x <= .04045 else ((x + .055) / 1.055) ** 2.4


def lab(w, n):
    """$0RGB of a grid with n+1 levels per channel -> OKLab, L x 100, a and b
    x 145 (the two colour axes count more than lightness)."""
    r, g, b = (srgb_linear(math.floor(((w >> s) & 15) * 255 / n + .5) / 255)
               for s in (8, 4, 0))
    l = math.cbrt(.4122214708 * r + .5363325363 * g + .0514459929 * b)
    m = math.cbrt(.2119034982 * r + .6806995451 * g + .1073969566 * b)
    s = math.cbrt(.0883024619 * r + .2817188376 * g + .6299787005 * b)
    return (100 * (.2104542553 * l + .793617785 * m - .0040720468 * s),
            145 * (1.9779984951 * l - 2.428592205 * m + .4505937099 * s),
            145 * (.0259040371 * l + .7827717662 * m - .808675766 * s))


def lab_tables():
    """The OKLab points of the two hardware grids: [STE, ST], each a list of
    4096 entries indexed by $0RGB, None where the grid has no such colour (the
    ST has the 512 with every digit 0..7).  The palette editor page takes these
    instead of computing them (pow and cbrt of two languages differ in the last
    digit, and a tie between two candidates would go the other way); only
    + - * / and sqrt are left, which are exact in both."""
    return [[lab(i, n) if n == 15 or not i & 0x888 else None for i in range(4096)]
            for n in (15, 7)]


def grids():
    """The two grids for the search: (lab by value, values ascending)."""
    return [(a, [i for i, v in enumerate(a) if v]) for a in lab_tables()]


GRIDS = None


def js_round(x):
    return math.floor(x + .5)


def place_ignored(pal, t, ste, ignore, d3=False, sky=-1, fixed=()):
    """The colours of an ignore line, after the register values are set: each
    (but those in fixed, which a colour line places) into the register whose
    STE value is nearest to its colour in OKLab (lab, the STE's grid; on a tie
    the lower register), of the registers that hold a colour not ignored, not
    sky's, and on a 3D map's palette one of its own side (1..15 or 16..31).
    A colour with no such register stays where it is.  Changes t."""
    used, low = set(), set()
    for i in range(1, 32):
        if i not in ignore:
            used.add(t[i])
            if i <= DIMMED_LAST:
                low.add(t[i])
    for c in sorted(ignore):
        if c in fixed:
            continue
        x = lab(pal[c] & 4095, 15)
        best, at = math.inf, None
        for q in range(1, 16):
            if q not in used or q == sky or (d3 and (q in low) != (c <= DIMMED_LAST)):
                continue
            y = lab(ste[q] & 4095, 15)
            d = (y[0] - x[0]) * (y[0] - x[0]) + (y[1] - x[1]) * (y[1] - x[1]) + \
                (y[2] - x[2]) * (y[2] - x[2])
            if d < best:
                best, at = d, q
        if at is not None:
            t[c] = at


def solve(pal, counts, city, edges_hist, method, seeds, hand, ignore=()):
    """pal: Thalion's 32 colours; counts: points per colour (index -> number);
    city: a 3D city palette (colour 9 is the sky); edges_hist: (hist, edges);
    method: one of METHODS; seeds: a function seed name -> object with tab,
    ste, st (lists) and own (groups), raising SystemExit for a seed that
    cannot be built; hand: (colours, ste, st) dicts of the hand corrections; ignore:
    the colours of the ignore lines, which weigh nothing, touch nothing, never
    move in the search and are put into the nearest register at the end
    (place_ignored).  Returns the best (tab, ste, st), or raises the last
    error."""
    global GRIDS
    if GRIDS is None:
        GRIDS = grids()
    accent = method == METHODS[1]
    hist, edges = edges_hist
    hand_colours, hand_ste, hand_st = hand
    hand_by = {"ste": hand_ste, "st": hand_st}
    X = [GRIDS[0][0][v & 4095] for v in pal]
    total = sum(counts.get(i, 0) for i in range(1, 32)) or 1
    w = []
    for i, (_, a, b) in enumerate(X):
        freq = counts.get(i, 0) / total
        chroma = min(1, math.sqrt(a * a + b * b) / 40)
        w.append((COUNT_SHARE * freq + PICTURE_SHARE * hist[i] + FLOOR_SHARE)
                 * (UI_FACTOR if i >= UI_FIRST else 1)
                 * ((1 + chroma * (.35 + .8 / (1 + 60 * (freq + hist[i])))) if accent else 1)
                 if i and i not in ignore else 0)
    adj = [[] for _ in X]
    for i, j, v in edges:
        if i in ignore or j in ignore:
            continue
        adj[i].append((j, EDGE_FACTOR * v))
        adj[j].append((i, EDGE_FACTOR * v))
    best, loss, fail = None, math.inf, None
    for seed in SEEDS:
        try:
            r = seeds(seed)
        except SystemExit as err:
            fail = err
            continue
        t, V = list(r.tab), {"ste": list(r.ste), "st": list(r.st)}
        ui = set(t[UI_FIRST:])
        lock = {0, *ui, *(t[i] for g in r.own for i in g), *hand_colours.values(),
                *hand_ste, *hand_st}
        protected = set()
        if accent:
            for g in r.own:
                if any(math.sqrt(X[i][1] * X[i][1] + X[i][2] * X[i][2]) >= ACCENT_CHROMA
                       for i in g):
                    q = t[g[0]]
                    protected.add(q)
                    mean = 0
                    for s in (8, 4, 0):
                        mean = mean * 16 + js_round(sum((pal[i] >> s) & 15 for i in g) / len(g))
                    if not city or q != t[9]:
                        V["ste"][q] = hand_ste.get(q, mean)
                        V["st"][q] = hand_st.get(q, (V["ste"][q] >> 1) & 0x777)
        sky = t[9] if city else -1
        groups = {}
        for i in range(1, 32):
            if i not in ignore:
                groups.setdefault(pal[i] & 4095, []).append(i)
        movable = [g for g in groups.values()
                   if all(i < UI_FIRST and t[i] not in lock and t[i] == t[g[0]] for i in g)]
        hw = [(k, V[k], *GRIDS[h]) for h, k in enumerate(("ste", "st"))]
        # a 3D map's palette (st_palettes.st_split): a colour of 1..15 never
        # joins a register of 16..31 or the other way round
        d3 = getattr(r, "d3", False)

        def low(q):
            return t.index(q) <= DIMMED_LAST

        def fit():
            for k, Vk, a, ids in hw:
                for q in range(1, 16):
                    if q == sky or q in protected or q in hand_by[k]:
                        continue
                    den, center = 0, [0, 0, 0]
                    for i in range(1, 32):
                        if t[i] != q:
                            continue
                        den += w[i]
                        for z in range(3):
                            center[z] += w[i] * X[i][z]
                        for j, v in adj[i]:
                            if t[j] != q:
                                den += v
                                y = a[Vk[t[j]]]
                                for z in range(3):
                                    center[z] += v * (X[i][z] + y[z] - X[j][z])
                    if not den:
                        continue
                    x, y, z = (c / den for c in center)
                    lo, hi, dist = -1, 101, math.inf
                    if q in ui:
                        def light(reg):
                            s = n = 0
                            for i in range(UI_FIRST, 32):
                                if t[i] == reg:
                                    s += X[i][0]
                                    n += 1
                            return s / n
                        for j in ui:
                            if j != q:
                                delta, lj = light(q) - light(j), a[Vk[j]][0]
                                if delta > 3:
                                    lo = max(lo, lj + 1)
                                if delta < -3:
                                    hi = min(hi, lj - 1)
                    for ident in ids:
                        pt = a[ident]
                        if pt[0] < lo or pt[0] > hi:
                            continue
                        d = (pt[0] - x) * (pt[0] - x) + (pt[1] - y) * (pt[1] - y) + (pt[2] - z) * (pt[2] - z)
                        if d < dist:
                            dist, Vk[q] = d, ident

        def cost(indices, q=None):
            total = 0
            for _, Vk, a, _ in hw:
                for i in indices:
                    y = a[Vk[t[i] if q is None else q]]
                    for z in range(3):
                        e = y[z] - X[i][z]
                        total += w[i] * e * e
                        for j, v in adj[i]:
                            if q is not None and j in indices:
                                continue
                            d = e - a[Vk[t[j]]][z] + X[j][z]
                            total += (.5 if q is None else 1) * v * d * d
            return total

        fit()
        fit()
        for _ in range(PASSES):
            changed = False
            sizes = [0] * 16
            for i, q in enumerate(t):
                if i not in ignore:
                    sizes[q] += 1
            for g in movable:
                old = t[g[0]]
                if sizes[old] == len(g):
                    continue
                value, target = cost(g, old), old
                for q in range(1, 16):
                    if q != old and q not in lock and sizes[q] and (not d3 or low(q) == low(old)):
                        e = cost(g, q)
                        if e < value - GAIN:
                            value, target = e, q
                if target != old:
                    for i in g:
                        t[i] = target
                    sizes[old] -= len(g)
                    sizes[target] += len(g)
                    changed = True
            fit()
            if not changed:
                break
        place_ignored(pal, t, V["ste"], ignore, d3, sky, hand_colours)
        e = cost(range(32))
        if e < loss:
            loss, best = e, (t, V["ste"], V["st"])
    if best is None:
        raise fail
    return best
