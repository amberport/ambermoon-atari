import sys; import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from svgkit import Pic
p=Pic(960,634,"Our layer, file by file (engine/src/)")
def grp(x,y,w,title,rows,kind='ours'):
    h=34+len(rows)*18
    p.box(x,y,w,h,kind,title,[],tsize=14)
    yy=y+40
    off=max(len(f) for f,d in rows)*7.6+18
    for f,d in rows:
        p.text(x+12,yy,f,12,bold=True,color='#222'); p.text(x+12+off,yy,d,12)
        yy+=18
    return y+h
# drawing column with machine split
p.box(24,60,440,330,'lib','Drawing, screens, colours',[],tsize=14)
p.box(40,92,408,96,'ours','HULL/LIBRARY.S · shared',["Thalion's names and contracts: Put_*_block, Draw_box,","Get_block, Switch_screens, the tile path, the pointer,","the VBL; calls the machine part by neutral names:","Zeilenfarbe, Quelle_aufweiten, Box_fuellen, Masked_icon …"],size=12)
p.line([(140,188),(140,214)]); p.line([(348,188),(348,214)])
p.box(40,216,200,110,'machine','Falcon and TT part',["FALCON_LIB.S: colour banks,","eight planes, the tile cache;","FALCON.S or TT.S: screen;","RASTER.S: banks, gradients"],size=12)
p.box(248,216,200,110,'machine','ST part',["ST_LIB.S: 16 registers,","Timer B, the ST's caches,","the blitter fill;","ST.S: screen, STE detection"],size=12)
p.text(40,350,"beside Thalion's HULL/: FADE_SUP.S (Set_fade), AREAS.S (PA, MA,",12)
p.text(40,368,"pointer stacks), EFFECTS_SUP.S, CONTROLS_SUP.S (buttons)",12)
# right groups
y=grp(488,60,448,"Frame",[("MAIN.S","start, Restart_game, Main_loop, exits"),("START_PAGE.S","the start page, START.TXT"),("FALCON_OFF.S","constants, a5 variables, TOS macros"),("shared/SETTINGS.S","AMBER.INF")])
y=grp(488,y+12,448,"Memory, files, save games",[("MEMORY.S","handles, kept blocks, the cache rule"),("FILES_SUP.S","containers, JH, LOB, Load_subfile"),("SPIELSTAND.S","save games"),("WORDS_SUP.S","texts from Text.amb"),("INVENTOR_SUP.S","the item table")])
y=grp(488,y+12,448,"Input",[("VARIOUS_SUP.S","Read_key, mouse events")])
y2=grp(24,410,440,"3D and combat (one renderer, every machine)",[("D3_FRAME.S","frame start and end, rules, D3CHECK"),("D3_WALLS.S","put_dpoly, walls (D8, D10)"),("D3_ZOOM.S","draw_zoomshape, objects (D12)"),("D3_FLOOR.S","floor, ceiling (D9, Falcon, TT)"),("D3_GEOM.S","rotation, sort (D13)"),("D3_TEX.S","wall forms (ST)"),("D3_SUP.S","the 3D buffer onto the screen"),("COMBAT_SUP.S","the combat zoom")])
y=grp(488,y+12,448,"Music",[("MUSIK_SUP.S","below Thalion's player: Paula shadow"),("musik/MISCHER.S","the mixer, CPU or DSP"),("musik/MUSIK_DSP.A56","the mixer on the DSP56001"),("MUSIK_YM.S","Music_routine: Thalion's or YM")])
y=grp(488,y+12,448,"Small and diagnostic",[("STARTMENUE.S","start menu (D4)"),("DIAGNOSE_SUP.S","diagnostic screen"),("AM2_CPU_STUBS.S","placeholders (none)")])
p.legend(24,604,[('ours','shared by all machines'),('machine','machine part only')])
p.save(sys.argv[1])
