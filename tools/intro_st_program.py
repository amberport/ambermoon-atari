#!/usr/bin/env python3
"""Thalion's intro (Ambermoon_intro) for the ST build: build/st_intro/.

The ST intro has its own layer (intro_st/, docs/05c-ST.md "ST intro"), so
it has its own K3 hooks.  K1 and K2 are the same as on the Falcon; this
tool only uses the functions of tools/amiga_programm.py (reading the
hunks, K1, K2, K3, the dc output) and does not change that file.

    K1  $DFFxxx -> Amiga_register+x, $BFE001 -> Amiga_cia_a, the four
        reads of ExecBase -> Exec_zeiger
    K2  each write to BLTSIZE -> trap #8 (K2_trap, intro_st/INTRO_ST.S)
    K3  HOOKS below: Thalion's instruction (6 bytes) -> jmp <label>; the
        original bytes are checked, a different file stops the build

DEVIATION (goals 1 and 2) D3: the K3 hooks.

"intro_st_program.py mono" is for INTROMO.TOS (docs/12a 11.4): HOOKS_MONO,
into build/mo_intro/.

Writes build/st_intro/intro_hunks.i and the data hunks as .bin next to
it.  Extracted hunks never go into the repository.  The German names
(ap.hunks_lesen, p["marke"], "daten" ...) are those of amiga_programm.py
and stay as they are.
"""

import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import amiga_programm as ap             # noqa: E402
import amiga_places                       # noqa: E402

OUT = os.path.join(ap.BUILD, "st_intro")
OUT_MONO = os.path.join(ap.BUILD, "mo_intro")

# The K3 hooks of the ST intro: offset in hunk 0 -> (the 6 original bytes,
# our label).  Each label does the replaced instruction itself.
HOOKS = {
    # Zoom ($1BAE): after clipping and step tables (bsr $2314) into our
    # zoom (intro_st/ZOOM_ST.S).  Replaced is move.w Intro_h5+$11CF8,d0.
    0x1C98: ("303900011cf8", "Zoom_st"),
    # End of Thalion's VBL ($2522), where all paths meet: our display after
    # Thalion's work, in the same frame (INTRO_ST.S, Vbl_end_hook).
    # Replaced is tst.w Intro_h5+$12148.
    0x2824: ("4a7900012148", "Vbl_end_hook"),
    # End of $2452 (new copper list): the base at once where the list shows
    # a target screen (INTRO_ST.S, Intro_switch; the Falcon's $24BE).
    0x24BE: ("23c000000008", "Intro_switch"),
    # The four-plane scenes in the target format (intro_st/TARGET_ST.S,
    # INTRO_ST.S; the same places as the Falcon's, docs/11 7.8): the table
    # at $4F4 and $AD4; our target writers instead of Thalion's CPU at
    # $294E, $1A42, $776, $B40, $169C, $12C0; Thalion's code between fetch
    # and bring at $7BA, $994/$A36; a reader at $6EE.  The covered
    # instructions are named there.
    0x04F4: ("34827e146100", "Space_begin"),
    0x0AD4: ("303c00c87204", "Meteor_begin"),
    0x294E: ("2d7900000018", "Space_clear"),
    0x1A42: ("227900000018", "Stars_set"),
    0x0776: ("227900000018", "City_space"),
    0x0B40: ("227900000018", "City_meteor"),
    0x07BA: ("6100231e6100", "City_text"),
    0x06EE: ("61000eb632fc", "Picture_fetch"),
    0x0994: ("207900012206", "Twinlake_before"),
    0x0A36: ("61000c266100", "Twinlake_after"),
    0x169C: ("207900012206", "Anim_eor"),
    0x12C0: ("207900000020", "Copy_shown_hidden"),
    # The intro without live conversion (E30; docs/11 7.8b, docs/05c-ST.md;
    # the Falcon's places and names): the logo phase ($1E0 table, $21E
    # clear, $137E the zoom's clear, $14E6 a scratch screen for the stages,
    # $2646 the stars in Thalion's VBL, $310 PRESENTS, $3C0 hold), the
    # clouds ($D00 hold and table, $D74/$DA2 the screens filled, $1270 the
    # column copy) and the menu ($F4E hold, $FB2 table, $1030 the entries).
    # Our clouds ($E3A, the four cloud blits up to $EB2; intro_st/
    # CLOUDS_ST.S): only the groups that change, from lists made at build
    # time (tools/intro_clouds.py; user, 2026-10-29 and 2026-12-22).
    0x01E0: ("068000000370", "Logo_begin"),
    0x021E: ("20790000001c", "Logo_clear"),
    0x137E: ("20790000001c", "Zoom_clear"),
    0x14E6: ("610014582279", "Logo_stages"),
    0x2646: ("2f3900000018", "Logo_stars"),
    0x0310: ("700922d851c8", "Presents_row"),
    0x03C0: ("207900000020", "Logo_end"),
    0x0D00: ("303c01007204", "Clouds_begin"),
    0x0D74: ("207900012206", "Clouds_background"),
    0x0DA2: ("22790000001c", "Clouds_fill"),
    0x1270: ("207900012206", "Clouds_column"),
    0x0E3A: ("41f90001bf88", "Clouds_draw"),
    0x0F4E: ("203c0000c8c0", "Menu_hold"),
    0x0FB2: ("207900000020", "Menu_begin"),
    0x1030: ("49f900000180", "Menu_texts"),
}

