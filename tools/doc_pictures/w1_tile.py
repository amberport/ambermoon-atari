"""W1: one tile of the 2D map, from the file to the screen."""
import sys
from svgkit import Pic

p = Pic(960, 742, "One tile, from the file to the screen")

BANDS = [(62, 132, "once", "per map"), (204, 128, "every", "frame"), (342, 148, "once per", "tile and colour"),
         (500, 100, "every", "frame"), (610, 84, "at the", "swap")]
for y, h, a, b in BANDS:
    p.box(24, y, 912, h, "plain", dash=True)
    p.text(36, y + 24, a, 12, bold=True)
    p.text(36, y + 40, b, 12, bold=True)

p.box(150, 76, 340, 104, "files", "2Icon_gfx.amb, entry 4", [
    "111 460 bytes, JH-encrypted and packed", "", "Icon_data.amb, entry 4", "2 500 records of 8 bytes, one per icon"], size=11, tsize=13)
p.box(580, 76, 340, 104, "ours", "Load_subfile (our library)", [
    "decrypts and unpacks; gives a handle", "Icongfx_handle: 190 720 bytes = 1 192 frames",
    "of 16 lines × 5 plane words (160 bytes)", "exactly as the Amiga has them"], size=11, tsize=13)
p.line([(490, 128), (576, 128)])

p.box(150, 218, 340, 100, "thalion", "Display_2D_map", [
    "place 14/2 of the map: underlay 62, overlay 654", "Get_icon_frame_address: which frame now?",
    "a0 = block + (frame − 1) × 160"], size=11, tsize=13)
p.box(580, 218, 340, 100, "thalion", "the two calls", [
    "`Put_unmasked_icon  frame 62`", "`Put_masked_icon    frame 636 to 639`",
    "at (96, 65), d4 = 0, d5 = 5"], size=11, tsize=13)
p.line([(490, 268), (576, 268)])
p.line([(750, 180), (750, 200), (320, 200), (320, 215)])

p.box(150, 356, 340, 120, "ours", "Falcon, TT: Kachel_holen", [
    "key: address, colour, planes + all source bytes", "miss: 5 planes widened to 8, mask kept",
    "entry: copy 160 + mask 32 + picture 256 bytes", "1 024 entries"], size=11, tsize=13)
p.box(580, 356, 340, 120, "ours", "ST: St_kachel", [
    "key: address, colour table, planes, load count", "miss: 5 planes through the table to 4, mask kept",
    "entry: picture 128 + mask 32 bytes", "1 024 entries; then the pair of both tiles"], size=11, tsize=13)
p.line([(660, 318), (660, 336), (320, 336), (320, 353)])
p.line([(750, 318), (750, 353)])

p.box(150, 514, 340, 72, "machine", "underlay copied, overlay mixed", [
    "16 lines × 16 bytes; overlay:", "(screen and not mask) or picture"], size=11, tsize=13)
p.box(580, 514, 340, 72, "machine", "the pair copied", [
    "16 lines × 8 bytes, once for both tiles;", "the underlay alone is not written"], size=11, tsize=13)
p.line([(320, 476), (320, 511)])
p.line([(750, 476), (750, 511)])

p.box(150, 624, 770, 56, "hw", "Switch_screens", [
    "pointer and dragged item into the back screen, screens swapped, wait for the VBL, both taken out of the new back screen"],
      size=11, tsize=13)
p.line([(320, 586), (320, 621)])
p.line([(750, 586), (750, 621)])
p.legend(24, 710, [("files", "game file"), ("thalion", "Thalion's code"), ("ours", "our library"), ("machine", "its machine part"), ("hw", "screen")])
p.save(sys.argv[1])
