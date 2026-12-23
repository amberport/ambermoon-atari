#!/usr/bin/env python3
"""module_table.py -- appendix D of the developer documentation.

Reads the module descriptors in Thalion's MODULES.S and every place that
names one, and writes docs/developer/appendix-d-modules.md: one line per
module (kind, own hooks, raster list, where its code is, which routines
push it).  Only names and what follows from the fields go into the table,
never lines of Thalion's source.  What a module is for (WHAT) is ours.

It stops when a descriptor does not have the shape of the contract (two
bytes, thirteen longwords), or when WHAT and MODULES.S name different
modules, so the table cannot go stale silently.

    python3 tools/doc_tables/module_table.py            # write the appendix
    python3 tools/doc_tables/module_table.py --check    # compare only
"""
import argparse
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tools"))
from doku_listen import URCODE, lesen, ohne_kommentar, thalion_dateien  # noqa: E402

TARGET = os.path.join(ROOT, "docs/developer/appendix-d-modules.md")
FIELDS = ("DisUpd VblQ ScrQ Mev Kev ModInit ModExit DisInit DisExit "
          "Raster Mouse PA MA").split()
LABEL = re.compile(r"^([A-Za-z_]\w*):?")
MODULE = re.compile(r"\b(\w+_Mod|Default_module)\b")
CR = chr(13)

# Group, then module -> what it is.
WHAT = [
    ("The bottom", {
        "Default_module": "slot 0 of the stack; never popped",
    }),
    ("The maps", {
        "C2Map_Mod": "2D city",
        "W2Map_Mod": "2D world map",
        "C3Map_Mod": "3D city, with the sky",
        "D3Map_Mod": "3D dungeon",
        "Mousemove_3D_Mod": "walking in 3D while the mouse button is held",
        "Eye_Mod": "2D: pick the square to look at",
        "Hand_Mod": "2D: pick the square to touch",
        "Mouth_Mod": "2D: pick the square to talk to",
        "Action2D_Mod": "2D, right button: pick a square; the pointer shows what a click does there",
    }),
    ("Screens the player opens", {
        "Inv1_Mod": "inventory, page 1: attributes, skills, conditions",
        "Inv2_Mod": "inventory, page 2: body and backpack",
        "Camp_Mod": "camp",
        "BattleOrder_Mod": "battle order",
        "Automap_Mod": "automap",
        "Options_Mod": "options: other buttons over the picture that is there",
        "Dialogue_Mod": "conversation",
        "Dialogue2_Mod": "conversation with items on the table: scroll bar and item slots added",
        "Chared_Mod": "character editor of a new game",
    }),
    ("Screens an event opens", {
        "Door_Mod": "locked door",
        "ClosedChest_Mod": "locked chest",
        "OpenedChest_Mod": "open chest",
        "RiddleM_Mod": "riddle mouth",
        "ShowPicTxt_Mod": "picture with text",
        "Trainer_Mod": "trainer",
        "Healer_Mod": "healer",
        "Sage_Mod": "sage",
        "Enchanter_Mod": "enchanter",
        "Inn_Mod": "inn",
        "MerchOBJC_Mod": "merchant, items (also the magic merchant)",
        "MerchFOOD_Mod": "merchant, food",
        "MerchTRANS_Mod": "merchant, transport (three kinds of place)",
        "Blacksmith_Mod": "blacksmith",
        "GameOver_Mod": "the party is dead",
    }),
    ("Combat", {
        "Combat_Mod": "the combat screen, between rounds: orders",
        "TacticSel_Mod": "pick a field in the tactic window",
        "CombatDisplay_Mod": "a combat round; its `ModInit` plays it and pops the module",
        "MonKnow_Mod": "what the monster knowledge spell shows",
        "Apres_Mod": "after combat: the loot",
    }),
    ("Selectors and windows", {
        "Lay3_ItemSelect_Mod": "pick an item (chest, place, dialogue)",
        "Merchant_ItemSelect_Mod": "pick an item of the merchant's",
        "Inv2_ItemSelect_Mod": "pick an item, backpack only",
        "Inv2B_ItemSelect_Mod": "pick an item, body or backpack",
        "Move_item_Mod": "an item hangs on the mouse pointer (inventory)",
        "Move_LAY3_item_Mod": "the same in a chest",
        "ItemView1_Mod": "item window",
        "ItemView2_Mod": "item window, second page",
        "TIVS_Mod": "pick a party member by portrait (to give something to)",
        "SpSelW_Mod": "spell list",
        "WSelW_Mod": "word list",
        "BOPosSel_Mod": "battle order: pick the new position",
        "OptionsW_Mod": "options window",
        "LoadSelW_Mod": "save game list, load",
        "SaveSelW_Mod": "save game list, save",
        "MusSelW_Mod": "song list",
        "Minimap_Mod": "minimap window",
        "MagicCompass_Mod": "compass window",
        "Make_levels_Mod": "level-up window; its `ModInit` shows it and pops the module",
    }),
    ("Questions and waiting", {
        "TxtW_Mod": "text window",
        "Req_Mod": "yes or no",
        "DiskReq_Mod": "asks for a disk",
        "BSReq_Mod": "buy or sell",
        "InputNr_Mod": "how many",
        "Input_Mod": "text input line",
        "MemberSel_Mod": "which party member",
        "ActiveSel_Mod": "who is the new leader",
        "Wait_4_user_Mod": "wait for a click or a key",
        "Continuous_Mod": "a button is held down: repeat its action",
    }),
]

