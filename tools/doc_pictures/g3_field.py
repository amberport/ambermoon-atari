"""G3: the battlefield as a table and on the screen."""
import sys
from svgkit import Pic

p = Pic(960, 560, "The battlefield: thirty squares, and how they become a picture")

p.text(24, 70, "Combat_matrix", 14, bold=True)
S = 46
X, Y = 60, 92
MON = {(1, 0), (3, 0), (2, 1), (0, 2), (4, 2)}
PARTY = {(1, 3), (2, 3), (4, 3), (3, 4)}
for r in range(5):
    p.text(40, Y + r * S + 28, str(r), 12, anchor="middle")
    for c in range(6):
        kind = "am2cpu" if r < 3 else "machine" if r == 3 else "thalion"
        p.box(X + c * S, Y + r * S, S - 4, S - 4, kind, rx=3)
        if (c, r) in MON:
            p.text(X + c * S + S / 2 - 2, Y + r * S + 27, "M", 15, bold=True, anchor="middle", color="#8a5a00")
        if (c, r) in PARTY:
            p.text(X + c * S + S / 2 - 2, Y + r * S + 27, "P", 15, bold=True, anchor="middle", color="#2f4f80")
p.text(X, Y + 5 * S + 18, "0 to 2: the monsters' rows at the start", 12)
p.text(X, Y + 5 * S + 36, "3: both sides may stand here", 12)
p.text(X, Y + 5 * S + 54, "4: party only; from here one can flee", 12)
p.text(X, Y + 5 * S + 82, "A square holds a pointer to whoever", 12)
p.text(X, Y + 5 * S + 100, "stands there, or 0.", 12)

p.text(400, 70, "The window, 320 x 95 points: rows 0 to 3 of the matrix", 14, bold=True)
sc = 1.7
WX, WY = 400, 92
p.box(WX, WY, int(320 * sc), int(95 * sc), "note", rx=2)
CX, CY, H = 160, 80, 57


def scr(x, y3, z):
    f = 512 / (512 + z)
    return WX + (CX + x * f) * sc, WY + (CY - 37 - (y3 - H) * f) * sc, f


for r in range(4):
    z = (2 - r) * 128
    a = [scr(((c - 3) * 2 + 1) * 20, 0, z) for c in range(6)]
    for (c, (x, y, f)) in enumerate(a):
        w, h = 32 * f * sc, 40 * f * sc
        low = WY + int(95 * sc)
        if (c, r) in MON:
            p.box(round(x - w / 2, 1), round(y - h, 1), round(w, 1), round(min(y, low) - (y - h), 1), "am2cpu", rx=3)
            p.text(round(x, 1), round(y - h / 2 + 5, 1), "M", 13, bold=True, anchor="middle", color="#8a5a00")
        elif r < 2:
            p.line([(round(x - 6, 1), round(y, 1)), (round(x + 6, 1), round(y, 1))], arrow=False, color="#b9a56a")

p.text(400, 284, "The same picture, 48 points high, in each row", 14, bold=True)
x = 400
for r in range(4):
    z = (2 - r) * 128
    f = 512 / (512 + z)
    h = 48 * f
    p.box(x, round(384 - h * 1.3, 1), round(40 * f * 1.3, 1), round(h * 1.3, 1), "am2cpu", rx=3)
    p.text(x, 404, "row %d" % r, 12, bold=True)
    p.text(x, 421, "Z = %d" % z, 11)
    p.text(x, 437, "x %.2f: %d points" % (f, int(h)), 11)
    x += 136
p.text(400, 470, "size and place on the screen = value x 512 / (512 + Z)", 12, mono=True)
p.text(400, 490, "Only row 2 has the size the monster was given in its record; the other rows are zoomed.", 12)

p.legend(24, 524, [("am2cpu", "monsters"), ("machine", "both"), ("thalion", "party"), ("note", "the combat window")])
p.save(sys.argv[1])
