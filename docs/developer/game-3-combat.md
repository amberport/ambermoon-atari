# G3. Combat: one round, one blow, and what a monster thinks

A combat is a board game with thirty squares. The player gives every
member of the party an order, presses OK, and watches: monsters and party
act in the order of their speed until everybody had a turn. Then the next
orders. All of it is Thalion's code and runs unchanged; the library zooms
the monsters, keeps the pace and does nothing else that a combat would
notice.

The code is in Thalion's `COMBAT/`: `COMBAT.S` (screen, round, weapons),
`MONSTER_.S` (what a monster decides), `COMBAT_M.S` and `REVERSE_.S`
(spells), `COMOBS.S` (the moving pictures), `TACTIC.S` (the board at the
bottom left) and `APRES.S` (afterwards). A monster is a record in
`Monster_char_data.amb`, built like a member of the party: attributes,
skills, items, spells. Version 1.07 has 61 of them, and 100 groups in
`Monster_groups.amb`.

![One round, and one blow in it](combat-round.svg)

## How a combat starts

| Start | What happens |
|---|---|
| a monster reaches the party's square (`Battle_check`) | the question "fight?" |
| "no" | a roll of dexterity + luck against 150. Won: back to the last square, and the monsters stand still for 15 turns. Lost: the monsters begin, with a round for which nobody in the party has an order |
| the event `Encounter` ([G2](game-2-maps-and-events.md)) | no question; the chain waits for the end |

1.07 has 313 monsters walking on 60 maps and 176 `Encounter` events on 64.

`Combat_ModInit` then lays everything out: background and palette by the
kind of place and the time of day (`Combat_bg_2D_table`,
`Combat_bg_3D_table`), the group with its 18 squares, and for every
monster **a copy of its record of its own**. In the copy, attributes,
skills, life and spell points are changed by up to 5 %, never above the
maximum: three bandits are not equally strong. Monsters that share a
picture and differ in their colours get a recoloured picture
(`Recolour_monsters`).

## The board

![The battlefield as a table and as a picture](combat-field.svg)

`Combat_matrix` has 5 rows of 6 squares, each with a pointer to a
**participant** or 0. A participant (`Combat_party`, `Combat_monsters`) is
a small record, the same for both sides: where it stands, its order
(`Part_action`), the order's target (`Part_target`), the handle of the
character data, flags, and how much damage it has done so far.

| Rule | Value |
|---|---|
| who may stand where | monsters rows 0–3, party rows 3–4 |
| squares per move | speed / 40, at least 1, at most 3, in all 8 directions, never through somebody (`Check_movement_range`) |
| close range | the eight squares round one's own |
| long range | any square with an enemy |
| flee | party from row 4, monsters from row 0 |

## The orders

| Order | Kept for the next round? |
|---|---|
| close range, long range | yes, until the target dies or has gone, the weapon breaks or the ammunition is used up |
| parade | yes |
| move, spell, use an item | no |
| flee | the member is out |

"Advance" is not an order but a move of the whole board: it is allowed only
while rows 2 and 3 have no monster, and brings the monsters of rows 0 and
1 one row nearer.

OK pushes the module `CombatDisplay_Mod`, and **its `ModInit` is the whole
round** (`Do_combat_round`). So nothing the player clicks arrives in the
middle: a round is one long call, and the module is gone at its end
([G1](game-1-modules.md)).

## The round

```
Do_combat_round:
    how dangerous is the party as a whole?            Calculate_global_danger
    each monster under control chooses its order      Determine_monster_action
    each participant out of control gets one          Select_uncontrollable_action
    sort all by speed, fastest first                  Shellsort
    for each in this order:
        skip, if there is no order or the condition forbids it
        call the order's routine                      Combat_action_table
        take out who is dead or has fled              Update_control_status
        show two frames
        no member under control left: lost, or fled if anybody has fled
        no monster left: won
    choose a new leader, if the old one can no longer act
    row 3 empty and more than one member left: the party moves up to row 3
```

