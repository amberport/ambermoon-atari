import sys; import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from svgkit import Pic
p = Pic(960, 912, "Thirty-two colours in black and white (the SM124)")

# ---- the rule of MONO_SETS.S, for a made-up palette without a sky ----
VAR = [0, 1, 8, 2, 4, 9, 6, 3, 12, 5, 10, 14, 7, 13, 11, 15]
FIRST, COUNT = [0, 1, 5, 7, 9, 11, 15], [1, 4, 2, 2, 2, 4, 1]
UI = [0, 8, 9, 6, 11, 15]                       # colours 26..31, MONO_UI_PAT


def luma(c):
    return 3 * c[0] + 6 * c[1] + c[2]


def level(c, gain):
    v = luma(c) * gain >> 8
    if v < 30: return 0
    if v < 55: return 1
    if v >= 115: return 6
    if v >= 90: return 5
    if max(c) - min(c) < 6: return 2
    return 3 if c[0] == max(c) else 4


def rule(pal):
    top = max(luma(c) for c in pal[1:26])
    gain = 512 if top <= 75 else 150 * 256 // top
    turn, out = [0] * 7, [0] * 32
    for n in sorted(range(1, 26), key=lambda n: (luma(pal[n]), n)):
        lv = level(pal[n], gain)
        out[n] = VAR[FIRST[lv] + turn[lv]]
        turn[lv] = (turn[lv] + 1) % COUNT[lv]
    out[26:] = UI
    return out


def dots(x, y, rows, s, frame=True):
    """rows of 0/1, a set dot white, s pixels a dot"""
    w, h = len(rows[0]) * s, len(rows) * s
    d = []
    for j, r in enumerate(rows):
        i = 0
        while i < len(r):
            n = i
            while n < len(r) and r[n]:
                n += 1
            if n > i:
                d.append(f'M{i} {j}h{n - i}')
            i = n + 1
    st = ' stroke="#666"' if frame else ''
    p.o.append(f'  <rect x="{x}" y="{y}" width="{w:g}" height="{h:g}" fill="#111"{st}/>')
    if d:
        p.o.append(f'  <path transform="translate({x} {y}) scale({s}) translate(0 .5)" d="{"".join(d)}" stroke="#fff"/>')


def tile(v, nx, ny):
    return [[v >> (2 * (j & 1) + (i & 1)) & 1 for i in range(2 * nx)] for j in range(2 * ny)]


# ---- A: brightness to level to pattern ----
def ramp(a, b, n):
    return [tuple(round(a[k] + (b[k] - a[k]) * i / max(n - 1, 1)) for k in range(3)) for i in range(n)]


pal = [(0, 0, 0)] + ramp((4, 2, 1), (10, 7, 4), 5) + ramp((2, 4, 2), (10, 13, 6), 7) \
    + ramp((1, 2, 6), (8, 11, 15), 6) + ramp((9, 1, 1), (15, 8, 3), 3) + ramp((12, 11, 7), (15, 14, 11), 4) \
    + [(k, k, k) for k in (2, 4, 6, 8, 10, 12)]
pat = rule(pal)
p.text(24, 74, "1. A colour becomes one of five levels, a level one of its patterns", 13, bold=True, color='#222')
levels = [("black", "below 30", [0]), ("one dot of four", "30–54", [1, 8, 2, 4]),
          ("two dots: grey", "55–89", [9, 6]), ("two: red largest", "", [3, 12]), ("two: other hue", "", [5, 10]),
          ("three dots", "90–114", [14, 7, 13, 11]), ("white", "from 115", [15])]
x = 24
for name, rng, vs in levels:
    w = max(len(vs) * 32 - 4, len(name) * 6.4)
    p.text(x, 96, name, 11.5, color='#222')
    if rng:
        p.text(x, 111, rng, 11, color='#777')
    for i, v in enumerate(vs):
        dots(x + i * 32, 118, tile(v, 2, 2), 7)
    x += w + 22
p.text(24, 166, "Brightness 3R + 6G + B of the Amiga colour (0–150), stretched per palette. Each pattern is shown twice across and down.", 11.5, color='#555')
CW, X0, Y0 = 28.6, 24, 188
p.text(24, Y0 - 4, "A palette (colours made up) and what it becomes:", 12)
for n, c in enumerate(pal):
    cx = X0 + n * CW + 1
    p.o.append(f'  <rect x="{cx:g}" y="{Y0 + 4}" width="26" height="22" fill="#{c[0]:x}{c[1]:x}{c[2]:x}" stroke="#555"/>')
    p.text(cx + 13, Y0 + 19, str(n), 10, color='#fff' if luma(c) < 75 else '#222', anchor='middle')
    dots(round(cx, 1), Y0 + 32, tile(pat[n], 6, 6), 2.15)
p.text(24, Y0 + 76, "Colour 0 is transparent, and only colour 0. Another black shows the same dots and still covers. 26–31, the UI ramp, take fixed patterns.", 12)

# ---- B: the layout ----
YB = 300
p.text(24, YB, "2. The same 160 bytes hold a line of the game", 13, bold=True, color='#222')
p.box(24, YB + 12, 440, 128, 'machine', "ST low: a group of 16 points", [], size=12)
for k in range(4):
    p.o.append(f'  <rect x="{36 + k * 104}" y="{YB + 44}" width="98" height="26" fill="#fff" stroke="#3f8aa0"/>')
    p.text(36 + k * 104 + 49, YB + 61, f"plane {k}, a word", 11.5, anchor='middle')
