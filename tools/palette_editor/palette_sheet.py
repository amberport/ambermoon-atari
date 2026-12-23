#!/usr/bin/env python3
"""
palette_sheet.py -- the palette editor: how each ST palette is grouped

Writes a page build/palette_editor/index.html.  For every palette of the
game it shows Thalion's colours and the STE and ST result next to pictures
from the game, and lets the user steer the grouping (user, 2026-11-08):

  method        how the colours are grouped (below); the default without a
                method line is unweighted
  UI registers  how many registers Thalion's UI ramp 26..31 may take, 5 to
                1; what it gives up goes to the map colours ("ramp N" line)
  own register  colours 1..25 marked by click form a register of their own,
                which no other colour joins ("own C C ..." line; e.g. the
                dark brown of the bridge in Lyramion, which the methods put
                with the green of the meadow)
  ignore        colours 1..25 marked by click count nowhere: not in the
                grouping, not in any register value; at the end each goes
                into the register whose STE value is nearest ("ignore C C
                ..." line; for a colour the pictures never show that only
                pulls a register off, e.g. the pink inks 24 and 25 beside the
                UI ramp of pal 5)
  register value  a click on a register's STE or ST value sets it by hand
                ("ste R RGB", "st R RGB" lines); "UI ramp neutral on the ST"
                sets the plain ST's UI registers to grey of the same
                lightness (user, 2026-11-17: Thalion's warm grey ramp turns
                olive on the ST's eight levels per channel)

The rest is grouped by the method.  The page computes all of it itself
(st_group.js, inlined), so every click shows the result at once: the colour
strips, the registers, the pictures (the 2D and 3D layouts with Thalion's
nine control buttons), the whole world of a 2D palette (the cut at full size
beside the overview), every 3D texture of a 3D palette and a mock-up per
sky and floor pair of its maps; for Main_pal the inventory with the portrait
bar and every portrait, the one clicked four times enlarged (user,
2026-11-27).  It writes the lines of tools/st_palettes.txt
(ST's file, format in its head) and offers the whole file to download.

**The page computes what the build will put into STPAL.DAT**: before it is
written, this tool runs st_group.js through node for every palette, with
every method, with the file's lines and with made-up own, ramp and ignore
lines, and stops on the first table that differs from tools/st_palettes.py.
What the page shows is always the result of the lines it writes into the
file (contrast.js, CAL.shown): a hand line whose colours the grouping split
is neither saved nor used.  The check also takes the round trip: hand lines
that follow their colours, the lines the page would write from them, and
st_palettes.py's build of those lines against what the page shows.  Without
node it says so and goes on.

The methods (tools/st_palettes.py):

  unweighted    St_bauen as at run time: all 32 colours count the same
  weighted N    by how many points of each colour the game shows with the
                palette, every colour at least N %; good for the worlds
                (Lyramion: sea blue instead of grey)
  ... oklab     either of them with the colour distance measured in OKLab,
                hue and saturation counting double (user, 2026-11-08)

The pictures go as colour numbers, zlib-packed, into one <slug>_view.js per
palette beside the page.  The page starts from the file the build read
(default tools/st_palettes.txt of this checkout; --file another);
"Open st_palettes.txt" on the page reads a newer one, hand corrections
included, without a new build.

The page contains Thalion's graphics and colours: it stays in build/, never
into the repository or a published page.

Usage:  palette_sheet.py [NAME ...] [--file FILE] [-o DIR]
        NAME as in st_palettes.txt ("pal 12", "combat 39", "main"); none = all
"""
import argparse
import base64
import collections
import datetime
import html
import inspect
import json
import math
import os
import shutil
import struct
import subprocess
import sys
import types
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
import ambmap                                           # noqa: E402
import ambtool                                          # noqa: E402
import farbreduktion                                    # noqa: E402
import st_contrast                                      # noqa: E402
import st_palettes as stp                               # noqa: E402

OUT_DIR = "build/palette_editor"
ST_GROUP = os.path.join(HERE, "st_group.js")
CONTRAST_JS = os.path.join(HERE, "contrast.js")
PRESET = os.path.join(HERE, "preset_contrast.txt")
REFERENCE = os.path.join(HERE, "reference_t133.txt")    # the hand-tuned file of T133

# What each method does, in the legend and as the tooltip of its button.
ABOUT = {
    "unweighted": "St_bauen as the ST computes it at run time: all 32 colours "
                  "count the same, so rare accents keep a register of their "
                  "own (the fire in Grandfather's house stays red).",
    "weighted": "Grouped by how many points of each colour the game shows "
                "with this palette (2D maps, 3D walls, objects, sky and floor, "
                "event pictures, the fights and battle effects in front of "
                "each combat background, the tactic field); large "
                "areas get the closer colours (Lyramion: "
                "sea blue instead of grey, the greens apart).  Every colour "
                "counts as at least %d %% of the points; the higher this "
                "floor, the more rare colours (lights, edges) keep their own "
                "register, the closer to unweighted.",
}
ABOUT_OKLAB = ("  OKLab: the distance between two colours is measured in OKLab, "
               "where a difference in hue or saturation counts twice as much as "
               "one in lightness, instead of in plain RGB: colours of the same "
               "lightness but another hue (dark brown wood, dark green meadow) "
               "stay apart.  The register values are still the means of their "
               "colours.  Only in STPAL.DAT; St_bauen on the ST (palettes not in "
               "the file, dark 3D light levels) measures in RGB.")


ABOUT_CONTRAST = {
    "weighted oklab contrast": "Searches the registers of the STE and the plain ST together "
        "(tools/st_contrast.py): starts from five of the groupings above, sets every "
        "register value in OKLab so that the colours the game shows most, and the "
        "neighbours that meet often in the pictures below (joints, shadows, outlines), "
        "stay apart, and moves colours that are free to move to the register where they "
        "cost least.  Your own groups, the ramp lines, the hand values and the sky of a "
        "3D city stay as they are.  Needs no hand values of its own.",
    "weighted oklab contrast accent": "As contrast, but rare saturated colours weigh more, "
        "and an own group with a vivid colour keeps its plain RGB mean as the STE value "
        "(the ST takes its upper three bits), so that a red mushroom or a fire stays "
        "red.  Hand values come first.",
}


def about(m):
    if m in ABOUT_CONTRAST:
        return ABOUT_CONTRAST[m]
    w = m.split()
    text = ABOUT[w[0]] if w[0] == "unweighted" else ABOUT["weighted"] % int(w[1])
    return text + (ABOUT_OKLAB if w[-1] == "oklab" else "")


def offered(corr):
    """The sheet's methods, and any other the file names (e.g. weighted 5),
    so that a palette always shows the method it has."""
    extra = sorted(set(corr.methods.values()) - set(stp.SHEET_METHODS)
                   - set(stp.CONTRAST_METHODS), key=lambda m: stp.method_floor(m) or 0)
    return tuple(stp.SHEET_METHODS) + tuple(extra) + tuple(stp.CONTRAST_METHODS)


WORLD_BIT = 10                  # World_map_bit of Map_special (GAME_OFF.S)
DETAIL = (40, 25)               # tiles of the full-size cut of a world


def packed(data):
    """bytes -> base64 of their zlib stream (the page inflates it with
    DecompressionStream)."""
    return base64.b64encode(zlib.compress(bytes(data), 9)).decode("ascii")


