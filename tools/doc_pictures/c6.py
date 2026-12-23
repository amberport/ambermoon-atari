import sys; import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from svgkit import Pic
p=Pic(960,600,"Thirty-two colours on sixteen registers (the ST)")

# ---- A: one palette, its table, its 16 registers (made-up colours) ----
def ramp(a,b,n):
    return [tuple(round(a[k]+(b[k]-a[k])*i/max(n-1,1)) for k in range(3)) for i in range(n)]
col=[(0,0,0)]
col+=ramp((70,45,30),(150,105,70),5)       # 1-5 browns
col+=ramp((40,80,40),(140,190,100),7)      # 6-12 greens
col+=ramp((30,50,110),(120,160,220),6)     # 13-18 blues
col+=ramp((150,30,20),(240,120,60),3)      # 19-21 reds
col+=ramp((190,170,110),(240,225,180),4)   # 22-25 sand
col+=ramp((70,70,70),(220,220,220),6)      # 26-31 UI ramp
groups=[[0],[1,2],[3,4,5],[6,7],[8,9,10],[11,12],[13,14,15],[16,17,18],[19],[20,21],[22,23,24,25],
        [26],[27],[28],[29],[30,31]]
CW,X0,YN,YR=28.6,24,104,176
def cx(n): return X0+n*CW+CW/2
def hexc(c): return '#%02x%02x%02x'%c
def ink(c): return '#ffffff' if sum(c)<330 else '#222222'
p.text(24,74,"One palette: Thalion's colours 0–31, a table, 16 registers (colours made up)",13,bold=True,color='#222')
for r,g in enumerate(groups):
    m=tuple(round(sum(col[n][k] for n in g)/len(g)) for k in range(3))
    rx=sum(cx(n) for n in g)/len(g)
    for n in g:
        p.line([(cx(n),YN+22),(rx,YR)],arrow=False,color='#999',width=1)
    p.o.append(f'  <rect x="{rx-12}" y="{YR}" width="24" height="22" rx="3" fill="{hexc(m)}" stroke="#555"/>')
    p.text(rx,YR+15,f"{r}",10,color=ink(m),anchor='middle')
for n,c in enumerate(col):
    p.o.append(f'  <rect x="{X0+n*CW+1}" y="{YN}" width="{CW-2}" height="22" rx="3" fill="{hexc(c)}" stroke="#555"/>')
    p.text(cx(n),YN+15,f"{n}",10,color=ink(c),anchor='middle')
p.text(cx(0)-12,YN-8,"0",11,color='#555')
p.text(cx(1)-12,YN-8,"map colours 1–25: k-means into the free registers",11,color='#555')
p.text(cx(26)-12,YN-8,"UI ramp 26–31: grouped apart",11,color='#555')
p.text(24,YR+42,"Register 0 holds colour 0 alone, so 0 stays transparent; every other register takes the mean of its group,",12)
p.text(24,YR+58,"rounded to 4 bits per channel on the STE, 3 on the plain ST. The picture data keep Thalion's numbers.",12)

# ---- B: the screen, one set per area, Timer B between ----
YB=272
p.text(24,YB,"One screen: a set per area of the raster list, Timer B between them",13,bold=True,color='#222')
SX,SY,SW=24,YB+12,300
p.o.append(f'  <rect x="{SX}" y="{SY}" width="{SW}" height="52" fill="#dfe3ea" stroke="#666"/>')
p.text(SX+12,SY+22,"lines 0–36: portraits, status",12); p.text(SX+12,SY+40,"Main_pal → set A",12)
p.o.append(f'  <rect x="{SX}" y="{SY+52}" width="{SW}" height="104" fill="#d9ecd9" stroke="#666"/>')
p.text(SX+12,SY+82,"lines 37 …: the 2D map",12); p.text(SX+12,SY+100,"Current_pal → set B",12)
p.hline(SX,SX+SW,SY+52,"Timer B")
p.box(350,YB+12,280,156,'ours',"St_raster_int",["at the border, the 16 values of","the next area into the registers;","once per border and frame;","a border between two equal","sets drops out"],size=12)
p.box(656,YB+12,280,156,'note',"Gradients",["stay flat, except the sky of","3D cities: Sky_steps steps (8),","each a Timer B record that","rewrites only the sky's register"],size=12)
p.line([(SX+SW,SY+52),(348,SY+52)])

# ---- C: where a set comes from ----
YC=472
p.text(24,YC,"Where a set comes from",13,bold=True,color='#222')
Y=YC+12; H=84
p.box(24,Y,200,H,'thalion',"Thalion's palettes",["Palettes.amb, Main_pal,","Tactic_pal, Automap_pal,","combat palettes"],size=12)
p.box(250,Y,220,H,'ours',"st_palettes.py build",["groups as St_bauen, or","weighted; corrections from","st_palettes.txt (palette editor)"],size=12)
p.box(496,Y,180,H,'files',"STPAL.DAT",["every set, for STE","and ST; built, never","in the repository"],size=12)
p.box(702,Y,234,H,'ours',"At run time",["St_from_file finds the set;","else St_bauen (about 1 s);","a fade scales the registers"],size=12)
for x in (224,470,676):
    p.line([(x,Y+H//2),(x+24,Y+H//2)])
p.legend(24,582,[('thalion',"Thalion's data"),('ours','ours'),('files','built, outside the repository'),('note','where the ST does less')])
p.save(sys.argv[1])
