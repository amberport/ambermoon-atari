"""lower_border.py -- which of the Amiga's 256 picture rows the ST intros show.

Draws two pictures for docs/developer/ and docs/testers/: the fantasy intro
and the intro, each scene as the Falcon shows it at RGB with PAL (all 256
rows of Thalion's picture), and on it the rows the ST shows with
LOWER_BORDER=OPEN (the lower border opened: the lines the program fills;
how many of them a monitor shows depends on the monitor) and with LOWER_BORDER=CLOSED (200 lines, for LCD screens).

The frames come from Hatari (Falcon, RGB), for example:

    sh tools/hatari/teste.sh -m rgb -p AMBFILES/INTRO.TOS -o DIR/intro \\
        -v 900,1500,4500,5400,6300,8100
    sh tools/hatari/teste.sh -m rgb -p AMBFILES/FANTASY.TOS -o DIR/fairy -v 1400

    python3 tools/doc_pictures/lower_border.py DIR [OUT_DIR]

The row numbers follow the ST programs (fantasy_st_defs.i, the WINDOW_*
constants of intro_st_defs.i and where INTRO_ST.S sets them): the fairy's ST line 0 is Amiga row
22, the intro's ST line 0 is Amiga row 0 (raster line $2C).
"""
import os
import sys

from PIL import Image, ImageDraw, ImageEnhance, ImageFont

# Hatari's frame at RGB, 50 Hz: the 256 rows doubled from y 24, x 20..659
FRAME_X, FRAME_Y, ROW_PX = 20, 24, 2
W, H = 640, 256 * ROW_PX
LEFT, TOP, GAP = 64, 54, 24            # ruler, panel title, space between
OPEN_C = (0, 190, 255)                 # dashed
CLOSED_C = (255, 214, 0)               # solid
INK, DIM, BG = (236, 230, 218), (163, 155, 139), (23, 21, 15)

# ST lines 0..247 of the intro's screens (ST_LINES), 0..233 of the fairy's
# (Amiga rows 22..255): what the opened border carries.
# scene, VBL of the frame, rows shown with OPEN, rows shown with CLOSED
INTRO = [
    ("Thalion logo", 900, (0, 247), (0, 199)),
    ("Credits in space", 1500, (0, 247), (40, 239)),
    ("Gemstone", 4500, (0, 247), (0, 199)),
    ("Twinlake", 5400, (0, 247), (32, 231)),
    ("Meteor", 6300, (0, 247), (0, 199)),
    ("Menu", 8100, (0, 247), (24, 223)),
]
FAIRY = [
    ("Fantasy intro", 1400, (22, 255), (22, 221)),
]


def font(size, bold=False):
    name = "DejaVuSans-Bold.ttf" if bold else "DejaVuSans.ttf"
    for d in ("/usr/share/fonts/truetype/dejavu", "/usr/share/fonts/dejavu"):
        p = os.path.join(d, name)
        if os.path.exists(p):
            return ImageFont.truetype(p, size)
    return ImageFont.load_default()


def dashed_h(d, x0, x1, y, colour, width=3, dash=14, space=8):
    x = x0
    while x < x1:
        d.line([(x, y), (min(x + dash, x1), y)], fill=colour, width=width)
        x += dash + space


def dashed_v(d, x, y0, y1, colour, width=3, dash=14, space=8):
    y = y0
    while y < y1:
        d.line([(x, y), (x, min(y + dash, y1))], fill=colour, width=width)
        y += dash + space