def world_maps(d, num):
    """The 2D maps of palette num that are world map squares, with their
    place: (columns, rows, map width, map height, [(nr, m, column, row)]),
    or None.  The squares are numbered row by row (Lyramion: maps 1..256,
    16 per row)."""
    ms = [(nr, m) for nr, m in sorted(d.karten.items())
          if m["palette"] == num and m["type"] == ambmap.TYPE_2D
          and m["flags"] >> WORLD_BIT & 1]
    if len(ms) < 2:
        return None
    mw, mh = ms[0][1]["width"], ms[0][1]["height"]
    lo, hi = ms[0][0], ms[-1][0]
    cols = math.isqrt(hi - lo + 1)
    if cols * cols < hi - lo + 1:
        cols += 1
    rows = (hi - lo) // cols + 1
    return cols, rows, mw, mh, [(nr, m, (nr - lo) % cols, (nr - lo) // cols)
                                for nr, m in ms if (m["width"], m["height"]) == (mw, mh)]


def world_data(d, world):
    """The whole world for the page: the tiles it uses (16 x 16 colour
    numbers each, id 0 = none), underlay and overlay ids per square
    (big-endian words), and an overview of 2 x 2 points per square (the
    most frequent colour of each 8 x 8 quarter of the square as drawn)."""
    cols, rows, mw, mh, maps = world
    W, H = cols * mw, rows * mh
    ids, tiles = {}, [bytes(256)]
    under, over = bytearray(W * H * 2), bytearray(W * H * 2)
    overview = bytearray(W * 2 * H * 2)
    quarters = {}
    for nr, m, cx, cy in maps:
        ts = m["tileset"]
        defs = ambmap.parse_tileset(d.icondata[ts - 1])
        gfx = d.kacheln(ts)
        for i in range(mw * mh):
            pair = []
            for layer in (m["underlay"][i], m["overlay"][i]):
                g, _ = ambmap.resolve(defs, layer)
                if not g or g > len(gfx):
                    pair.append(0)
                    continue
                if (ts, g) not in ids:
                    ids[(ts, g)] = len(tiles)
                    tiles.append(bytes(gfx[g - 1]))
                pair.append(ids[(ts, g)])
            x, y = cx * mw + i % mw, cy * mh + i // mw
            o = (y * W + x) * 2
            under[o:o + 2] = pair[0].to_bytes(2, "big")
            over[o:o + 2] = pair[1].to_bytes(2, "big")
            key = tuple(pair)
            if key not in quarters:
                pix = bytearray(tiles[pair[0]])
                for j, c in enumerate(tiles[pair[1]] if pair[1] else ()):
                    if c:
                        pix[j] = c
                quarters[key] = [collections.Counter(
                    pix[(qy * 8 + yy) * 16 + qx * 8 + xx]
                    for yy in range(8) for xx in range(8)).most_common(1)[0][0]
                    for qy in (0, 1) for qx in (0, 1)]
            q = quarters[key]
            o = (2 * y) * 2 * W + 2 * x
            overview[o], overview[o + 1] = q[0], q[1]
            overview[o + 2 * W], overview[o + 2 * W + 1] = q[2], q[3]
    return {"kind": "world", "w": W, "h": H, "mw": mw, "mh": mh, "cols": cols,
            "maps": [[nr, cx, cy] for nr, _, cx, cy in maps],
            "detail": list(DETAIL), "tiles": packed(b"".join(tiles)),
            "under": packed(under), "over": packed(over), "overview": packed(overview)}


# The inventory screen (Thalion's INVENTOR.S): the 9 body slots
# (Body_pos_list) and the 12 backpack slots on view (Backpack_pos_list), the
# top left of each icon.  Display_object clears a slot with colour 27 (16 x
# 24 in the backpack, room for the quantity; 16 x 16 on the body), then
# draws the icon masked, colour 0 open, without colour offset.
BODY_SLOTS = [(20, 72), (52, 72), (84, 72), (20, 124), (84, 97), (84, 124),
              (20, 176), (52, 176), (84, 176)]
BACKPACK_SLOTS = [(x, y) for y in (76, 105, 134, 163) for x in (109, 131, 153)]
SLOT_COLOUR = 27
ICON = 16
SHEET_COLUMNS, SHEET_CELL = 16, 20


def item_icons():
    """Object_icons: 16 x 16, five planes, lines interleaved -> colour
    numbers per icon."""
    [raw] = farbreduktion.lade("Object_icons")
    size = ICON // 8 * 5 * ICON
    return [ambtool.planar_to_indices(raw[o:o + size], ICON, 5, ICON)[0]
            for o in range(0, len(raw) - size + 1, size)]


def colour_cover(icons, n):
    """n icons that together show as many of the icons' colours as they can
    (greedy; ties: the icon with more points of colours not yet shown)."""
    shown, out = {0}, []
    for _ in range(n):
        best = max((i for i in range(len(icons)) if i not in out), key=lambda i: (
            len(set(icons[i]) - shown),
            sum(1 for c in icons[i] if c not in shown), -i))
        out.append(best)
        shown |= set(icons[best])
    return out


def put_icon(pic, w, icon, x, y):
    for j in range(ICON):
        for i in range(ICON):
            c = icon[j * ICON + i]
            if c:
                pic[(y + j) * w + x + i] = c


def item_examples(d):
    """For "main": the inventory layout with items in its slots and its
    control buttons (Inv2_CIL), and every item icon on the slot colour, as
    the game shows them."""
    icons = item_icons()
    pic = stp.layout_picture(d, stp.LAYOUT_INV)
    put_buttons(pic, "inv", stp.am2cpu_bytes("Button_up"), button_graphics())
    slots = [(x, y, ICON) for x, y in BODY_SLOTS] + \
            [(x, y, 24) for x, y in BACKPACK_SLOTS]
    pick = colour_cover(icons, len(slots))
    for (x, y, h), i in zip(slots, pick):
        for j in range(h):
            pic[(y + j) * 320 + x:(y + j) * 320 + x + ICON] = [SLOT_COLOUR] * ICON
        put_icon(pic, 320, icons[i], x, y)
    shown = set().union(*(icons[i] for i in pick)) - {0}
    in_bar = put_portrait_bar(pic, portraits())
    rows = -(-len(icons) // SHEET_COLUMNS)
    w, h = SHEET_COLUMNS * SHEET_CELL, rows * SHEET_CELL
    sheet = [SLOT_COLOUR] * (w * h)
    for k, icon in enumerate(icons):
        put_icon(sheet, w, icon, k % SHEET_COLUMNS * SHEET_CELL + 2,
                 k // SHEET_COLUMNS * SHEET_CELL + 2)
    used = set().union(*icons) - {0}
    return [("inventory layout with %d item icons in its slots, chosen to show "
             "the most colours (%d of the %d the icons use), the control "
             "buttons of the backpack (Inv2_CIL) and, in the bar at the top, "
             "portraits %s as Display_portrait draws them (the status bars "
             "beside them are not drawn)"
             % (len(slots), len(shown), len(used), ", ".join(map(str, in_bar))),
             pic, 320, 200),
            ("all %d item icons (Object_icons) on the slot colour %d"
             % (len(icons), SLOT_COLOUR), sheet, w, h)]


# The portraits (Thalion's DISPLAY.S Display_portrait): six places in the bar
# at the top, member n at X = 16 + 48*(n-1); the bar Status_TB (32 x 1,
# three planes, colour offset 24) on lines 0 and 35, the portrait from
# Portraits.amb (32 x 34, five planes, unmasked) on lines 1..34, an empty
# place Empty_portrait (three planes, offset 24).  All in Main_pal.
PORTRAIT_W, PORTRAIT_H, PORTRAIT_PLACES = 32, 34, 6
PORTRAIT_COLUMNS = 17                   # the sheet: 17 x 6 for the 102 of 1.07/1.2x


def portraits():
    """Portraits.amb: colour numbers per portrait."""
    size = PORTRAIT_W // 8 * 5 * PORTRAIT_H
    out = []
    for k, raw in enumerate(farbreduktion.lade("Portraits.amb"), 1):
        if len(raw) != size:
            raise SystemExit("palette_sheet: portrait %d has %d bytes, not %d"
                             % (k, len(raw), size))
        out.append(ambtool.planar_to_indices(raw, PORTRAIT_W, 5, PORTRAIT_H)[0])
    return out


def put_portrait_bar(pic, faces):
    """The bar at the top of a 320 x 200 picture with the six portraits that
    together show the most colours; returns their numbers (1 = first)."""
    pick = colour_cover(faces, PORTRAIT_PLACES)
    bar = stp.am2cpu_bytes("Status_TB")
    for n, i in enumerate(pick):
        x = 16 + 48 * n
        put_planar(pic, bar, x, 0, 1, False)
        put_planar(pic, bar, x, 35, 1, False)
        for j in range(PORTRAIT_H):
            o = (1 + j) * 320 + x
            pic[o:o + PORTRAIT_W] = faces[i][j * PORTRAIT_W:(j + 1) * PORTRAIT_W]
    return [i + 1 for i in pick]


def portrait_viewer():
    """Every portrait for the page, one after the other, 32 x 34 colour
    numbers each; the page lays them out and enlarges the one clicked."""
    faces = portraits()
    used = set().union(*faces) - {0}
    return ("all %d portraits (Portraits.amb, %d of the 32 colours); click one "
            "to see it four times enlarged as Thalion, STE and ST"
            % (len(faces), len(used)),
            {"kind": "portraits", "w": PORTRAIT_W, "h": PORTRAIT_H, "n": len(faces),
             "cols": PORTRAIT_COLUMNS, "pixels": packed(b"".join(bytes(f) for f in faces))})


# The control buttons below the map (Thalion's HULL/CONTROLS.S): nine at
# Icon_pos, each drawn by Display_up_button as the frame Button_up (32 x 17,
# three planes, unmasked) and, two lines lower, its symbol from
# Button_graphics (Control_icons, 32 x 13, three planes, masked), both with
# colour offset 24.  The symbols of a 2D and a 3D map are M2_CIL
# (MAP/2D_MAP.S) and M3_CIL (MAP/3D_MAP.S), those of the backpack Inv2_CIL
# (INVENTOR.S: stats, use, exit / drop item, gold, food / view item,
# transfer gold, food), numbered as in GAME_OFF.S.  Thalion's colours 24..31
# are mostly the UI ramp 26..31, which these buttons show best.
ICON_POS = [(x, y) for y in (143, 160, 177) for x in (208, 240, 272)]
BUTTON_W, BUTTON_H, CICON_H, CICON_SIZE = 32, 17, 13, 13 * 12
HOURGLASS = 72
CILS = {"2D": [9, 10, 11, 12, HOURGLASS, 13, 14, 15, 16],
        "3D": [1, 2, 3, 4, HOURGLASS, 5, 6, 7, 8],
        "inv": [52, 54, 30, 58, 59, 60, 55, 56, 57]}
BUTTONS_SIZE = 78 * CICON_SIZE


def button_graphics():
    """Control_icons: the game file Button_graphics of 1.2x, or for 1.0x
    the same bytes from AM2_CPU, as tools/thalion_prepare.py makes them."""
    path = os.path.join(farbreduktion.AMBERFILES, "Button_graphics")
    if os.path.exists(path):
        raw = farbreduktion.lade("Button_graphics")
        raw = raw[0] if isinstance(raw, list) else raw
    else:
        import thalion_prepare
        raw = thalion_prepare.buttons(thalion_prepare.OldCpu(
            os.path.join(farbreduktion.AMBERFILES, "AM2_CPU")))
    if len(raw) < BUTTONS_SIZE:
        raise SystemExit("palette_sheet: Button_graphics has %d bytes, not %d"
                         % (len(raw), BUTTONS_SIZE))
    return raw


def put_planar(pic, raw, x, y, h, masked):
    """A 32 point wide block of three planes, lines interleaved, at x, y with
    colour offset 24; 0 stays 0 (layout_picture), and is open if masked."""
    px, _ = ambtool.planar_to_indices(raw, BUTTON_W, 3, h)
    for j in range(h):
        for i in range(BUTTON_W):
            c = px[j * BUTTON_W + i]
            if c or not masked:
                pic[(y + j) * 320 + x + i] = c + 24 if c else 0


def put_buttons(pic, kind, frame, icons):
    for (x, y), n in zip(ICON_POS, CILS[kind]):
        put_planar(pic, frame, x, y, BUTTON_H, False)
        o = (n - 1) * CICON_SIZE
        put_planar(pic, icons[o:o + CICON_SIZE], x, y + 2, CICON_H, True)


def walls_on(m):
    return sum(1 for b in m["wall"] if b >= stp.FIRST_WALL)


def sky_floor_views(game, d, e):
    """Every sky and floor colour pair of the palette's 3D maps (lab data
    bytes 4 and 5, Sky_colour_nr and Floor_colour_nr), one mock-up each,
    from the pair's map with the most wall squares; two per row, 320 wide.
    The layout picture shows one map only (the old crypt, map 283, has
    floor 13, while the map with the most walls of pal 6 has floor 4:
    finding 402).  (caption, colour numbers, width, height) or None."""
    pairs = collections.defaultdict(list)
    for n in e.names:
        kind, _, num = n.partition(" ")
        if kind != "pal":
            continue
        for nr, m in sorted(d.karten.items()):
            if m["palette"] == int(num) and m["type"] != ambmap.TYPE_2D:
                lab = game.d3.contents(nr, m)[0]
                pairs[(lab["sky"], lab["floor"])].append(nr)
    if len(pairs) < 2:
        return None
    v, gap = stp.VIEW3D, 8
    w, rows = 320, -(-len(pairs) // 2)
    h = rows * (v + gap) - gap
    pic = [0] * (w * h)
    text = []
    for k, ((sky, floor), maps) in enumerate(sorted(pairs.items())):
        nr = max(maps, key=lambda n: (walls_on(d.karten[n]), -n))
        view = game.d3.view_picture(nr, d.karten[nr])
        x, y = (k % 2) * (w - v), (k // 2) * (v + gap)
        for yy in range(v):
            pic[(y + yy) * w + x:(y + yy) * w + x + v] = view[yy * v:(yy + 1) * v]
        text.append("sky %d, floor %d: map %d%s" % (
            sky, floor, nr, " (also %s)" % ", ".join(map(str, [n for n in maps if n != nr]))
            if len(maps) > 1 else ""))
    return ("every sky and floor of its %d 3D maps, one mock-up each, two per row: "
            % sum(map(len, pairs.values())) + "; ".join(text), pic, w, h)


def examples(game, d, e):
    """stp.examples with the control buttons in the 2D and 3D layouts and,
    for a 3D palette, a mock-up per sky and floor pair; for "main" the
    items with the inventory layout instead of the empty layout; for a
    combat palette the fights it can show (combat_scenes) after its bare
    background.  [(caption, pixels, w, h, share)]: share is the example's
    part in the statistics (indexed_pictures); the scenes of a combat
    palette share the one part of its background, which then counts 0."""
    out, frame, icons = [], None, None
    scenes, groups = combat_scenes(game, d, combat_numbers(e)) if combat_numbers(e) else ([], 0)
    for c, pic, w, h in stp.examples(game, d, e):
        kind = c[:2]
        share = 1
        if c[2:7] == " map " and kind in CILS:
            if frame is None:
                frame, icons = stp.am2cpu_bytes("Button_up"), button_graphics()
            put_buttons(pic, kind, frame, icons)
            c += ", with the control buttons (M%s_CIL)" % kind[0]
        if c.startswith("combat background") and scenes:
            c += (", bare; the %d fights below count in its place (the groups on the most "
                  "map squares%s)" % (len(scenes), "" if groups <= len(scenes)
                                      else ", %d of %d" % (len(scenes), groups)))
            share = 0
        out.append((c, pic, w, h, share))
        if c.startswith("combat background"):
            out += [(sc, spic, sw, sh, 1 / len(scenes)) for sc, spic, sw, sh in scenes]
            scenes = []
        if kind == "3D":
            views = sky_floor_views(game, d, e)
            if views:
                out.append(views + (1,))
    if "main" in e.names:
        out = [x for x in out if x[0] != "inventory layout"] + [x + (1,) for x in item_examples(d)]
    return out


def viewers(game, d, e):
    """The large pictures: every portrait for "main", the whole world of a
    2D palette, the 3D textures of a 3D palette.  [(caption, block)]"""
    blocks = [portrait_viewer()] if "main" in e.names else []
    blocks += combat_views(game, d, e)
    for n in e.names:
        kind, _, num = n.partition(" ")
        if kind != "pal":
            continue
        num = int(num)
        world = world_maps(d, num)
        if world:
            cols, rows, mw, mh, maps = world
            blocks.append(("the whole world: %d x %d maps of %d x %d squares "
                           "(maps %d-%d); overview 2 points per square, click it for the "
                           "cut at full size" % (cols, rows, mw, mh, maps[0][0], maps[-1][0]),
                           world_data(d, world)))
        maps3d = [(nr, m) for nr, m in sorted(d.karten.items())
                  if m["palette"] == num and m["type"] != ambmap.TYPE_2D]
        if maps3d:
            pic, w, h, legend = game.d3.sheet(maps3d)
            blocks.append(("3D textures of its %d maps: %s" % (len(maps3d), legend),
                           {"kind": "pixels", "w": w, "h": h, "pixels": packed(pic)}))
    return blocks


# ---------------------------------------------------------------- the fights of a combat palette

# Get_location_status (MAP/MAP.S): the combat background is the top four bits
# of the square's status; on a 2D map the overlay's status when there is one
# without Underlay_priority_bit, on a 3D map the wall's bits, else (no wall,
# an object, a dummy wall) the lab data's Default_combat_bg_nr.  The number
# picks an entry of Combat_bg_2D_table or Combat_bg_3D_table: (background,
# three palettes by the time of day).  Only squares the party can stand on
# count: not Way_blocked_bit.
BG_SHIFT = 28
UNDERLAY_PRIORITY_BIT = 5               # of the 2D icon bits (GAME_OFF.S)
WAY_BLOCKED_BIT = 7
ENCOUNTER = 11                          # event type; Event_w6 is the monster group
MAX_MONSTERS = 18                       # Max_monsters: words of a monster group
# The monster record (GAME_OFF.S, MONSTER character data) from its end:
# Anim_dat, Anim_frame, Atari_recol, Amiga_recol, Anim_motion, then the
# four sizes; Monster_picture_load_nr is byte 12 of the character data.
MON_PICTURE, MON_ANIM_FROM_END, MON_RECOL_FROM_END, MON_SIZES_FROM_END = 12, 322, 42, 8
# The battle FX graphics at the start of Combat_graphics (GAME_OFF.S):
# name, width, height, frames.  Drawn with the combat palette as they are.
FX_GFX = (("fireball", 16, 16, 8), ("fire pillar", 16, 32, 8), ("flame", 16, 16, 6),
          ("missile to", 32, 32, 24), ("missile fro", 32, 32, 12), ("whirlwind", 32, 64, 4),
          ("blood", 32, 32, 4), ("ice", 16, 16, 5), ("star", 16, 16, 5),
          ("lightning", 32, 64, 1), ("beam", 16, 1, 1), ("crossbow to", 16, 19, 1),
          ("crossbow fro", 16, 19, 1), ("arrow to", 16, 20, 1), ("arrow fro", 16, 20, 1),
          ("stone", 16, 16, 1), ("dagger", 16, 15, 1), ("iceball", 16, 16, 1),
          ("rock", 32, 16, 1), ("earth mass", 64, 32, 1), ("water mass", 64, 32, 1),
          ("LP globe", 16, 16, 1), ("PP globe", 16, 16, 1), ("condition circle", 32, 32, 1),
          ("conditions", 16, 16, 11), ("explosion", 48, 59, 14), ("scratches", 32, 32, 4),
          ("ice pillar", 16, 32, 2), ("slash", 16, 43, 3), ("deflect", 32, 32, 4),
          ("special", 16, 13, 4))
SPRITE_SHEET_W = 320
SPRITE_GAP = 3
# A fight as it starts (COMBAT/COMBAT.S, COMOBS.S; GAME_OFF.S): slot k of a
# monster group stands on tactic square (k mod 6, k div 6) (Monster_positions),
# Calculate_3D_coordinates puts it at X = ((x-3)*2+1)*20, Z = (2-y)*128 on the
# floor, Process_COMOB projects it (camera height, factor 512 = 2^9, centre)
# with its bottom centre on that point and scales its display size by the
# same factor, Draw_all_COMOBs draws the far ones first, clipped to Combat_CA.
COMBAT_X, COMBAT_Y, COMBAT_W, COMBAT_H = 0, 37, 320, 95
COMBAT_CAMERA_HEIGHT, COMBAT_PROJ_FACTOR, COMBAT_PROJ_LOG = 57, 512, 9
COMBAT_CX, COMBAT_CY = COMBAT_X + COMBAT_W // 2, 80
TACTIC_COLUMNS = 6
MAX_SCENES = 16                 # monster groups shown and counted per combat palette


def wall_bits(raw):
    """The Wall_bits of every wall of a lab data entry (st_palettes.lab_data's
    offsets)."""
    n, o = struct.unpack_from(">H", raw, 8)[0], 10
    o += n * (2 + 8 * 8)
    n = struct.unpack_from(">H", raw, o)[0]
    o += 2 + n * 14
    n = struct.unpack_from(">H", raw, o)[0]
    o += 2
    out = []
    for _ in range(n):
        out.append(struct.unpack_from(">I", raw, o)[0])
        o += 8 + 6 * raw[o + 7]
    return out


def map_backgrounds(d, nr, m):
    """How many squares of a map the party can stand on give which combat
    background number."""
    out = collections.Counter()
    if m["type"] == ambmap.TYPE_2D:
        defs = ambmap.parse_tileset(d.icondata[m["tileset"] - 1])
        for u, o in zip(m["underlay"], m["overlay"]):
            s = defs[u - 1]["flags"] if 0 < u <= len(defs) else 0
            if 0 < o <= len(defs) and not defs[o - 1]["flags"] >> UNDERLAY_PRIORITY_BIT & 1:
                s = defs[o - 1]["flags"]
            if not s >> WAY_BLOCKED_BIT & 1:
                out[s >> BG_SHIFT] += 1
        return out
    raw = stp.loaded("%dLab_data.amb" % stp.part3d(nr))[m["tileset"] - 1]
    default = struct.unpack_from(">H", raw, 2)[0] & 15
    bits = wall_bits(raw)
    for b in m["wall"]:
        k = b - stp.FIRST_WALL
        if b == 255 or k < 0:
            out[default] += 1
        elif k < len(bits) and not bits[k] >> WAY_BLOCKED_BIT & 1:
            out[bits[k] >> BG_SHIFT] += 1
    return out


_COMBAT_GROUPS = None


def combat_groups(d):
    """Palette number -> Counter(monster group -> squares): the monster
    groups of each map (its monster characters and encounter events) with
    each combat palette its squares can give, counted by the squares.  A
    monster walks, so every square of its map counts."""
    global _COMBAT_GROUPS
    if _COMBAT_GROUPS is not None:
        return _COMBAT_GROUPS
    tables = {}
    for d3, label in ((False, "Combat_bg_2D_table"), (True, "Combat_bg_3D_table")):
        b = stp.am2cpu_bytes(label)
        for i in range(0, len(b) - 3, 4):
            tables[(d3, i // 4)] = set(b[i + 1:i + 4])
    n_groups = len(stp.loaded("Monster_groups.amb"))
    out = collections.defaultdict(collections.Counter)
    for nr, m in sorted(d.karten.items()):
        gs = {c["index"] for c in m["characters"] if c["kind"] == "Monster"}
        gs |= {struct.unpack(">H", bytes(e["data"][5:7]))[0]
               for e in m["events"] if e["type"] == ENCOUNTER}
        gs = {g for g in gs if 0 < g <= n_groups and group_slots(g)}
        if not gs:
            continue
        for idx, k in map_backgrounds(d, nr, m).items():
            for pal in tables.get((m["type"] != ambmap.TYPE_2D, idx), ()):
                for g in gs:
                    out[pal][g] += k
    _COMBAT_GROUPS = out
    return out


def group_slots(g):
    """The monsters of a group: [(slot, monster number)], empty slots left out."""
    words = struct.unpack(">%dH" % MAX_MONSTERS, stp.loaded("Monster_groups.amb")[g - 1][:2 * MAX_MONSTERS])
    return [(k, x) for k, x in enumerate(words) if x]


def monster_records():
    """The file of the monsters' records: Monster_char.amb in 1.2x,
    Monster_char_data.amb in 1.01 and 1.07 (tools/thalion_prepare.py)."""
    for name in ("Monster_char.amb", "Monster_char_data.amb"):
        if os.path.exists(os.path.join(farbreduktion.AMBERFILES, name)):
            return name
    raise SystemExit("palette_sheet.py: no Monster_char.amb or "
                     "Monster_char_data.amb in %s" % farbreduktion.AMBERFILES)


def monster_picture(nr):
    """A monster's default frame as Thalion draws it in combat: the first
    frame of its animation, recoloured by its Amiga_recol table
    (Recolour_the_monster).  (colour numbers, width, height, display width,
    display height), 0 is clear."""
    r = stp.loaded(monster_records())[nr - 1]
    n = len(r)
    w, h, dw, dh = struct.unpack(">4H", r[n - MON_SIZES_FROM_END:n - MON_SIZES_FROM_END + 8])
    recol = r[n - MON_RECOL_FROM_END:n - MON_RECOL_FROM_END + 32]
    gfx = stp.loaded("Monster_gfx.amb")[r[MON_PICTURE] - 1]
    size = w // 16 * 2 * h * 5
    frame = min(r[n - MON_ANIM_FROM_END], len(gfx) // size - 1)
    px = ambtool.planar_to_indices(gfx[frame * size:(frame + 1) * size], w, 5, h)[0]
    return [recol[c] for c in px], w, h, dw, dh


def divs(a, b):
    """The 68000's divs: the quotient rounded towards zero."""
    q = abs(a) // abs(b)
    return q if (a < 0) == (b < 0) else -q


def scene(background, g):
    """The combat picture (320 x 95) as the fight against monster group g
    starts: the background, every monster of the group on its square, the
    far rows first.  Thalion's Draw_zoom_shape (AM2_CPU) scales a monster
    whose projected size is not its source size; here each point takes the
    nearest source point, which can differ from Thalion's in single points."""
    pic = list(background)
    placed = []
    for k, nr in group_slots(g):
        x, y = k % TACTIC_COLUMNS, k // TACTIC_COLUMNS
        x3, z3 = ((x - 3) * 2 + 1) * 20, (2 - y) * 128      # Calculate_3D_coordinates
        placed.append((z3, k, x3, nr))
    for z3, _, x3, nr in sorted(placed, key=lambda t: (-t[0], t[1])):
        px, sw, sh, dw, dh = monster_picture(nr)
        d3 = z3 + COMBAT_PROJ_FACTOR or 1
        x2 = divs(x3 << COMBAT_PROJ_LOG, d3) + COMBAT_CX
        y2 = -divs(-COMBAT_CAMERA_HEIGHT << COMBAT_PROJ_LOG, d3) + COMBAT_CY
        w, h = divs(dw << COMBAT_PROJ_LOG, d3), divs(dh << COMBAT_PROJ_LOG, d3)
        y2 -= h
        x2 -= w // 2
        for yy in range(h):
            sy = y2 + yy - COMBAT_Y
            if not 0 <= sy < COMBAT_H:
                continue
            row = (yy * sh // h) * sw
            for xx in range(w):
                sx = x2 + xx - COMBAT_X
                if 0 <= sx < COMBAT_W:
                    c = px[row + xx * sw // w]
                    if c:
                        pic[sy * COMBAT_W + sx] = c
    return pic


def combat_numbers(e):
    return [int(n.split()[1]) for n in e.names if n.startswith("combat ")]


def combat_scenes(game, d, nums):
    """For combat palettes nums (one entry): one example per monster group
    that can fight in front of their backgrounds, the groups on the most map
    squares first, at most MAX_SCENES.  ([(caption, pixels, w, h)], groups found)"""
    found = collections.Counter()
    for n in nums:
        for g, k in combat_groups(d).get(n, {}).items():
            found[(game.combat_bg[n], g)] += k
    pick = sorted(found, key=lambda t: (-found[t], t))[:MAX_SCENES]
    out, bgs = [], {}
    for bg, g in pick:
        if bg not in bgs:
            bgs[bg] = stp.planar_picture("Combat_background.amb", bg, COMBAT_H)
        mons = " ".join(str(x) for _, x in group_slots(g))
        out.append(("combat background %d with monster group %d as the fight starts "
                    "(monsters %s)" % (bg, g, mons), scene(bgs[bg], g), COMBAT_W, COMBAT_H))
    return out, len(found)


def fx_pictures():
    """Every frame of the battle FX graphics: [(name, colour numbers, w, h)]."""
    raw, o, out = stp.loaded("Combat_graphics")[0], 0, []
    for name, w, h, n in FX_GFX:
        size = w // 16 * 2 * h * 5
        for k in range(n):
            out.append((name, ambtool.planar_to_indices(raw[o:o + size], w, 5, h)[0], w, h))
            o += size
    return out


def sheet(pictures, width=SPRITE_SHEET_W, gap=SPRITE_GAP, under=None):
    """Pictures [(colour numbers, w, h)] in rows: (pixels, w, h).  Under them
    colour 0, or the picture under (pixels, w, h) repeated downwards."""
    rows, row, x, rh = [], [], 0, 0
    for px, w, h in pictures:
        if row and x + w > width:
            rows.append((row, rh))
            row, x, rh = [], 0, 0
        row.append((px, w, h, x))
        x += w + gap
        rh = max(rh, h)
    if row:
        rows.append((row, rh))
    height = sum(rh for _, rh in rows) + gap * (len(rows) - 1)
    if under:
        upx, uw, uh = under
        out = [upx[(y % uh) * uw + x] if x < uw else 0
               for y in range(height) for x in range(width)]
    else:
        out = [0] * (width * height)
    y = 0
    for row, rh in rows:
        for px, w, h, x0 in row:
            for yy in range(h):
                for xx in range(w):
                    c = px[yy * w + xx]
                    if c and x0 + xx < width:
                        out[(y + yy) * width + x0 + xx] = c
        y += rh + gap
    return out, width, height


def fx_over(bg):
    """Every frame of the battle FX over combat background bg, as Thalion
    draws them over the fight: (pixels, w, h, names)."""
    fx = fx_pictures()
    px, w, h = sheet([(p, fw, fh) for _, p, fw, fh in fx],
                     under=(stp.planar_picture("Combat_background.amb", bg, COMBAT_H),
                            COMBAT_W, COMBAT_H))
    return px, w, h, ", ".join(dict.fromkeys(n for n, *_ in fx))


def combat_views(game, d, e):
    """For a combat palette: the battle effects over its (first) background
    (fx_over).  [(caption, block)]"""
    nums = combat_numbers(e)
    if not nums:
        return []
    bg = game.combat_bg[nums[0]]
    px, w, h, names = fx_over(bg)
    return [("battle effects, every frame, over combat background %d (%s)" % (bg, names),
             {"kind": "pixels", "w": w, "h": h, "pixels": packed(px)})]


def combat_counts(game, n):
    """The points of combat palette n for the weighted methods, as the
    statistics weigh its pictures (st_palettes.count_pixels calls this): one
    background's worth of points, its fights (combat_scenes) on average or,
    without any, the bare background; plus the battle effects over it
    (fx_over), scaled to EXTRA_VIEW_WEIGHT of that.  Counter(colour -> points),
    floats."""
    d, bg, size = game.d, game.combat_bg[n], COMBAT_W * COMBAT_H
    scenes, _ = combat_scenes(game, d, [n])
    pics = [p for _, p, _, _ in scenes] or [stp.planar_picture("Combat_background.amb", bg, COMBAT_H)]
    out = collections.Counter()
    for p in pics:
        for c, k in collections.Counter(p).items():
            out[c] += k / len(pics)
    px = fx_over(bg)[0]
    for c, k in collections.Counter(px).items():
        out[c] += EXTRA_VIEW_WEIGHT * size * k / len(px)
    return out


def palette_data(e):
    """What st_group.js needs of an entry: Thalion's colours, their OKLab
    points (computed here, so that no pow() of two languages has to agree),
    the counted points and which of them Python holds as floats (py_sum),
    whether a 3D city uses it (the sky colour then has a register of its own),
    whether a 3D map does (colours 1..15 apart from 16..31, st_split) and, for
    a combat palette, the UI ramp it takes of tactic (st_palettes.tactic_ramp;
    the page replaces it by what tactic's current lines give)."""
    counts = [e.counts.get(i, 0) for i in range(32)]
    fixed = getattr(e, "ramp_fixed", None)
    return {"pal": list(e.pal), "ok": [list(stp.oklab(w & 0xFFF)) for w in e.pal],
            "counts": counts, "countsFloat": [isinstance(c, float) for c in counts],
            "city": bool(e.city), "d3": map3d(e),
            "fixedRamp": [[list(cs), v, w] for cs, v, w in fixed] if fixed else None}


def map3d(e):
    """Whether st_palettes.py groups this entry as a 3D map's palette (its
    Entry decides the same from MAP3D and SPLIT_3D)."""
    return bool(getattr(stp, "SPLIT_3D", False)
                and any(n in getattr(stp, "MAP3D", ()) for n in e.names))


# ---------------------------------------------------------------- the picture statistics

EXTRA_VIEW_WEIGHT = 0.8         # a world overview, a texture sheet, the portraits together


def unpacked(text):
    return zlib.decompress(base64.b64decode(text))


def indexed_pictures(shown, views):
    """Every indexed picture of an entry the page shows (its examples and
    viewers), with its weight: [(pixels, width, height, weight)].  The examples
    share the weight 1 by their shares, each extra view (world overview, 3D
    texture sheet, the battle effects over a combat background) counts 0.8,
    the portraits 0.8 together; no edge crosses from one portrait to the
    next."""
    out, parts = [], sum(x[4] for x in shown)
    for _, pic, w, h, share in shown:
        if share:
            out.append((pic, w, h, share / parts))
    for _, b in views:
        if b["kind"] == "world":
            out.append((unpacked(b["overview"]), 2 * b["w"], 2 * b["h"], EXTRA_VIEW_WEIGHT))
        elif b["kind"] == "pixels":
            out.append((unpacked(b["pixels"]), b["w"], b["h"], EXTRA_VIEW_WEIGHT))
        elif b["kind"] == "portraits":
            px, size = unpacked(b["pixels"]), b["w"] * b["h"]
            for k in range(b["n"]):
                out.append((px[k * size:(k + 1) * size], b["w"], b["h"],
                            EXTRA_VIEW_WEIGHT / b["n"]))
    return out


def picture_statistics(pictures):
    """How often each colour 1..31 is used and which colours touch, over the
    pictures of one palette: (hist, edges), the input of tools/st_contrast.py.
    hist[i] is the share of colour i among the pixels but colour 0, edges is
    [(i, j, weight)] with i > j: the share of the horizontally and vertically
    adjacent pairs of two different colours (colour 0 counts here), the
    symmetric matrix normalised to a total of 1.  Each picture first on its
    own, scaled by its weight, then both over all pictures once more."""
    hist = [0.0] * 32
    edge = collections.defaultdict(float)
    for px, w, h, weight in pictures:
        count = collections.Counter(px)
        count.pop(0, None)
        total = sum(count.values())
        if total:
            for i, n in count.items():
                hist[i] += weight * n / total
        pairs = collections.Counter()
        for y in range(h):
            row = px[y * w:(y + 1) * w]
            for a, b in zip(row, row[1:]):
                if a != b:
                    pairs[(max(a, b), min(a, b))] += 1
            if y + 1 < h:
                below = px[(y + 1) * w:(y + 2) * w]
                for a, b in zip(row, below):
                    if a != b:
                        pairs[(max(a, b), min(a, b))] += 1
        total = 2 * sum(pairs.values())         # the symmetric matrix holds every pair twice
        if total:
            for k, n in pairs.items():
                edge[k] += weight * 2 * n / total / 2
    total = sum(hist)
    hist = [round(v / total, 9) if total else 0.0 for v in hist]
    total = 2 * sum(edge.values())
    edges = [[i, j, round(v / total, 10)] for (i, j), v in sorted(edge.items())
             if total and round(v / total, 10) > 0]
    return hist, edges


def statistics(game, es, shown=None):
    """slug -> (hist, edges) for entries; shown: slug -> (examples, viewers)
    if the caller has them already."""
    d = game.d
    d.layouts = farbreduktion.lade("Layouts.amb")
    out = {}
    for e in es:
        sl = stp.slug(e.names)
        ex, vw = shown[sl] if shown and sl in shown else (examples(game, d, e), viewers(game, d, e))
        out[sl] = picture_statistics(indexed_pictures(ex, vw))
    return out


# ---------------------------------------------------------------- the check against st_palettes.py

RUNNER = r"""
global.STG = require(process.argv[1]);
global.CAL_STATS = {};
let s = "";
process.stdin.setEncoding("utf8");
process.stdin.on("data", d => { s += d; });
process.stdin.on("end", () => {
  const q = JSON.parse(s);
  Object.assign(CAL_STATS, q.stats);
  global.CAL_LAB = q.lab;
  const CAL = require(process.argv[2]);
  const res = q.cases.map(k => {
    const r = CAL.shown(q.slugs[k.p], q.palettes[k.p], k.c);
    return r.error ? {error: r.error} : r.written ? {tab: r.tab, ste: r.ste, st: r.st, written: r.written}
                                                  : {tab: r.tab, ste: r.ste, st: r.st};
  });
  process.stdout.write(JSON.stringify({res, file: STG.readFile(q.file)}));
});
"""


def made_up(e):
    """Own, ramp and ignore lines no file has, to try the paths the file
    does not take: (own groups, ramp, hand colours, hand ste, hand st,
    ignored colours)."""
    ramp_values = {e.pal[i] & 0xFFF for i in stp.RAMP}
    free, seen = [], set()
    for i in range(1, stp.RAMP[0]):
        w = e.pal[i] & 0xFFF
        if w not in seen and w not in ramp_values:
            seen.add(w)
            free.append(i)
    out = []
    if len(free) >= 2:
        out.append(([free[:2]], 3, {free[0]: 3}, {2: 0xA84}, {3: 0x333}, []))
    if len(free) >= 6:
        out.append(([free[2:3], free[3:6]], 2, {}, {}, {}, []))
        out.append(([free[k:k + 1] for k in range(len(free))][:11], 5, {}, {}, {}, []))
    out.append(([], 1, {}, {}, {}, []))
    # ignore lines: the file's own lines with two colours ignored (one of them
    # placed by a colour line), a colour that is also own (an error), and every
    # colour 16..25 (pal 5's pink inks, the prompt's ink on a 3D map)
    if len(free) >= 4:
        out.append((e.own, e.ramp, {free[3]: 2}, {}, {}, sorted({free[2], free[3]} - {i for g in e.own for i in g})))
        out.append(([free[:2]], 3, {}, {}, {}, [free[1]]))
    out.append((e.own, e.ramp, {}, {}, {}, [i for i in range(16, 26)]))
    if map3d(e):
        # a 3D map's palette: own groups only of 1..15, and a colour line that
        # puts one of them into a ramp register (an error, as in the build)
        low = [i for i in free if i <= stp.DIMMED[-1]] if hasattr(stp, "DIMMED") else []
        if len(low) >= 3:
            out.append(([low[:2], low[2:3]], 3, {}, {1: 0x420}, {}, []))
            out.append(([low[:1]], 4, {}, {}, {}, low[1:3] + [24, 25]))
        if low:
            out.append(([], 5, {low[0]: 1}, {}, {}, []))
    return out


def ignored(e):
    """The colours of an entry's ignore lines (none where st_palettes.py has
    no ignore lines yet)."""
    return sorted(getattr(e, "ignore", ()))


def following(e, method, stats):
    """Hand lines as the page holds them, following their colours: the plain
    ST's UI registers in grey, an STE value and a colour line, set for the
    colours the file's lines put together, with the file's own, ramp and
    ignore lines, under method; c for check_js.  Another method or another
    start of the contrast search groups them otherwise, so some are not used
    there, and the page shows what the lines it writes build."""
    x = python_result(e, e.method, e.own, e.ramp, e.hand_colours, e.hand_ste, e.hand_st,
                      stats, ignore=ignored(e), entry=True)
    if isinstance(x, dict):
        return None
    regs = lambda r: [i for i in range(1, 32) if x.tab[i] == r]
    nui = len(set(x.tab[stp.RAMP[0]:]))
    hl = [{"kind": "st", "reg": r, "v": 0x111 * min(7, r + 1), "colours": regs(r)}
          for r in range(1, nui + 1)]
    last = max(x.tab)
    hl.append({"kind": "ste", "reg": last, "v": 0x963, "colours": regs(last)})
    owned = {i for g in x.own for i in g}
    free = [i for i in range(1, stp.RAMP[0]) if i not in ignored(e) and i not in owned]
    side = lambda i: not map3d(e) or i <= stp.DIMMED[-1]
    cl = []
    for c in reversed(free[1:]):
        anchor = [i for i in regs(x.tab[free[0]]) if i != c]
        if side(c) == side(free[0]) and anchor:
            cl.append({"c": c, "reg": x.tab[free[0]], "anchor": anchor})
            break
    return {"method": method, "own": [list(g) for g in e.own], "ramp": e.ramp,
            "ignore": ignored(e), "handList": hl, "colourList": cl}


def python_result(e, method, own, ramp, colours, ste, st, stats=None, reference=False,
                  ignore=(), entry=False):
    """st_palettes.py's Entry for these lines: (tab, ste, st) or an error.
    reference: as the hand-tuned file of T133 was built (SPLIT_3D = False, the
    plain ST the upper three bits of each STE value, a hand st line wins).
    entry: the Entry itself instead of (tab, ste, st)."""
    n = e.names[0]
    corr = types.SimpleNamespace(colours={n: colours}, ste={n: ste}, st={n: st},
                                 own={n: [tuple(g) for g in own]}, ramp={n: ramp},
                                 ignore={n: set(ignore)})
    split = getattr(stp, "SPLIT_3D", False)
    try:
        if reference:
            stp.SPLIT_3D = False
        fixed = {} if reference or not STP_FIXED else {"ramp_fixed": e.ramp_fixed}
        x = stp.Entry(e.names, e.pal, corr, e.counts, method, city=e.city, stats=stats, **fixed)
    except SystemExit as err:
        return {"error": str(err)}
    finally:
        stp.SPLIT_3D = split
    if entry:
        return x
    if reference:
        return {"tab": x.tab, "ste": x.ste,
                "st": [st.get(r, (v >> 1) & 0x777) for r, v in enumerate(x.ste)]}
    return {"tab": x.tab, "ste": x.ste, "st": x.st}


def reference_lines(ref, e):
    """The hand-tuned file's lines for an entry, as st_palettes.py's Entry
    takes them: (method, own, ramp, colours, ste, st)."""
    method = next((ref.methods[n] for n in e.names if n in ref.methods), stp.DEFAULT_METHOD)
    own = [list(g) for n in e.names for g in ref.own.get(n, [])]
    ramp = next((ref.ramp[n] for n in e.names if n in ref.ramp), stp.RAMP_REGS)
    hand = [{}, {}, {}]
    for n in e.names:
        for d, kind in zip(hand, ("colours", "ste", "st")):
            d.update(getattr(ref, kind).get(n, {}))
    return (method, own, ramp, *hand)


# st_palettes.py with ignore lines (ST's file; until it has them the page's
# ignore lines are not checked against it)
STP_IGNORE = "ignore" in inspect.signature(stp.st_ramp).parameters
# ... and with the combat palettes' UI ramp from tactic (tactic_ramp)
STP_FIXED = "fixed" in inspect.signature(stp.st_ramp).parameters

CONTRAST_TRIED = ("main", "pal_2", "pal_5")     # the contrast methods take longer: made-up
                                                # lines only on these (a city, the UI, a world)


def check_js(corr, es, methods, stats, ref):
    """Runs st_group.js and contrast.js through node for every entry and
    method, with the file's lines and made-up ones (the contrast methods: the
    file's lines for every entry, the made-up ones for CONTRAST_TRIED), with
    the hand-tuned reference file's lines as it was built then (ref), and the
    file through its reader; stops on the first difference.  Returns a line
    for the page."""
    node = shutil.which("node")
    if not node:
        print("palette_sheet: no node: the page's grouping (st_group.js, contrast.js) was "
              "not compared with st_palettes.py")
        return "not compared with st_palettes.py (no node at build time)"
    palettes, slugs, cases, expected = [], [], [], []
    for k, e in enumerate(es):
        palettes.append(palette_data(e))
        slugs.append(stp.slug(e.names))
        lines = [(e.own, e.ramp, e.hand_colours, e.hand_ste, e.hand_st, ignored(e))]
        lines += [x for x in made_up(e) if STP_IGNORE or not x[5]]
        for m in methods:
            for n, (own, ramp, colours, ste, st, ignore) in enumerate(lines):
                if m in stp.CONTRAST_METHODS and n and slugs[k] not in CONTRAST_TRIED:
                    continue
                cases.append({"p": k, "c": {
                    "method": m, "own": [list(g) for g in own], "ramp": ramp, "ignore": ignore,
                    "hand": {"colours": colours, "ste": ste, "st": st}}})
                expected.append(python_result(e, m, own, ramp, colours, ste, st,
                                              stats.get(slugs[k]), ignore=ignore))
        # the round trip: lines that follow their colours, with the file's
        # method and one other; st_palettes.py builds what the page writes
        for m in dict.fromkeys([e.method, stp.DEFAULT_METHOD]):
            c = following(e, m, stats.get(slugs[k]))
            if c:
                cases.append({"p": k, "c": c})
                expected.append("written")
        m, own, ramp, colours, ste, st = reference_lines(ref, e)
        cases.append({"p": k, "c": {
            "method": m, "own": own, "ramp": ramp, "reference": True,
            "hand": {"colours": colours, "ste": ste, "st": st}}})
        expected.append(python_result(e, m, own, ramp, colours, ste, st,
                                      stats.get(slugs[k]), reference=True))
    text = open(corr.path).read() if os.path.exists(corr.path) else ""
    ste, st = st_contrast.lab_tables()
    query = json.dumps({"palettes": palettes, "slugs": slugs, "stats": stats,
                        "lab": {"ste": ste, "st": st}, "cases": cases, "file": text})
    run = subprocess.run([node, "-e", RUNNER, ST_GROUP, CONTRAST_JS], input=query,
                         capture_output=True, text=True)
    if run.returncode:
        raise SystemExit("palette_sheet: node stopped on st_group.js or contrast.js:\n"
                         + run.stderr)
    got = json.loads(run.stdout)
    for n, (case, js) in enumerate(zip(cases, got["res"])):
        if expected[n] != "written":
            continue
        # what the page writes for these lines, built as st_palettes.py builds it
        e, c = es[case["p"]], case["c"]
        if "error" in js:
            expected[n] = {"error": "(page: %s)" % js["error"]}
            continue
        w = js.pop("written")
        expected[n] = python_result(e, c["method"], c["own"], c["ramp"],
                                    {int(a): b for a, b in w["colours"].items()},
                                    {int(a): b for a, b in w["ste"].items()},
                                    {int(a): b for a, b in w["st"].items()},
                                    stats.get(slugs[case["p"]]), ignore=c["ignore"])
    bad = []
    for case, py, js in zip(cases, expected, got["res"]):
        js.pop("written", None)
        if ("error" in py) != ("error" in js) or ("error" not in py and py != js):
            bad.append("%s, %s: st_palettes.py %s, st_group.js %s" % (
                es[case["p"]].names[0], json.dumps(case["c"]), py, js))
    bad += file_differences(corr, got["file"])
    if bad:
        raise SystemExit("palette_sheet: st_group.js or contrast.js differs from st_palettes.py "
                         "(%d of %d):\n  %s" % (len(bad), len(cases), "\n  ".join(bad[:10])))
    print("  palette editor: st_group.js and contrast.js equal st_palettes.py in %d cases "
          "(%d palettes, %d methods)" % (len(cases), len(es), len(methods)))
    return "checked at build time: equals st_palettes.py in %d cases" % len(cases)


def file_differences(corr, js):
    """What st_group.js read of the file, against Corrections."""
    out = []
    if js["bad"]:
        out.append("st_group.js cannot read line %s" % js["bad"])
    if js["keep"] != "".join(corr.lines):
        out.append("st_group.js keeps other lines than Corrections")
    for n in sorted(corr.names() | set(js["names"])):
        j = js["names"].get(n, {"own": [], "ignore": [], "hand": {"colours": {}, "ste": {}, "st": {}}})
        mine = (corr.methods.get(n), [list(g) for g in corr.own.get(n, [])], corr.ramp.get(n),
                sorted(getattr(corr, "ignore", {}).get(n, ())),
                corr.colours.get(n, {}), corr.ste.get(n, {}), corr.st.get(n, {}))
        theirs = (j.get("method"), j["own"], j.get("ramp"), j.get("ignore", []),
                  *({int(a): b for a, b in j["hand"][k].items()} for k in ("colours", "ste", "st")))
        if mine != theirs:
            out.append("%s: Corrections %s, st_group.js %s" % (n, mine, theirs))
    return out


# ---------------------------------------------------------------- the page

def write_page(game, corr, names=(), out=OUT_DIR):
    d = game.d
    d.layouts = farbreduktion.lade("Layouts.amb")
    # The pictures first: the contrast methods need their statistics to group.
    meta = stp.entries(game, corr, method=stp.DEFAULT_METHOD)
    shown = {stp.slug(e.names): (examples(game, d, e), viewers(game, d, e)) for e in meta}
    stats = statistics(game, meta, shown)
    es = stp.entries(game, corr, stats=stats)
    methods = offered(corr)
    ref = stp.Corrections(REFERENCE)
    checked = check_js(corr, es, methods, stats, ref)
    picked = list(range(len(es)))
    if names:
        want = set(names)
        picked = [k for k in picked if want & set(es[k].names)]
        if not picked:
            raise SystemExit("palette_sheet: no palette called %s" % ", ".join(names))
    os.makedirs(out, exist_ok=True)
    for f in os.listdir(out):           # the PNGs of the page before 2026-11-08
        if f.endswith(".png") or f.endswith("_view.js") or f == "calibration.js":
            os.remove(os.path.join(out, f))
    scripts, palettes = [], []
    for k in picked:
        e = es[k]
        sl = stp.slug(e.names)
        uses = [u for n in e.names for u in game.usage.get(n, [])]
        block = palette_data(e)
        block.update({
            "names": e.names,
            "usage": "; ".join(uses[:12]) + (" ..." if len(uses) > 12 else ""),
            "counted": bool(sum(e.counts.values())),
            "examples": [{"caption": c, "w": w, "h": h, "px": packed(pic)}
                         for c, pic, w, h, _ in shown[sl][0]],
            "viewers": [dict(b, caption=c) for c, b in shown[sl][1]]})
        fn = "%s_view.js" % sl
        with open(os.path.join(out, fn), "w") as f:
            f.write("PV.add(%s, %s);\n" % (json.dumps(sl), json.dumps(block)))
        scripts.append("<script src='%s'></script>" % fn)
        palettes.append(sl)
    with open(os.path.join(out, "calibration.js"), "w") as f:
        ste, st = st_contrast.lab_tables()
        f.write("const CAL_STATS=%s;\nconst CAL_LAB=%s;\n" % (
            json.dumps({stp.slug(es[k].names): stats[stp.slug(es[k].names)] for k in picked},
                       separators=(",", ":")),
            json.dumps({"ste": ste, "st": st}, separators=(",", ":"))))
    scripts.append("<script src='calibration.js'></script>")
    legend = "".join("<dt>%s%s</dt><dd>%s</dd>" % (
        m, " <em class=def>default</em>" if m == stp.DEFAULT_METHOD else "", about(m))
        for m in methods)
    when = datetime.datetime.fromtimestamp(os.path.getmtime(corr.path)) \
        if os.path.exists(corr.path) else None
    data = json.dumps({
        "default": stp.DEFAULT_METHOD, "methods": list(methods),
        "about": {m: about(m) for m in methods}, "palettes": palettes,
        "text": open(corr.path).read() if when else "",
        "file": os.path.relpath(corr.path), "checked": checked,
        "contrast": list(stp.CONTRAST_METHODS), "preset": open(PRESET).read(),
        "reference": open(REFERENCE).read(),
        "when": when.strftime("%Y-%m-%d %H:%M") if when else "missing"})
    page = PAGE.replace("@LEGEND@", legend).replace("@SCRIPTS@", "\n".join(scripts)) \
               .replace("@STG@", open(ST_GROUP).read()) \
               .replace("@CAL@", open(CONTRAST_JS).read()) \
               .replace("@DATA@", data.replace("</", "<\\/"))
    path = os.path.join(out, "index.html")
    with open(path, "w") as f:
        f.write(page)
    return path


PAGE = r"""<!doctype html><html><head><meta charset=utf-8>
<meta name=viewport content="width=device-width,initial-scale=1">
<title>Palette editor</title><style>
body{font:14px sans-serif;background:#222;color:#ddd;margin:16px;padding-bottom:60px}
a{color:#9cf;margin-right:6px}
table{border-collapse:collapse;margin:6px 0}
td,th{border:1px solid #444;padding:2px 4px;font:12px monospace;text-align:center}
th{text-align:left;white-space:nowrap}
table.pal td{width:20px;height:20px;padding:0}
table.pal tr.thal td.pick{cursor:pointer}
table.reg td.pick{cursor:pointer}
table.pal tr.thal td{position:relative;font:bold 11px sans-serif;color:#fff;
 text-shadow:0 0 2px #000,0 0 2px #000}
table.pal td.sel{outline:3px solid #fff;outline-offset:-3px}
table.pal td.ui{opacity:.75}
.hand{background:#753 !important}
.own{background:#356 !important}
table.pal tr.thal td.ign{background-image:linear-gradient(to top right,transparent 45%,#f33 46%,#f33 54%,transparent 55%) !important}
.uireg{background:#444 !important}
.use{color:#aaa}
.err{color:#f96}
dl{margin:6px 0 12px}dt{font-weight:bold;margin-top:6px}dd{margin:2px 0 0 20px;color:#bbb}
em{font-style:normal;font-size:11px;padding:0 4px;border-radius:3px;margin-left:4px}
em.def{background:#346;color:#cdf}
em.inf{background:#552;color:#ffc}
.ctl{display:flex;gap:6px 16px;flex-wrap:wrap;align-items:center;margin:6px 0;
 padding:6px;background:#2a2a2a;border-radius:4px}
.ctl label{cursor:pointer;white-space:nowrap}
.ctl .grp{display:inline-block;background:#356;border-radius:3px;padding:1px 6px;margin-right:4px}
.ctl .grp button{padding:0 4px;margin-left:4px;font-size:11px}
.pics{display:flex;gap:8px;flex-wrap:wrap;align-items:flex-start}
figure{margin:0}figcaption{font-size:13px;margin-bottom:3px}
canvas.pic{display:block;image-rendering:pixelated;width:320px;max-width:100%}
section{border-top:1px solid #555;margin-top:16px}
details{margin:4px 0}summary{cursor:pointer;color:#aaa}
#state{padding:6px 8px;background:#2a2a2a;border-left:3px solid #6c6}
#state.warn{border-left-color:#c84}
#out{position:fixed;left:0;right:0;bottom:0;background:#333;border-top:2px solid #6c6;z-index:5}
#bar{display:flex;gap:6px;align-items:center;flex-wrap:wrap;padding:4px 16px}
#bar button,#bar summary{font:12px sans-serif;padding:2px 8px}
#count{flex:1;min-width:120px;font-size:12px;color:#bbb;white-space:nowrap;overflow:hidden;
 text-overflow:ellipsis}
#linebox{display:none;padding:0 16px 6px}
#out.open #linebox{display:block}
#out textarea{display:block;width:100%;box-sizing:border-box;height:30vh;min-height:100px;
 font:12px monospace;background:#111;color:#dfd;border:1px solid #555;resize:vertical}
#bulk{position:relative}
#bulk summary{cursor:pointer;list-style:none;background:#555;border-radius:3px;color:#ddd}
#bulk summary::-webkit-details-marker{display:none}
#bulk .menu{position:absolute;bottom:100%;right:0;margin-bottom:4px;background:#2a2a2a;
 border:1px solid #666;border-radius:4px;padding:6px;display:flex;flex-direction:column;
 gap:4px;width:230px}
details.how{margin:6px 0}
details.how>summary{font-size:14px;color:#9cf}
button{font:13px sans-serif;padding:4px 8px}
.vbar{display:flex;gap:4px;flex-wrap:wrap;margin:4px 0}
.vbar button{font-size:12px;padding:2px 6px}
.vbar button.on{background:#6c6;color:#000}
.vbox{overflow:auto;max-width:100%;max-height:70vh;border:1px solid #444}
.vbox canvas{display:block;image-rendering:pixelated;cursor:crosshair}
canvas.detail{display:block;image-rendering:pixelated;width:1280px;max-width:100%;margin-top:4px}
.vrow{display:flex;gap:12px;align-items:flex-start}
.vrow .vbox{flex:1 1 0;min-width:0}
.vside{flex:1 1 0;min-width:0}
.vside p{margin:0}
.vside canvas.detail{width:100%;max-width:1280px;margin-top:2px}
.vbox canvas.sheet{width:100%;cursor:pointer}
canvas.face{display:block;image-rendering:pixelated;width:128px;height:136px}
#views{display:flex;gap:6px;margin:8px 0}
#views button.on{background:#6c6;color:#000}
.cbox{max-height:45vh;overflow:auto;border:1px solid #444}
table.cmp td{font:12px monospace;text-align:right;padding:2px 6px}
table.cmp th{position:sticky;top:0;background:#333;font:12px sans-serif;text-align:center}
table.cmp td.name{text-align:left}
table.cmp tr.row{cursor:pointer}
table.cmp tr.row:hover td{background:#333}
table.cmp tr.on td{background:#354}
table.cmp td.worse{color:#f96}
table.cmp td.better{color:#9e9}
@media (max-width:900px){.vrow{flex-direction:column}.vrow .vbox,.vside{flex:none;width:100%}}
</style>
<script>const PV = {d: {}, add(id, v) { this.d[id] = v; }};</script>
@SCRIPTS@
</head><body>
<h1>Palette editor</h1>
<details class=how><summary>How it works, and what the colours and methods mean</summary>
<p>How each palette of the ST is grouped from Thalion's 32 colours onto 16
registers.  Built from the original files by
tools/palette_editor/palette_sheet.py; contains Thalion's graphics and
colours, so it stays in build/, never into the repository or a published
page.</p>
<p>Per palette: choose the <b>method</b>; choose how many <b>UI
registers</b> Thalion's window and text colours 26..31 may take (fewer
leave more for the map); click colours 1..25 in the Thalion row and make
them an <b>own register</b>, which no other colour joins (colours of the same
value go along), or <b>ignore</b> them (struck through): they count neither in
the grouping nor in any register value and go at the end into the register
whose STE value is nearest, for a colour the pictures never show that would
only pull a register off.  The rest is grouped by the method.  What the page
shows is what the lines it writes build.  Every change is
computed at once by the page, the same way the build computes STPAL.DAT
(<span id=checked></span>); the pictures, the whole world and the 3D
textures show it, their buttons switch between Thalion, STE and ST.  In a
world, click the overview for the cut at full size.  Click a register value
(STE or ST row of the register table) to set it by hand; "UI ramp neutral on
the ST" sets the plain ST's UI registers to grey of the same lightness
(Thalion's warm grey turns olive on the ST's eight levels).  Brown cells are
set by hand (colour, ste, st lines).  A register value by hand belongs to
the colours its register held when it was set: another method, ramp or own
line that puts them under another number takes the value along (the line
names the new number); one that splits them or adds other colours to them
leaves the value out until they are grouped as then, and the page says so.
A colour line goes along the same way, with the colours it joined.</p>
<dl>@LEGEND@</dl>
<p>Each palette starts as <b>in the file</b>; without lines it has the
<b>default</b>.  The slim bar at the bottom holds the buttons; <b>Lines</b> opens the box with the method, ramp, own and ignore lines
that differ from the default and the register values by hand; "Download" gives the whole st_palettes.txt
with them.  Put it into tools/st_palettes.txt and build again
(tools/build_st.sh).</p>
<p>On the palettes of 3D maps Thalion dims colours 1..15 by the light level
(night, dusk, dark dungeons) and leaves 16..31, so there no register holds
a colour of each: the UI ramp 26..31 keeps its registers, 16..25 share one
around colour 17 (the input prompt's ink) or join a ramp register, 1..15 are
grouped among themselves in the rest.  Own registers there take only colours
1..15, and a colour line that mixes the two is refused.</p>
<p><b>Compare with T133</b> sets the hand-tuned file of the hardware test
T133 (tools/palette_editor/reference_t133.txt, built as then: without the
3D split, the plain ST the upper three bits of each STE value) beside the
current settings.  Per palette, weighted by how often the editor's pictures
show each colour (by the counted points where it has none): the distance to
Thalion's colours, the share of the contrast between touching colours that
is lost, and how far the two are apart, all in OKLab (lightness x 100, the
colour axes x 145, as the contrast methods and the ST values measure).  The
palettes are sorted by how far apart they are; click one for its colours and
pictures, its name for the editor.</p>
</details>
<p id=state></p>
<div id=views><button id=vEdit class=on>Editor</button>
<button id=vCmp title="the hand-tuned file of T133 (tools/palette_editor/reference_t133.txt) against the current settings">Compare with T133</button></div>
<div id=editor><p id=index></p>
<div id=parts></div></div>
<div id=compare hidden></div>
<div id=out><div id=bar>
<button id=toggle title="show or hide the lines that the page would write">Lines &#9650;</button>
<span id=count></span>
<button id=open>Open st_palettes.txt</button>
<input id=pick type=file accept=".txt,text/plain" hidden>
<button id=copy>Copy lines</button>
<button id=save>Download st_palettes.txt</button>
<details id=bulk><summary>For all palettes &#9662;</summary><div class=menu>
<button id=asfile>As in the file</button>
<button id=todefault>All to default</button>
<button id=preset title="replaces the lines by the built-in calibration (tools/palette_editor/preset_contrast.txt)">Calibration preset</button>
<button id=contrastAll>Contrast for all pictured</button>
<button id=accentAll>Contrast Accent for all pictured</button></div></details></div>
<div id=linebox><textarea id=lines readonly></textarea></div></div>
<script>
@STG@
@CAL@
</script>
<script>
"use strict";
const D = @DATA@;
const RAMP0 = STG.RAMP0, RAMP_REGS = STG.RAMP_REGS;
const S = {};                    // slug -> state of its palette
let fileName = D.file, fileWhen = D.when, keepText = "", others = [], methods = D.methods.slice();

const el = (tag, attrs, ...kids) => {
  const e = document.createElement(tag);
  for (const [k, v] of Object.entries(attrs || {}))
    if (k === "class") e.className = v; else if (k.startsWith("on")) e[k] = v; else e.setAttribute(k, v);
  for (const k of kids) e.append(k);
  return e;
};
const amiga = w => [((w >> 8) & 15) * 17, ((w >> 4) & 15) * 17, (w & 15) * 17];
const stRgb = v => [8, 4, 0].map(s => Math.round(((v >> s) & 7) * 255 / 7));
const css = c => "rgb(" + c.join(",") + ")";
const hex3 = v => v.toString(16).toUpperCase().padStart(3, "0");
const sameLines = (a, b) => a.method === b.method && a.ramp === b.ramp &&
  JSON.stringify(a.own) === JSON.stringify(b.own) && JSON.stringify(a.ignore) === JSON.stringify(b.ignore);
const copyLines = l => ({method: l.method, ramp: l.ramp, own: l.own.map(g => g.slice()),
                         ignore: (l.ignore || []).slice()});
const HANDKINDS = ["ste", "st"];          // register values by hand, set on the page too
const copyHand = h => ({ste: Object.assign({}, h.ste), st: Object.assign({}, h.st)});
const sameHand = (a, b) => HANDKINDS.every(k => JSON.stringify(Object.entries(a[k]).sort()) ===
                                                JSON.stringify(Object.entries(b[k]).sort()));
const changed = s => !sameLines(s.cur, s.file) || !sameHand(s.hand, s.handFile);
const regList = (r, reg) => r.tab.map((t, i) => i && t === reg ? i : 0).filter(Boolean);
const regColours = (r, reg) => regList(r, reg).join(" ");
// The hand register values of a palette: s.handList, [{kind, reg, v, colours,
// key}] (st_group.js, placeHand): a value follows the colours it was set for
// when another method, ramp or own line moves them to another register.
// s.hand.ste and s.hand.st are the values as the current lines place them.
const copyList = l => l.map(e => Object.assign({}, e, {colours: e.colours && e.colours.slice()}));
function setHandValue(s, kind, reg, v) {
  const lost = new Set(s.result.handLost || []);
  s.handList = s.handList.filter(e => !(e.kind === kind && e.reg === reg && !lost.has(e)));
  if (v !== undefined) s.handList.push({kind, reg, v, colours: regList(s.result, reg)});
}
// The plain ST's grey of the same lightness as an STE value (relative
// luminance, sRGB), as $0RGB with three equal digits 0..7.
function stGrey(v) {
  const lin = c => (c /= 15) <= 0.04045 ? c / 12.92 : ((c + 0.055) / 1.055) ** 2.4;
  const [r, g, b] = [8, 4, 0].map(x => lin((v >> x) & 15));
  const y = 0.2126 * r + 0.7152 * g + 0.0722 * b;
  const e = y <= 0.0031308 ? 12.92 * y : 1.055 * y ** (1 / 2.4) - 0.055;
  return Math.min(7, Math.round(e * 7)) * 0x111;
}

// The lines of the file for one palette, as st_palettes.py's Entry takes
// them: the method of the first name that has one, the own and ignore lines
// of all names, the ramp of the first, the hand corrections of all.
function fromFile(P, f) {
  let name = null, method = null, ramp = null;
  const own = [], ignore = new Set(), hand = {colours: {}, ste: {}, st: {}};
  const notes = {method: "", ramp: "", own: {}, ignore: ""};
  for (const n of P.names) {
    const e = f.names[n];
    if (!e) continue;
    name = name || n;
    if (method === null && e.method) { method = e.method; notes.method = e.note; }
    if (ramp === null && e.ramp) { ramp = e.ramp; notes.ramp = e.rampNote; }
    e.own.forEach((g, k) => { own.push(g.slice()); notes.own[g.join(" ")] = e.ownNotes[k]; });
    e.ignore.forEach(c => ignore.add(c));
    if (!notes.ignore && e.ignoreNote) notes.ignore = e.ignoreNote;
    for (const k of ["colours", "ste", "st"]) Object.assign(hand[k], e.hand[k]);
  }
  return {name: name || P.names[0], notes, hand,
          lines: {method: method || D.default, ramp: ramp || RAMP_REGS, own,
                  ignore: [...ignore].sort((a, b) => a - b)}};
}
// A combat palette takes the UI ramp of tactic (st_palettes.tactic_ramp): the
// combat picture lies above the tactic field, and a window over the border is
// drawn with one ramp.  With tactic on the page, from tactic's current lines;
// else as tactic's lines in the file give it (PV.d[slug].fixedRamp).
const TACTIC = D.palettes.find(sl => PV.d[sl].names.includes("tactic"));
function withRamp(slug) {
  const P = PV.d[slug];
  if (!P.fixedRamp || !TACTIC || !S[TACTIC] || !S[TACTIC].cur) return P;
  const t = compute(TACTIC, S[TACTIC].cur);
  if (t.error) return null;
  return Object.assign({}, P, {fixedRamp: STG.tacticRamp(t)});
}
function compute(slug, lines) {
  const s = S[slug], p = withRamp(slug);
  if (!p) return {error: "tactic's lines cannot be built, and a combat palette takes tactic's UI ramp"};
  return CAL.shown(slug, p, {method: lines.method, own: lines.own, ramp: lines.ramp,
                                      ignore: lines.ignore || [],
                                      handList: s.handList, colourList: s.colourList});
}
function methodsFor(slug) {
  const P = PV.d[slug], ms = methods.filter(m => P.counted || STG.methodFloor(m) === null);
  if (!ms.includes(S[slug].cur.method)) ms.push(S[slug].cur.method);
  return ms;
}
function lineText(head, note) {
  return (head.padEnd(28) + " " + (note ? "# " + note : "")).trimEnd();
}
function linesOf(name, l, notes) {
  const out = [];
  if (l.method !== D.default) out.push(lineText(name + " method " + l.method, notes.method));
  if (l.ramp !== RAMP_REGS) out.push(lineText(name + " ramp " + l.ramp, notes.ramp));
  for (const g of l.own) out.push(lineText(name + " own " + g.join(" "), notes.own[g.join(" ")]));
  if (l.ignore && l.ignore.length) out.push(lineText(name + " ignore " + l.ignore.join(" "), notes.ignore));
  return out;
}
// The colour lines and register values the current lines use, under the
// register numbers they hold now; one whose colours are split (colourLost,
// handLost) has no line.
function handLines(name, s, notes) {
  const ok = s.result && !s.result.error, out = [];
  const lostC = new Set(ok ? s.result.colourLost : []);
  for (const e of s.colourList.filter(e => !lostC.has(e)).sort((a, b) => a.c - b.c))
    out.push(lineText(name + " colour " + e.c + " " + e.reg, e.key && notes[e.key]));
  const lost = new Set(ok ? s.result.handLost : []);
  const used = s.handList.filter(e => !lost.has(e))
    .sort((a, b) => HANDKINDS.indexOf(a.kind) - HANDKINDS.indexOf(b.kind) || a.reg - b.reg);
  for (const e of used)
    out.push(lineText(name + " " + e.kind + " " + e.reg + " " + hex3(e.v), e.key && notes[e.key]));
  return out;
}
function allLines() {
  const out = [];
  for (const slug of D.palettes) {
    const s = S[slug];
    out.push(...linesOf(s.name, s.cur, s.notes), ...handLines(s.name, s, s.notes.hand));
  }
  return out.concat(others);
}

// ---- one palette
function build(slug) {
  const P = PV.d[slug], s = S[slug];
  const sec = el("section", {id: slug});
  sec.append(el("h2", {}, P.names.join(" = ")));
  if (P.usage) sec.append(el("p", {class: "use"}, P.usage));
  const info = el("p", {class: "use"});
  const ctl = el("div", {class: "ctl"});
  const err = el("p", {class: "err"});
  // the colour table
  const tab = el("table", {class: "pal"});
  const head = el("tr", {}, el("th", {}, "colour"));
  for (let i = 0; i < 32; i++) head.append(el("td", {}, String(i)));
  const rows = {};
  for (const [key, title] of [["thal", "Thalion (click 1..25)"], ["ste", "STE"], ["st", "ST"], ["reg", "register"]]) {
    rows[key] = el("tr", {class: key}, el("th", {}, title));
    for (let i = 0; i < 32; i++) rows[key].append(el("td"));
    tab.append(rows[key]);
  }
  tab.prepend(head);
  for (let i = 1; i < RAMP0; i++) {
    const td = rows.thal.children[i + 1];
    td.classList.add("pick");
    td.title = "colour " + i + ": click to mark";
    td.onclick = () => {
      const w = P.pal[i] & 0xFFF, on = !s.sel.has(i);
      for (let j = 1; j < RAMP0; j++) if ((P.pal[j] & 0xFFF) === w) on ? s.sel.add(j) : s.sel.delete(j);
      refresh(slug, false);
    };
  }
  for (let i = RAMP0; i < 32; i++) {
    rows.thal.children[i + 1].classList.add("ui");
    rows.thal.children[i + 1].title = "colour " + i + ": Thalion's UI ramp";
  }
  const reg = el("table", {class: "reg"});
  const rh = el("tr", {}, el("th", {}, "register"));
  const rste = el("tr", {}, el("th", {}, "STE")), rst = el("tr", {}, el("th", {}, "ST"));
  for (let r = 1; r < 16; r++) {
    rh.append(el("td", {}, String(r)));
    rste.append(el("td", {class: "pick", onclick: () => setHand(slug, "ste", r)}));
    rst.append(el("td", {class: "pick", onclick: () => setHand(slug, "st", r)}));
  }
  reg.append(rh, rste, rst);
  const hw = el("p", {class: "err"});
  const cmp = el("table", {class: "pal"});
  const det = el("details", {}, el("summary", {}, "all methods with these UI and own registers"), cmp);
  sec.append(info, ctl, err, tab, reg, hw, det);
  // pictures, painted when the section comes into view
  const pics = [];
  for (const ex of P.examples) {
    const cs = ["Thalion", "STE", "ST"].map(() => el("canvas", {class: "pic"}));
    sec.append(el("p", {}, ex.caption),
               el("div", {class: "pics"}, ...["Thalion (Amiga/Falcon)", "STE", "ST"].map(
                 (t, k) => el("figure", {}, el("figcaption", {}, t), cs[k]))));
    pics.push({ex, cs, px: null});
  }
  const views = [];
  for (const v of P.viewers) {
    const box = el("div", {class: "viewer"});
    sec.append(el("p", {}, v.caption), box);
    views.push({v, box, draw: null});
  }
  s.dom = {sec, info, ctl, err, hw, rows, rste, rst, cmp, pics, views};
  new IntersectionObserver((ents, obs) => {
    if (!ents.some(x => x.isIntersecting)) return;
    obs.disconnect();
    load(slug).catch(x => { err.textContent = "This browser cannot show the pictures: " + x; });
  }, {rootMargin: "800px"}).observe(sec);
  return sec;
}

function controls(slug) {
  const s = S[slug], d = s.dom, P = PV.d[slug];
  d.ctl.textContent = "";
  const mbox = el("span", {}, "method: ");
  for (const m of methodsFor(slug)) {
    const r = el("input", {type: "radio", name: "m_" + slug, value: m});
    r.checked = m === s.cur.method;
    r.onchange = () => change(slug, l => { l.method = m; });
    const lab = el("label", {title: D.about[m] || ""}, r, " " + m);
    if (m === D.default) lab.append(el("em", {class: "def"}, "default"));
    if (m === s.file.method) lab.append(el("em", {class: "inf"}, "in file"));
    mbox.append(lab, " ");
  }
  const sel = el("select", {});
  for (let n = RAMP_REGS; n >= 1; n--) {
    const o = el("option", {value: n}, String(n) + (n === RAMP_REGS ? " (default)" : ""));
    o.selected = n === s.cur.ramp;
    sel.append(o);
  }
  sel.onchange = () => change(slug, l => { l.ramp = Number(sel.value); });
  const groups = el("span", {});
  s.cur.own.forEach((g, k) => groups.append(el("span", {class: "grp"},
    String.fromCharCode(65 + k) + ": " + g.join(" "),
    el("button", {title: "dissolve this own register",
                  onclick: () => change(slug, l => { l.own.splice(k, 1); })}, "×"))));
  // A 3D city's palette: st_palettes.py gives the sky colour a register of
  // its own when no own line holds it (Timer B steps the sky through it);
  // fixed, never written as a line.
  if (s.result && !s.result.error && s.result.own.length > s.cur.own.length)
    groups.append(el("span", {class: "grp", title: "a 3D city uses this palette: the ST's " +
      "Timer B steps the sky through this register; st_palettes.py sets it, no line"},
      String.fromCharCode(65 + s.cur.own.length) + ": " + STG.SKY_COLOUR + " (sky, fixed)"));
  const make = el("button", {onclick: () => {
    const cs = [...s.sel].sort((a, b) => a - b);
    if (!cs.length) return;
    change(slug, l => {
      l.own = l.own.map(g => g.filter(c => !s.sel.has(c))).filter(g => g.length);
      l.own.push(cs);
      l.ignore = l.ignore.filter(c => !s.sel.has(c));
    }, () => s.sel.clear());
  }}, "own register from the marked colours");
  make.disabled = !s.sel.size;
  const ignore = el("button", {title: "the marked colours count neither in the grouping nor in any " +
    "register value; each goes at the end into the register whose STE value is nearest " +
    "(an \"ignore\" line)", onclick: () => {
    if (!s.sel.size) return;
    change(slug, l => {
      l.own = l.own.map(g => g.filter(c => !s.sel.has(c))).filter(g => g.length);
      l.ignore = [...new Set([...l.ignore, ...s.sel])].sort((a, b) => a - b);
    }, () => s.sel.clear());
  }}, "ignore the marked colours");
  ignore.disabled = !s.sel.size;
  const ignored = el("span", {});
  s.cur.ignore.forEach(c => ignored.append(el("span", {class: "grp"}, String(c),
    el("button", {title: "count colour " + c + " again",
                  onclick: () => change(slug, l => { l.ignore = l.ignore.filter(x => x !== c); })}, "×"))));
  const clear = el("button", {onclick: () => { s.sel.clear(); refresh(slug, false); }}, "unmark");
  clear.disabled = !s.sel.size;
  const r = s.result, nui = r && !r.error && !r.fixedRegs ? new Set(r.tab.slice(RAMP0)).size : 0;
  const neutral = el("button", {title: "the plain ST's UI registers in grey of the same " +
    "lightness as the STE (Thalion's warm grey turns olive on the ST's eight levels); " +
    "click a register value below to set it yourself", onclick: () => {
    for (let reg = 1; reg <= nui; reg++) setHandValue(s, "st", reg, stGrey(s.result.ste[reg]));
    handChanged(slug);
  }}, "UI ramp neutral on the ST");
  neutral.disabled = !nui;
  const drop = el("button", {title: "drop the STE and ST register values set by hand",
    onclick: () => { s.handList = []; handChanged(slug); }}, "computed register values");
  drop.disabled = !s.handList.length;
  const uiBox = P.fixedRamp
    ? el("span", {title: "the combat picture lies above the tactic field; a window over the " +
                         "border (load, options) is drawn with one ramp, so the UI ramp is tactic's"},
         "UI registers: tactic's" + (r && !r.error ? " (1.." + r.fixedRegs + ")" : ""))
    : el("label", {}, "UI registers: ", sel);
  d.ctl.append(mbox, uiBox, make, ignore, clear,
               el("span", {}, "own registers: "), groups.childNodes.length ? groups : "none",
               el("span", {}, " ignored: "), ignored.childNodes.length ? ignored : "none",
               neutral, drop);
}

// A register value by hand ("ste" or "st" line); empty takes it back.
function setHand(slug, kind, reg) {
  const s = S[slug], r = s.result;
  if (!r || r.error) return;
  if (reg <= r.fixedRegs) {
    s.dom.err.textContent = "Register " + reg + " holds tactic's UI ramp; set it on tactic.";
    return;
  }
  const st = kind === "st", now = st ? r.st[reg] : r.ste[reg];
  const t = prompt("Register " + reg + " (colours " + (regColours(r, reg) || "none") + ") on the " +
                   (st ? "plain ST: three digits 0..7, e.g. 333" : "STE: three hex digits, e.g. A84") +
                   ". Empty: the computed value.", hex3(now));
  if (t === null) return;
  const v = t.trim();
  if (!v) setHandValue(s, kind, reg);
  else if (/^[0-9A-Fa-f]{3}$/.test(v) && (!st || /^[0-7]{3}$/.test(v))) setHandValue(s, kind, reg, parseInt(v, 16));
  else {
    s.dom.err.textContent = "Not taken: " + v + " is not " + (st ? "three digits 0..7" : "three hex digits") + ".";
    return;
  }
  s.dom.err.textContent = "";
  handChanged(slug);
}
function handChanged(slug) {
  refresh(slug, true);
  combatsAfter(slug);
  update();
}

// a change of the lines: refused (and said why) if it leaves no register
function change(slug, edit, after) {
  const s = S[slug], l = copyLines(s.cur);
  edit(l);
  const r = compute(slug, l);
  if (r.error) {
    s.dom.err.textContent = "Not taken: " + r.error + ".";
    refresh(slug, false);
    return;
  }
  s.cur = l;
  s.dom.err.textContent = "";
  if (after) after();
  refresh(slug, true);
  combatsAfter(slug);
  update();
}
// tactic changed: the combat palettes on the page take its new UI ramp
function combatsAfter(slug) {
  if (slug !== TACTIC) return;
  for (const sl of D.palettes) if (PV.d[sl].fixedRamp && S[sl].dom) refresh(sl, true);
}

function coloursOf(slug, r) {
  const P = PV.d[slug];
  const out = {Thalion: P.pal.map(amiga)};
  if (r && !r.error) {
    out.STE = r.tab.map(t => amiga(r.ste[t]));
    out.ST = r.tab.map(t => stRgb(r.st[t]));
  } else out.STE = out.ST = out.Thalion.map(() => [0, 0, 0]);
  return out;
}

function refresh(slug, pictures) {
  const s = S[slug], d = s.dom, P = PV.d[slug];
  const r = compute(slug, s.cur);
  s.result = r;
  if (!r.error) {
    s.colourList = r.colourList;
    s.hand.colours = r.hand.colours;
    s.handList = r.handList;
    s.hand.ste = r.hand.ste;
    s.hand.st = r.hand.st;
  }
  controls(slug);
  if (r.error) d.err.textContent = "These lines cannot be built: " + r.error + ".";
  const cs = coloursOf(slug, r);
  const ownOf = {}, own = r.error ? s.cur.own : r.own;
  own.forEach((g, k) => g.forEach(c => { ownOf[c] = k; }));
  const nui = r.error ? 0 : r.fixedRegs || new Set(r.tab.slice(RAMP0)).size;
  const ownRegs = new Set(r.error ? [] : own.map((g, k) => nui + k + 1));
  for (let i = 0; i < 32; i++) {
    const t = d.rows.thal.children[i + 1];
    t.style.background = css(cs.Thalion[i]);
    t.classList.toggle("sel", s.sel.has(i));
    t.classList.toggle("ign", s.cur.ignore.includes(i));
    const w = P.pal[i] & 0xFFF;
    const k = Object.keys(ownOf).find(c => (P.pal[c] & 0xFFF) === w && i < RAMP0);
    t.textContent = k !== undefined ? String.fromCharCode(65 + ownOf[k]) : "";
    t.title = "colour " + i + " $" + hex3(w) + (s.cur.ignore.includes(i) ? " (ignored)" : "") +
      (i >= RAMP0 ? ": Thalion's UI ramp"
      : P.d3 && i > STG.DIMMED_LAST ? ": click to mark (a 3D map: own registers only of 1.." +
        STG.DIMMED_LAST + ")" : ": click to mark");
    d.rows.ste.children[i + 1].style.background = css(cs.STE[i]);
    d.rows.st.children[i + 1].style.background = css(cs.ST[i]);
    const g = d.rows.reg.children[i + 1];
    g.textContent = r.error ? "" : String(r.tab[i]);
    g.className = (s.hand.colours[i] !== undefined ? "hand" : "") + (ownRegs.has(r.tab && r.tab[i]) ? " own" : "");
  }
  for (let reg = 1; reg < 16; reg++) {
    const a = d.rste.children[reg], b = d.rst.children[reg];
    a.textContent = r.error ? "" : hex3(r.ste[reg]);
    b.textContent = r.error ? "" : hex3(r.st[reg]);
    const kind = r.error ? "" : reg <= nui ? "uireg" : ownRegs.has(reg) ? "own" : "";
    a.className = "pick " + (s.hand.ste[reg] !== undefined ? "hand " : "") + kind;
    b.className = "pick " + (s.hand.st[reg] !== undefined ? "hand " : "") + kind;
    const cols = r.error ? "" : regColours(r, reg) || "none";
    const how = !r.error && reg <= r.fixedRegs ? ": tactic's UI ramp, set it there" : ": click to set by hand";
    a.title = "register " + reg + " on the STE, colours " + cols + how;
    b.title = "register " + reg + " on the ST, colours " + cols + how;
  }
  // A hand value follows its colours (st_group.js, placeHand); one whose
  // colours these lines split over several registers is not used.
  const lost = r.error ? [] : r.handLost.map(e => e.kind + " " + hex3(e.v) + (e.colours ?
                                              " (set for colours " + e.colours.join(" ") + ")" : " (register " + e.reg + ")"))
    .concat(r.colourLost.map(e => "colour " + e.c + (e.anchor ? " (set to join colours " +
                                  e.anchor.join(" ") + ")" : " (register " + e.reg + ")")));
  d.hw.textContent = lost.length ? "Hand lines not used, these lines group the colours they were " +
    "set for otherwise" + (r.fixedRegs ? ", or they are on tactic's UI ramp (registers 1.." +
    r.fixedRegs + ", set on tactic)" : "") + ": " + lost.join("; ") + ". They come back when the " +
    "colours are grouped as then; saved now, the file has no line for them." : "";
  d.info.textContent = r.error ? "" :
    (CAL.methods.includes(s.cur.method) ? "OKLab contrast search, start " + r.seed
     : r.weighted ? "weighted by the counted points" : "unweighted") + "; registers: " + nui +
    " UI, " + own.length + " own, " + (new Set(r.tab.slice(1)).size - nui - own.length) +
    " by the method" + (r.d3 ? "; a 3D map's palette: 1..15 apart from 16..31" : "") +
    (r.fixedRegs ? "; UI ramp as tactic's" : "") +
    (s.cur.ignore.length ? "; ignored: " + s.cur.ignore.join(" ") : "") +
    (changed(s) ? "; changed against the file" : "; as in the file");
  // all methods
  d.cmp.textContent = "";
  for (const m of methodsFor(slug)) {
    const x = compute(slug, {method: m, ramp: s.cur.ramp, own: s.cur.own, ignore: s.cur.ignore});
    const c = coloursOf(slug, x);
    for (const k of ["STE", "ST"]) {
      const tr = el("tr", {}, el("th", {}, k + " " + m + (m === s.cur.method ? " (chosen)" : "")));
      for (let i = 0; i < 32; i++) {
        const td = el("td");
        td.style.background = css(c[k][i]);
        tr.append(td);
      }
      if (x.error) tr.append(el("td", {class: "err"}, x.error));
      d.cmp.append(tr);
    }
  }
  if (pictures) paintAll(slug);
}

// ---- pictures
async function inflate(b64) {
  const bin = Uint8Array.from(atob(b64), c => c.charCodeAt(0));
  const st = new Blob([bin]).stream().pipeThrough(new DecompressionStream("deflate"));
  return new Uint8Array(await new Response(st).arrayBuffer());
}
function paint(cv, idx, w, h, rgb) {
  cv.width = w; cv.height = h;
  const ctx = cv.getContext("2d"), im = ctx.createImageData(w, h), p = im.data;
  for (let i = 0, j = 0; i < w * h; i++, j += 4) {
    const c = rgb[idx[i] & 31];
    p[j] = c[0]; p[j + 1] = c[1]; p[j + 2] = c[2]; p[j + 3] = 255;
  }
  ctx.putImageData(im, 0, 0);
}
async function load(slug) {
  const d = S[slug].dom;
  for (const p of d.pics) p.px = await inflate(p.ex.px);
  for (const v of d.views) v.draw = await viewer(slug, v);
  S[slug].loaded = true;
  paintAll(slug);
}
function paintAll(slug) {
  const s = S[slug];
  if (!s.loaded) return;
  const cs = coloursOf(slug, s.result);
  for (const p of s.dom.pics)
    ["Thalion", "STE", "ST"].forEach((k, j) => paint(p.cs[j], p.px, p.ex.w, p.ex.h, cs[k]));
  for (const v of s.dom.views) v.draw(cs);
}
async function viewer(slug, view) {
  const v = view.v, el0 = view.box;
  const bar = el("div", {class: "vbar"});
  let current = "ST", last = null, draw;
  for (const name of ["Thalion", "STE", "ST"]) {
    const b = el("button", {onclick: () => { current = name; draw(last); }}, name);
    b.dataset.name = name;
    bar.append(b);
  }
  const box = el("div", {class: "vbox"});
  el0.append(bar, box);
  const mark = () => { for (const b of bar.children) b.classList.toggle("on", b.dataset.name === current); };
  if (v.kind === "pixels") {
    const px = await inflate(v.pixels);
    const cv = el("canvas");
    box.append(cv);
    draw = cs => { last = cs; mark(); paint(cv, px, v.w, v.h, cs[current]); };
    return draw;
  }
  if (v.kind === "portraits") {
    // the sheet in the chosen version, a gap of colour 0 around each; beside
    // it the portrait clicked, four times enlarged, in all three versions
    const px = await inflate(v.pixels), size = v.w * v.h;
    const CW = v.w + 4, CH = v.h + 4, rows = Math.ceil(v.n / v.cols);
    const sheet = new Uint8Array(v.cols * CW * rows * CH);
    for (let k = 0; k < v.n; k++) {
      const x0 = k % v.cols * CW + 2, y0 = Math.floor(k / v.cols) * CH + 2;
      for (let y = 0; y < v.h; y++)
        sheet.set(px.subarray(k * size + y * v.w, k * size + (y + 1) * v.w), (y0 + y) * v.cols * CW + x0);
    }
    const sc = el("canvas", {class: "sheet", title: "click a portrait: four times enlarged"});
    box.append(sc);
    const info = el("p", {class: "use"});
    const big = ["Thalion", "STE", "ST"].map(() => el("canvas", {class: "face"}));
    box.remove();
    el0.append(el("div", {class: "vrow"}, box, el("div", {class: "vside"}, info,
      el("div", {class: "pics"}, ...["Thalion (Amiga/Falcon)", "STE", "ST"].map(
        (t, k) => el("figure", {}, el("figcaption", {}, t), big[k]))))));
    let pick = 0;
    draw = cs => {
      last = cs;
      mark();
      paint(sc, sheet, v.cols * CW, rows * CH, cs[current]);
      const ctx = sc.getContext("2d");
      ctx.strokeStyle = "#fff"; ctx.lineWidth = 1;
      ctx.strokeRect(pick % v.cols * CW + 0.5, Math.floor(pick / v.cols) * CH + 0.5, CW - 1, CH - 1);
      const one = px.subarray(pick * size, (pick + 1) * size);
      ["Thalion", "STE", "ST"].forEach((k, j) => paint(big[j], one, v.w, v.h, cs[k]));
      info.textContent = "portrait " + (pick + 1) + " of " + v.n + "; the sheet shows " + current;
    };
    sc.onclick = ev => {
      const r = sc.getBoundingClientRect();
      const c = Math.floor((ev.clientX - r.left) * v.cols / r.width);
      const k = Math.floor((ev.clientY - r.top) * rows / r.height) * v.cols + c;
      if (c >= 0 && c < v.cols && k >= 0 && k < v.n) { pick = k; draw(last); }
    };
    return draw;
  }
  const [tiles, under, over, ov] = await Promise.all([v.tiles, v.under, v.over, v.overview].map(inflate));
  const du = new DataView(under.buffer), dov = new DataView(over.buffer);
  const W = v.w, H = v.h, DW = v.detail[0], DH = v.detail[1];
  const cut = new Uint8Array(DW * 16 * DH * 16);
  let cx = W >> 1, cy = H >> 1;
  const ovc = el("canvas", {title: "click: the cut at full size"});
  box.append(ovc);
  // the cut beside the overview, so that a click on a colour shows in both
  const info = el("p", {class: "use"}), det = el("canvas", {class: "detail"});
  box.remove();
  el0.append(el("div", {class: "vrow"}, box, el("div", {class: "vside"}, info, det)));
  draw = cs => {
    last = cs;
    mark();
    const rgb = cs[current];
    const X = Math.max(0, Math.min(W - DW, cx - (DW >> 1)));
    const Y = Math.max(0, Math.min(H - DH, cy - (DH >> 1)));
    paint(ovc, ov, 2 * W, 2 * H, rgb);
    const ctx = ovc.getContext("2d");
    ctx.strokeStyle = "#fff"; ctx.lineWidth = 2;
    ctx.strokeRect(2 * X, 2 * Y, 2 * DW, 2 * DH);
    for (let ty = 0; ty < DH; ty++)
      for (let tx = 0; tx < DW; tx++) {
        const o = ((Y + ty) * W + X + tx) * 2, u = du.getUint16(o), a = dov.getUint16(o);
        for (let y = 0; y < 16; y++)
          for (let x = 0; x < 16; x++) {
            let c = tiles[u * 256 + y * 16 + x];
            if (a) { const dd = tiles[a * 256 + y * 16 + x]; if (dd) c = dd; }
            cut[(ty * 16 + y) * DW * 16 + tx * 16 + x] = c;
          }
      }
    paint(det, cut, DW * 16, DH * 16, rgb);
    const mx = Math.floor((X + (DW >> 1)) / v.mw), my = Math.floor((Y + (DH >> 1)) / v.mh);
    const m = v.maps.find(t => t[1] === mx && t[2] === my);
    info.textContent = "cut at full size: squares " + X + "-" + (X + DW - 1) + " x " + Y +
      "-" + (Y + DH - 1) + (m ? ", around map " + m[0] : "") + "; " + current;
  };
  ovc.onclick = ev => {
    const r = ovc.getBoundingClientRect();
    cx = Math.floor((ev.clientX - r.left) * W / r.width);
    cy = Math.floor((ev.clientY - r.top) * H / r.height);
    draw(last);
  };
  return draw;
}

// ---- the file
function applyFile(name, when, text) {
  const f = STG.readFile(text);
  keepText = f.keep;
  const known = new Set();
  for (const slug of D.palettes) {
    const P = PV.d[slug], x = fromFile(P, f);
    P.names.forEach(n => known.add(n));
    x.notes.hand = {};
    S[slug] = Object.assign(S[slug] || {sel: new Set()},
                            {name: x.name, notes: x.notes, hand: x.hand, handFile: copyHand(x.hand),
                             file: x.lines, cur: copyLines(x.lines)});
    if (!methods.includes(x.lines.method)) methods.push(x.lines.method);
    // The file's colour lines and values keep their numbers under the file's
    // own lines; the colours they meet there are what they follow from then on.
    S[slug].colourList = Object.entries(x.hand.colours).map(([c, reg]) =>
      ({c: Number(c), reg: Number(reg), anchor: null, key: "colour " + c}));
    S[slug].handList = [];
    for (const k of HANDKINDS)
      for (const reg of Object.keys(x.hand[k]).map(Number))
        S[slug].handList.push({kind: k, reg, v: x.hand[k][reg], colours: null, key: k + " " + reg});
    const r = compute(slug, x.lines);
    for (const e of S[slug].handList) {
      const cs = r.error ? [] : regList(r, e.reg);
      e.colours = cs.length ? cs : null;
    }
    for (const e of S[slug].colourList) {
      const cs = r.error ? [] : regList(r, e.reg).filter(i => !(i in x.hand.colours));
      e.anchor = cs.length ? cs : null;
    }
    S[slug].handListFile = copyList(S[slug].handList);
    S[slug].colourListFile = S[slug].colourList.map(e => Object.assign({}, e));
  }
  // The page writes the ste and st lines of its palettes itself (handLines);
  // the comment of such a line goes along.
  const slugOf = {};
  for (const slug of D.palettes) for (const n of PV.d[slug].names) slugOf[n] = slug;
  keepText = keepText.split(/^/m).filter(line => {
    const t = line.split("#")[0].trim().split(/\s+/), off = t[0] === "pal" || t[0] === "combat" ? 1 : 0;
    const name = off ? t[0] + " " + parseInt(t[1], 10) : t[0], rest = t.slice(1 + off);
    if (!(name in slugOf) || rest.length !== 3 || !["colour", ...HANDKINDS].includes(rest[0])) return true;
    const reg = Number(rest[1]), hand = S[slugOf[name]].hand[rest[0] === "colour" ? "colours" : rest[0]];
    if (!/^\d+$/.test(rest[1])) return true;                                         // unreadable: kept
    if (rest[0] === "colour" ? hand[reg] !== Number(rest[2]) : hand[reg] !== parseInt(rest[2], 16)) return true;
    if (line.includes("#")) S[slugOf[name]].notes.hand[rest[0] + " " + reg] = line.split("#").slice(1).join("#").trim();
    return false;
  }).join("");
  others = [];
  for (const [n, e] of Object.entries(f.names))
    if (!known.has(n))
      others.push(...linesOf(n, {method: e.method || D.default, ramp: e.ramp || RAMP_REGS, own: e.own,
                                 ignore: e.ignore},
                             {method: e.note, ramp: e.rampNote, ignore: e.ignoreNote,
                              own: Object.fromEntries(e.own.map((g, k) => [g.join(" "), e.ownNotes[k]]))}));
  fileName = name; fileWhen = when;
  const warn = [];
  if (others.length)
    warn.push("Lines for palettes not on this page, kept as they are: " +
              others.map(l => l.split(/ (method|ramp|own|ignore) /)[0]).join(", ") + ".");
  if (f.bad.length) warn.push("Unreadable lines, kept as they are: line " + f.bad.join(", ") + ".");
  const st = document.getElementById("state");
  st.className = warn.length ? "warn" : "";
  st.textContent = "File: " + fileName + (fileWhen ? " (" + fileWhen + ")" : "") + "." +
    (warn.length ? " " + warn.join(" ") : "");
}
function update() {
  const l = allLines();
  document.getElementById("lines").value = l.join("\n");
  const n = D.palettes.filter(slug => changed(S[slug])).length;
  document.getElementById("count").textContent = l.length + " lines (method, ramp, own, ignore, colour, ste, st), " +
    n + " palettes changed against the file";
}
function refreshAll() { for (const slug of D.palettes) if (S[slug].dom) refresh(slug, true); update(); }
function wholeFile() {
  let t = keepText.replace(/\n*$/, "\n");
  const l = allLines();
  if (l.length && !/^# Methods/m.test(t))
    t += "\n# Methods (default " + D.default + "), UI and own registers, register values, chosen in the palette editor\n";
  if (l.length) t += l.join("\n") + "\n";
  return t;
}
document.getElementById("open").onclick = () => document.getElementById("pick").click();
document.getElementById("pick").onchange = e => {
  const file = e.target.files[0];
  if (!file) return;
  const when = new Date(file.lastModified), pad = n => String(n).padStart(2, "0");
  const stamp = when.getFullYear() + "-" + pad(when.getMonth() + 1) + "-" + pad(when.getDate()) +
                " " + pad(when.getHours()) + ":" + pad(when.getMinutes());
  file.arrayBuffer().then(buf => {
    const b = new Uint8Array(buf), st = document.getElementById("state");
    if (b.includes(0)) {          // STPAL.DAT ("STP1") or any other binary file
      const dat = b.length >= 4 && String.fromCharCode(...b.slice(0, 4)) === "STP1";
      st.className = "warn";
      st.textContent = file.name + " not opened: " +
        (dat ? "this is STPAL.DAT, the build's result (register values only, no method, own or ramp lines). "
             : "a binary file, not a text file. ") +
        "Open st_palettes.txt, the file the build makes STPAL.DAT from (tools/st_palettes.txt in the repository).";
      return;
    }
    applyFile(file.name + ", opened", stamp, new TextDecoder().decode(b)); refreshAll();
  });
  e.target.value = "";
};
document.getElementById("asfile").onclick = () => {
  for (const slug of D.palettes) {
    const s = S[slug];
    s.cur = copyLines(s.file); s.sel.clear();
    Object.assign(s.hand, copyHand(s.handFile));
    s.handList = copyList(s.handListFile);
    s.colourList = s.colourListFile.map(e => Object.assign({}, e));
  }
  refreshAll();
};
document.getElementById("todefault").onclick = () => {
  for (const slug of D.palettes) {
    const s = S[slug];
    s.cur = {method: D.default, ramp: RAMP_REGS, own: [], ignore: []}; s.sel.clear();
    Object.assign(s.hand, {ste: {}, st: {}}); s.handList = [];
  }
  refreshAll();
};
// The built-in preset is a file like any other: the page takes its lines and
// register values instead of the opened file's.
document.getElementById("preset").onclick = () => {
  applyFile("calibration preset, built in", "", D.preset);
  refreshAll();
};
function allPictured(method) {
  for (const slug of D.palettes) {
    const s = S[slug], l = copyLines(s.cur);
    if (!PV.d[slug].examples.length) continue;
    l.method = method;
    if (!compute(slug, l).error) { s.cur = l; s.sel.clear(); }
  }
  refreshAll();
}
document.getElementById("contrastAll").onclick = () => allPictured(D.contrast[0]);
document.getElementById("accentAll").onclick = () => allPictured(D.contrast[1]);
const outBox = document.getElementById("out");
const padBody = () => { document.body.style.paddingBottom = (outBox.offsetHeight + 16) + "px"; };
document.getElementById("toggle").onclick = e => {
  outBox.classList.toggle("open");
  e.target.innerHTML = outBox.classList.contains("open") ? "Lines &#9660;" : "Lines &#9650;";
  padBody();
};
for (const b of document.querySelectorAll("#bulk .menu button"))
  b.addEventListener("click", () => { document.getElementById("bulk").open = false; });
window.addEventListener("resize", padBody);
padBody();
document.getElementById("copy").onclick = () => {
  const t = document.getElementById("lines");
  t.select();
  navigator.clipboard ? navigator.clipboard.writeText(t.value) : document.execCommand("copy");
};
document.getElementById("save").onclick = () => {
  const a = document.createElement("a");
  a.href = URL.createObjectURL(new Blob([wholeFile()], {type: "text/plain"}));
  a.download = "st_palettes.txt";
  a.click();
};
// ---- the comparison with the hand-tuned file of T133
// The reference is computed once, as it was built for the hardware test
// (STG.compute with c.reference); the current settings are each palette's
// result in the editor.
const REF = STG.readFile(D.reference), refRes = {}, cmpPix = {};
let cmpSlug = null, cmpHw = "STE";
function refResult(slug) {
  if (!(slug in refRes)) {
    const x = fromFile(PV.d[slug], REF);
    refRes[slug] = CAL.solve(slug, Object.assign({}, PV.d[slug], {fixedRamp: null}),
                             {method: x.lines.method, own: x.lines.own,
                             ramp: x.lines.ramp, ignore: x.lines.ignore, hand: x.hand, reference: true});
  }
  return refRes[slug];
}
// What each colour shows, as OKLab points of the two grids (CAL_LAB).
function shownLab(r) {
  if (!r || r.error) return null;
  return {STE: r.tab.map(t => CAL_LAB.ste[r.ste[t]]), ST: r.tab.map(t => CAL_LAB.st[r.st[t]])};
}
// How often the editor's pictures show each colour 1..31 (CAL_STATS), else
// the counted points, else all alike; sums to 1.
function colourWeights(slug) {
  const P = PV.d[slug], hist = (CAL_STATS[slug] || [[]])[0];
  for (const src of [hist, P.counts || [], null]) {
    const w = Array.from({length: 32}, (_, i) => i ? (src ? src[i] || 0 : 1) : 0);
    const sum = w.reduce((a, b) => a + b, 0);
    if (sum) return w.map(v => v / sum);
  }
}
const labDist = (a, b) => Math.hypot(a[0] - b[0], a[1] - b[1], a[2] - b[2]);
// {STE, ST}: {thalion: the weighted distance to Thalion's colours, lost: the
// share (%) of the contrast between touching colours that is lost, null
// without pictures}
function measures(slug, r) {
  const P = PV.d[slug], Y = shownLab(r);
  if (!Y) return null;
  const X = P.pal.map(v => CAL_LAB.ste[v & 0xFFF]), w = colourWeights(slug);
  const edges = (CAL_STATS[slug] || [[], []])[1], out = {};
  for (const k of ["STE", "ST"]) {
    let d = 0, c0 = 0, lost = 0;
    for (let i = 1; i < 32; i++) d += w[i] * labDist(Y[k][i], X[i]);
    for (const [i, j, v] of edges) {
      const a = labDist(X[i], X[j]);
      c0 += v * a;
      lost += v * Math.max(0, a - labDist(Y[k][i], Y[k][j]));
    }
    out[k] = {thalion: d, lost: c0 ? 100 * lost / c0 : null};
  }
  return out;
}
function apart(slug, a, b) {
  const A = shownLab(a), B = shownLab(b);
  if (!A || !B) return null;
  const w = colourWeights(slug), out = {};
  for (const k of ["STE", "ST"]) {
    let d = 0;
    for (let i = 1; i < 32; i++) d += w[i] * labDist(A[k][i], B[k][i]);
    out[k] = d;
  }
  return out;
}
function showView(cmp) {
  document.getElementById("editor").hidden = cmp;
  document.getElementById("compare").hidden = !cmp;
  document.getElementById("vEdit").classList.toggle("on", !cmp);
  document.getElementById("vCmp").classList.toggle("on", cmp);
  if (cmp) compareView();
}
function toEditor(slug) {
  showView(false);
  document.getElementById(slug).scrollIntoView();
}
function compareView() {
  const box = document.getElementById("compare");
  box.textContent = "";
  const rows = D.palettes.map(slug => {
    const ref = refResult(slug), cur = S[slug].result;
    const a = apart(slug, ref, cur);
    return {slug, ref, cur, a, mr: measures(slug, ref), mc: measures(slug, cur),
            key: a ? (a.STE + a.ST) / 2 : Infinity};
  }).sort((x, y) => y.key - x.key);
  const f = v => v === null || v === undefined ? "–" : v.toFixed(1);
  const pair = (tr, a, b) => {        // T133, now; now coloured against T133
    tr.append(el("td", {}, f(a)));
    const td = el("td", {}, f(b));
    if (a !== null && b !== null && Math.abs(b - a) >= 0.05) td.className = b > a ? "worse" : "better";
    tr.append(td);
  };
  const table = el("table", {class: "cmp"});
  table.append(el("tr", {}, el("th", {rowspan: 2}, "palette"), el("th", {rowspan: 2}, "method now"),
    el("th", {colspan: 2}, "apart, now from T133"),
    el("th", {colspan: 2}, "STE to Thalion"), el("th", {colspan: 2}, "ST to Thalion"),
    el("th", {colspan: 2}, "STE contrast lost %"), el("th", {colspan: 2}, "ST contrast lost %")));
  table.append(el("tr", {}, ...["STE", "ST", "T133", "now", "T133", "now", "T133", "now", "T133", "now"]
    .map(t => el("th", {}, t))));
  for (const x of rows) {
    const tr = el("tr", {class: "row" + (x.slug === cmpSlug ? " on" : "")});
    tr.onclick = () => { cmpSlug = x.slug; compareView(); };
    const name = el("a", {href: "#" + x.slug, title: "open this palette in the editor",
                          onclick: ev => { ev.preventDefault(); ev.stopPropagation(); toEditor(x.slug); }},
                    PV.d[x.slug].names[0]);
    tr.append(el("td", {class: "name"}, name, PV.d[x.slug].d3 ? el("em", {class: "inf"}, "3D") : ""));
    tr.append(el("td", {class: "name"}, x.cur.error ? "" : S[x.slug].cur.method));
    if (x.cur.error || x.ref.error) {
      tr.append(el("td", {colspan: 10, class: "err name"},
                   (x.ref.error ? "T133: " + x.ref.error + " " : "") + (x.cur.error ? "now: " + x.cur.error : "")));
    } else {
      tr.append(el("td", {}, f(x.a.STE)), el("td", {}, f(x.a.ST)));
      for (const k of ["STE", "ST"]) pair(tr, x.mr[k].thalion, x.mc[k].thalion);
      for (const k of ["STE", "ST"]) pair(tr, x.mr[k].lost, x.mc[k].lost);
    }
    table.append(tr);
  }
  box.append(el("p", {class: "use"}, "Sorted by how far the current settings are from T133 " +
    "(the mean of STE and ST).  Distances in OKLab (lightness x 100, colour axes x 145), " +
    "weighted by how often the pictures show each colour.  Orange: the current settings " +
    "are further from Thalion or lose more contrast than T133, green: less."),
    el("div", {class: "cbox"}, table));
  if (cmpSlug) compareDetail(box, cmpSlug);
}
function compareDetail(box, slug) {
  const P = PV.d[slug], ref = refResult(slug), cur = S[slug].result;
  const sec = el("section", {});
  sec.append(el("h2", {}, P.names.join(" = ") + ": T133 and now"));
  const bar = el("div", {class: "vbar"});
  for (const k of ["STE", "ST"]) {
    const b = el("button", {class: k === cmpHw ? "on" : "", onclick: () => { cmpHw = k; compareView(); }}, k);
    bar.append(b);
  }
  bar.append(el("button", {onclick: () => toEditor(slug)}, "edit this palette"));
  sec.append(bar);
  const cr = coloursOf(slug, ref), cc = coloursOf(slug, cur);
  const tab = el("table", {class: "pal"});
  const head = el("tr", {}, el("th", {}, "colour"));
  for (let i = 0; i < 32; i++) head.append(el("td", {}, String(i)));
  tab.append(head);
  const strip = (title, rgb, regs) => {
    const tr = el("tr", {}, el("th", {}, title));
    for (let i = 0; i < 32; i++) {
      const td = el("td", {}, regs ? String(regs[i]) : "");
      td.style.background = css(rgb[i]);
      if (regs) td.style.cssText += ";font:10px monospace;color:#fff;text-shadow:0 0 2px #000";
      tr.append(td);
    }
    tab.append(tr);
  };
  strip("Thalion", cr.Thalion);
  for (const k of ["STE", "ST"]) {
    strip(k + " T133", cr[k], ref.error ? null : ref.tab);
    strip(k + " now", cc[k], cur.error ? null : cur.tab);
  }
  sec.append(tab, el("p", {class: "use"}, "The numbers are the registers.  T133: " +
    (ref.error ? ref.error : "method " + fromFile(P, REF).lines.method) + "; now: " +
    (cur.error ? cur.error : "method " + S[slug].cur.method) + "."));
  const pics = el("div", {});
  sec.append(pics);
  box.append(sec);
  comparePictures(slug).then(list => {
    for (const p of list) {
      const cs = [cr.Thalion, cr[cmpHw], cc[cmpHw]].map(() => el("canvas", {class: "pic"}));
      pics.append(el("p", {}, p.caption), el("div", {class: "pics"}, ...["Thalion", "T133 " + cmpHw, "now " + cmpHw]
        .map((t, k) => el("figure", {}, el("figcaption", {}, t), cs[k]))));
      [cr.Thalion, cr[cmpHw], cc[cmpHw]].forEach((rgb, k) => paint(cs[k], p.px, p.w, p.h, rgb));
      if (p.wide) cs.forEach(c => { c.style.width = "100%"; c.style.maxWidth = p.w + "px"; });
    }
    if (!list.length) pics.append(el("p", {class: "use"}, "No pictures for this palette."));
  }).catch(x => { pics.append(el("p", {class: "err"}, "This browser cannot show the pictures: " + x)); });
}
// The palette's examples, its texture sheets and the world overview (not the
// portrait sheet), inflated once.
async function comparePictures(slug) {
  if (cmpPix[slug]) return cmpPix[slug];
  const P = PV.d[slug], out = [];
  for (const ex of P.examples) out.push({caption: ex.caption, w: ex.w, h: ex.h, px: await inflate(ex.px)});
  for (const v of P.viewers) {
    if (v.kind === "pixels") out.push({caption: v.caption, w: v.w, h: v.h, px: await inflate(v.pixels), wide: true});
    else if (v.kind === "world")
      out.push({caption: v.caption + " (overview)", w: 2 * v.w, h: 2 * v.h, px: await inflate(v.overview), wide: true});
  }
  return (cmpPix[slug] = out);
}
document.getElementById("vEdit").onclick = () => showView(false);
document.getElementById("vCmp").onclick = () => showView(true);
document.getElementById("checked").textContent = D.checked;
applyFile(D.file, D.when, D.text);
const parts = document.getElementById("parts"), index = document.getElementById("index");
for (const slug of D.palettes) {
  index.append(el("a", {href: "#" + slug}, PV.d[slug].names[0]), " ");
  parts.append(build(slug));
  refresh(slug, false);
}
update();
</script>
</body></html>
"""


def main():
    # st_palettes.py imports this file for the weighting (combat_counts): one module
    sys.modules.setdefault("palette_sheet", sys.modules[__name__])
    p = argparse.ArgumentParser(description=__doc__.strip().split("\n")[0])
    p.add_argument("names", nargs="*", help='e.g. "pal 12" "combat 39" main')
    p.add_argument("--file", default=stp.CORRECTIONS,
                   help="the st_palettes.txt to start from (default: this checkout's)")
    p.add_argument("-o", default=OUT_DIR, help="output folder (default %(default)s)")
    a = p.parse_args()
    if not os.path.exists(a.file):
        raise SystemExit("palette_sheet: %s does not exist" % a.file)
    game = stp.Game(maps=True)
    print(write_page(game, stp.Corrections(a.file), a.names, a.o))


if __name__ == "__main__":
    main()
