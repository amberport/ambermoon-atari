import sys; import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from svgkit import Pic
p=Pic(960,520,"Getting started: what the build needs, and what it makes")
p.text(24,74,"tools/paths.py asks, key by key:",13,bold=True,color='#222')
chain=[("1 · the environment","AMBER_DATEN, AMBER_URCODE …"),("2 · build.cfg","KEY=PATH, from the repository root up"),("3 · the default","ambermoon_gamedata/ next to it")]
y=86
for t,d in chain:
    p.box(24,y,300,50,'plain',t,[d],size=12,tsize=13); y+=58
    if y<250: p.line([(174,y-8),(174,y)])
p.box(24,268,300,184,'files',"Outside the repository",["AMBER_URCODE: Thalion's source","(fetched if missing)","AMBER_DATEN: your game files,","1.01, 1.07, 1.20, 1.21","AMBER_YMSNDH: Big Alec's YM, optional","AMBER_TOS: a TOS image for Hatari","AMBER_OBJDUMP: an m68k objdump"],size=12)
p.line([(324,360),(356,360)])
p.box(358,86,250,366,'ours',"sh tools/build_all.sh",["vasm 1.9a, vlink 0.17a","(fetched on Linux x86-64),","Python 3.9+, objdump,","a56 only for the DSP mixer","","one line per step,","everything else in","build/build.log;","the last line names","the build: version,","commit, game files"],size=12)
p.line([(608,270),(640,270)])
p.box(642,86,294,300,'hw',"ATARI/",["`AMBER.TOS        the loader`","`CREDITS.TXT      who did what`","`AMBFILES/`","`  ENGINE.TOS     Falcon`","`  ENGINEST.TOS   ST`","`  ENGINETT.TOS   TT`","`  FANTASY, INTRO, EXTRO`","`  FANTSYST, INTROST, EXTROST`","`  Thalion's files (8.3)`","`  SAVE.00 … SAVE.10, SAVES`","`  AMBER.INF      settings`","`  BUILD.TXT, STPAL.DAT`"],size=12)
p.line([(789,386),(789,412)])
p.box(642,414,294,38,'machine',None,["copy to the Falcon, ST or TT, start AMBER.TOS"],size=12,center=True)
p.text(24,486,"A build empties ATARI/ except *.INF and the other machines' programs: copy your save games away first.",12)
p.save(sys.argv[1])