def panel(frame, title, open_rows, closed_rows):
    """One scene: the 256 rows, dimmed where the ST does not show them."""
    pic = Image.open(frame).convert("RGB").crop((FRAME_X, FRAME_Y, FRAME_X + W, FRAME_Y + H))
    out = Image.new("RGB", (LEFT + W + 8, TOP + H + 8), BG)
    faint = ImageEnhance.Brightness(pic).enhance(0.25)
    half = ImageEnhance.Brightness(pic).enhance(0.6)
    out.paste(faint, (LEFT, TOP))
    o0, o1 = open_rows[0] * ROW_PX, (open_rows[1] + 1) * ROW_PX
    c0, c1 = closed_rows[0] * ROW_PX, (closed_rows[1] + 1) * ROW_PX
    out.paste(half.crop((0, o0, W, o1)), (LEFT, TOP + o0))
    out.paste(pic.crop((0, c0, W, c1)), (LEFT, TOP + c0))
    d = ImageDraw.Draw(out)
    # OPEN: dashed, the full width; CLOSED: solid, inset so both stay visible
    ox0, ox1 = LEFT + 1, LEFT + W - 2
    dashed_h(d, ox0, ox1, TOP + o0, OPEN_C)
    dashed_h(d, ox0, ox1, TOP + o1 - 1, OPEN_C)
    dashed_v(d, ox0, TOP + o0, TOP + o1 - 1, OPEN_C)
    dashed_v(d, ox1, TOP + o0, TOP + o1 - 1, OPEN_C)
    d.rectangle([LEFT + 7, TOP + c0 + 3, LEFT + W - 8, TOP + c1 - 4], outline=CLOSED_C, width=3)
    # the ruler: Amiga rows at the window edges, row 0 and 255
    f = font(13)
    marks = sorted({0, 255, open_rows[0], open_rows[1], closed_rows[0], closed_rows[1]})
    last = -99
    for r in marks:
        y = TOP + r * ROW_PX + (ROW_PX if r in (open_rows[1], closed_rows[1], 255) else 0)
        colour = CLOSED_C if r in closed_rows else OPEN_C if r in open_rows else DIM
        d.line([(LEFT - 10, y), (LEFT - 2, y)], fill=colour, width=2)
        ty = max(y - 8, last + 15)
        d.text((LEFT - 14, ty), str(r), fill=colour, font=f, anchor="ra")
        last = ty
    d.text((LEFT, 6), title, fill=INK, font=font(18, True))
    d.text((LEFT, 30), "OPEN rows %d-%d  ·  CLOSED rows %d-%d" % (open_rows + closed_rows),
           fill=DIM, font=font(14))
    return out


def legend(width):
    """The key; on a narrow sheet the two notes go below the two boxes."""
    lines = [("open", "LOWER_BORDER=OPEN: the lines the ST fills with the lower border opened"),
             ("closed", "LOWER_BORDER=CLOSED: the 200 lines an LCD screen (STacy) shows")]
    notes = ["numbers: Amiga picture rows 0-255", "dimmed: not shown",
             "how far down a monitor shows OPEN depends on the monitor"]
    wide = width >= 1600
    out = Image.new("RGB", (width, 32 + 24 * (len(lines) - 1 + (0 if wide else len(notes)))), BG)
    d = ImageDraw.Draw(out)
    f = font(15)
    x, y = LEFT, 9
    for kind, text in lines:
        if kind == "open":
            dashed_h(d, x, x + 44, y + 9, OPEN_C)
        else:
            d.rectangle([x, y + 3, x + 44, y + 15], outline=CLOSED_C, width=3)
        d.text((x + 54, y), text, fill=INK, font=f)
        y += 24
    if wide:
        for i, n in enumerate(notes[:2]):
            d.text((width - 16, 9 + 24 * i), n, fill=DIM, font=f, anchor="ra")
        out2 = Image.new("RGB", (width, out.height + 24), BG)
        out2.paste(out, (0, 0))
        ImageDraw.Draw(out2).text((x + 54, y), notes[2], fill=DIM, font=f)
        return out2
    for n in notes:
        d.text((x + 54, y), n, fill=DIM, font=f)
        y += 24
    return out


def sheet(scenes, folder, cols):
    panels = [panel(os.path.join(folder, "vbl%d.png" % v), t, o, c) for t, v, o, c in scenes]
    pw, ph = panels[0].size
    cols = min(cols, len(panels))
    rows = (len(panels) + cols - 1) // cols
    width = cols * pw + (cols - 1) * GAP
    lg = legend(width)
    out = Image.new("RGB", (width, lg.height + rows * ph + (rows - 1) * GAP), BG)
    out.paste(lg, (0, 0))
    for i, p in enumerate(panels):
        out.paste(p, ((i % cols) * (pw + GAP), lg.height + (i // cols) * (ph + GAP)))
    return out


def main():
    if len(sys.argv) < 2:
        raise SystemExit(__doc__)
    frames = sys.argv[1]
    target = sys.argv[2] if len(sys.argv) > 2 else os.path.join(
        os.path.dirname(os.path.abspath(__file__)), "..", "..", "docs", "developer")
    for name, scenes, folder, cols in (("lower-border-intro.png", INTRO, "intro", 3),
                                       ("lower-border-fairy.png", FAIRY, "fairy", 1)):
        p = os.path.normpath(os.path.join(target, name))
        sheet(scenes, os.path.join(frames, folder), cols).save(p, optimize=True)
        print(p)


if __name__ == "__main__":
    main()
