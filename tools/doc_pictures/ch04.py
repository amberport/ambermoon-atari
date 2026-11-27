import sys; import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from svgkit import Pic
p=Pic(960,566,"The interface: 425 names, two translation units")
# units
p.box(24,60,400,150,'thalion','engine/spiel.s · the game unit',["MAIN.S, MAP/, COMBAT/, EVENTS.S,","INVENTOR.S, MAGIC.S, DISPLAY.S …","all of Thalion's files","but HULL/ and FAIRY.S"],size=12)
p.box(536,60,400,150,'lib','engine/engine.s · the library unit',[],size=12)
p.box(552,92,368,44,'thalion',None,["Thalion's HULL/: module stack, windows, text …"],size=12)
p.box(552,144,180,52,'ours',None,["our layer","engine/src/"],size=12,center=True)
p.box(740,144,180,52,'am2cpu',None,["pieces of AM2_CPU","build/am2cpu_*.i"],size=12,center=True)
p.line([(424,110),(534,110)]); p.line([(536,160),(426,160)])
p.text(480,102,"jsr Name",12,bold=True,anchor='middle')
p.text(480,180,"export lists",12,anchor='middle',color='#555')
p.text(480,196,"build/xdef_*.i",12,anchor='middle',color='#555',mono=True)
p.text(24,232,"tools/einheiten_verbinden.py stops the build on a name in both units or in neither. Across the units only jsr, never bsr;",12)
p.text(24,248,"vasm does not compute with a name from the other unit (#Name/2-1).",12)
p.hline(24,936,276,"name boundary: what Thalion's game uses but never defines (appendix B)")
# four kinds
kinds=[("Routines","72",["Put_unmasked_block, Draw_box,","Load_subfile, Claim_pointer,","Read_key, Set_fade"],"our layer, engine/src/","ours"),
("Data and variables","222",["Main_pal, Default_Mptr,","Status_icons, Gold_txt;","Mouse_X, VBL_counter …"],"from AM2_CPU at build time,\nText.amb at run time, or ours","am2cpu"),
("Constants and offsets","119",["Screen_depth (5), Pal_size (32),","Middle_Y, the offsets of","the module descriptor"],"tools/originalcode/vorspann.i","include"),
("Macros","12",["Get, Free (memory),","Push, Pop (stacks),","R_palette, R_range, R_end"],"tools/originalcode/vorspann.i","include")]
x=24
for t,n,ex,where,kind in kinds:
    p.box(x,300,216,110,kind,f"{t} · {n}",ex,size=12)
    p.line([(x+108,410),(x+108,432)])
    lines=where.split('\n')
    p.box(x,434,216,30+16*len(lines),'plain',None,lines,size=12,center=True)
    x+=232
p.text(24,528,"A name is a contract: registers in and out, what survives, data or code, structure length, macro behaviour.",12,color='#222')
p.text(24,546,"The linker checks only that the name exists; the call sites, and where they leave it open AM2_CPU, give the rest.",12,color='#222')
p.save(sys.argv[1])
