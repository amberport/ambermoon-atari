"""G1: the module stack in one moment, and the calls that hold it."""
import sys
from svgkit import Pic

p = Pic(960, 502, "The module stack: an item window in the inventory, opened from a chest")
p.text(24, 70, "The stack; Module_Sp points to the top", 14, bold=True)
SLOTS = [
    ("4", "ItemView1_Mod", "local", "am2cpu", "raster list: none, so slot 3's applies"),
    ("3", "Inv2_Mod", "global, made local", "am2cpu", "Inv_RL: the palettes on the screen now"),
    ("2", "OpenedChest_Mod", "local", "am2cpu", "Main_RL"),
    ("1", "D3Map_Mod", "global", "thalion", "Map_RL"),
    ("0", "Default_module", "never popped", "lib", "Main_RL"),
]
y = 84
for number, name, kind, colour, raster in SLOTS:
    p.box(56, y, 330, 58, colour, name, [raster])
    p.text(34, y + 34, number, 14, bold=True, anchor="middle")
    p.text(374, y + 20, kind, 12, anchor="end")
    y += 68

p.text(460, 70, "The calls", 14, bold=True)
p.box(460, 84, 476, 330, "ours", "Main_loop (ours, MAIN.S)",
      ["draws and asks the top module, for ever; the map's Push_Module has returned"], size=11, tsize=13)
p.box(476, 136, 448, 266, "thalion", "Push_Module(OpenedChest_Mod): loop 1",
      ["called by the chest event; the event chain waits here"], size=11, tsize=13)
p.box(492, 188, 420, 202, "thalion", "Push_Module(Inv2_Mod): loop 2",
      ["called by Member_right, a click on a portrait or a key"], size=11, tsize=13)
p.box(508, 240, 392, 138, "thalion", "Push_Module(ItemView1_Mod): loop 3",
      ["called by View_item"], size=11, tsize=13)
p.box(524, 292, 360, 74, "plain", None,
      ["running now, for slot 4 only:",
       "Update_display, Handle_input, Switch_screens;",
       "its VblQ every 1/50 s, its ScrQ after every frame"])
p.line([(524, 329), (424, 329), (424, 113), (388, 113)])

p.text(24, 446, "A local module is a call: Push_Module comes back when the module has been popped. A global one is a change of screen: Push_Module comes")
p.text(24, 463, "back at once. Above a local module every module is local, whatever its descriptor says, so the loops below keep their order.")
p.legend(24, 476, [("thalion", "global; Thalion's code"), ("am2cpu", "local: a slot with a loop of its own"),
                   ("ours", "ours"), ("lib", "the bottom")])
p.save(sys.argv[1])