Four things follow from this that one can feel while playing:

- **The monsters know nothing of the round.** They decide before anybody
  acts. If the member a spell was meant for has moved away, it is wasted.
- **An order aims at a square, not at a person.** Whoever stands there when
  the blow comes is hit; if nobody does: "Missed".
- **Parading does not depend on speed.** What counts is that the order of
  this round is "parade", not whether its owner has had the turn yet.
- **A party that is asleep has lost.** Only members *under control* count
  (not dead, petrified, asleep, mad or in panic). Monsters count until they
  are dead or have fled.

The message at the end says "the monsters advance", but the code moves the
party: from row 4 to row 3. Nobody can wait in the back for ever.

## One blow

The picture above shows the ladder of checks, for a close attack
(`Do_close_range`) and one from afar (`Do_long_range`). The numbers:

| Step | Formula |
|---|---|
| skill (`Probe_100`) | a roll from 0 to 99, not above the skill; 0 never succeeds |
| parade | the same roll with the defender's skill; if it succeeds, the blow is deflected |
| damage | weapon + magic + strength / 25; party: + the attack spell in %; of this 50 to 100 % at random |
| protection | armour + magic + constitution / 25; party: + the shield spell in %; of this 50 to 100 % at random |
| life points lost | damage − protection |
| breaking | each item has a chance in thousandths (`Item_break`): the weapon with every blow that does not miss, sword and shield of the one who parades, the armour of the one who is hit |

A critical hit does not multiply the damage, it **takes all life points**.
End monsters are safe from it.

What breaks lies in the loot afterwards, as a broken item.

## What a monster thinks

`Determine_monster_action` first asks: how bad does it look? The answer is
a number from 0 to 100.

| Part | Range | Meaning |
|---|---:|---|
| own wounds | 0 … 75 | 75 × lost life points / all |
| the two sides (`Global_danger`) | −12 … 12 | mean damage of the party's attacks against the monsters', 50 = equal; (value − 50) / 4 |
| losses of the group | −10 … 30 | all there: −10; nearly all gone: 30; alone from the start: 0 |

It is compared with the monster's **courage**. Up to its courage the
monster attacks. Above it, it draws: the further above, the more often it
draws back, towards row 0 and from there out of the combat. End monsters
always attack.

*An example.* Three bandits, courage 50, 9 life points. In the first round
nobody has done any damage: 0 + 0 − 10, so 0, and all attack. Later one of
them is dead, and one has 4 life points left while the party hits twice as
hard as the bandits: 41 + 12 + 10 = 63. That is 13 above his courage, and
13 of the 50 that are possible: about one time in four he backs away, else
he goes on.

**Attack, but how?** It draws one of 16 lots: 8 for magic, 6 for long
range, 2 for close range. What it cannot do is drawn again, and what fails
(no target, no spell points) is tried no more in this round. Close range
also means walking there. If nothing is left, it parades.

**Attack, but whom?** Whoever has done the most damage per attack so far
(`Part_mean_damage`). In the first round all are equal, and chance
decides. For a spell on all, the mean of the party must reach 75 % of the
strongest, for a spell on a row 50 %; otherwise the strongest gets it
alone. Monsters cast only spells of class 3 (destruction), and from
class 1 the ghost weapon and the two stealers.

**Out of control.** Asleep: nothing. In panic: back and out, like a monster
that draws back. Mad: a random step, or a blow at whoever stands next to
it, friend or enemy. The same routines do it for the party.

## Spells

`Spell_data` has five bytes for each of 7 × 30 spells: where it may be
cast, spell points, learning points, target, type (fire, ice …). The
target decides what the player is asked (one monster, a row, all, a
member), and whether anything is asked at all.

