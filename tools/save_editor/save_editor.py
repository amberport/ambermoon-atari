#!/usr/bin/env python3
"""save_editor.py -- the save game editor: a page to change the party's characters.

Writes one file, build/save_editor/ambermoon_save_editor.html (never into
the repository: it holds Thalion's graphics and texts).  Everything is in
it: the page (tools/save_editor/editor.html), its code
(tools/save_editor/editor.js) and per game version the item table and the
names (races, classes, attributes, skills, conditions, languages, spells,
item types) in the language of that version; portraits and item icons once
for all versions that share them.  The file can be passed on as it is.

The page loads a save game (the folder SAVE.nn, or AMBFILES with its slots,
or PARTYCHR.AMB alone), shows the characters with portrait and inventory,
lets the values be changed and writes PARTYCHR.AMB back in the form it came
in, plain or JH-encrypted.  What it changes and how is in the head of
editor.js.

A save game does not say which version wrote it.  Every version has its own
item table and texts, so the page takes the version from the game files
next to the save games when it can (BUILD.TXT, Text.amb, AM2_CPU) and checks
it against the save game itself; how is in editor.js.  Versions whose data
are the same (1.20 and 1.21 Deutsch) become one entry.  Thalion's 1.01 and
1.07 keep items and texts in AM2_CPU: tools/thalion_prepare.py lays them
out as 1.2x, in memory.

Where the data comes from (all at the time this tool runs):

    portraits      Portraits.amb, 102 of 32x34, five planes
    item icons     Object_icons, 16x16, five planes
    items          Objects.amb (1.0x: thalion_prepare.item_table)
    names          Text.amb (text_labels.py finds the lists)
    colours        Main_pal in AM2_CPU (hunk 4 $5B18, am2cpu_extract.py);
                   colour 25 of a portrait changes per line, Thalion's
                   Portrait_range (DISPLAY.S), taken from AMBER_URCODE when
                   it is there

Usage:  python3 tools/save_editor/save_editor.py [GAME_FILES ...] [--out DIR]
        GAME_FILES: what tools/build_all.sh takes (folder, zip, disk
        images); default the game files of build.cfg (AMBER_DATEN)
"""
import argparse
import base64
import contextlib
import json
import os
import re
import struct
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
TOOLS = os.path.dirname(HERE)
ROOT = os.path.dirname(TOOLS)
sys.path[:0] = [TOOLS]
import am2cpu_old                     # noqa: E402
import ambchest                       # noqa: E402
import ambtool                        # noqa: E402
import game_files                     # noqa: E402
import paths                          # noqa: E402
import text_labels                    # noqa: E402

MAIN_PAL = (4, 0x5B18)                # hunk, offset (am2cpu_extract.py)
PORTRAIT_W, PORTRAIT_H = 32, 34
ICON_W = ICON_H = 16
PLANES = 5
NAME_LISTS = {
    "races": "Race_names",
    "classes": "Class_names",
    "attributes": "Attribute_names",
    "skills": "Skill_names",
    "conditions": "Condition_names",
    "languages": "Language_names",
    "spell_classes": "Spell_class_names",
    "spells": "Spell_names",
    "item_types": "Item_type_names",
}
# the bytes of an item record the page needs (GAME_OFF.S "object data")
ITEM_FIELDS = (
    ("pic", 0), ("type", 1), ("place", 2), ("sex", 4), ("hands", 5),
    ("rings", 6), ("lp", 7), ("sp", 8), ("attr", 9), ("attr_v", 10),
    ("skill", 11), ("skill_v", 12), ("prot", 13), ("dmg", 14),
    ("skill1", 17), ("skill2", 18), ("malus1", 19), ("malus2", 20),
    ("charges", 25), ("ench", 26), ("armour_mb", 30), ("weapon_mb", 31),
    ("bits", 32), ("dyn", 33),
)
ITEM_KEYS = [k for k, _ in ITEM_FIELDS] + ["name", "weight", "price", "classes"]
PAGE = "ambermoon_save_editor.html"
# what earlier versions of this tool wrote into --out, removed on the way
OLD_OUTPUT = re.compile(r"^(index\.html|editor\.js|versions\.js|data_.*\.js)$")
MARKER = "<!-- save_editor.py: scripts -->"


