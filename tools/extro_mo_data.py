#!/usr/bin/env python3
"""
extro_mo_data.py -- the pictures of the mono extro (EXTROMO.TOS, the SM124),
at build time (docs/12a section 11).

Reads Thalion's `Ambermoon_extro` like extro_st_data.py (whose reading of
the picture lists and pictures it uses) and writes to build/mo_extro/, never
into the repository:

    extro_mo_pictures.bin  per picture 400 rows of 80 bytes, 1 = white
    extro_st_data.i        St_pictures, the fade masks, the doubling table
                           (the name EXTRO_ST.S includes)
    extro_<n>_mono.png     to look at

The window is the colour ST's: Amiga rows 28..227 of 256 (S1).  The
hatching: mono_hatch.py.

DEVIATION (goals 1 and 2) D3: precomputed graphics, black and white.
"""

import os
import struct
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import amiga_programm as ap             # noqa: E402
import amiga_places                     # noqa: E402
import extro_st_data as esd             # noqa: E402
import mono_hatch as mh                 # noqa: E402

OUT = os.path.join(ap.BUILD, "mo_extro")
ENTRY = 8                   # St_pictures: Thalion's picture, ours


def main():
    p = ap.PROGRAMME["extro"]
    try:
        d = open(os.path.join(ap.AMBERFILES, p["datei"]), "rb").read()
        hunks = ap.read_program(d, p)
        p = amiga_places.for_version("extro", d, hunks, p)
        ap.aufbau_pruefen(p, hunks)
        offsets = esd.pictures(hunks[2]["daten"], hunks[2]["rel"], p["places"])
    except (ap.Fehler, amiga_places.PlacesError) as e:
        sys.exit(f"extro_mo_data: {p['datei']}: {e}")
    h3 = hunks[3]["daten"]

    os.makedirs(OUT, exist_ok=True)
    blob = bytearray()
    with open(os.path.join(OUT, "extro_st_data.i"), "w") as f:
        f.write("; build/mo_extro/extro_st_data.i -- written by "
                "tools/extro_mo_data.py\n; from Ambermoon_extro (Thalion); "
                "do not edit, not for the repository.\n\n")
        f.write(f"ST_FIRST\tequ\t{esd.FIRST}\t\t; Amiga row of ST line 0\n")
        f.write(f"ST_PICTURE\tequ\t{ENTRY}\t\t; an entry of St_pictures\n\n")
        f.write("\tSECTION\tExtro_data,data\n")
        f.write("; per picture: Thalion's picture, ours\nSt_pictures:\n")
        for n, o in enumerate(offsets):
            pal = [struct.unpack_from(">H", h3, o + 6 + 2 * i)[0] & 0xFFF
                   for i in range(32)]
            rows = esd.background(h3, o)[esd.FIRST:esd.FIRST + esd.ST_LINES]
            dots = mh.hatch(rows, pal)
            mh.save_png(os.path.join(OUT, f"extro_{n}_mono.png"), dots)
            f.write(f"\tdc.l\tExtro_h3+${o:x},St_picture_data+{len(blob)}\n")
            blob += mh.packed(dots)
        f.write("\tdc.l\t0\n")
        f.write("; per fade level 0..16 the dots that show, for Amiga row & 3\n"
                "Fade_masks:\n")
        for m in mh.fade_masks():
            f.write("\tdc.l\t" + ",".join(f"${v:08x}" for v in m) + "\n")
        f.write("; byte -> each bit twice\nDouble_table:\n")
        for i in range(0, 256, 8):
            f.write("\tdc.w\t" + ",".join(
                f"${sum(3 << 2 * b for b in range(8) if v >> b & 1):04x}"
                for v in range(i, i + 8)) + "\n")
        f.write("St_picture_data:\n\tincbin\t\"extro_mo_pictures.bin\"\n")
    with open(os.path.join(OUT, "extro_mo_pictures.bin"), "wb") as f:
        f.write(blob)
    print(f"  Mono extro: {len(offsets)} pictures hatched, {len(blob)} bytes")


if __name__ == "__main__":
    main()
