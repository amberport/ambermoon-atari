#!/usr/bin/env python3
"""
mess_auswerten.py -- die Messdatei einer Amiga-Messfassung auswerten
(Schalter AMIGA_MESSEN, amiga/AMIGA_RAHMEN.S; docs/11 7.6).

Die Datei (<Programm>.MES, etwa INTROMES.MES, FEEDIAG.MES) zählt, wo Timer A das Programm angetroffen
hat: je 64 Byte ab `start` ein Fach, dazu je Sekunde die drei Arten Blits,
Anzeige, sonst.  Die Linkkarte der Messfassung (build/INTROMES.map) nennt
die Routinen; Thalions Programm hat dort nur einen Namen je Hunk, darum
erscheint es als Intro_h0+Versatz (der Versatz passt zu
`am2cpu_read.py`-artigen Disassemblierungen des Hunks).

Mit BLIT_STATISTIK steht hinter dem Verlauf die Tabelle der Blit-Arten
(Bs_zaehlen in amiga/AMIGA_MESSEN.S); sie wird nach Proben geordnet gezeigt.
Zuletzt steht "VBLS" mit der Zahl der VBLs: die echte Laufzeit, daraus der
Anteil, in dem Timer A nicht durchkam (HOG-Blits des Falcon-Blitters).
Dahinter "H200" mit den Takten von _hz_200 (Uhr des TOS, 200 je Sekunde):
die Laufzeit unabhaengig vom VBL, daraus die Bildfrequenz (50 oder 60 Hz).
Dahinter beim Fantasy-Intro "BILD": je Sekunde Bilder, knapp, zu spaet und
die Summe von vindex (Bild_messen in fantasy/FEE_SUP.S).

Dahinter beim 3D-Test T73 "D3FR": Bilder und Bildzeiten; dann die Teile eines
Bilds in VBL (D3_TEILE).

Aufruf: mess_auswerten.py <Datei.MES> <Linkkarte.map> [--verlauf]
"""

import re
import struct
import sys


def karte_lesen(pfad):
    """Codemarken der Karte: [(Adresse, Name)], aufsteigend."""
    text = open(pfad, encoding="latin-1").read()
    teil = text.split("Symbols of .text:")[1].split("Symbols of")[0]
    marken = []
    for m in re.finditer(r"0x([0-9a-f]+) ([A-Za-z_][\w]*): \w+ reloc", teil):
        name = m.group(2)
        if name.startswith("."):
            continue
        marken.append((int(m.group(1), 16), name))
    marken.sort()
    return marken


def name_von(marken, adresse):
    vorher = None
    for a, n in marken:
        if a > adresse:
            break
        vorher = (a, n)
    if vorher is None:
        return f"${adresse:x}"
    return f"{vorher[1]}+${adresse - vorher[0]:x}"


