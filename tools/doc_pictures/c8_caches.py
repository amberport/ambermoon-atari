"""C8: every cache of the three machines, by what it serves and by how it knows that it still holds."""
import sys
from svgkit import Pic

p = Pic(960, 862, "The caches: what each keeps, and how it knows that it still holds")
L, LW, R, RW = 150, 370, 540, 380   # left column (Falcon, TT), right column (ST)
p.text(L + LW / 2, 72, "Falcon and TT", 15, bold=True, anchor="middle")
p.text(R + RW / 2, 72, "ST (and mono)", 15, bold=True, anchor="middle")

ROWS = [(84, 72, "files", ""), (168, 72, "tiles", "2D map"), (252, 136, "large", "blocks"),
        (400, 72, "monsters", "combat"), (484, 136, "walls and", "objects, 3D"),
        (632, 72, "colours", ""), (716, 72, "mouse", "pointer")]
for y, h, a, b in ROWS:
    p.box(24, y, 912, h, "plain", dash=True)
    p.text(36, y + 30, a, 13, bold=True)
    if b:
        p.text(36, y + 47, b, 12)


def c(x, y, w, kind, title, *lines):
    p.box(x, y, w, 56, kind, title, lines, size=11, tsize=13)


c(L, 92, R + RW - L, "machine", "Kept file blocks (memtab)", "an unpacked file entry in Thalion's format, after Thalion has freed it; the oldest go first when memory runs short")
c(L, 176, LW, "ours", "Tile cache (Kachel_holen)", "a tile on eight planes with its mask; 1 024 places, 456 KB")
c(R, 176, 186, "am2cpu", "Tile cache (St_kachel)", "1 024 places, 192 KB")
c(R + 194, 176, 186, "am2cpu", "Tile pairs (st_paar)", "two tiles mixed, 34 KB")
p.box(L, 260, LW, 112, "plain", "none", ["converted each time: five planes are copied as they are,", "three are filled with the bank"], size=11, tsize=13, dash=True)
c(R, 260, RW, "ours", "Central cache (St_block_cache)", "converted lines; 256 KB, and up to 8 × 64 KB from TOS")
c(R, 324, RW, "ours", "Memo list (St_block)", "16 points of one line, the source itself is the key; 32 KB")
c(L, 408, LW, "ours", "Shape cache (Zk_take)", "a monster at one size, five planes and mask; 256 KB")
c(R, 408, RW, "ours", "Central cache (St_cache_take)", "zoomed shapes and their lines, in the same ring as above")
p.box(L, 492, LW, 112, "plain", "none", ["drawn from Thalion's data, the bank added on the way;", "prepared walls gained nothing on the 68030"], size=11, tsize=13, dash=True)
c(R, 492, 186, "files", "Colour copies", "walls in registers")
c(R + 194, 492, 186, "files", "Wall forms", "30 KB each, at most 64")
c(R, 556, RW, "machine", "Parks (sab_parken)", "the colour copies of up to six maps the party has left")
p.box(L, 640, LW, 56, "plain", "none", ["a palette is a bank of colour registers"], size=11, tsize=13, dash=True)
c(R, 640, RW, "ours", "Register tables (St_bauen)", "32 colours to 16 registers, for 8 palettes")
c(L, 724, R + RW - L, "files", "Pointer images", "the pointer shifted to each of 16 positions; the ST keeps them once for each screen area")

p.text(24, 816, "How it knows:", 12, bold=True)
p.legend(130, 804, [("ours", "compares the source"), ("am2cpu", "counts changes"), ("files", "is told"), ("machine", "goes by the file entry")])
p.text(24, 844, "The tile pairs rest on the tiles: each tile made gets a new stamp, and a pair is found by its two stamps.", 12)
p.save(sys.argv[1])
