#!/usr/bin/env python3
"""event_table.py -- appendix E of the developer documentation.

Reads the event types, their masks and the Query/Modify types from
Thalion's GAME_OFF.S and the jump table of Modify from EVENTS.S, and
writes docs/developer/appendix-e-events.md: one row per event type (where
it may run, what it does to the chain) and what its fields mean.  Only
names and what follows from the masks go into the tables, never lines of
Thalion's source.  The meaning of the fields (WHAT, QM) is ours, read from
the routines in EVENTS.S.

It stops when WHAT or QM and GAME_OFF.S name different types, so the
tables cannot go stale silently.

    python3 tools/doc_tables/event_table.py            # write the appendix
    python3 tools/doc_tables/event_table.py --check    # compare only
"""
import argparse
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tools"))
from doku_listen import URCODE, lesen, ohne_kommentar  # noqa: E402

TARGET = os.path.join(ROOT, "docs/developer/appendix-e-events.md")
CR = chr(13)
MASKS = ("Map_event_mask", "Dia_event_mask", "Map_break_mask", "Dia_break_mask",
         "Clear_success_mask", "Visible_event_mask", "Handable_event_mask",
         "Talkable_event_mask")

# type -> (what it does, [(field, meaning)], sets Success when, branch when)
WHAT = {
    "Map_exit_type": ("leads to another place", [
        ("b1, b2", "target square X, Y; 0,0 = keep the coordinates"),
        ("b3", "view direction 0–3 (N, E, S, W); 4 = keep"),
        ("b4", "travel mode; 128–255 = keep"),
        ("b5", "kind: 0 normal, 1 teleporter, 2 wind gate (only with the wind "
               "chain), 3 trapdoor up, 4 end of the game, 5 trapdoor down"),
        ("w6", "target map; the current one = jump without loading")], "", ""),
    "Door_type": ("a door; nothing happens when its bit says open", [
        ("b1", "lock in per cent, taken off the lock-picking skill; 100 = "
               "cannot be picked"),
        ("b2", "number of the door bit"),
        ("b3", "text when the door is shown; 255 = none"),
        ("b4", "text when it opens; 255 = the standard one"),
        ("w6", "item that is the key"),
        ("w8", "trap: event to go on with; `$FFFF` = no trap")],
        "opened", "the trap goes off"),
    "Item_found_type": ("a chest, or a pile without a lock", [
        ("b1", "lock in per cent, as for the door; 0 = open"),
        ("b2", "not 0 = hidden: a roll of the searching skill first"),
        ("b3", "text, for a pile or when the lock has just opened; 255 = none"),
        ("b4", "number of the chest: its bit, and entry number + 1 in "
               "`Chest_data.amb`"),
        ("b5", "bit 0: a pile; bit 1: do not write the contents back"),
        ("w6", "item that is the key"),
        ("w8", "trap, as for the door")],
        "unlocked; a pile: emptied", "the trap goes off"),
    "Show_pictxt_type": ("a text, with or without a picture; ends the chain "
                         "when its conditions do not hold", [
        ("b1", "picture (entry − 1 in `Event_pix.amb`); 255 = a text window"),
        ("b2", "bit 0: when walking; bit 1: when looking"),
        ("b3", "not 0 = in the dark too"),
        ("b5", "text; 255 = none")], "", ""),
    "Spinner_type": ("turns the party", [
        ("b1", "direction 0–3; from 4 on a random other one")], "", ""),
    "Trap_type": ("hurts those who fail a roll of luck", [
        ("b1", "condition: 0 none, 1 mad, 2 blind, 3 stoned, 4 lamed, "
               "5 poisoned, 6 petrified, 7 diseased, 8 ageing, 9 dead"),
        ("b2", "0 = the active member, else the party"),
        ("b3", "bit 0 and bit 1: which sex it hits"),
        ("b4", "damage: this value up to one and a half times it; 0 = none")],
        "somebody was hit", ""),
    "Anti_magic_type": ("ends running spells", [
        ("b1", "0 = all six, else the number of the one")], "", ""),
    "Riddle_mouth_type": ("a mouth that asks for a word", [
        ("b1", "text of the question"),
        ("b2", "text after the right answer; 255 = none"),
        ("w6, w8", "the two words that are right")], "answered", ""),
    "Datachange_type": ("changes a value of a character", [
        ("b1", "0 attribute, 1 skill, 2 life points, 3 spell points, 4 spell "
               "learning points, 5 conditions, 6 spell classes, 7 languages, "
               "8 experience"),
        ("b2", "0 add, 1 subtract, 2 and 3 the same in per cent of the "
               "maximum, 4 full; for the bit fields 5 clear, 6 set, 7 toggle"),
        ("b3", "not 0 = a random amount up to w8"),
        ("b4", "0 = the active member, else the party"),
        ("w6", "which attribute, skill or bit"),
        ("w8", "amount")], "", ""),
    "Change_icon_type": ("changes one square of a map, for good", [
        ("b1, b2", "square X, Y; 0,0 = the square of the event"),
        ("w6", "2D: the new tile, 0 = take the overlay away; 3D: the new map "
               "byte"),
        ("w8", "map; 0 = this one")], "", ""),
    "Encounter_type": ("a combat", [
        ("w6", "monster group")], "won", ""),
    "Places_type": ("a shop, an inn, a healer …", [
        ("b1", "text when closed; 255 = none"),
        ("b2", "kind: 0 trainer, 1 healer, 2 sage, 3 enchanter, 4 inn, "
               "5 items, 6 food, 7 magic, 8 raft, 9 ship, 10 horse, "
               "11 blacksmith"),
        ("b3, b4", "opening and closing hour; 0,0 = always open"),
        ("b5", "text after a deal; 255 = the standard one"),
        ("w6", "record in `Place_data`"),
        ("w8", "goods merchants: which stock")], "something was bought or done", ""),
    "Query_type": ("asks a question of the game state", [
        ("b1", "what (table below)"),
        ("b2", "0 = turn the answer round"),
        ("b3", "how many, for items"),
        ("w6", "number of the bit, item, word …"),
        ("w8", "event to go on with when the answer is no")], "", "no"),
    "Modify_type": ("changes the game state", [
        ("b1", "what (table below)"),
        ("b2", "0 clear, 1 set, 2 toggle"),
        ("b3", "how many, for items"),
        ("w6", "number or amount")], "", ""),
    "Chance_type": ("rolls the dice", [
        ("b1", "chance in per cent"),
        ("w8", "event to go on with on failure")], "", "failure"),
    "Dia_action_type": ("the head of a dialogue chain; does nothing itself", [
        ("b1", "0 a word is said, 1 item shown, 2 item given, 3 gold given, "
               "4 food given, 5 asked to join, 6 asked to leave, 7 the talk "
               "begins, 8 it ends"),
        ("w6", "which word or item, how much at least; `$FFFF` = any")], "", ""),
    "Dia_text_type": ("the person says something", [
        ("b1", "text of the person")], "", ""),
    "Dia_give_type": ("the person gives something", [
        ("b1", "0 item, 1 gold, 2 food"),
        ("w6", "how many"),
        ("w8", "which item")], "", ""),
    "Requester_type": ("yes or no", [
        ("b1", "text of the question"),
        ("w8", "event to go on with after no")], "", "no"),
    "Sound_type": ("changes the music", [
        ("b1", "0 = music; sound effects are not implemented"),
        ("b2", "song; 255 = the map's own")], "", ""),
    "Dia_end_type": ("ends the conversation; the chain goes on", [], "", ""),
    "Create_trans_type": ("puts a horse, raft, ship … on a map", [
        ("b1, b2", "square X, Y"),
        ("b3", "travel mode of the vehicle"),
        ("w6", "map")], "", ""),
    "Dia_execute_type": ("carries out what the chain's head stands for: takes "
                         "the item, gold or food, lets the person join or "
                         "leave", [], "", ""),
    "Remove_member_type": ("takes a character out of the party", [
        ("b1", "character"),
        ("b2", "chest for what they wear"),
        ("b3", "chest for the backpack")], "they were in the party", ""),
}