def text(b):
    """The game's characters: code page 437 (Thalion's font), $9E is sz."""
    return "".join("ß" if c == 0x9E else bytes([c]).decode("cp437")
                   for c in b)


def amberfiles_of(path, out):
    """GAME_FILES -> the folder Amberfiles of that version."""
    d, _ = game_files.resolve(os.path.abspath(path), os.path.abspath(out))
    return os.path.join(d, "Amberfiles")


def version_of(text_amb):
    with contextlib.redirect_stdout(sys.stderr):
        labels, _ = text_labels.parse_text_amb(text_amb)
    lines = []
    for name in text_labels.VERSION:
        o = next(o for o, n in labels.items() if name in n)
        lines.append(text_amb[o:text_amb.index(b"\0", o)])
    m = re.search(rb"v(\d\.\d\d)", lines[0])
    language = lines[1].rsplit(b"/", 1)[-1].strip().decode("latin-1")
    return m.group(1).decode(), language, labels


def name_list(t, labels, name):
    o = next(o for o, n in labels.items() if name in n)
    n = struct.unpack(">H", t[o - 2:o])[0]
    return [text(s) for s in t[o:o + 4 * n].split(b"\0")]


def portrait_range():
    """Thalion's Portrait_range from DISPLAY.S: 35 colour words, or None."""
    try:
        src = open(os.path.join(paths.urcode(), "DISPLAY.S"), "rb").read()
    except OSError:
        return None
    m = re.search(rb"Portrait_range:\s*\r?\n((?:\s*dc\.w[^\n]*\n)+)", src)
    if not m:
        return None
    words = [int(w, 16) for w in re.findall(rb"\$([0-9a-fA-F]+)", m.group(1))]
    return words[:35] if len(words) >= 35 else None


def rgb(word):
    return "#%02x%02x%02x" % ((word >> 8 & 15) * 17, (word >> 4 & 15) * 17,
                              (word & 15) * 17)


def pixels(entries, width, height):
    """Planar pictures (lines interleaved) -> one byte per point, base64."""
    out = bytearray()
    for e in entries:
        idx, _ = ambtool.planar_to_indices(e, width, PLANES, height)
        out += bytes(idx)
    return base64.b64encode(bytes(out)).decode()


def version_data(amberfiles):
    cpu = os.path.join(amberfiles, "AM2_CPU")
    if am2cpu_old.is_old(cpu):            # Thalion's 1.01, 1.07
        import thalion_prepare
        old = thalion_prepare.OldCpu(cpu)
        with contextlib.redirect_stdout(sys.stderr):
            t = thalion_prepare.text_amb(old)
        objects = thalion_prepare.item_table(old)
    else:
        t = ambtool.unpack(open(os.path.join(amberfiles, "Text.amb"), "rb").read())[1][0]
        objects = ambtool.unpack(open(os.path.join(amberfiles, "Objects.amb"),
                                      "rb").read())[1][0]
    number, language, labels = version_of(t)

    hunks = am2cpu_old.read_am2cpu(cpu)
    h, o = MAIN_PAL
    pal = struct.unpack(">32H", hunks[h]["data"][o:o + 64])

    items = []
    for i, it in enumerate(ambchest.parse_objects(objects)):
        r = objects[2 + i * 60:2 + (i + 1) * 60]
        d = {k: r[o] for k, o in ITEM_FIELDS}
        d["name"] = text(it["name"])
        d["weight"] = it["weight"]
        d["price"] = it["price"]
        d["classes"] = struct.unpack(">H", r[34:36])[0]
        items.append(d)

    _, portraits = ambtool.unpack(open(os.path.join(amberfiles, "Portraits.amb"),
                                       "rb").read())
    _, [icons] = ambtool.unpack(open(os.path.join(amberfiles, "Object_icons"),
                                     "rb").read())
    size = ICON_W // 8 * PLANES * ICON_H
    icons = [icons[o:o + size] for o in range(0, len(icons), size)]

    graphics = {
        "palette": [rgb(w) for w in pal],
        "portrait_range": [rgb(w) for w in (portrait_range() or [pal[25]] * 35)],
        "portraits": {"count": len(portraits), "w": PORTRAIT_W, "h": PORTRAIT_H,
                      "data": pixels(portraits, PORTRAIT_W, PORTRAIT_H)},
        "icons": {"count": len(icons), "w": ICON_W, "h": ICON_H,
                  "data": pixels(icons, ICON_W, ICON_H)},
    }
    version = {
        "numbers": [number],
        "language": language,
        "item_fields": ITEM_KEYS,
        "items": [[it[k] for k in ITEM_KEYS] for it in items],
        "names": {k: name_list(t, labels, v) for k, v in NAME_LISTS.items()},
    }
    return version, graphics


