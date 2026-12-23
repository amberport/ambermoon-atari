#!/usr/bin/env python3
"""thalion_fixes.py -- bug fixes of the original source, applied at build time.

DEVIATION (goal 1) D16: Thalion's game files have errors that crash the
game or corrupt its data (docs/17 D16).  Thalion's files are never changed:
this tool copies the few files it must touch into build/thalion_fixed/ and
corrects the lines there; the build looks in that folder before AMBER_URCODE
(build_engine.sh, einheiten_verbinden.py).  The way back: THALION_FIXES=NO
in the environment (the folder is then emptied and the build assembles
Thalion's files as they are).

Each fix names the file, the line in Thalion's file, the line(s) it expects
there (compared as code, without comments and spacing: if Thalion's source
is not the tested state the build stops) and the new line(s).  Every fix
corrects an error of the original; there is no new feature, no new routine
and no new variable (user, 2026-12-17: "Fehlerbereinigung, nicht
Erweiterung").  The fixes follow those of Pyrdacor's AmbermoonSource
(github.com/Pyrdacor/Ambermoon, FIX: comments), checked against Thalion's
source line by line; where the register contract could not be confirmed the
fix is left out (see the end of docs/17 D16).

Save games between the Amiga and the Atari (user, 2026-12-17): with the
game files of 1.01 and 1.07 the fixes that change what a save game means
(F6 to F14: record size of attributes and skills, ageing) are left out, so
that a save game moves between the Amiga original and this port without a
difference.  1.2x (the Amiga 1.20 and later corrected these places itself)
takes all.  The version is read from the game files (AM2_CPU in the old
format = 1.0x), as thalion_prepare.py does.

Usage: thalion_fixes.py [--out build/thalion_fixed] [--check]
  --check   only verify that every fix matches (all of them), write nothing
"""
import os
import re
import shutil
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import paths                           # noqa: E402

T = "\t"

# Left out for the game files of 1.01 and 1.07 (save game exchange).
SAVE_GAME_FIXES = {"F%d" % n for n in range(6, 15)}

