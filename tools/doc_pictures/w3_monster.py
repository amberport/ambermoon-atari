"""W3: a monster in the combat picture, from the file to the screen."""
import sys
from svgkit import Pic

p = Pic(960, 826, "A monster, from the file to the screen")

BANDS = [(62, 116, "once", "per fight"), (188, 116, "every", "frame"), (314, 196, "first and", "second time"),
         (520, 152, "from the", "second time"), (682, 84, "at the", "swap")]
for y, h, a, b in BANDS:
    p.box(24, y, 912, h, "plain", dash=True)
    p.text(36, y + 24, a, 12, bold=True)
    p.text(36, y + 40, b, 12, bold=True)

p.box(150, 76, 340, 88, "files", "Monster_gfx.amb, entry 16", [
    "12 frames of 80 × 54 points, 5 planes", "Monster_char_data.amb, entry 2:", "display size 40 × 27, order of the frames"], size=11, tsize=13)
p.box(580, 76, 340, 88, "thalion", "Combat_ModInit", [
    "loads through Load_subfile (our library),", "recolours, gives every monster a COMOB:", "place X = 60, Z = 128, size, frame"], size=11, tsize=13)
p.line([(490, 120), (576, 120)])

p.box(150, 202, 340, 88, "thalion", "Process_COMOB", [
    "divided by the distance Z + 512:", "32 × 21 points at (192, 104)", "its rectangle goes on the list if it changed"], size=11, tsize=13)
p.box(580, 202, 340, 88, "thalion", "Draw_all_COMOBs, per rectangle", [
    "clip area, background, then all objects;", "size not that of the picture:", "`Draw_zoom_shape  80×54 → 32×21`"], size=11, tsize=13)
p.line([(490, 246), (576, 246)])
p.line([(750, 164), (750, 183), (320, 183), (320, 199)])

p.box(150, 328, 770, 56, "thalion", "Zoom_tabellen (from AM2_CPU)", [
    "steps of 2 or 3: line 113 of the screen shows line 23 of the picture, column 223 shows column 79"], size=11, tsize=13)
p.line([(750, 290), (750, 325)])
p.box(150, 406, 340, 90, "machine", "Falcon, TT: zm_punkt", [
    "per point: five planes, bit by bit,", "16 points in five registers and a mask,", "then the bank as planes 5 to 7"], size=11, tsize=13)
p.box(580, 406, 340, 90, "machine", "ST: zr_row", [
    "per frame: every point becomes colour × 32,", "per colour: a slot of code for its register;", "the point's word jumps to its slot"], size=11, tsize=13)
p.line([(320, 384), (320, 403)])
p.line([(750, 384), (750, 403)])

p.box(150, 534, 340, 124, "ours", "Falcon, TT: shape cache (Zk_take)", [
    "the whole shape: per 16 points", "mask + 5 planes = 12 bytes", "spider: 782 bytes + 2 700 of source to compare",
    "pool 256 KB; bank added when drawn"], size=11, tsize=13)
p.box(580, 534, 340, 124, "ours", "ST: shape cache (St_cache_take)", [
    "the whole shape: per 16 points", "mask + 4 planes = 10 bytes, already registers", "key with the colour table of every line",
    "in the ST's central cache"], size=11, tsize=13)
p.line([(320, 496), (320, 531)])
p.line([(750, 496), (750, 531)])

p.box(150, 696, 770, 56, "hw", "Switch_screens", [
    "zk_replay has drawn the window the call asked for; the next frame copies the changed rectangles to the other screen"], size=11, tsize=13)
p.line([(320, 658), (320, 693)])
p.line([(750, 658), (750, 693)])
p.legend(24, 794, [("files", "game file"), ("thalion", "Thalion's code"), ("ours", "our library"), ("machine", "its machine part"), ("hw", "screen")])
p.save(sys.argv[1])
