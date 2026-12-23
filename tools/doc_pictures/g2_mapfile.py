"""G2: what a map file holds, and how a square leads to its events."""
import sys
from svgkit import Pic

p = Pic(960, 560, "A map file, and the way from a square to its events")

p.text(24, 70, "The file (one entry of nMap_data.amb)", 14, bold=True)
PARTS = [
    ("header, 12 bytes", "kind, size, tiles, music, palette, world", "lib", 44),
    ("32 characters of 10 bytes", "who, how they move, their chain", "ours", 44),
    ("the squares, from $14C", "2D: 4 bytes each, 3D: 2 bytes each", "thalion", 60),
    ("chains", "a count, then the number of each first event", "am2cpu", 44),
    ("events of 12 bytes", "a count, then the events of all chains", "am2cpu", 60),
    ("paths and places of the characters", "288 squares for a day, or one square", "ours", 44),
    ("Goto points", "names for the automap's travel (3D)", "lib", 44),
    ("automap icons", "one byte per chain (3D)", "lib", 44),
]
y, at = 84, {}
for title, line, colour, h in PARTS:
    p.box(24, y, 330, h, colour, title, [line], size=11, tsize=13)
    at[title.split()[0].strip(",")] = y + h / 2
    y += h + 4

p.text(430, 70, "One square", 14, bold=True)
p.box(430, 84, 506, 62, "thalion", None,
      ["2D:  underlay (1 byte)  |  chain (1 byte)  |  overlay (1 word)",
       "3D:  wall or object group (1 byte)  |  chain (1 byte)"], size=13)
p.line([(354, at["the"]), (392, at["the"]), (392, 115), (426, 115)])

p.text(430, 186, "Example: map 258, square 2,15", 14, bold=True)
p.box(430, 200, 150, 46, "thalion", "chain 3", ["byte 1 of the square"], size=11, tsize=13)
p.box(620, 200, 316, 46, "am2cpu", "entry 3 of the chains: event 2",
      ["entries count from 1, events from 0"], size=11, tsize=13)
p.line([(580, 223), (616, 223)])

p.box(430, 286, 506, 66, "am2cpu", "event 2: Show_pictxt (4)",
      ["b1 = 1: picture     b2 = 1: only when walking     b5 = 1: text",
       "next = 3"], size=12, tsize=13)
p.line([(778, 246), (778, 282)])
p.box(430, 392, 506, 66, "am2cpu", "event 3: Modify (14)",
      ["b1 = 1: an event bit     b2 = 1: set     w6 = 16450: which one",
       "next = $FFFF: the end"], size=12, tsize=13)
p.line([(683, 352), (683, 388)])
p.text(430, 484, "16450 = (258 - 1) * 64 + 3 - 1, the chain's own bit: the picture comes once.", 12)
p.legend(24, 526, [("thalion", "the map"), ("am2cpu", "chains and events"), ("ours", "characters"), ("lib", "the rest")])
p.save(sys.argv[1])