# (id, file, first line, [expected lines, code only], [new lines], what)
# The expected lines are the code of Thalion's lines first..first+n-1.
FIXES = [
    # ---- crashes ---------------------------------------------------------
    ("F1", "DIALOGUE.S", 12, ["sf Abort_dialogue"],
     [T + "sf" + T + "Abort_dialogue",
      T + "sf" + T + "Dialogue_items" + T + "; FIX F1: not cleared before;"
      " a dialogue left with items in the slots broke the next one"],
     "Leaving a conversation without taking the offered items crashed or"
     " messed up the next conversation (Pyrdacor #74)"),

    ("F2", "ACTIONS.S", 259,
     ["jsr Remove_HDOB", "jsr Update_screen", "move.b HDOB_gfx_handle(a0),d0"],
     [T + "move.b" + T + "HDOB_gfx_handle(a0),d0" + T
      + "; FIX F2: read before Remove_HDOB clears it",
      T + "jsr" + T + "Remove_HDOB" + T + "; Exit",
      T + "jsr" + T + "Update_screen"],
     "The eagle's fake graphics handle was never released (handle 0 was"
     " destroyed): out of memory handles after repeated eagle flights"),

    ("F3", "MAGIC.S", 1777,
     ["jsr Remove_HDOB", "move.b HDOB_gfx_handle(a0),d0"],
     [T + "move.b" + T + "HDOB_gfx_handle(a0),d0" + T
      + "; FIX F3: read before Remove_HDOB clears it",
      T + "jsr" + T + "Remove_HDOB" + T + "; Exit"],
     "The same for the eagle's flight in the magic code"),

    ("F4", "AUTOMAPP.S", 86, ["sub.w #First_wall,d2"],
     [T + "sub.w" + T + "#First_wall,d2" + T + "; Wall !",
      T + "cmp.w" + T + "Nr_of_walls,d2" + T + "; FIX F4: legal ? The airship"
      " maps use a wall the labdata does not have",
      T + "bpl.s" + T + ".Done"],
     "The automap in the airship (maps 435 to 437) read wall data behind the"
     " labdata: garbage tiles and icons (Pyrdacor #99)"),

    ("F5", "MINIMAP.S", 309, ["sub.w #First_wall,d2"],
     [T + "sub.w" + T + "#First_wall,d2" + T + "; Display",
      T + "cmp.w" + T + "Nr_of_walls,d2" + T + "; FIX F5: legal ? (as F4)",
      T + "bpl.s" + T + ".Next_X"],
     "The same for the magic map (clairvoyance minimap)"),

    # ---- record sizes of the party data ----------------------------------
    ("F6", "TIME.S", 215, ["mulu.w #6,d0"],
     [T + "mulu.w" + T + "#Attr_data_size,d0" + T
      + "; FIX F6: was #6, an attribute is 8 bytes"],
     "Disease reduced a value of the wrong attribute (it hit backup and"
     " maximum values of the neighbour)"),

    ("F7", "INVENTOR.S", 2789, ["mulu.w #6,d0"],
     [T + "mulu.w" + T + "#Skill_data_size,d0" + T
      + "; FIX F7: was #6, a skill is 8 bytes"],
     "Taking off an item removed its skill penalty from the wrong skill"),
    ("F8", "INVENTOR.S", 2797, ["mulu.w #6,d0"],
     [T + "mulu.w" + T + "#Skill_data_size,d0" + T
      + "; FIX F8: was #6, a skill is 8 bytes"],
     "(second skill of the same item)"),
    ("F9", "INVENTOR.S", 2861, ["mulu.w #6,d0"],
     [T + "mulu.w" + T + "#Skill_data_size,d0" + T
      + "; FIX F9: was #6, a skill is 8 bytes"],
     "Putting on an item applied its skill penalty to the wrong skill"),
    ("F10", "INVENTOR.S", 2869, ["mulu.w #6,d0"],
     [T + "mulu.w" + T + "#Skill_data_size,d0" + T
      + "; FIX F10: was #6, a skill is 8 bytes"],
     "(second skill of the same item)"),

    # ---- ageing ----------------------------------------------------------
    ("F11", "DIALOGUE.S", 727, ["add.w Time_data_year,d0"],
     [T + "; FIX F11: removed add.w Time_data_year,d0 (age counted twice)"],
     "The age shown counted the years twice"),
    ("F12", "ACTIONS.S", 1148, ["add.w Time_data_year,d0"],
     [T + "; FIX F12: removed add.w Time_data_year,d0 (age counted twice)"],
     "A character died of old age twice as fast"),
    ("F13", "INVENTOR.S", 453, ["add.w Time_data_year,d0"],
     [T + "; FIX F13: removed add.w Time_data_year,d0 (age counted twice)"],
     "The age on the character screen counted the years twice"),
    ("F14", "TIME.S", 251, ["add.w Time_data_year,d0"],
     [T + "; FIX F14: removed add.w Time_data_year,d0 (age counted twice)"],
     "The yearly ageing check counted the years twice"),

    # ---- random rewards: 0..max-1 -> 1..max -------------------------------
    ("F15", "EVENTS.S", 2395, ["move.w d0,d2"],
     [T + "move.w" + T + "d0,d2",
      T + "addq.w" + T + "#1,d2" + T + "; FIX F15: random value 1...max"],
     "Random rewards (e.g. a wishing well) could give 0 and never the"
     " maximum"),
    ("F16", "EVENTS.S", 2413, ["move.w d0,d2"],
     [T + "move.w" + T + "d0,d2",
      T + "addq.w" + T + "#1,d2" + T + "; FIX F16: random value 1...max"],
     "(next kind of reward)"),
    ("F17", "EVENTS.S", 2430, ["move.w d0,d2"],
     [T + "move.w" + T + "d0,d2",
      T + "addq.w" + T + "#1,d2" + T + "; FIX F17: random value 1...max"],
     "(next kind of reward)"),
    ("F18", "EVENTS.S", 2451, ["move.w d0,d2"],
     [T + "move.w" + T + "d0,d2",
      T + "addq.w" + T + "#1,d2" + T + "; FIX F18: random value 1...max"],
     "(next kind of reward)"),

    # ---- gold is unsigned ------------------------------------------------
    ("F19", "PLACES.S", 227, ["bpl.s .Ok1"],
     [T + "bcc.s" + T + ".Ok1" + T + "; FIX F19: gold is unsigned"],
     "With more than 32767 gold the trainer refused the money"),
    ("F20", "PLACES.S", 346, ["bpl.s .Ok"],
     [T + "bcc.s" + T + ".Ok" + T + "; FIX F20: gold is unsigned"],
     "(healer: life points)"),
    ("F21", "PLACES.S", 397, ["bpl.s .Ok"],
     [T + "bcc.s" + T + ".Ok" + T + "; FIX F21: gold is unsigned"],
     "(healer: cursed items)"),
    ("F22", "PLACES.S", 515, ["bpl.s .Ok"],
     [T + "bcc.s" + T + ".Ok" + T + "; FIX F22: gold is unsigned"],
     "(healer: a condition)"),
    ("F23", "PLACES.S", 730, ["bpl.s .Ok"],
     [T + "bcc.s" + T + ".Ok" + T + "; FIX F23: gold is unsigned"],
     "(sage)"),
    ("F24", "PLACES.S", 767, ["bpl.s .Ok"],
     [T + "bcc.s" + T + ".Ok" + T + "; FIX F24: gold is unsigned"],
     "(sage)"),
    ("F25", "PLACES.S", 980, ["bpl.s .Ok"],
     [T + "bcc.s" + T + ".Ok" + T + "; FIX F25: gold is unsigned"],
     "(inn)"),
    ("F26", "PLACES.S", 1102, ["bpl.s .Yes"],
     [T + "bcc.s" + T + ".Yes" + T + "; FIX F26: gold is unsigned"],
     "(shop: affordable ?)"),

    # ---- smaller errors ---------------------------------------------------
    ("F27", "MAP/3D_MAP.S", 2500, ["mulu.w Map_width,d0"],
     [T + "mulu.w" + T + "Width_of_map,d0" + T
      + "; FIX F27: Map_width is a structure offset, it read address 4"],
     "The hash of random object animations read the word at address 4"
     " instead of the map width (Pyrdacor #127)"),

    ("F28", "MAGIC.S", 1434, ["move.w AAge(a0),d1"],
     [T + "move.w" + T + "AAge(a0),d1" + T + "; Subtract from age",
      T + "cmp.w" + T + "#Minimum_age,d1" + T + "; FIX F28: already young"
      " enough ?",
      T + "ble.s" + T + ".Ok" + T + "; Yes -> keep the age (was set to 18)"],
     "The youth spell and the youth potion made characters younger than 18"
     " older (Pyrdacor #23)"),

    ("F29", "INVENTOR.S", 1570, ["tst.b Battling"],
     [T + "move.w" + T + "Body_conditions(a1),d0" + T
      + "; FIX F29: a dead character may not use items",
      T + "and.w" + T + "#Dead_mask,d0",
      T + "beq.s" + T + ".Not_dead",
      T + "bset" + T + "#7,2(a0)" + T + "; Disable {Use item}",
      ".Not_dead:" + T + "tst.b" + T + "Battling" + T + "; Well ?"],
     "Dead characters could use items outside of combat (Pyrdacor #68)"),

    ("F30", "COMBAT/MONSTER_.S", 422, ["cmp.w #24,d7"],
     [T + "cmp.w" + T + "#30,d7" + T
      + "; FIX F30: was 24, wrong end of the last row"],
     "A monster's choice of target row summed the wrong squares"),

    ("F31", "COMBAT/COMBAT.S", 1106, ["cmp.b #1,Part_type(a0)"],
     [T + "cmp.b" + T + "#1,Part_type(a1)" + T
      + "; FIX F31: the defender, not the attacker (a0)"],
     "The protection spell protected the monsters instead of the party"
     " (Pyrdacor 1c8f40f)"),

    ("F32", "COMBAT/COMBAT_M.S", 814, [".Ok1: move.w d0,d4"],
     [".Ok1:" + T + "move.w" + T + "d0,d4" + T + "; Save for later",
      T + "move.w" + T + "d0,d5" + T + "; FIX F32: the stolen PP for the"
      " victim and the globes (d5 was left over)"],
     "The SP stealer spell took the wrong amount and drew the wrong globes"),
    ("F33", "COMBAT/COMBAT_M.S", 823, ["sub.w d0,Power_points(a3)"],
     [T + "sub.w" + T + "d5,Power_points(a3)" + T
      + "; FIX F33: was d0, the caster's new PP"],
     "(the victim lost the caster's new PP)"),

    # ---- the parade (user, 2026-12-22; Docs' finding) ----------------------
    # Probe_100 (MAIN.S) returns pl for a success; the blow went on after a
    # success and was deflected after a failure.
    ("F34", "COMBAT/COMBAT.S", 1007, ["bpl.s .Ok3"],
     [T + "bmi.s" + T + ".Ok3" + T + T + T
      + "; FIX F34: was bpl, a failed parade deflected the blow"],
     "Parading worked the wrong way round: the higher the skill, the less"
     " it helped (close combat)"),
    ("F35", "COMBAT/COMBAT.S", 1299,
     ["move.w SParade(a2),d0", "add.w SParade+Magic(a2),d0"],
     [T + "move.w" + T + "SParade(a3),d0" + T + T
      + "; FIX F35: the defender's skill, not the attacker's (a2)",
      T + "add.w" + T + "SParade+Magic(a3),d0"],
     "Against a shot the attacker's parade skill was rolled"),
    ("F36", "COMBAT/COMBAT.S", 1302, ["bpl.s .Ok3"],
     [T + "bmi.s" + T + ".Ok3" + T + T + T
      + "; FIX F36: was bpl, a failed parade deflected the shot"],
     "(the wrong way round, as F34, long range)"),

    # ---- remove curse and the rest of the gold (user, 2026-12-22) ----------
    ("F37", "MAGIC.S", 912, ["lea.l Char_inventory(a0),a0"],
     [T + "lea.l" + T + "Char_inventory(a1),a0" + T
      + "; FIX F37: was a0, the icon list; Update_weight leaves the"
      " character in a1"],
     "The spell remove curse searched the wrong place and removed nothing"),
    ("F38", "PLACES.S", 857, ["bpl.s .Ok0"],
     [T + "bcc.s" + T + ".Ok0" + T + "; FIX F38: gold is unsigned"],
     "More than 32767 gold, as F19 (enchanter)"),
    ("F39", "PLACES.S", 1328, ["bpl.s .Ok1"],
     [T + "bcc.s" + T + ".Ok1" + T + "; FIX F39: gold is unsigned"],
     "(food merchant: the button stayed off)"),
    ("F40", "PLACES.S", 1494, ["bpl.s .Ok"],
     [T + "bcc.s" + T + ".Ok" + T + "; FIX F40: gold is unsigned"],
     "(horses and ships: the button stayed off)"),
]


