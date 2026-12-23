import sys; import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from svgkit import Pic
p=Pic(960,560,"Release packages: make_packages.py here, install.py on the player's PC")
p.text(24,74,"on our side",13,bold=True,color='#222')
p.box(24,84,216,74,'ours',"release checkout",["one commit, cloned clean;","BUILD.TXT names it"],size=12,tsize=13)
p.box(272,84,216,74,'machine',"build_all.sh per language",["no build.cfg, no YM SNDH, no test","builds; grouped by version"],size=12,tsize=13)
p.box(520,84,416,74,'plain',"the zip: one per version",["README.TXT, PACKAGE.TXT, install.py, tools/,","ATARI/ (programs), languages/<code>/ (intro, extro)"],size=12,tsize=13)
p.line([(240,121),(270,121)]); p.line([(488,121),(518,121)])
p.box(520,172,416,58,'note',"self-test",["unpack, run install.py once per language:","the result must equal its build byte for byte"],size=12,tsize=13)
p.line([(728,158),(728,170)])
p.text(24,262,"on the player's PC: python3 install.py GAME_FILES [--ym FILE] [--saves OLD_ATARI]",13,bold=True,color='#222')
p.text(24,282,"every check first, then the copies: a FAIL changes nothing",12,color='#b04a3a')
steps=[("1 · Programs","BUILD.TXT there;","engines → machines"),
("2 · Game files","folder, zip, ADF/DMS/IPF;","1.0x: thalion_prepare"),
("3 · Version","PACKAGE.TXT: version, AM2_CPU,","language → its intro, extro"),
("4 · Names","game_names.py: Amiga","names → 8.3, SAVE.nn")]
x=24
for t,a,b in steps:
    p.box(x,296,216,70,'ours',t,[a,b],size=12,tsize=13); x+=232
for xx in (240,472,704): p.line([(xx,331),(xx+14,331)])
steps2=[("5 · YM music","--ym, or *.snd/*.sndh naming","Ambermoon → ym_extract.py"),
("6 · Your files","--saves; a backup to","saves-DATE-TIME first"),
("7 · Copy","into ATARI/AMBFILES/",""),
("Report","ok, missing, kept, new, taken,","backup, FAIL; what you have")]
x=24
for t,a,b in steps2:
    p.box(x,388,216,70,'ours',t,[a,b] if b else [a],size=12,tsize=13); x+=232
for xx in (240,472,704): p.line([(xx,423),(xx+14,423)])
p.line([(832,366),(832,376),(132,376),(132,386)])
p.box(24,480,912,52,'hw',"ATARI/ · copy it to the Atari and start AMBER.TOS",["the programs of the package, the game files under 8.3 names, MUSIK_YM.BIN if the SNDH was found, the save games"],size=12,tsize=12)
p.line([(596,458),(596,478)])
p.save(sys.argv[1])