```
Do_cast_spell:
    jump through a table by class and number          one table per side
the spell's routine:
    take spell points or a charge of the item,
        roll "use magic"; failed: the turn is over    Handle_spell
    for every target, from the last square to the first   Do_all_combat_targets
        fly, burn, freeze ...                         loops over frames
        does it hold?                                 Handle_magical_defense
        damage                                        Do_destruction_damage
```

"Does it hold" is a roll of the victim's anti-magic, then a look whether it
is immune to the class or the type. The attack spells from number 15 on
have their damage in `Destruction_table`, from 4–8 (number 15, a lump
of mud) to 128–256 (number 30, a shower of ice).

**Two tables,** because a fireball has to fly the other way when a monster
throws it. `REVERSE_.S` holds only the ten routines that look different
from the other side; all others stand in both tables.

## The moving pictures

A monster, an arrow, a flame is a **COMOB**: a place in space (X, Y, Z), a
size, a picture and its frame, a speed in three directions, flags. There
may be 30. `Process_COMOB` moves each one and computes where it lands on
the screen (formula in the picture above). `Draw_combat_screen` then
draws, but not everything:

1. Each COMOB that changed reports the rectangle it covered and the one it
   covers now. Rectangles inside others are dropped (`Add_combat_CA`).
2. Per rectangle: the background, then **all** COMOBs in it, the farthest
   first.
3. Every 8 ticks of the 50 Hz clock the animations move on by one frame.

**Effects count frames, not time.** A spell's routine is a loop: change a
few COMOBs, `Update_combat_screen`, again. A machine that draws faster
plays it faster.

## Afterwards

| End | `Apres_combat` |
|---|---|
| lost | `Game_over` |
| fled | the party goes back to the last square, the monsters stand still for 15 turns; an event chain goes on with "no success" |
| won | the monster disappears from the map for good (its bit in `CD`), or the chain goes on with "success"; then the loot (`Apres_Mod`) and the experience, divided among the living |

Loot comes from killed monsters. One that was dissolved, destroyed as undead or
has fled brings experience but no items. `Reset_after_combat` ends the
conditions that hold for a combat only.

## Where our library comes in

**The zoom.** A COMOB whose size on the screen is that of its picture goes
through `Put_masked_block`, like any block; that is the case in row 2 for 43
of the 61 monsters. All others go through `Draw_zoom_shape`, which was a
matter for the Amiga's blitter. Ours is a loop for the processor. Thalion's
own preamble before it, which clips and computes which source column and
line every point comes from, is taken from `AM2_CPU` at build time
(chapter 13, D2). For one point of the picture on the screen, plane by
plane:

<!-- excerpt engine/src/HULL/COMBAT_SUP.S zm_punkt 9 -->
```
zm_punkt:
        move.w  (a3)+,d0
        bmi.b   zm_zeilenende
        move.w  (a3)+,d1
        lea     0(a0,d0.w),a2
        btst    d1,(a2)
        beq.b   zm_p1
        or.w    d2,d3
zm_p1:  adda.w  a5,a2
```

`a3` walks through the list of source columns, `d2` has the one bit of the
point that is being drawn, `d3` to `d7` collect 16 points in five planes;
`a5` leads to the same line in the next source plane. Only then is the
screen written: with the colour bank of the line, and nothing where all five
planes are 0.

**Zoomed once, not each time.** A monster that stands still is redrawn all
the same, because an arrow passes or its neighbour breathes. The library
keeps a zoomed picture from its second appearance on and then only copies
it (the *shape cache*; chapter 5, `COMBAT_SUP.S`).

