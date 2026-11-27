import sys; import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from svgkit import Pic, K
p=Pic(960,540,"Five planes on eight: one pixel, drawn, saved, restored")
def bits(x,y,vals,labels,colors,title):
    p.text(x,y-10,title,13,bold=True,color='#222')
    for i,(v,l,c) in enumerate(zip(vals,labels,colors)):
        yy=y+(len(vals)-1-i)*26
        f,s=K[c]
        p.o.append(f'  <rect x="{x}" y="{yy}" width="34" height="22" rx="3" fill="{f}" stroke="{s}"/>')
        p.text(x+17,yy+16,v,14,bold=True,color='#222',anchor='middle')
        p.text(x+44,yy+16,l,12)
# source
bits(40,92,['1','1','0'],['plane 0','plane 1','plane 2'],['thalion']*3,"Thalion's source")
p.text(40,190,"an interface layout,",12); p.text(40,206,"three planes: value 3",12)
p.text(40,226,"d5 = 3 (planes of the source)",12,mono=True); p.text(40,244,"d4 = 24 (colour offset)",12,mono=True)
p.line([(200,140),(300,140)])
p.text(250,128,"draw",12,bold=True,anchor='middle')
# screen pixel
vals=['1','1','0','1','1','0','1','0']
labels=['plane 0','plane 1','plane 2','plane 3 ← d4','plane 4 ← d4','plane 5','plane 6','plane 7']
cols=['thalion']*3+['include']*2+['machine']*3
bits(310,92,vals,labels,cols,"Falcon screen, line 50")
p.line([(430,94),(440,94),(440,164),(430,164)],arrow=False)
p.text(448,134,'bank',12,bold=True)
p.text(310,320,"planes 0–4: colour 27 (3 + 24)",12); p.text(310,338,"planes 5–7: bank 2, from the line",12)
p.text(310,356,"Videl register 2 × 32 + 27 = 91",12,bold=True,color='#222')
# rule box
p.box(560,60,376,150,'note','The rule of every drawing routine',["`colour = bank of the line`","`       + bits of d4 from plane d5 up`","`       + source value`","but a source value of 0 stays 0 (transparent)","Screen_depth stays 5: Thalion's code never","sees the three bank planes"],size=12)
# round trip
p.box(560,226,376,130,'plain','The round trip',["`draw     value 27, line 50 → 27 + bank 2`","`save     Get_block, d5 = 5 → 27, no bank`","`restore  line 50 again    → 27 + bank 2`","Lossless only because every routine keeps the rule."],size=12)
# tile cache
p.text(24,400,"Speed: the tile cache (Kachel_holen, FALCON_LIB.S)",15,bold=True,color='#222')
p.box(24,416,250,74,'thalion',"Thalion's tile",["16 × 16, five planes, Amiga layout,","stays as loaded"],size=12)
p.line([(274,453),(316,453)])
p.box(318,416,300,74,'ours',"widened once",["key: address, colour, planes; valid only","while the source bytes are the same"],size=12)
p.line([(618,453),(660,453)])
p.box(662,416,274,74,'machine',"copied every frame",["about 200 tiles a frame on the 2D","map; 456 KB, 1024 places"],size=12)
p.legend(24,508,[('thalion',"Thalion's data"),('include','from d4'),('machine','Falcon only'),('ours','our layer')])
p.save(sys.argv[1])
