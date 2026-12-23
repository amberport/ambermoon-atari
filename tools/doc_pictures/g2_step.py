"""G2: one step, from the key to the event chain."""
import sys
from svgkit import Pic

p = Pic(960, 620, "One step, from the key to the event")

p.text(24, 70, "The step", 14, bold=True)
STEPS = [
    ("Before_move", "remember the square; too much weight: stop", "lib"),
    ("Movement_check", "may this travel mode go there? else \"Ouch!\"", "lib"),
    ("the new square", "coordinates, view; the world map changes maps", "thalion"),
    ("Time_after_move", "every few steps five minutes pass", "ours"),
    ("Game_after_move", "poison, swimming, clairvoyance", "ours"),
    ("Event_handler", "is there something on this square?", "am2cpu"),
]
y = 84
for i, (title, line, colour) in enumerate(STEPS):
    p.box(24, y, 336, 50, colour, title, [line], size=11, tsize=13)
    if i:
        p.line([(192, y - 18), (192, y - 3)])
    y += 68
last = y - 68 + 25

p.text(430, 70, "Other ways to a chain", 14, bold=True)
WAYS = [("the eye", "Eye_flag"), ("the hand", "Hand_flag"), ("the mouth", "Mouth_flag"),
        ("an item used", "Using_item"), ("levitation", "Levitation_flag")]
x = 430
for title, flag in WAYS:
    p.box(x, 84, 96, 46, "plain", title, [flag], size=10, tsize=12)
    p.line([(x + 48, 130), (x + 48, 152)], arrow=False)
    x += 102.5
p.line([(478, 152), (888, 152)], arrow=False)
p.line([(683, 152), (683, 173)])

p.box(430, 176, 506, 50, "am2cpu", "Find_event",
      ["first a character standing there, then the square's own byte"], size=11, tsize=13)
p.box(430, 244, 506, 50, "am2cpu", "Check_event_save_status",
      ["the chain's bit in the save game is set: nothing happens"], size=11, tsize=13)
p.line([(683, 226), (683, 241)])
p.line([(360, last), (396, last), (396, 201), (426, 201)])

p.box(430, 318, 506, 218, "am2cpu", "Handle_event_chain", ["Success = off"], size=11, tsize=13)
p.line([(683, 294), (683, 315)])
p.box(450, 370, 220, 66, "plain", "Handle_event",
      ["the routine of the type;", "may put w8 in place of next"], size=11, tsize=13)
p.box(700, 370, 216, 66, "plain", "Chain_to_next_event",
      ["fetches event number next;", "$FFFF: the chain is over"], size=11, tsize=13)
p.line([(670, 403), (696, 403)])
p.line([(808, 436), (808, 458), (560, 458), (560, 439)])
p.text(684, 474, "again", 11, anchor="middle")
p.text(450, 500, "A map exit, or a text whose conditions do not hold, ends the chain at once.", 12)
p.text(450, 520, "At the end the map is built again, if an event has faded it out.", 12)

p.text(24, 520, "Ten seconds without a step count as a step", 12)
p.text(24, 537, "on the spot: the last two boxes run again.", 12)
p.legend(24, 580, [("lib", "may I?"), ("thalion", "the move"), ("ours", "what happens anyway"), ("am2cpu", "events"), ("plain", "steps and starts")])
p.save(sys.argv[1])