# INTROMO.TOS (intro_st/SCENES_MO.S): every writer draws dots itself, so no
# blit of Thalion's is left.  The places it shares with the colour ST, and
# its own: Twinlake prepared ($972, on at $A24) and the menu picture ($D4A,
# on at $D6C) instead of Thalion's unpacking, the credits ($8A6), a picture
# with mask ($1472), a logo stage read back ($1560) and shown ($13D0), after
# each step of a fade ($1634, $1658), a text over the picture ($29FC: the
# lines before the clouds, the menu's entries).
HOOKS_MONO = {o: HOOKS[o] for o in (
    0x1C98, 0x2824, 0x24BE, 0x04F4, 0x0AD4, 0x294E, 0x1A42, 0x0776, 0x0B40,
    0x07BA, 0x06EE, 0x169C, 0x12C0, 0x01E0, 0x021E, 0x137E, 0x14E6, 0x2646,
    0x0310, 0x03C0, 0x0D00, 0x0D74, 0x0DA2, 0x1270, 0x0E3A, 0x0F4E,
    0x0FB2)}
HOOKS_MONO.update({
    0x0972: ("41f900000000", "Twinlake_begin"),
    0x0D4A: ("41f900001954", "Menu_picture_skip"),
    0x08A6: ("20790001220a", "Credits_new_text"),
    0x1472: ("c2fc00a0e648", "Object_put"),
    0x1560: ("740fc4400240", "Stage_read"),
    0x13D0: ("20790001217e", "Stage_put"),
    0x1634: ("4a4066de4e75", "Fade_step_16"),
    0x1658: ("4a4066de4e75", "Fade_step_32"),
    0x29FC: ("48a7e0002279", "Text_blit"),
})


def main():
    global OUT
    p = dict(ap.PROGRAMME["intro"])
    p["k3"] = HOOKS
    if sys.argv[1:] == ["mono"]:
        OUT = OUT_MONO
        p["k3"] = HOOKS_MONO
    elif sys.argv[1:]:
        sys.exit("intro_st_program.py [mono]")
    out_name = os.path.relpath(OUT, os.path.dirname(ap.BUILD))
    prefix = p["marke"]
    kind = {n: a for n, (a, _) in p["hunks"].items()}
    try:
        d = open(os.path.join(ap.AMBERFILES, p["datei"]), "rb").read()
        hunks = ap.hunks_lesen(d)
        p = amiga_places.for_version("intro", d, hunks, p)   # other versions
        count = ap.aufbau_pruefen(p, hunks)
        k1 = ap.k1_stellen(p, hunks[0]["daten"], hunks[0]["rel"])
        code = ap.k2_ersetzen(p, hunks[0]["daten"], hunks[0]["rel"], k1)
        code, code_rel, k1 = ap.k3_einsetzen(p, code, hunks[0]["rel"], k1)
    except (ap.Fehler, amiga_places.PlacesError) as e:
        sys.exit(f"intro_st_program: {p['datei']}: {e}")

    os.makedirs(OUT, exist_ok=True)
    for n in sorted(kind):
        if kind[n] == "BIN":
            with open(os.path.join(OUT, f"intro_h{n}.bin"), "wb") as f:
                f.write(hunks[n]["daten"])
    with open(os.path.join(OUT, "intro_hunks.i"), "w") as f:
        f.write(f"; {out_name}/intro_hunks.i -- written by "
                "tools/intro_st_program.py from\n"
                f"; {p['datei']}.  Thalion's program; do not edit, "
                "not for the repository.\n\n")
        f.write(f"\tSECTION\tIntro_code,code\n\tcnop\t0,4\n{prefix}0:\n")
        ap.dc_ausgabe(f, prefix, code, code_rel, k1)
        f.write("\n\tSECTION\tIntro_data,data\n")
        f.write("; K2: return address behind the trap, first word of the "
                "instruction\nK2_tabelle:\n")
        for o in sorted(p["k2"]):
            f.write(f"\tdc.l\t{prefix}0+${o + 2:x}\n\tdc.w\t${p['k2'][o]:04x}\n")
        f.write("\tdc.l\t0\n")
        for n in sorted(kind):
            if kind[n] == "DC":
                f.write(f"\tcnop\t0,4\n{prefix}{n}:\n")
                ap.dc_ausgabe(f, prefix, hunks[n]["daten"], hunks[n]["rel"], {})
        for n in sorted(kind):
            if kind[n] == "BIN":
                f.write(f"\tcnop\t0,4\n{prefix}{n}:\n\tincbin\t\"intro_h{n}.bin\"\n")
        f.write("\n\tSECTION\tIntro_bss,bss\n")
        for n in sorted(kind):
            if kind[n] == "BSS":
                f.write(f"\tcnop\t0,4\n{prefix}{n}:\n\tds.b\t{hunks[n]['groesse']}\n")
        try:
            amiga_places.write_names(f, p)
        except amiga_places.PlacesError as e:
            sys.exit(f"intro_st_program: {e}")
    print(f"  {p['datei']}: {count} relocations, K1 at {len(k1)} places, "
          f"K2 at {len(p['k2'])}, K3 at {len(p['k3'])} -> {out_name}/intro_hunks.i")


if __name__ == "__main__":
    main()
