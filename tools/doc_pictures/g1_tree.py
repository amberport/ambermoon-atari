"""G1: which module opens which.  Every caller by name: appendix D."""
import sys
from svgkit import Pic

G, L = "thalion", "am2cpu"      # global, local
SCREENS = [
    ("The player's buttons, keys and portraits", None, None, None),
    ("Inv1_Mod, Inv2_Mod", "each replaces the other", G,
     ["Inv2_, Inv2B_ItemSelect", "Move_item", "ItemView1 → ItemView2", "TIVS", "InputNr"]),
    ("Camp_Mod", "", G, ["SpSelW", "Lay3_ItemSelect"]),
    ("SpSelW_Mod", "map, camp; then the spell:", L,
     ["MemberSel", "Inv2B_ItemSelect", "Minimap", "MagicCompass", "MusSelW", "*Automap"]),
    ("BattleOrder_Mod", "", G, ["BOPosSel"]),
    ("Automap_Mod", "", G, []),
    ("Options_Mod", "also in combat", G, ["OptionsW", "LoadSelW, SaveSelW"]),
    ("Dialogue_Mod", "people, party members", G,
     ["*Dialogue2", "WSelW", "Lay3_ItemSelect", "InputNr"]),
    ("Events of the map", None, None, None),
    ("Door_Mod, ClosedChest_Mod", "", L, ["Lay3_ItemSelect", "OpenedChest (replaces the closed one)"]),
    ("OpenedChest_Mod", "", L, ["Move_LAY3_item", "Lay3_ItemSelect", "ItemView1", "TIVS", "InputNr"]),
    ("RiddleM_Mod", "", L, ["WSelW"]),
    ("ShowPicTxt_Mod", "", L, []),
    ("Nine places", "trainer, healer, merchants …", L,
     ["Lay3_, Merchant_ItemSelect", "BSReq", "ItemView1", "TIVS", "InputNr"]),
    ("Combat_Mod", "event, or a monster arrives", L,
     ["TacticSel", "SpSelW", "*CombatDisplay", "MonKnow", "Apres → TIVS, InputNr"]),
    ("The map waits for the mouse", None, None, None),
    ("Eye_, Hand_, Mouth_, Action2D", "2D: pick a square", L, []),
    ("Mousemove_3D_Mod", "while the button is held", G, []),
]


def height(sub):
    return 42 if sub else 30


total = 66 + sum(24 if k is None else height(s) + 6 for _, s, k, _ in SCREENS)
p = Pic(960, total + 100, "Which module opens which")
y, spine = 66, []
for title, sub, kind, children in SCREENS:
    if kind is None:
        p.text(214, y + 14, title, 13, bold=True)
        y += 24
        continue
    h = height(sub)
    p.box(214, y, 224, h, kind, title, [sub] if sub else [], size=11, tsize=12)
    middle = y + h / 2
    spine.append(middle)
    x = 462
    for child in children:
        own = G if child.startswith("*") else L
        child = child.lstrip("*")
        w = int(len(child) * 5.8 + 16)
        p.box(x, middle - 12, w, 24, own)
        p.text(x + w / 2, middle + 4, child, 11, anchor="middle")
        x += w + 6
    if children:
        p.line([(438, middle), (460, middle)])
    y += h + 6

map_y = 330
p.box(24, 66, 148, 42, L, "Chared_Mod", ["a new game only"], size=11, tsize=12)
p.line([(98, map_y), (98, 110)], arrow=False, dash=True)
p.box(24, map_y, 148, 42, G, "One of four maps", ["C2, W2, C3, D3Map"], size=11, tsize=12)
p.line([(172, map_y + 21), (192, map_y + 21)], arrow=False)
p.line([(192, spine[0]), (192, spine[-1])], arrow=False)
for middle in spine:
    p.line([(192, middle), (212, middle)])

p.box(24, y + 10, 912, 46, "files", "From anywhere",
      ["TxtW (text), Req (yes or no), InputNr (how many), Input (typing), Wait_4_user, Continuous (a button is held down), GameOver"],
      tsize=13)
p.legend(24, y + 70, [(G, "global"), (L, "local (the descriptor's flag)")])
p.text(330, y + 83, "Most names without _Mod. Every caller of every module: appendix D.")
p.save(sys.argv[1])
