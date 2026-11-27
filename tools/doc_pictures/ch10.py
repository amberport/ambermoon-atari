import sys; import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from svgkit import Pic
p=Pic(960,530,"The Amiga layer: Thalion's intro and extro on an Amiga made of memory")
p.box(24,60,440,100,'thalion',"Thalion's binary (Ambermoon_intro, _extro)",["split into hunks at build time (amiga_programm.py);","the places of 1.20, moved to other versions","by amiga_places.py; nothing of it in the repository"],size=12)
p.line([(464,110),(494,110)])
p.box(496,60,440,100,'ours',"Bent at build time",["K1: hardware operands ($DFFxxx, $BFE001, ExecBase)","    onto our shadow block","K2: every write to BLTSIZE → trap #8","K3: a jmp into our routine at a bottleneck"],size=12)
p.line([(244,160),(244,186)]); p.line([(716,160),(716,186)])
p.box(24,188,912,96,'lib',"The Amiga as a block of memory",[],tsize=14)
cells=[("Amiga_register","custom chips $DFF000"),("Amiga_cia_a","CIA-A, the left button"),("Exec_basis, Gfx_basis","five library calls"),("K2_trap","the blitter in software")]
x=40
for a,b in cells:
    p.box(x,218,212,52,'ours',a,[b],size=12,tsize=13); x+=224
p.line([(480,284),(480,310)])
p.box(24,312,912,104,'ours',"Every VBL · Amiga_vbl (AMIGA_RAHMEN.S)",["Farben_schreiben: last frame's colours, only those that changed","Liste_lesen: copper list, BPLCON0, BPL1MOD, DIW → the state","Anzeige_nachfuehren: a target screen → point the Videl at it; else convert, or roll behind the beam","Zeiger_zeichnen: sprites 0/1 as the pointer · Mischer_vbl: the music · then Thalion's level-3 VBL"],size=12)
p.line([(244,416),(244,442)]); p.line([(716,416),(716,442)])
p.box(24,444,440,64,'machine',"Falcon",["Amiga planes converted to 8 planes, colours into","banks 0 and 1; target screens shown directly"],size=12)
p.box(496,444,440,64,'machine',"ST (fantasy_st/, intro_st/, extro_st/)",["the same cut, target screens in ST format,","16 colours a band, Timer B; K3 of its own"],size=12)
p.save(sys.argv[1])
