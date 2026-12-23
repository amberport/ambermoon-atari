"""W2: one column of a 3D wall, from the map to the screen."""
import sys
from svgkit import Pic

p = Pic(960, 640, "One wall column, from the map to the screen")


def rect(x, y, w, h, fill, stroke='#888888', sw=1):
    p.o.append(f'  <rect x="{x}" y="{y}" width="{w}" height="{h}" fill="{fill}" stroke="{stroke}" stroke-width="{sw}"/>')


# 1: the map from above
p.text(24, 70, "1  The map from above", 14, bold=True)
S = 56
for r in range(3):
    for c in range(3):
        wall = r == 0 or c == 2 or (r == 2 and c == 0)
        rect(40 + c * S, 86 + r * S, S, S, '#c9d6ea' if wall else '#ffffff')
rect(40 + S, 86, S, S, '#8fa9d0', '#5b7bb0', 2)
p.text(40 + S * 1.5, 118, "10/2", 12, bold=True, anchor='middle')
p.o.append(f'  <circle cx="{40 + S * 1.5}" cy="{86 + S * 2.5}" r="7" fill="#b04a3a"/>')
p.text(40 + S * 1.5, 86 + S * 2.5 + 22, "10/4", 12, anchor='middle')
p.line([(40 + S * 1.5, 86 + S * 2.5 - 9), (40 + S * 1.5, 86 + S + 3)])
p.text(222, 170, "768 units:", 12)
p.text(222, 186, "1.5 squares", 12)
p.line([(218, 174), (40 + S * 1.5 + 6, 174)], arrow=False, dash=True)
p.text(24, 276, "wall number 0 of the labyrinth's", 12)
p.text(24, 292, "list, picture 77 of 2Wall3D.amb", 12)

# 2: the window, 2 pixels per point
p.text(340, 70, "2  The 3D window, 144 × 144", 14, bold=True)
wx, wy, Z = 340, 86, 1.5
rect(wx, wy, 144 * Z, 144 * Z, '#f4f1ea')
rect(wx + 8 * Z, wy + 17 * Z, 129 * Z, 85 * Z, '#c9d6ea', '#5b7bb0', 1.5)
rect(wx + 40 * Z, wy + 17 * Z, 8 * Z, 85 * Z, '#4f9a63', '#2f6a3f')
p.line([(wx, wy + 48 * Z), (wx + 144 * Z, wy + 48 * Z)], arrow=False, dash=True)
p.text(wx + 144 * Z + 8, wy + 48 * Z + 4, "horizon, row 48", 11)
p.text(wx + 144 * Z + 8, wy + 17 * Z + 4, "row 17", 11)
p.text(wx + 144 * Z + 8, wy + 102 * Z, "row 101", 11)
p.text(wx + 144 * Z + 8, wy + 75 * Z, "columns 8 to 136", 11)
p.text(wx, wy + 144 * Z + 18, "green: the group of columns 40 to 47", 12)

# 3: the group
p.text(24, 346, "3  One row of the group: screen row 60, texel row 40", 14, bold=True)
p.box(24, 360, 270, 96, "am2cpu", "the wall's picture", [
    "128 × 80 texels, 64 bytes a row", "longword at 40 × 64 + 16:", "texels 32 to 39, four plane bytes"], size=11, tsize=13)
p.box(346, 360, 270, 96, "ours", "Falcon: wall_column, long 43", [
    "pairs 40+41, 42+43, 44+45, 46+47:", "one bit in each plane byte per texel;", "85 rows, then written at once"], size=11, tsize=13)
p.box(668, 360, 268, 96, "ours", "ST: from the wall's form", [
    "four table look-ups, two texels each,", "one longword, straight to the buffer", "(no form yet: the Falcon's way)"], size=11, tsize=13)
p.line([(294, 408), (342, 408)])
p.line([(159, 456), (159, 470), (800, 470), (800, 459)], dash=True)
p.box(24, 490, 592, 50, "lib", "the 3D buffer, 72 bytes a row", [
    "longword at 60 × 72 + 20 = 4340: columns 40 to 47, plane bytes 0 to 3"], size=11, tsize=13)
p.line([(481, 456), (481, 487)])
p.line([(875, 456), (875, 515), (620, 515)])
p.box(24, 560, 592, 50, "hw", "Show_MOVEP_screen: screen row 49 + 60 = 109, x = 32 + 40 = 72", [
    "two longwords become a block of 16 points: 8 plane words (Falcon), 4 (ST)"], size=11, tsize=13)
p.line([(320, 540), (320, 557)])
p.legend(640, 576, [("am2cpu", "Thalion's data"), ("ours", "our loops")])
p.save(sys.argv[1])