# Query/Modify type -> (Query: true when, Modify: what it does)
QM = {
    "Quest_QM_type": ("quest bit w6 is set", "the bit"),
    "Event_QM_type": ("event bit w6 is set", "the bit"),
    "Door_QM_type": ("door w6 is open", "the bit"),
    "Chest_QM_type": ("chest w6 is unlocked", "the bit"),
    "CD_QM_type": ("map character w6 has been taken away",
                   "the bit: takes a map character away or brings it back"),
    "Party_QM_type": ("character w6 is in the party", ""),
    "Item_carried_QM_type": ("the party carries b3 of item w6 (0: at least one)",
                             "takes b3 of item w6 away"),
    "Item_used_QM_type": ("item w6 is being used; uses one up and closes the "
                          "inventory", ""),
    "Word_QM_type": ("the party knows word w6",
                     "the bit; in a dialogue the word is marked as new too"),
    "Success_QM_type": ("the flag `Success` is set", ""),
    "Internal_QM_type": ("internal flag w6 (0–15) is set", "the flag"),
    "Light_QM_type": ("the party can see", ""),
    "Direction_QM_type": ("the view direction is w6", "sets the direction"),
    "Condition_QM_type": ("the partner of the dialogue has condition w6",
                          "that condition"),
    "Touched_QM_type": ("the chain was started by the hand", ""),
    "Word_spoken_QM_type": ("the chain was started by the mouth, with word w6", ""),
    "Alien_nr_QM_type": ("the number the player now types in is w6", ""),
    "Levitate_QM_type": ("the chain was started by the levitation spell", ""),
    "Gold_QM_type": ("the active member has w6 gold", "takes w6 gold away"),
    "Food_QM_type": ("the active member has w6 food", "takes w6 food away"),
    "Seen_QM_type": ("the chain was started by the eye", ""),
}