HEAD = """<!-- Generated by tools/doc_tables/module_table.py. Do not edit by hand. -->

# Appendix D: Thalion's modules

Every module of Thalion's `MODULES.S`: {n} descriptors and the default
module. What the fields mean and how the stack works:
[G1](game-1-modules.md).

- **Kind**: the flag in the descriptor. *ID* = the module has an ID of
  its own, so code can ask for it.
- **Hooks**: which routines the descriptor names: `I` ModInit, `X`
  ModExit, `D` DisInit, `E` DisExit, `U` DisUpd; `u` = DisUpd is taken
  from the module below (-1). A letter that is missing is an empty entry.
- **Raster list**: *below* = copied from the module below (-1); — = none
  given (0), the library uses the nearest list below.
- **Code**: the file of the first routine the descriptor names (ModInit,
  else DisInit, DisUpd, ModExit) that is not one of the shared ones in
  `MODULES.S`.
- **Pushed by**: every routine that names the module. With more than
  eight, the files only.
"""


def lines_of(rel):
    """Statement lines of a file of Thalion's; some have CR line endings."""
    for line in lesen(os.path.join(URCODE, rel)):
        yield ohne_kommentar(line.rstrip(CR)).rstrip()


def descriptors():
    """name -> {flag, ID, field: operand}, in the order of MODULES.S."""
    found, name = {}, None
    for line in lines_of("MODULES.S"):
        m = LABEL.match(line)
        if m:
            name = m.group(1) if MODULE.fullmatch(m.group(1)) else None
            if name:
                found[name] = {"b": [], "l": []}
        d = re.search(r"\bdc\.([bl])\s+(\S+)", line)
        if not name or not d or line.lstrip().startswith("."):
            if name and line.lstrip().startswith("."):
                name = None                     # local data: descriptor over
            continue
        found[name][d.group(1)] += d.group(2).split(",")
    for name, d in found.items():
        if len(d["b"]) != 2 or len(d["l"]) != len(FIELDS):
            sys.exit(f"module_table: {name} has {len(d['b'])} bytes and "
                     f"{len(d['l'])} longwords, expected 2 and {len(FIELDS)}")
    return {n: dict(zip(["flag", "ID"] + FIELDS, d["b"] + d["l"]))
            for n, d in found.items()}


def references():
    """module -> [(file, routine)], and label -> file."""
    users, home = {}, {}
    for rel in thalion_dateien():
        routine = None
        for line in lines_of(rel):
            m = LABEL.match(line)
            if m:
                routine = m.group(1)
                home.setdefault(routine, rel)
            if rel == "MODULES.S" or re.search(r"\bX(REF|DEF)\b", line, re.I):
                continue
            for name in MODULE.findall(line):
                place = (rel, routine)
                if place not in users.setdefault(name, []):
                    users[name].append(place)
    return users, home


def code_file(d, home):
    """The file of the module's own routines, not the shared Basic_ ones."""
    for field in ("ModInit", "DisInit", "DisUpd", "ModExit"):
        name = d[field]
        if name not in ("0", "-1") and home.get(name) != "MODULES.S":
            return f"`{home[name]}`"
    return "—"


def pushed_by(places):
    files = {}
    for rel, routine in places:
        files.setdefault(rel, []).append(routine)
    if len(places) > 8:
        return (f"{len(places)} routines in " +
                ", ".join(f"`{f}`" for f in sorted(files)))
    return "; ".join(f"`{f}`: " + ", ".join(f"`{r}`" for r in files[f])
                     for f in sorted(files))


def build():
    found, (users, home) = descriptors(), references()
    listed = [n for _, group in WHAT for n in group]
    if sorted(listed) != sorted(found):
        sys.exit("module_table: WHAT and MODULES.S differ: " +
                 ", ".join(sorted(set(listed) ^ set(found))))
    unused = [n for n in found if n not in users]
    if unused:
        sys.exit("module_table: nothing names " + ", ".join(unused))
    out = [HEAD.format(n=len(found) - 1)]
    for title, group in WHAT:
        out += [f"\n## {title}\n\n",
                "| Module | What it is | Kind | Hooks | Raster list | Code | Pushed by |\n",
                "|---|---|---|---|---|---|---|\n"]
        for name, what in group.items():
            d = found[name]
            kind = d["flag"].replace("_mod", "").lower()
            if d["ID"] != "0":
                kind += ", ID"
            hooks = "".join(
                letter for letter, field in zip(
                    "IXDEU", ("ModInit", "ModExit", "DisInit", "DisExit", "DisUpd"))
                if d[field] not in ("0", "-1"))
            if d["DisUpd"] == "-1":
                hooks += "u"
            raster = {"0": "—", "-1": "below", ".RL": "its own"}.get(
                d["Raster"], f"`{d['Raster']}`")
            out.append(f"| `{name}` | {what} | {kind} | {hooks or '—'} | "
                       f"{raster} | {code_file(d, home)} | "
                       f"{pushed_by(users[name])} |\n")
    return "".join(out)


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--check", action="store_true",
                    help="compare with the file in docs/developer/, write nothing")
    a = ap.parse_args()
    if not os.path.isdir(URCODE):
        sys.exit(f"module_table: Thalion's source not found ({URCODE}, "
                 "AMBER_URCODE)")
    text = build()
    rel = os.path.relpath(TARGET, ROOT)
    if a.check:
        old = open(TARGET, encoding="utf-8").read() if os.path.exists(TARGET) else ""
        if old != text:
            sys.exit(f"module_table: {rel} is out of date")
        print(f"module_table: {rel} is current")
        return
    with open(TARGET, "w", encoding="utf-8") as f:
        f.write(text)
    print(f"module_table: {rel}")


if __name__ == "__main__":
    main()