def script(call, data):
    """One <script> with SaveEditor.<call>(data); "</" may not end it early."""
    return "<script>SaveEditor.%s(%s);</script>\n" % (
        call, json.dumps(data, ensure_ascii=False, separators=(",", ":")).replace("</", "<\\/"))


def main():
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    p.add_argument("data", nargs="*",
                   help="game files (folder, zip, disk images); default AMBER_DATEN")
    p.add_argument("--out", default=os.path.join(ROOT, "build", "save_editor"))
    a = p.parse_args()
    os.makedirs(a.out, exist_ok=True)
    unpacked = os.path.join(ROOT, "build", "game_files")
    sets = [amberfiles_of(d, unpacked) for d in a.data] or [paths.amberfiles()]

    versions, graphics = [], []          # graphics: [(data, id)]
    for amberfiles in sets:
        v, g = version_data(amberfiles)
        same = next((x for x in versions if x["language"] == v["language"]
                     and x["items"] == v["items"] and x["names"] == v["names"]
                     and x["graphics"] == g), None)
        if same:
            if v["numbers"][0] in same["numbers"]:
                print("  %s %s: given twice, the first counts" % (v["numbers"][0], v["language"]))
            else:
                same["numbers"] += v["numbers"]
            continue
        v["graphics"] = g
        versions.append(v)

    out = ["<!-- written by tools/save_editor/save_editor.py from the game files; "
           "not for the repository -->\n",
           "<script>\n", open(os.path.join(HERE, "editor.js"), encoding="utf-8").read(),
           "</script>\n"]
    for v in versions:
        g = v.pop("graphics")
        gid = next((i for d, i in graphics if d == g), None)
        if gid is None:
            gid = "g%d" % len(graphics)
            graphics.append((g, gid))
            out.append(script("addGraphics", dict(g, id=gid)))
        v["id"] = "%s-%s" % (v["numbers"][0], v["language"].lower())
        v["label"] = "%s %s" % ("/".join(v["numbers"]), v["language"])
        v["graphics"] = gid
        out.append(script("addVersion", v))
        print("  %-18s %3d items, graphics %s" % (v["label"], len(v["items"]), gid))
    page = open(os.path.join(HERE, "editor.html"), encoding="utf-8").read()
    if MARKER not in page:
        sys.exit("editor.html: the marker %r is missing" % MARKER)
    for name in os.listdir(a.out):
        if OLD_OUTPUT.match(name):
            os.remove(os.path.join(a.out, name))
    target = os.path.join(a.out, PAGE)
    with open(target, "w", encoding="utf-8") as f:
        f.write(page.replace(MARKER, "".join(out)))
    print("page: %s (%d KB)" % (os.path.abspath(target), os.path.getsize(target) // 1024))


if __name__ == "__main__":
    main()
