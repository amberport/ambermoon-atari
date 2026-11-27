import sys; import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from svgkit import Pic
p=Pic(960,600,"One 3D frame: Thalion decides what, our renderer draws")
p.text(24,74,"Thalion's MAP/3D_MAP.S, unchanged",13,bold=True,color='#222')
p.text(500,74,"what draws it",13,bold=True,color='#222')
steps=[("M3_DisUpd: Draw_floor, Draw_ceiling (68020 path)","ours (D9): wait in a slot until the walls are known",'ours'),
("Draw_horizon, if the map has one","Insert_horizon, Thalion's from AM2_CPU",'am2cpu'),
("Draw_dungeon: Rotate_points → rotate_y","ours: Rotate_grid (D13), bound by D3_bind",'ours'),
("Insert_NPCs, Get_faces, Quicksort","ours: Sort_faces (D13), stable merge sort",'ours'),
("Draw_faces pass 1 and 2: walls","ours: put_dpoly, Wall_columns (D8; D10 coarse)",'ours'),
("Draw_faces: objects","ours: draw_zoomshape (D12)",'ours'),
("Show_MOVEP_screen","ours (D3_SUP.S): frame end, buffer to the screen",'ours'),
("Clear_1plane_block, Draw_stars","ours: clear plane 4; Thalion's stars",'ours')]
y=86
for t,w,k in steps:
    p.box(24,y,410,34,'thalion',None,[t],size=12)
    p.line([(434,y+17),(494,y+17)])
    p.box(496,y,440,34,k,None,[w],size=12)
    y+=42
# floor deferred arrow
p.line([(936,103),(950,103),(950,271),(938,271)],dash=True)
# buffer
p.box(24,436,300,96,'plain',"The 3D buffer",["144 × 144, 4 planes, MOVEP format","(4 bytes per 8 pixels); stars on","plane 4, straight onto the screen"],size=12)
p.line([(324,484),(356,484)])
p.box(358,436,280,96,'machine',"Falcon",["8 planes: bank 0, gradient","slots for the sky (R_range);","plane words built in registers"],size=12)
p.box(656,436,280,96,'machine',"ST",["walls from the renderer's forms,","else the colour copies, else the","frame mapped by St_movep_schirm"],size=12)
p.text(24,560,"Each of our routines starts with D3_ENTRY and can take Thalion's way (D3_THALION); D3CHECK draws every frame both ways",12)
p.text(24,578,"and compares the buffers. A frame starts at the first call into the renderer after a show (D3_begin, D3_FRAME.S).",12)
p.save(sys.argv[1])
