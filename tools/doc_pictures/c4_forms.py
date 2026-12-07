import sys; import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from svgkit import Pic, K
p = Pic(960, 640, "The renderer's form of a wall (the ST), its tables and its life")


def rect(x, y, w, h, kind, label=None, size=11, bold=False, rx=3):
    f, s = K[kind]
    p.o.append(f'  <rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{rx}" fill="{f}" stroke="{s}"/>')
    if label is not None:
        p.text(x + w / 2, y + h / 2 + size / 2 - 1, label, size, bold=bold, color='#222', anchor='middle')


# ---- row 1: Thalion's wall and the form ----
p.box(24, 60, 250, 150, 'thalion', "Thalion's wall, as loaded",
      ["128 × 80 texels", "80 rows of 64 bytes", "8 texels a longword, 4 planes",
       "Thalion's code reads it; it", "stays as it is"], size=12)
p.line([(274, 135), (352, 135)])
p.text(313, 122, "made once", 11, bold=True, anchor='middle')
p.text(313, 156, "while the view", 10, color='#555', anchor='middle')
p.text(313, 169, "stands", 10, color='#555', anchor='middle')
p.box(354, 60, 582, 150, 'machine', "The renderer's form · about 30 KB")
for q in range(4):
    rect(370 + q * 66, 104, 60, 50, 'plain', f"W{q}", 12, True)
p.text(370, 172, "W: a word a texel, code << 6", 12, mono=False)
p.text(370, 188, "four quarters of 32 columns", 12)
for h in range(2):
    rect(650 + h * 132, 104, 126, 50, 'plain', f"B{h}", 12, True)
p.text(650, 172, "B: a byte a texel, code << 2", 12)
p.text(650, 188, "two halves of 64 columns", 12)
p.text(370, 98, "each part 80 rows of 64 bytes: Thalion's step lists walk them unchanged", 11, color='#555')

# ---- row 2: one look-up for two points ----
p.text(24, 250, "Two points of a pair from one table entry: no shift, no mask", 14, bold=True, color='#222')
p.box(24, 266, 200, 62, 'plain', "W of the left column", ["`code_L << 6`"], size=12, tsize=12)
p.box(24, 338, 200, 62, 'plain', "B of the right column", ["`code_R << 2`"], size=12, tsize=12)
p.box(24, 410, 200, 62, 'plain', "the pair's place", ["`(k − 1) × 1024`"], size=12, tsize=12)
for y in (297, 369, 441):
    p.line([(224, y), (262, 369)])
p.box(264, 330, 150, 78, 'ours', "or", ["= byte offset", "of the entry"], size=12, tsize=13, center=True)
p.line([(414, 369), (452, 369)])
p.box(454, 316, 190, 106, 'ours', "tex_pairs", ["7 tables of 16 × 16", "longwords, one per", "place of the pair, in", "the frame's colours"], size=12, tsize=13)
p.line([(644, 369), (676, 369)])
# the resulting longword, pair at bits 5 and 4 (k = 5)
gx, gy, cw, ch = 728, 318, 25, 22
p.text(gx + 4 * cw, gy - 6, "the entry, k = 5", 11, bold=True, anchor='middle')
for r in range(4):
    p.text(gx - 6, gy + r * ch + 15, f"plane {r}", 10, anchor='end')
    for c in range(8):
        kind = 'include' if c in (2, 3) else 'plain'
        rect(gx + c * cw, gy + r * ch, cw, ch, kind, rx=0)
p.text(gx + 4 * cw, gy + 4 * ch + 16, "both points at bits 5 and 4,", 11, anchor='middle')
p.text(gx + 4 * cw, gy + 4 * ch + 30, "all four plane bytes", 11, anchor='middle')
p.box(264, 456, 672, 50, 'note', None,
      ["A wall close in front (Tc_uniform): four pairs a row, four entries ORed, the group's longword written",
       "straight into the buffer: 14 memory accesses for 8 points, against Thalion's 48."], size=12)

# ---- row 3: life of a form ----
p.text(24, 540, "A form's life", 14, bold=True, color='#222')
y = 554
p.box(24, y, 170, 66, 'plain', "no form", ["drawn from the colour", "copy, as before"], size=11, tsize=13)
p.line([(194, y + 33), (238, y + 33)])
p.text(216, y + 24, "stands", 10, color='#555', anchor='middle')
p.box(240, y, 170, 66, 'machine', "form", ["drawn from it;", "one made a frame"], size=11, tsize=13)
p.line([(410, y + 22), (454, y + 22)])
p.line([(454, y + 46), (410, y + 46)])
p.text(432, y + 14, "freed", 10, color='#555', anchor='middle')
p.text(432, y + 62, "back", 10, color='#555', anchor='middle')
p.box(456, y, 220, 66, 'machine', "kept with its block", ["Thalion freed the wall; the", "same handle comes back"], size=11, tsize=13)
p.line([(676, y + 33), (720, y + 33)])
p.text(698, y + 24, "goes", 10, color='#555', anchor='middle')
p.box(722, y, 214, 66, 'plain', "back to TOS", ["the block goes or is killed;", "or memory runs short"], size=11, tsize=13)
p.save(sys.argv[1])