def code(line):
    """The code of a source line: no comment, spacing collapsed."""
    return " ".join(line.split(";")[0].split())


def data_is_old():
    """True if AMBER_DATEN holds the game files of 1.01 or 1.07, False for
    1.2x, None if the folder is unknown (a stand-alone call)."""
    import am2cpu_old
    daten = os.environ.get("AMBER_DATEN", "")
    for d in (daten, os.path.join(daten, "Amberfiles")):
        f = os.path.join(d, "AM2_CPU")
        if daten and os.path.isfile(f):
            return am2cpu_old.is_old(f)
    return None


def check_folder(urcode):
    if not os.path.isfile(os.path.join(urcode, "GAME_OFF.S")):
        sys.exit("thalion_fixes.py: Thalion's source not found: " + urcode)


def apply(urcode, out, write, skip=()):
    by_file = {}
    for f in FIXES:
        by_file.setdefault(f[1], []).append(f)
    count = 0
    nfiles = 0
    for name, fixes in sorted(by_file.items()):
        if all(f[0] in skip for f in fixes):
            continue                    # nothing to change in this file
        nfiles += 1
        path = os.path.join(urcode, name)
        with open(path, "rb") as fh:
            data = fh.read()
        eol = "\r\n" if b"\r\n" in data else "\n"
        text = data.decode("latin-1")
        lines = text.split(eol)
        fixes.sort(key=lambda f: -f[2])
        for fid, _, first, expect, new, _what in fixes:
            if fid in skip:
                continue
            for k, want in enumerate(expect):
                got = code(lines[first - 1 + k])
                if " ".join(want.split()) != got:
                    sys.exit("thalion_fixes.py: %s: %s line %d is %r, "
                             "expected %r -- Thalion's source is not the "
                             "tested state (AMBER_URCODE)"
                             % (fid, name, first + k, got, want))
            lines[first - 1:first - 1 + len(expect)] = new
            count += 1
        if write:
            dest = os.path.join(out, name)
            os.makedirs(os.path.dirname(dest), exist_ok=True)
            with open(dest, "wb") as fh:
                fh.write(eol.join(lines).encode("latin-1"))
    return count, nfiles


def main(argv):
    out = os.path.join(os.path.dirname(os.path.dirname(
        os.path.abspath(__file__))), "build", "thalion_fixed")
    check = False
    args = list(argv)
    while args:
        a = args.pop(0)
        if a == "--out":
            out = args.pop(0)
        elif a == "--check":
            check = True
        else:
            sys.exit(__doc__)
    if os.path.isdir(out):
        shutil.rmtree(out)
    if os.environ.get("THALION_FIXES", "").upper() == "NO":
        os.makedirs(out, exist_ok=True)
        print("  Thalion fixes: off (THALION_FIXES=NO)")
        return 0
    urcode = paths.urcode()
    check_folder(urcode)
    if not check:
        os.makedirs(out, exist_ok=True)
    old = None if check else data_is_old()
    skip = SAVE_GAME_FIXES if old else ()
    n, files = apply(urcode, out, not check, skip)
    note = ""
    if skip:
        note = ", %d left out for the 1.0x game files: save games stay " \
            "exchangeable with the Amiga" % len(skip)
    print("  Thalion fixes: %d places in %d files (docs/17 D16)%s"
          % (n, files, note))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
