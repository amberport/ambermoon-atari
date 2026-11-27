import sys; import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from svgkit import Pic
p=Pic(960,566,"One call of Load_subfile, from two numbers to plain data")
p.box(24,60,220,96,'thalion',"Thalion's code",["`moveq #Chest_data_file,d1`","`jsr Load_subfile`","d0 = entry, d1 = file"],size=12)
p.line([(244,108),(276,108)])
p.box(278,60,220,96,'ours',"Reallocate_memory",["MEMORY.S: an entry in use","or kept from before comes","back without reading"],size=12)
p.line([(498,108),(530,108)])
p.text(514,100,"else",11,anchor='middle',color='#555')
p.box(532,60,404,96,'ours',"Which file · FILES_SUP.S",["Teildatei_waehlen: parts 1–3 of maps, texts, tiles,","3D files, chosen by Map_nr (as AM2_CPU does)","Datei_name: number → 8.3 name, AMBFILES\\ in front"],size=12)
p.line([(734,156),(734,186)])
# container
p.box(24,188,912,120,'files',"The container on disk · read with Eintrag_lesen",[],tsize=14)
cells=[("id","id",50),("n","entries",40),("len 1","",56),("len 2","",56),("…","",30),("entry 1","",140),("entry 2","",140),("…","",40)]
x=40
for t,d,w in cells:
    p.o.append(f'  <rect x="{x}" y="226" width="{w}" height="30" fill="#ffffff" stroke="#8a5bb0"/>')
    p.text(x+w/2,246,t,12,anchor='middle',mono=True)
    x+=w
p.text(40,278,"open, read the head and the lengths up to the entry, Fseek to it, read only it, close.",12)
p.text(40,296,"The entry's place is the sum of the lengths before it; its JH key is its number.",12)
p.text(620,246,"one file, many numbered entries",12,color='#555')
p.line([(480,308),(480,334)])
# by id
ids=[("AMNC","the whole entry JH-encrypted","files"),("AMNP","pack head in clear, rest JH","files"),("AMPC","pack head, not encrypted","files"),("AMBR","raw, fixed size (written back)","files")]
x=24
for t,d,k in ids:
    p.box(x,336,216,58,k,t,[d],size=12,tsize=13)
    x+=232
p.line([(132,394),(132,420)]); p.line([(364,394),(364,420)]); p.line([(596,394),(596,420)])
p.box(24,422,440,64,'thalion',"Crypt_block · HULL/VARIOUS.S",["XOR each word with the key, key = key × 17 + 87;","an odd last byte with the next key's high byte"],size=12)
p.line([(464,454),(496,454)])
p.box(498,422,438,64,'am2cpu',"Packkopf_aufloesen → Lob_core",["packed (1,\"LOB\",size,length): unpacked into a new","block by Thalion's loop from AM2_CPU; else head dropped"],size=12)
p.line([(716,486),(716,508)])
p.box(498,510,438,40,'ours',None,["→ d0 = a memory handle; Claim_pointer gives the address"],size=12)
p.save(sys.argv[1])