HEAD = """<!-- Generated by tools/doc_tables/event_table.py. Do not edit by hand. -->
# Appendix E: Thalion's events

The {n} event types of `EVENTS.S`. What an event and a chain are and how
they run: [G2](game-2-maps-and-events.md).

An event is twelve bytes: the type in byte 0, five bytes `b1` to `b5`, and
the words `w6`, `w8` and `next` at 6, 8 and 10. `next` is the number of the
event that follows, `$FFFF` the end of the chain.

- **Map**, **Dialogue**: the type runs there; elsewhere the event is
  skipped and the chain goes on.
- **Chain**: *ends it* = nothing after this event runs; *leaves the
  dialogue* = in a dialogue its screen is closed first.
- **Success**: what the event does to the flag `Success`. *off* = cleared
  before it runs, then set if what is named happened.
- **Branch**: when the chain goes on with `w8` instead of `next`.
- **Starts by**: the event may be the first one of a chain for the eye
  (E), the hand (H) or the mouth (M). `Query` may be for all three, when it
  asks for exactly that (20, 14, 15 below). Every chain starts by walking
  onto its square.

"""


def lines_of(rel):
    """Statement lines of a file of Thalion's; some have CR line endings."""
    for line in lesen(os.path.join(URCODE, rel)):
        yield ohne_kommentar(line.rstrip(CR)).rstrip()


def types(first, last, base):
    """The labels from first up to last in GAME_OFF.S, numbered from base."""
    names, on = {}, False
    for line in lines_of("GAME_OFF.S"):
        m = re.match(r"([A-Za-z_]\w*):?\s+rs\.b\s+(\d+)", line)
        if m and m.group(1) == first:
            on = True
        if not on or not m:
            continue
        if m.group(1) == last:
            return names
        names[m.group(1)] = base + len(names)
    sys.exit(f"event_table: {first} … {last} not found in GAME_OFF.S")


def masks():
    found = {}
    for line in lines_of("GAME_OFF.S"):
        m = re.match(r"(\w+)\s+EQU\s+%([01]+)", line, re.I)
        if m and m.group(1) in MASKS:
            found[m.group(1)] = int(m.group(2), 2)
    if set(found) != set(MASKS):
        sys.exit("event_table: masks missing in GAME_OFF.S: " +
                 ", ".join(sorted(set(MASKS) - set(found))))
    return found


