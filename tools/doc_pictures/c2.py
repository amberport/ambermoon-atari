import sys; import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from svgkit import Pic, K
p=Pic(960,540,"The copper becomes colour banks (2D map screen)")
# screen mock
p.text(24,74,"screen lines",13,bold=True,color='#222')
X,Y,W=24,84,260
p.o.append(f'  <rect x="{X}" y="{Y}" width="{W}" height="56" fill="#dfe3ea" stroke="#666"/>')
for i in range(12):
    g=200-i*8
    p.o.append(f'  <rect x="{X+4}" y="{Y+4+i*4}" width="18" height="4" fill="rgb({g},{g-30},{g-60})"/>')
p.text(X+30,Y+20,"0–36: portraits, status",12); p.text(X+30,Y+40,"Main_pal; colour 25 a",12); p.text(X+30,Y+54,"gradient in lines 1–35",11)
p.o.append(f'  <rect x="{X}" y="{Y+56}" width="{W}" height="150" fill="#d9ecd9" stroke="#666"/>')
p.text(X+12,Y+100,"37 …: the 2D map",12); p.text(X+12,Y+118,"Current_pal",12)
# raster list
p.box(310,84,300,120,'thalion',"Thalion's raster list (Map_RL)",["`R_palette 0,Main_pal`","`R_range 1,25,35,Portrait_range`","`R_palette Middle_Y+1,Current_pal`","`R_end`"],size=12)
p.text(310,226,"read through the module stack: the top",12); p.text(310,242,"module's list, else the one below",12)
# banks bar
BX,BY=650,84
banks=[("bank 0 · 0–31","2nd R_palette: Current_pal",'ours'),("bank 1 · 32–63","3rd R_palette (combat: Tactic_pal)",'ours'),("bank 2 · 64–95","1st R_palette: Main_pal",'ours'),("banks 3–7 · 96–255","gradient slots, one register a line",'am2cpu')]
yy=BY
for t,d,k in banks:
    h=44 if not t.startswith('banks') else 70
    p.box(BX,yy,286,h,k,t,[d],size=12,tsize=13)
    yy+=h+6
p.text(BX,BY-10,"256 Videl registers",13,bold=True,color='#222')
p.line([(610,118),(622,118),(622,206),(648,206)])
p.line([(610,135),(632,135),(632,269),(648,269)])
p.line([(610,152),(616,152),(616,104),(648,104)])
# the pixel
p.box(24,300,586,92,'note','A pixel holds its bank',["planes 0–4: Thalion's colour; planes 5–7: the bank of its line (C1).","The bank follows the place of the R_palette in the list, never what a bank holds,","so a pixel keeps its meaning however the banks are refilled by fades."],size=12)
# comparison
p.text(24,424,"Three machines, one raster list",15,bold=True,color='#222')
p.box(24,436,290,84,'thalion','Amiga · in time',["the copper rewrites 32 registers","at each border, for free"],size=12)
p.box(334,436,290,84,'machine','Falcon · in space',["256 registers, 8 banks;","no interrupt (RASTER_RAUM)"],size=12)
p.box(644,436,292,84,'machine','ST · in time',["Timer B reloads the 16 registers","at each border; gradients flat but the","sky of 3D cities (chapter 6)"],size=12)
p.save(sys.argv[1])