def main():
    if len(sys.argv) < 3:
        print(__doc__)
        sys.exit(1)
    daten = open(sys.argv[1], "rb").read()
    marken = karte_lesen(sys.argv[2])
    kennung, takt, fach, faecher, sekunden = struct.unpack_from(">4sHHHH", daten, 0)
    if kennung != b"AMES":
        sys.exit("keine Messdatei (Kennung AMES fehlt)")
    blits, anzeige, sonst, fremd = struct.unpack_from(">LLLL", daten, 12)
    bl_anzahl, bl_schnell, bl_fremd, k2_fremd = struct.unpack_from(">HHHH", daten, 28)
    werte = struct.unpack_from(f">{faecher}L", daten, 36)
    verlauf_ab = 36 + 4 * faecher
    verlauf = [struct.unpack_from(">HHH", daten, verlauf_ab + 6 * i) for i in range(sekunden)]

    gesamt = blits + anzeige + sonst
    print(f"Proben: {gesamt} ({gesamt / takt:.0f} s bei {takt}/s), außerhalb des Programms: {fremd}")
    for name, n in (("Blits", blits), ("Anzeige", anzeige), ("Thalion/sonst", sonst)):
        print(f"  {name:14s} {n:8d}  {100 * n / max(gesamt, 1):5.1f} %")
    print(f"Amiga-Blits: {bl_anzahl} (Zähler läuft bei 65536 über), schnell: {bl_schnell}, "
          f"nicht unterstützt: {bl_fremd}, K2 fremd: {k2_fremd}")

    # Fächer zu Routinen zusammenfassen
    je_routine = {}
    for i, n in enumerate(werte):
        if not n:
            continue
        name = name_von(marken, i * fach).split("+")[0]
        je_routine[name] = je_routine.get(name, 0) + n
    print("\nNach Routinen (Marke der Karte):")
    for name, n in sorted(je_routine.items(), key=lambda x: -x[1])[:20]:
        print(f"  {name:24s} {n:8d}  {100 * n / max(gesamt, 1):5.1f} %")
    print("\nVollste Fächer:")
    for i in sorted(range(faecher), key=lambda i: -werte[i])[:20]:
        if not werte[i]:
            break
        print(f"  ${i * fach:05x}  {name_von(marken, i * fach):28s} {werte[i]:8d}  "
              f"{100 * werte[i] / max(gesamt, 1):5.1f} %")

    block_ab = verlauf_ab + 6 * sekunden
    if daten[block_ab:block_ab + 4] == b"BSTA":
        eintraege = struct.unpack_from(">H", daten, block_ab + 4)[0]
        statistik(daten, block_ab, gesamt, blits)
        block_ab += 8 + 16 * eintraege
    bilder = None
    if daten[block_ab:block_ab + 4] == b"VBLS":
        vbls = struct.unpack_from(">L", daten, block_ab + 4)[0]
        block_ab += 8
        takte = None
        if daten[block_ab:block_ab + 4] == b"H200":
            takte = struct.unpack_from(">L", daten, block_ab + 4)[0]
            block_ab += 8
        if daten[block_ab:block_ab + 4] == b"D3FR":
            d3_block(daten, block_ab, werte, fach, fremd, gesamt, vbls, marken)
        if daten[block_ab:block_ab + 4] == b"BILD":
            n = struct.unpack_from(">H", daten, block_ab + 4)[0]
            bilder = [struct.unpack_from(">HHHH", daten, block_ab + 8 + 8 * i)
                      for i in range(min(n, sekunden))]
        if takte:
            laufzeit = takte / 200
            print(f"\nEchte Laufzeit (Uhr des TOS): {takte} Takte = {laufzeit:.1f} s; "
                  f"{vbls} VBLs, also {vbls / laufzeit:.1f} Hz Bildfrequenz.")
        else:
            laufzeit = vbls / 50
            print(f"\nEchte Laufzeit: {vbls} VBLs = {laufzeit:.1f} s bei 50 Hz (bei 60 Hz: "
                  f"{vbls / 60:.1f} s).  Ohne H200-Block ist die Bildfrequenz unbekannt.")
        erwartet = laufzeit * takt
        print(f"Erwartet {erwartet:.0f} Proben, da {gesamt}: "
              f"{100 * (1 - gesamt / max(erwartet, 1)):.1f} % fehlen, so lange war Timer A "
              f"aufgehalten (HOG-Blits halten die CPU an).  Eine Messsekunde ist dann "
              f"entsprechend laenger als eine echte.")

    if bilder:
        n = sum(z[0] for z in bilder)
        print(f"\nBilder (Fantasy-Intro, Takt 3 VBL): {n}, knapp {sum(z[1] for z in bilder)}, "
              f"zu spaet {sum(z[2] for z in bilder)}")

    if "--verlauf" in sys.argv:
        print("\nVerlauf je Sekunde (Blits / Anzeige / sonst, in Prozent):")
        if bilder:
            print("  (dahinter Bilder, knapp, zu spaet, mittleres vindex beim Fertigwerden)")
        for s, (b, a, r) in enumerate(verlauf):
            summe = max(b + a + r, 1)
            zeile = f"  {s:4d} s  {100 * b / summe:5.1f} {100 * a / summe:5.1f} {100 * r / summe:5.1f}"
            if bilder and s < len(bilder):
                bi, kn, sp, vi = bilder[s]
                zeile += f"   {bi:3d} {kn:3d} {sp:3d}  {vi / max(bi, 1):4.2f}"
            print(zeile)


