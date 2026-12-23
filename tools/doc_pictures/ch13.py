import sys; import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from svgkit import Pic, K
p=Pic(960,520,"Deviations D1–D17: where, when, from which goal")
G={1:'thalion',2:'files',12:'am2cpu'}
cols=[("at build time",210),("at run time",580)]
rows=[("Library and 2D",[("D2","AM2_CPU pieces taken",12,0),("D4","own start menu",12,1),("D11","Timer capped",1,1)]),
("Thalion's game files",[("D16","40 bug fixes, in copies",1,0)]),
("Combat",[("D15","pace: 25 frames/s",1,1),("D17","ST: late step undrawn",1,1)]),
("3D renderer",[("D8","walls: column loop",1,1),("D9","floor, ceiling (Falcon)",1,1),("D10","coarse walls, a switch",1,1),("D12","objects",1,1),("D13","rotation, sort",1,1)]),
("Files and versions",[("D7","1.0x: Text, Objects, buttons",2,0)]),
("ST colours",[("D1","STPAL.DAT, 65 palettes",2,0)]),
("Music",[("D6","YM block from the SNDH",12,0),("D6","Big Alec's player",12,1)]),
("Intro, extro, fantasy",[("D3","split, K1, K2, graphics",12,0),("D3","K3: our routines",12,1),("D14","ST: 200-line window",1,1)])]
p.text(cols[0][1],74,cols[0][0],13,bold=True,color='#222'); p.text(cols[1][1],74,cols[1][0],13,bold=True,color='#222')
y=86
for name,items in rows:
    n0=sum(1 for i in items if i[3]==0); n1=len(items)-n0
    rowsneeded=max((n0+1)//2 if False else n0, (n1+1)//2)
    h=max(1,max(n0,(n1+1)//2))*34+14
    p.o.append(f'  <rect x="24" y="{y}" width="912" height="{h}" rx="6" fill="#fafafa" stroke="#ddd"/>')
    p.text(36,y+24,name,13,bold=True,color='#222')
    c0=c1=0
    for d,t,g,col in items:
        f,s=K[G[g]]
        if col==0:
            x=cols[0][1]; yy=y+8+c0*34; c0+=1
        else:
            x=cols[1][1]+(c1%2)*180; yy=y+8+(c1//2)*34; c1+=1
        w=170 if col==1 else 350
        p.o.append(f'  <rect x="{x}" y="{yy}" width="{w}" height="28" rx="5" fill="{f}" stroke="{s}"/>')
        p.text(x+8,yy+19,d,12,bold=True,color='#222'); p.text(x+44,yy+19,t,12)
    y+=h+6
p.h=y+50
p.legend(24,y+14,[('thalion','goal 1: Thalion\'s code taken unchanged'),('files','goal 2: game files read at run time'),('am2cpu','both goals')])
p.save(sys.argv[1])
