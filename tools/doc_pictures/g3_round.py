"""G3: one round of a combat, and one blow in it."""
import sys
from svgkit import Pic

p = Pic(960, 690, "One round, and one blow in it")

p.text(24, 70, "The round", 14, bold=True)
STEPS = [
    ("The player's orders", "one per member, in any order; then OK", "thalion"),
    ("The monsters' orders", "each decides now, before anyone acts", "am2cpu"),
    ("Orders nobody gave", "asleep: none; panic: run; mad: anything", "am2cpu"),
    ("One list, by speed", "party and monsters together, fastest first", "lib"),
]
y = 84
for i, (title, line, colour) in enumerate(STEPS):
    p.box(24, y, 330, 50, colour, title, [line], size=11, tsize=13)
    if i:
        p.line([(189, y - 16), (189, y - 3)])
    y += 66
p.line([(189, y - 16), (189, y - 3)])
p.box(24, y, 330, 180, "ours", "For each in the list", [], tsize=13)
for i, (a, b) in enumerate([("still able to do it?", "if not, the order is lost"),
                            ("do it", "the routine of the order, with its animation"),
                            ("who is out of control now?", "dead, asleep, fled ..."),
                            ("one side gone?", "the combat ends here, in mid-round")]):
    yy = y + 32 + i * 36
    p.box(36, yy, 306, 31, "plain")
    p.text(44, yy + 13, a, 11, bold=True)
    p.text(44, yy + 26, b, 10, color="#666")
p.line([(189, y + 180), (189, y + 193)])
p.box(24, y + 196, 330, 50, "lib", "After the last", ["new leader; the monsters may advance"], size=11, tsize=13)
bottom = y + 221
p.line([(354, bottom), (380, bottom), (380, 109), (358, 109)])

p.text(430, 70, "One blow, close or from afar", 14, bold=True)
p.text(712, 70, "it ends here with", 12, color="#666")
ASK = [
    ("someone on the square?", "\"Missed\"", "lib"),
    ("can it be hurt?", "petrified: \"Cannot damage\"", "lib"),
    ("magic of armour > of weapon?", "\"Magic too strong\"", "lib"),
    ("attack skill: roll", "\"Attack failed\"", "thalion"),
    ("ordered to parade, roll made?", "\"Deflected\"; weapons may break", "thalion"),
    ("critical hit skill: roll", "all life points gone (not end monsters)", "thalion"),
    ("damage minus protection", "0 or less: \"No damage\"", "thalion"),
]
y = 84
for i, (q, out, colour) in enumerate(ASK):
    p.box(440, y, 240, 40, colour)
    p.text(452, y + 25, q, 12, bold=True)
    p.line([(680, y + 20), (704, y + 20)])
    p.text(712, y + 24, out, 12)
    if i:
        p.line([(560, y - 20), (560, y - 3)])
    y += 60
p.line([(560, y - 20), (560, y - 3)])
p.box(440, y, 240, 40, "ours")
p.text(452, y + 25, "life points go down", 12, bold=True)
p.text(712, y + 17, "a sleeper wakes; armour", 12)
p.text(712, y + 33, "and weapon may break", 12)
first = 84 + 3 * 60 + 20
p.line([(440, y + 20), (414, y + 20), (414, first), (436, first)], dash=True)
p.text(430, y + 62, "dashed: once per attack; haste doubles their number", 11, color="#666")

p.legend(24, 656, [("thalion", "player, dice"), ("am2cpu", "the machine decides"), ("lib", "order and checks"), ("ours", "what happens"), ("plain", "steps")])
p.save(sys.argv[1])