p.text(36, YB + 92, "point i: bit 15−i of each word;", 12)
p.text(36, YB + 109, "the four bits are a register number", 12)
p.text(36, YB + 126, "8 bytes a group, side by side", 12, color='#555')
p.box(496, YB + 12, 440, 128, 'ours', "The SM124: the same 16 points", [], size=12)
for r, (a, b, lab) in enumerate((("0", "1", "upper row, at line + 4g"), ("2", "3", "lower row, at line + 80 + 4g"))):
    y = YB + 40 + r * 28
    for i in range(8):
        for j, bit in enumerate((a, b)):
            xx = 508 + i * 26 + j * 12
            p.o.append(f'  <rect x="{xx}" y="{y}" width="12" height="22" fill="{"#fff" if i != 2 else "#fffbe6"}" stroke="#4f9a63"/>')
            p.text(xx + 6, y + 15, bit, 10, anchor='middle')
    p.text(722, y + 15, "… a long, " + lab, 11)
p.text(508, YB + 112, "point i: its pattern bits 0, 1 side by side above, 2, 3 below;", 12)
p.text(508, YB + 129, "the four bits are the picture itself", 12)

# ---- C: where a colour becomes a pattern ----
YC = 474
p.text(24, YC, "3. Where Thalion's colour numbers become patterns", 13, bold=True, color='#222')
Y = YC + 12
p.box(24, Y, 190, 260, 'thalion')
for i, (a, b) in enumerate((("a new palette", "32 Amiga colours"), ("tiles, blocks, items", "five planes or fewer"),
                            ("text, boxes", "a shape and one colour"), ("walls, objects", "four planes, colours 0–15"),
                            ("monsters", "five planes, shrunk"))):
    p.text(36, Y + i * 53 + 21, a, 12.5, bold=True, color='#222')
    p.text(36, Y + i * 53 + 38, b, 11.5)
rows = [('ours', "Mono_set", "once a palette: 32 patterns", 0), ('ours', "St_block", "once a tile or block", 1),
        ('ours', "Zeilenfarbe", "once for lines of one set", 2), ('ours', "sab_block_faerben, wall forms", "once a wall, then kept", 3),
        ('ours', "zoom loops, one per set", "point by point, then kept", 4)]
mid = []
for kind, a, b, i in rows:
    y = Y + i * 53
    p.box(250, y, 236, 48, kind, a, [b], size=11.5, tsize=12.5)
    mid.append(y + 24)
    p.line([(214, y + 24), (248, y + 24)])
right = [('machine', "the set of the line", "every other row reads it", 0), ('machine', "tile and block cache", "layout M: copy", 1),
         None, ('machine', "3D buffer", "pattern bits as planes", 3), ('machine', "shape cache", "pattern bits as planes", 4)]
for r in right:
    if r:
        kind, a, b, i = r
        p.box(522, Y + i * 53, 190, 48, kind, a, [b], size=11.5, tsize=12.5)
        p.line([(486, mid[i]), (520, mid[i])])
p.box(752, Y + 53, 184, 207, 'hw', "The screen", ["640 × 400, one plane", "", "what is drawn is shown;", "no copy, no compare,", "no palette, no Timer B"], size=12)
p.line([(712, mid[1]), (750, mid[1])])
p.line([(486, mid[2]), (750, mid[2])])
p.line([(712, mid[3]), (750, mid[3])]); p.line([(712, mid[4]), (750, mid[4])])

# ---- D: floor, ceiling, sky ----
YD = 776
M = ((0, 32, 8, 40, 2, 34, 10, 42), (48, 16, 56, 24, 50, 18, 58, 26), (12, 44, 4, 36, 14, 46, 6, 38),
     (60, 28, 52, 20, 62, 30, 54, 22), (3, 35, 11, 43, 1, 33, 9, 41), (51, 19, 59, 27, 49, 17, 57, 25),
     (15, 47, 7, 39, 13, 45, 5, 37), (63, 31, 55, 23, 61, 29, 53, 21))


def gradient(x, y, light, cols=112, rows=52):
    n = rows // 2
    out = []
    for r in range(rows):
        v = round(light(r // 2 / (n - 1)))
        out.append([int(M[r & 7][i & 7] < v) for i in range(cols)])
    dots(x, y, out, 1.6)


p.text(24, YD, "4. Floor, ceiling and sky of the 3D view: each row its own light", 13, bold=True, color='#222')
gradient(24, YD + 12, lambda t: 24 * (1.5 - 1.2 * t))
gradient(220, YD + 12, lambda t: 28 * (0.4 + 0.8 * t))
p.text(24, YD + 111, "ceiling, down to the horizon", 11.5, color='#555')
p.text(220, YD + 111, "floor, from the horizon down", 11.5, color='#555')
p.box(420, YD + 12, 516, 84, 'ours', "Mono_fl_claim, after Thalion's fill", ["a dot is white where the 8 × 8 matrix is below the row's light: 65 levels;", "one longword a row, eight points wide; walls and objects keep 2 × 2;", "the sky takes Thalion's own colour of each row (Current_sky)"], size=12)
p.save(sys.argv[1])