**The pace.** Because effects count frames, a TT would play them several times
too fast. While a round runs (Thalion's flag `Fighting`), a frame lasts at
least two ticks of the 50 Hz clock:

<!-- excerpt engine/src/HULL/LIBRARY.S Combat_pace 11 -->
```
Combat_pace:
        tst.b   Fighting
        beq.s   cp_out
        move.w  d0,-(sp)
cp_wait:
        move.w  Tick50,d0
        sub.w   cp_shown,d0
        cmp.w   #COMBAT_TICKS-1,d0
        bcs.s   cp_wait
        move.w  (sp)+,d0
cp_out: rts
```

Outside a round, while the player chooses, nothing is held back. An ST
needs longer than that for a frame anyway (chapter 13, D15).

**Corrected errors.** Seven of the corrections in
[chapter 14](14-original-errors.md) are in the
combat: which row a monster's spell goes for (F30), whose shield spell
counts (F31), the spell point stealer (F32, F33) and the parade (F34 to
F36). The tables above
describe the corrected code.

## Things to know when working on it

- **Breakpoint on `Do_combat_round`,** then on the routines of
  `Combat_action_table`: that is the way to one certain action. `a0` is
  the participant; its handle leads to the character data.
- **Nothing in a round returns to the main loop.** All frames of a round are
  drawn by `Update_combat_screen`, deep inside the actions. What must happen
  every frame has to hang in a queue ([G1](game-1-modules.md)).
- **Parading differs from the Amiga.** In Thalion's source both routines go
  on with the blow if the parade succeeds, and deflect it if it fails;
  against a shot, `Do_long_range` also rolls the skill of the *attacker*.
  Every version of the Amiga plays that way. Here the build corrects it, so
  the source and the running program do not agree at these lines
  ([chapter 14](14-original-errors.md)).
- **A monster can cast a spell nobody chose.** `Try_magical_attack` fixes the
  target first and then looks for a spell that fits. If it can only afford
  one on a row or on all, and settles for a single target, the list stays
  empty, and it takes what the last monster left there. In 1.07 only two
  monsters can get there, Drek the mage and S'Lorwin, when their spell
  points run low.
- **New data can break the numbers.** More than 18 monsters do not fit the
  group, more than 30 COMOBs are not shown.

## In the code

| Routine | File | What it does |
|---|---|---|
| `Combat_check`, `Combat_ModInit` | `COMBAT/COMBAT.S` | the question, the set-up |
| `Do_combat_round`, `Update_control_status` | `COMBAT/COMBAT.S` | the round |
| `Do_move`, `Do_close_range`, `Do_long_range`, `Do_flee`, `Do_parade` | `COMBAT/COMBAT.S` | the orders |
| `Calculate_damage_and_protection`, `Try_to_break_combat_item` | `COMBAT/COMBAT.S` | the numbers of a blow |
| `Do_combat_damage`, `Do_damage_to_monster`, `Kill_monster`, `Destroy_monster` | `COMBAT/COMBAT.S` | the result |
| `Check_movement_range`, `Get_occupied_targets`, `Get_closerange_targets`, `Get_longrange_targets` | `COMBAT/COMBAT.S` | squares as bits of a longword |
| `Determine_monster_action`, `Calculate_global_danger`, `Process_damage` | `COMBAT/MONSTER_.S` | the danger |
| `Try_magical_attack`, `Try_long_range_attack`, `Try_close_range_attack`, `Search_another_weapon` | `COMBAT/MONSTER_.S` | the attack |
| `Combat_spell_entry`, `Do_cast_spell`, `Handle_magical_defense`, `Do_destruction_damage` | `COMBAT/COMBAT_M.S` | the spells |
| `Monster_comma_class_ptrs` | `COMBAT/REVERSE_.S` | the monsters' table |
| `Add_COMOB`, `Process_COMOB`, `Draw_combat_screen`, `Add_combat_CA` | `COMBAT/COMOBS.S` | the pictures |
| `Apres_combat`, `Divide_EP`, `Reset_after_combat` | `COMBAT/APRES.S` | afterwards |
| `Draw_zoom_shape`, `Draw_zoom_silhouette` | `engine/src/HULL/COMBAT_SUP.S`, `COMBAT_ST.S` | the zoom |
| `Combat_pace` | `engine/src/HULL/LIBRARY.S` | the pace |