def modify_table():
    """The jump table of Modify: which types have a routine."""
    inside, table, out = False, False, []
    for line in lines_of("EVENTS.S"):
        m = re.match(r"([A-Za-z_]\w*):", line)
        if m:
            inside = m.group(1) == "Modify"
        if not inside:
            continue
        if line.startswith(".Ptrs:"):
            table = True
        if table:
            m = re.search(r"\bdc\.l\s+(\S+)", line)
            if not m:
                if out:
                    return out
                continue
            out += m.group(1).split(",")
    sys.exit("event_table: the table of Modify was not found")


def differ(what, listed, found):
    if list(listed) != list(found):
        sys.exit(f"event_table: {what} and GAME_OFF.S differ: " +
                 (", ".join(sorted(set(listed) ^ set(found))) or "another order"))


def build():
    ev = types("Map_exit_type", "Max_events", 1)
    qm = types("Quest_QM_type", "Max_QM_type", 0)
    differ("WHAT", WHAT, ev)
    differ("QM", QM, qm)
    mask, does = masks(), modify_table()
    if len(does) != len(qm):
        sys.exit(f"event_table: Modify has {len(does)} entries, expected {len(qm)}")

    out = [HEAD.format(n=len(ev)),
           "| | Type | What it does | Map | Dialogue | Chain | Success | Branch | Starts by |\n",
           "|---:|---|---|---|---|---|---|---|---|\n"]
    for name, nr in ev.items():
        what, _, success, branch = WHAT[name]
        def has(m):
            return bool(mask[m] >> nr & 1)
        chain = "; ".join(t for t, m in (("ends it", "Map_break_mask"),
                                         ("leaves the dialogue", "Dia_break_mask")) if has(m))
        if has("Clear_success_mask"):
            success = "off; " + success if success else "off"
        elif success:
            success = "set: " + success if name != "Places_type" else success
        by = "".join(c for c, m in (("E", "Visible_event_mask"),
                                    ("H", "Handable_event_mask"),
                                    ("M", "Talkable_event_mask")) if has(m))
        out.append("| " + " | ".join(x or "–" for x in (
            str(nr), f"`{name[:-5]}`", what,
            "yes" if has("Map_event_mask") else "",
            "yes" if has("Dia_event_mask") else "",
            chain, success, branch, by)) + " |\n")
    out.append("\n## The fields\n\nFields that are not named are not read.\n\n"
               "| | Type | Field | Meaning |\n|---:|---|---|---|\n")
    for name, nr in ev.items():
        a, b = str(nr), f"`{name[:-5]}`"
        for field, meaning in WHAT[name][1] or [("–", "none")]:
            field = ", ".join(f"`{f}`" if f != "–" else f for f in field.split(", "))
            out.append(f"| {a} | {b} | {field} | {meaning} |\n")
            a = b = ""
    out.append("\n## Query and Modify\n\n"
               "`b1` of the types 13 and 14. For the bit fields `b2` of `Modify` "
               "says clear,\nset or toggle.\n\n"
               "| `b1` | Name | Query: yes, when | Modify changes |\n|---:|---|---|---|\n")
    for (name, nr), routine in zip(qm.items(), does):
        ask, change = QM[name]
        if (routine != "0") != bool(change):
            sys.exit(f"event_table: Modify and QM disagree on {name}")
        out.append(f"| {nr} | `{name[:-8]}` | {ask} | {change or '–'} |\n")
    return "".join(out)


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--check", action="store_true",
                    help="compare with the file in docs/developer/, write nothing")
    a = ap.parse_args()
    if not os.path.isdir(URCODE):
        sys.exit(f"event_table: Thalion's source not found ({URCODE}, "
                 "AMBER_URCODE)")
    text = build()
    rel = os.path.relpath(TARGET, ROOT)
    if a.check:
        old = open(TARGET, encoding="utf-8").read() if os.path.exists(TARGET) else ""
        if old != text:
            sys.exit(f"event_table: {rel} is out of date")
        print(f"event_table: {rel} is current")
        return
    with open(TARGET, "w", encoding="utf-8") as f:
        f.write(text)
    print(f"event_table: {rel}")


if __name__ == "__main__":
    main()
