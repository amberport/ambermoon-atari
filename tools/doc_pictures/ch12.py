import sys; import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from svgkit import Pic
INK,INK2,MUTED,GRID,S1='#0b0b0b','#52514e','#898781','#e1e0d9','#2a78d6'
p=Pic(960,470,"VBL per frame at the same place (cellar A, standing; fewer is faster)")
def chart(y0,rows,vmax,title,note):
    p.text(24,y0,title,13,bold=True,color='#222')
    X0,W=250,560; sc=W/vmax
    top=y0+16; bh=22; gap=12
    n=len(rows); h=n*(bh+gap)
    for v in range(0,vmax+1,2):
        x=X0+v*sc
        p.o.append(f'  <line x1="{x}" y1="{top-4}" x2="{x}" y2="{top+h}" stroke="{GRID}" stroke-width="1"/>')
        p.text(x,top+h+16,str(v),11,color=MUTED,anchor='middle')
    for i,(lab,v,extra) in enumerate(rows):
        y=top+i*(bh+gap)
        w=v*sc
        p.o.append(f'  <path d="M{X0},{y} h{w-4} a4,4 0 0 1 4,4 v{bh-8} a4,4 0 0 1 -4,4 h{-(w-4)} z" fill="{S1}"/>')
        p.text(X0-10,y+16,lab,12,color=INK,anchor='end')
        lbl=f"{v:g}"
        if extra:
            x2=X0+extra*sc
            p.o.append(f'  <line x1="{X0+w}" y1="{y+bh/2}" x2="{x2}" y2="{y+bh/2}" stroke="{INK2}" stroke-width="2"/>')
            p.o.append(f'  <line x1="{x2}" y1="{y+5}" x2="{x2}" y2="{y+bh-5}" stroke="{INK2}" stroke-width="2"/>')
            p.text(x2+8,y+16,f"{v:g}; {extra:.1f} in a second run",12,color=INK2)
        else:
            p.text(X0+w+8,y+16,lbl,12,color=INK2)
    notes=note if isinstance(note,tuple) else (note,)
    for k,line in enumerate(notes):
        p.text(X0,top+h+34+16*k,line,11,color=MUTED)
    return top+h+50+16*(len(notes)-1)
y=chart(76,[("A500 (FS-UAE, cycle exact)",12.7,None),("STE 8 MHz",11.8,None),("Falcon 030, floor and ceiling on",8.15,9.0),("Falcon 030, floor and ceiling off",5.2,None),("CT60",1,None)],14,
 "The machines side by side",("hardware; STE and Falcon with D8, D12, D13; the A500 draws no textured floor",
 "the STE runs Thalion's processor versions (AM2_CPU, for Amigas with fast RAM) on a 68000; the A500 draws walls with the blitter"))
chart(y+10,[("Falcon 030, Thalion's renderer",10.30,None),("Falcon 030, our renderer",8.08,None)],14,
 "Our renderer against Thalion's (D3_THALION), the same build","hardware, frame clock; floor and ceiling 3.11 → 2.32, objects 1.49 → 0.50, walls 1.92 → 1.65 VBL")
p.save(sys.argv[1])