# D3MESS (engine/src/HULL/D3_MESS.S): the parts of a 3D frame.  A label's part
# is the first entry whose prefix fits; what fits none counts as "other", and
# Thalion's geometry is in there.  Walls and objects name both Thalion's loops
# and ours in D3_WALLS.S (D8, D10, D12); T74's first count had the wall loop
# under "other".
D3_TEILE = (
    ("wait for the VBL", ("as_warten",)),
    ("floor, ceiling", ("Draw_floor", "Draw_ceiling", "Floor_", "fl_", "fll_", "fld_")),
    ("walls", ("put_dpoly", "Am2cpu_0_29E52", "Am2cpu_11_",
               "Wall_", "wall_", "wc", "wpo_", "wpm_", "wpl", "Coarse_")),
    ("objects", ("draw_zoomshape", "Am2cpu_0_2A6CA", "Zoom_columns", "zoom_ours", "zc")),
    ("horizon", ("Insert_horizon",)),
    ("show buffer", ("Show_MOVEP_screen", "sms_", "sme_", "smv_", "Zeilenersatz", "ze_")),
    ("mouse pointer", ("Zeiger", "zeiger", "Draw_HDOBs", "Erase_HDOBs")),
    ("music", ("Musik", "Mischer", "md_", "mx_", "mk_", "Sa_", "sa_")),
    ("measuring", ("D3m_", "d3f_", "d3s_", "d3p_", "d3t_", "d3w_", "Zeigertakt", "ztb_", "ztz_")),
)


def d3_teil(name):
    for teil, praefixe in D3_TEILE:
        if name.startswith(praefixe):
            return teil
    return "other"


def d3_block(daten, ab, werte, fach, fremd, gesamt, vbls, marken):
    """The parts of a frame, in VBL per frame.  A bin with a label in it goes
    to its last label: the wait loop as_warten shares a bin with the code in
    front of it, and nearly all of that bin's samples are the loop."""
    bilder = struct.unpack_from(">L", daten, ab + 4)[0]
    takte = struct.unpack_from(">16H", daten, ab + 8)
    print(f"\n3D frames: {bilder}, {vbls / max(bilder, 1):.2f} VBL per frame")
    print("Frame times: " + ", ".join(f"{i}: {n}" for i, n in enumerate(takte) if n)
          + "  (VBL: frames; 15 = 15 or more)")
    teile = {}
    andere = {}
    k = 0
    for i, n in enumerate(werte):
        while k < len(marken) and marken[k][0] < (i + 1) * fach:
            k += 1
        if not n or not k:
            continue
        name = marken[k - 1][1]
        teil = d3_teil(name)
        teile[teil] = teile.get(teil, 0) + n
        if teil == "other":
            andere[name] = andere.get(name, 0) + n
    teile["outside the program (TOS)"] = fremd
    je_bild = vbls / max(bilder, 1) / max(gesamt, 1)
    print(f"\nParts of a frame ({gesamt} samples):")
    for teil, n in sorted(teile.items(), key=lambda x: -x[1]):
        print(f"  {teil:28s} {n:8d}  {100 * n / max(gesamt, 1):5.1f} %  {n * je_bild:5.2f} VBL")
    print("\nThe largest of \"other\":")
    for name, n in sorted(andere.items(), key=lambda x: -x[1])[:25]:
        print(f"  {name:28s} {n:8d}  {100 * n / max(gesamt, 1):5.1f} %  {n * je_bild:5.2f} VBL")


def art_text(art):
    """Art aus Bs_zaehlen: BLTCON0 Bits 0-11, 12 DESC, 13 Linie/Fuellen,
    14 ASH > 0, 15 C = D."""
    kanaele = "".join(k for b, k in ((11, "A"), (10, "B"), (9, "C"), (8, "D")) if art >> b & 1)
    merkmale = [f"${art & 0xFF:02X}", kanaele or "-"]
    if art >> 12 & 1:
        merkmale.append("ab")
    if art >> 13 & 1:
        merkmale.append("Linie/Fuellen")
    if art >> 14 & 1:
        merkmale.append("ASH")
    if art >> 15 & 1:
        merkmale.append("C=D")
    return " ".join(merkmale)


def statistik(daten, ab, gesamt, blits):
    eintraege, ueberlauf = struct.unpack_from(">HH", daten, ab + 4)
    zeilen = [struct.unpack_from(">HHLLL", daten, ab + 8 + 16 * i) for i in range(eintraege)]
    print(f"\nBlit-Arten ({eintraege}, Ueberlauf {ueberlauf}), nach Proben:")
    print(f"  {'Minterm Kanaele Merkmale':32s} {'Blits':>8s} {'Worte':>10s} {'W/Blit':>7s} "
          f"{'breit':>5s} {'Proben':>7s} {'ges.':>6s} {'Blits':>6s}")
    for art, breit, anzahl, worte, proben in sorted(zeilen, key=lambda z: -z[4]):
        print(f"  {art_text(art):32s} {anzahl:8d} {worte:10d} {worte / max(anzahl, 1):7.1f} "
              f"{breit:5d} {proben:7d} {100 * proben / max(gesamt, 1):5.1f}% "
              f"{100 * proben / max(blits, 1):5.1f}%")


if __name__ == "__main__":
    main()
