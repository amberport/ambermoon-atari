#!/usr/bin/env python3
"""daten.py -- the build-time inputs of the measuring program DMAMESS.TOS.

DMAMESS is a measuring tool for the STE's DMA sound (docs/05c), never
delivered to players.  It plays one of Thalion's songs through Thalion's
player and our measuring mixer (engine/src/HULL/MUSIK_STE.S), so it needs,
at build time, into build/dmamess/ (never into the repository: Thalion's
code and the game's data):

- sa_spieler.i: Thalion's Sonic Arranger player and its data block, cut
  unchanged out of build/am2cpu_code.i, which an ST or Falcon build writes
  (tools/am2cpu_code.py; the pieces "Sa_spieler" and the data block of
  hunk 3);
- lied_NN.bin: the song(s) from Music.amb, unpacked (tools/ambtool.py), as
  Thalion's Set_music hands them to the player;
- lieder.i: names, numbers and the incbin lines;
- the YM block MUSIK_YM.BIN of the same build (Big Alec's player, D6), if
  there is one, for the YM phase.

Usage:  daten.py [--lied N] [--alle] [--build DIR] [--out DIR]
        --lied N   the song for DMAMESS.TOS (Thalion's number, default 14)
        --alle     all 32 songs (DMAZAEHL.TOS, the count in Hatari)
"""
import argparse
import os
import re
import shutil
import sys

HIER = os.path.dirname(os.path.abspath(__file__))
TOOLS = os.path.dirname(HIER)
sys.path.insert(0, TOOLS)
from ambtool import unpack              # noqa: E402
from sa_auszug import titel_lesen       # noqa: E402
import paths                            # noqa: E402

TRENNER = re.compile(r"^; -{20,}$")


def fehler(text):
    sys.exit("dmamess/daten.py: " + text)


def stueck(zeilen, kopf):
    """The piece of am2cpu_code.i whose header line starts with kopf:
    from its first separator line to the separator of the next piece."""
    k = [i for i, z in enumerate(zeilen) if z.startswith(kopf)]
    if len(k) != 1:
        fehler("%r: %d header lines in am2cpu_code.i" % (kopf, len(k)))
    i0 = k[0] - 1
    if not TRENNER.match(zeilen[i0]):
        fehler("%r: no separator above the header" % kopf)
    i1 = next(i for i in range(k[0], len(zeilen)) if TRENNER.match(zeilen[i]))
    i2 = next((i for i in range(i1 + 1, len(zeilen)) if TRENNER.match(zeilen[i])), len(zeilen))
    return zeilen[i0:i2]


def ym_tabelle():
    t = {}
    for z in open(os.path.join(TOOLS, "musik_ym.inf"), encoding="latin-1"):
        z = z.split(";")[0].split()
        if len(z) >= 2:
            t[int(z[0])] = int(z[1])
    return t


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--lied", type=int, default=14)
    p.add_argument("--alle", action="store_true")
    p.add_argument("--build", default=os.path.join(os.path.dirname(TOOLS), "build"))
    p.add_argument("--out", default=None)
    a = p.parse_args()
    out = a.out or os.path.join(a.build, "dmamess")
    os.makedirs(out, exist_ok=True)

    code = os.path.join(a.build, "am2cpu_code.i")
    if not os.path.isfile(code):
        fehler("%s missing: build the ST first (sh tools/build_st.sh)" % code)
    zeilen = open(code, encoding="latin-1").read().split("\n")
    spieler = stueck(zeilen, "; Sa_spieler -- AM2_CPU")
    daten = stueck(zeilen, "; Vorbelegte Daten der Bibliothek, AM2_CPU 3:")
    if not any(z.startswith("Sa_spieler:") for z in spieler):
        fehler("no label Sa_spieler in its piece")
    if not any(z.startswith("Am2cpu_3_035E0:") for z in daten):
        fehler("the data block does not start at 3:$035E0")
    with open(os.path.join(out, "sa_spieler.i"), "w", encoding="latin-1") as f:
        f.write("; build/dmamess/sa_spieler.i -- written by tools/dmamess/daten.py from\n"
                "; build/am2cpu_code.i: Thalion's player, unchanged.  Not in the repository.\n\n"
                "\tSECTION\tProgram,code\n")
        f.write("\n".join(spieler) + "\n")
        f.write("\n".join(daten) + "\n")
        f.write("\tSECTION\tProgram,code\n")

    amberfiles = paths.amberfiles()
    art, lieder = unpack(open(os.path.join(amberfiles, "Music.amb"), "rb").read())
    try:                                # 1.20 de has Text.amb; else no titles
        titel = titel_lesen(amberfiles)
    except (OSError, SystemExit):
        titel = ["song %d" % n for n in range(1, 33)]
    if len(lieder) != 32:
        fehler("Music.amb: %d entries, not 32" % len(lieder))
    ym = ym_tabelle()
    nummern = list(range(1, 33)) if a.alle else [a.lied]
    for n in nummern:
        if not 1 <= n <= 32:
            fehler("song %d: only 1-32" % n)
        open(os.path.join(out, "lied_%02d.bin" % n), "wb").write(bytes(lieder[n - 1]))

    ym_bin = os.path.join(a.build, "MUSIK_YM.BIN")
    mit_ym = os.path.isfile(ym_bin) and not a.alle and ym.get(nummern[0], 0) > 0
    if mit_ym:
        shutil.copy(ym_bin, os.path.join(out, "MUSIK_YM.BIN"))

    def text(s):
        s = s.encode("latin-1", "replace").decode("latin-1")
        return '"' + s.replace('"', "'") + '"'

    with open(os.path.join(out, "lieder.i"), "w", encoding="latin-1") as f:
        f.write("; build/dmamess/lieder.i -- written by tools/dmamess/daten.py.\n\n")
        groesste = max(len(lieder[n - 1]) for n in nummern)
        f.write("DM_ANZAHL\tequ\t%d\n" % len(nummern))
        f.write("DM_GROESSTE\tequ\t%d\t\t; the largest song, bytes\n" % groesste)
        f.write("DM_YM\t\tequ\t%d\t\t; YM piece of the first song (0: no YM phase)\n"
                % (ym.get(nummern[0], 0) if mit_ym else 0))
        f.write("\n\tSECTION\tFast_DATA,data\n\tcnop\t0,4\n")
        f.write("dm_lieder:\t\t\t\t; per song: number.w, length.l, data, title\n")
        for n in nummern:
            f.write("\tdc.w\t%d\n\tdc.l\t%d,dm_lied_%02d,dm_titel_%02d\n"
                    % (n, len(lieder[n - 1]), n, n))
        for n in nummern:
            f.write("dm_titel_%02d:\n\tdc.b\t%s,0\n" % (n, text(titel[n - 1])))
        for n in nummern:
            f.write("\tcnop\t0,4\ndm_lied_%02d:\n\tincbin\t\"lied_%02d.bin\"\n" % (n, n))
        if mit_ym:
            f.write("\tcnop\t0,4\ndm_ym_block:\n\tincbin\t\"MUSIK_YM.BIN\"\n")
        f.write("\teven\n\tSECTION\tProgram,code\n")
    print("dmamess: %s, song(s) %s%s" % (out, ",".join(str(n) for n in nummern),
                                          ", YM piece %d" % ym.get(nummern[0], 0) if mit_ym else ", no YM"))


if __name__ == "__main__":
    main()
