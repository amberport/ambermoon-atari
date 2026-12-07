import sys; import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from svgkit import Pic, K
p = Pic(960, 600, "A wall column of the 3D view, Thalion's way and ours")


def cell(x, y, w, h, kind, label=None, size=11, bold=False):
    f, s = K[kind]
    p.o.append(f'  <rect x="{x}" y="{y}" width="{w}" height="{h}" fill="{f}" stroke="{s}"/>')
    if label is not None:
        p.text(x + w / 2, y + h / 2 + size / 2 - 1, label, size, bold=bold, color='#222', anchor='middle')


# ---- 1: one longword of the buffer ----
p.text(24, 74, "1 · One longword of the 3D buffer: 8 points, 4 planes", 14, bold=True, color='#222')
gx, gy, cw, ch = 130, 106, 38, 26
for c in range(8):
    p.text(gx + c * cw + cw / 2, gy - 18, f"col {c}", 11, anchor='middle')
    p.text(gx + c * cw + cw / 2, gy - 5, f"bit {7 - c}", 10, color='#777', anchor='middle')
for r in range(4):
    p.text(gx - 10, gy + r * ch + 17, f"byte {r} · plane {r}", 11, anchor='end')
    for c in range(8):
        hit = c == 2
        cell(gx + c * cw, gy + r * ch, cw, ch, 'include' if hit else 'plain', '●' if hit else '', 12)
p.text(24, gy + 4 * ch + 24, "A point of column 2 is bit 5 of all four bytes. 72 bytes a row, 144 rows.", 12)
p.text(24, gy + 4 * ch + 42, "Thalion's wall textures have the same layout, 8 texels a longword.", 12)

# ---- 2: Thalion's loop ----
bx, by = 488, 56
p.box(bx, by, 448, 196, 'am2cpu', "2 · Thalion's loop, every point of a column")
code = [
    ("move.l  (a5),d0", "the texel's longword", "R"),
    ("lsr.l   d1,d0", "to the column's bit", ""),
    ("and.l   d4,d0", "only this column", ""),
    ("and.l   d2,(a6)", "clear its bits in the buffer", "R W"),
    ("or.l    d0,(a6)", "set the texel's bits", "R W"),
    ("adda.w  (a2)+,a5", "the next texel row", "R"),
]
for i, (c, what, acc) in enumerate(code):
    y = by + 46 + i * 19
    p.text(bx + 12, y, c, 12, mono=True)
    p.text(bx + 166, y, what, 12)
    p.text(bx + 430, y, acc, 12, bold=True, color='#b04a3a', anchor='end')
p.text(bx + 12, by + 180, "6 memory accesses a point; the 8 columns of a longword: 48", 12, bold=True, color='#222')

# ---- 3: a group with its block ----
p.text(24, 296, "3 · One group of a wall: the block gathered, the edges point by point", 14, bold=True, color='#222')
gx, gy, cw, ch, rows = 70, 330, 30, 13, 16
top = [1, 1, 2, 2, 3, 3, 4, 4]
bot = [14, 14, 13, 13, 12, 12, 11, 11]
b0, b1 = max(top[0], top[7]), min(bot[0], bot[7])
for c in range(8):
    for r in range(rows):
        if top[c] <= r <= bot[c]:
            kind = 'ours' if b0 <= r <= b1 else 'am2cpu'
        else:
            kind = 'plain'
        cell(gx + c * cw, gy + r * ch, cw, ch, kind)
for k in range(4):
    x0 = gx + 2 * k * cw + 3
    p.line([(x0, gy - 6), (x0 + 2 * cw - 6, gy - 6)], arrow=False, color='#4f9a63', width=2)
    p.text(x0 + cw - 3, gy - 11, "pair", 10, color='#4f9a63', anchor='middle')
p.text(gx + 4 * cw, gy + rows * ch + 16, "8 columns = one longword of the buffer", 11, anchor='middle')
p.line([(gx - 6, gy + b0 * ch), (gx - 6, gy + (b1 + 1) * ch)], arrow=False, color='#4f9a63', width=3)
p.text(gx - 12, gy + (b0 + b1 + 1) * ch / 2 + 4, "block", 11, bold=True, color='#4f9a63', anchor='end')
p.text(gx - 12, gy + 2.5 * ch, "edge", 11, color='#c08a2b', anchor='end')
p.text(gx - 12, gy + 13.5 * ch, "edge", 11, color='#c08a2b', anchor='end')

wx = 350
p.box(wx, 330, 172, 78, 'ours', "wall_column", ["144 longwords of ours", "per pair and row:", "2 texels, 1 write"], size=11, tsize=13)
p.line([(gx + 8 * cw + 4, gy + 7 * ch), (wx - 2, 368)])
p.box(wx, 430, 172, 78, 'ours', "into the buffer", ["once a row for the group:", "move.l when all 8 columns", "are the wall's, else and + or"], size=11, tsize=13)
p.line([(wx + 86, 408), (wx + 86, 428)])

# ---- 4: accesses for one row of eight points ----
x4 = 560
p.text(x4, 296, "4 · Memory accesses for one row of 8 columns", 14, bold=True, color='#222')
bars = [
    ("Thalion's loop", 48, 'am2cpu'),
    ("ours, single columns", 33, 'ours'),
    ("ours, pairs", 25, 'ours'),
    ("ST: the renderer's form", 14, 'machine'),
]
scale = 200 / 48
for i, (label, n, kind) in enumerate(bars):
    y = 316 + i * 38
    p.text(x4, y + 14, label, 12)
    f, s = K[kind]
    w = n * scale
    p.o.append(f'  <rect x="{x4 + 150}" y="{y}" width="{w:.0f}" height="22" rx="4" fill="{f}" stroke="{s}"/>')
    p.text(x4 + 150 + w + 8, y + 16, str(n), 13, bold=True, color='#222')
p.text(x4, 476, "Inside the block, a group of 8 columns, counted from", 11, color='#555')
p.text(x4, 491, "the instructions (texels, steps, buffer, wall_column).", 11, color='#555')
p.text(x4, 516, "Measured: STE wall pixel 121 → 95 cycles;", 12, bold=True, color='#222')
p.text(x4, 533, "STE facing a door, from the form: 12.0 → 8.0 VBL a frame.", 12, bold=True, color='#222')

p.legend(24, 566, [('am2cpu', "Thalion's way, point by point"), ('ours', "ours, gathered"),
                   ('include', "one point"), ('machine', "the ST's forms")])
p.save(sys.argv[1])
