import sys; import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from svgkit import Pic
p=Pic(960,620,"tools/build_all.sh: from Thalion's files to ATARI/")
# inputs
p.text(24,74,"read, never stored in the repository",13,bold=True,color='#222')
ins=[("Thalion's source","AMBER_URCODE"),("game files","AMBER_DATEN: folder,","zip, ADF, DMS, IPF"),("AM2_CPU","inside the game files"),("YM SNDH","AMBER_YMSNDH, optional")]
x=24
for t,*l in ins:
    p.box(x,84,216,64,'files',t,l,size=12,tsize=13); x+=232
p.line([(480,148),(480,170)])
p.box(24,172,912,50,'plain',"build_common.sh, sourced: tool paths, fetch the source and vasm/vlink if missing, find and unpack the game files; 1.0x: thalion_prepare.py",[],tsize=12)
p.line([(480,222),(480,244)])
steps=[("1 · Sources and switches","what comes from where;","stops if a source is missing"),
("2 · Library data","am2cpu_extract.py, ..._code.py,","text_labels.py (text slots)"),
("3 · Constants","ambchest.py: our constants","against Thalion's source"),
("4 · YM music","ym_extract.py →","MUSIK_YM.BIN")]
x=24
for t,a,b in steps:
    p.box(x,246,216,74,'ours',t,[a,b],size=12,tsize=13); x+=232
for xx in (240,472,704): p.line([(xx,283),(xx+14,283)])
for xx in (170,480,790): p.line([(xx,320),(xx,346)])
# engine
p.box(24,348,293,170,'machine',"Falcon · build_falcon.sh",["build_engine.sh: the DSP mixer","(a56 or musik_dsp.dsp), export lists,","vasm -m68030 -esc -align engine.s and","spiel.s, vlink, text_places.py → ENGINE.TOS;","68000 cross-check; fantasy intro, intro,","extro (amiga_programm.py: K1, K2, K3),","loader, source checks, appendices"],size=12)
p.box(334,348,292,170,'machine',"ST · build_st.sh",["the same sources, VASM_CPU=68000,","-DZIEL_ST=1, no DSP mixer","→ ENGINEST.TOS;","st_palettes.py build → STPAL.DAT (D1),","the palette editor's page;","FANTSYST.TOS, INTROST.TOS,","EXTROST.TOS, the loader"],size=12)
p.box(643,348,293,170,'machine',"TT · build_tt.sh",["the Falcon's sources, -DZIEL_TT=1,","68030: FALCON_LIB.S, and TT.S","instead of FALCON.S; no DSP mixer","→ ENGINETT.TOS; the Falcon's intros","(tt_intros.sh) → FANTSYTT.TOS,","INTROTT.TOS, EXTROTT.TOS, the loader"],size=12)
for xx in (170,480,790): p.line([(xx,518),(xx,544)])
p.box(24,546,912,52,'hw',"ATARI/ · AMBER.TOS and CREDITS.TXT on top, AMBFILES/ with the programs of all three machines, game files (8.3), SAVE.00–SAVE.10, BUILD.TXT",["*.INF and the other machines' last deliveries stay; everything else is replaced"],size=12,tsize=12)
p.save(sys.argv[1])
