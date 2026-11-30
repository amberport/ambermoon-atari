import sys; import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from svgkit import Pic
p=Pic(960,408,"The tools in seven groups (tools/)")
G=[(24,"1 · Paths and build",'plain',["paths.py: where things lie","build_all.sh, build_falcon.sh, build_st.sh,","build_common.sh, build_engine.sh","einheiten_verbinden.py, doku_listen.py","make_packages.py, install.py"]),
(340,"2 · Build-time extracts",'am2cpu',["am2cpu_extract.py, am2cpu_code.py,","am2cpu_read.py, am2cpu_places.py,","text_labels.py, thalion_prepare.py,","amiga_programm.py, amiga_places.py,","fantasy_auszug.py, ym_extract.py …"]),
(656,"3 · Reading the game data",'files',["ambtool.py: containers, JH, LOB,","hunks, palettes, graphics","ambmap.py, ambchest.py, sa_auszug.py","save_editor/, ussref.py"])]
for x,t,k,l in G:
    p.box(x,60,280,124,k,t,l,size=12,tsize=13)
G2=[(24,"4 · Checks",'ours',["after every build: trap_pruefen.py,","register_pruefen.py, vars_pruefen.py,","platzhalter_pruefen.py","by hand: platzhalter_karte.py, vollprobe.py"]),
(340,"5 · Testing and measuring",'machine',["hatari/teste.sh, testpaket.py,","set_save_game.py","d3check_build.sh, frameclock_build.sh,","musik_messbau.sh, mess_auswerten.py …"]),
(656,"6 · The ST's own tools",'machine',["st_palettes.py + st_palettes.txt (D1)","palette_editor/ (the page)","farbreduktion.py, *_st_build.sh,","st_shot.py, st_rand/"])]
for x,t,k,l in G2:
    p.box(x,200,280,110,k,t,l,size=12,tsize=13)
p.box(24,326,280,64,'hw',"7 · On the Atari",["ambercfg/: AMBERCFG.PRG","bugreport/: BUGREPRT.TOS"],size=12,tsize=13)
p.box(340,326,596,64,'plain',None,["What tools write from Thalion's files goes into build/ and never","into the repository; the repository holds the tools and the places they read."],size=12,center=True)
p.save(sys.argv[1])
