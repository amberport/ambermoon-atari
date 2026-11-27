import sys; import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from svgkit import Pic
p=Pic(960,616,"Entry points and flow of ENGINE.TOS")
# start column
p.box(24,60,300,262,'ours','start · MAIN.S',[
 "command line of the loader:",
 "'P' start page only, '0' continue,",
 "'1' new quest, '-' start menu, empty = alone",
 "own stack, supervisor, etv_term → Notausgang",
 "Ordner_suchen, Einstellungen_lesen (AMBER.INF)",
 "Start_page (also AMBFILES\\START.TXT)",
 "library data: Objects.amb, buttons,",
 "Text.amb, Keymap",
 "Check_game_files",
 "Open_screen, Raster_install, Musik_install,",
 "Mouse_install",
 "no choice: Startmenue (D4)",
],size=12)
p.line([(324,300),(346,300),(346,370),(368,370)])
# restart
p.box(370,330,280,96,'ours','Restart_game · MAIN.S',["also entered by Thalion's Load_game","Set_music(0), memory cleared","stacks reset: PA, module, tree, scroll bar"])
p.line([(510,330),(510,296)])
p.box(370,254,280,42,'thalion',"Thalion's Init_program",[],center=True)
p.line([(510,254),(510,232)])
# main loop
p.box(370,60,280,172,'lib','Main_loop · MAIN.S',[],)
p.box(386,92,248,36,'thalion',None,["Thalion's Update_display: modules draw"],center=True)
p.box(386,136,248,36,'thalion',None,["Thalion's Handle_input: .Mev / .Kev"],center=True)
p.box(386,180,248,40,'ours',None,["Switch_screens: HDOBs, pointer,","swap, wait, Thalion's ScrQ_handler"],size=11,center=True)
p.line([(634,200),(644,200),(644,110),(636,110)])
# VBL
p.box(680,60,256,214,'ours','Every VBL',[
 "Raster_vbl · RASTER.S",
 "(ST: registers, Timer B armed)",
 "Bibliothek_vbl · LIBRARY.S:",
 "· VBL_counter + 1",
 "· Basis_setzen (video base)",
 "· Maus_vbl: Button_state, one event",
 "· Zeiger_vbl: the pointer",
 "· Thalion's VblQ_handler",
 "· Timer capped (D11)",
 "· Musik_vbl",
],size=12)
p.box(680,290,256,74,'thalion',"Module stack · HULL/MODULE_C.S",["which palette in which line,","whose queues run in the VBL"],size=12)
p.line([(680,327),(660,327),(660,150),(652,150)],arrow=False,dash=True)
# exits
p.text(24,458,"Leaving",15,bold=True,color='#222')
p.box(24,470,440,96,'ours','Exit_program · MAIN.S',["Thalion jumps there from any depth: music, raster,","mouse, screen removed, cache register restored,","Pterm(Return_value); −5000…−5002 = game completed"],size=12)
p.box(484,470,452,96,'ours','Notausgang · MAIN.S, in etv_term',["called by GEMDOS on every Pterm, also after a crash:","the same removal steps, each with a flag,","so VBL, mouse vector and Timer B never point","into freed memory"],size=12)
p.legend(24,584,[('thalion',"Thalion's code, unchanged"),('ours','our layer'),('lib','our loop around Thalion\'s calls')])
p.save(sys.argv[1])
