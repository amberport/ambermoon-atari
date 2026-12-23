# 14. Errors of the original, and where they are fixed

Thalion's Ambermoon for the Amiga has errors. This port assembles Thalion's
source, so it would have every one of them too, but most are fixed. Each row
of the tables below is **an error in Thalion's game**, and two columns say who
has fixed it:

- **Fixed in this Atari port**: our version for ST, STE, TT and Falcon.
- **Fixed in Pyrdacor's 1.22**: the last version for the Amiga. Pyrdacor also
  found most of what stands here.

What the entries mean:

| Entry | Meaning |
|---|---|
| fixed | the error is gone in that version |
| **not fixed** | the error is still there |
| **not fixed**; fixed later in the source | 1.22 still has the error. Pyrdacor has corrected it since then in the [source on GitHub](https://github.com/Pyrdacor/Ambermoon/tree/master/AmbermoonSource), but no version of the game with it is out yet (December 2026) |
| only with the files of 1.22 | the port fixes it when it is built with the game files of 1.22. With those of 1.01 and 1.07, Thalion's own versions, the error stays on purpose, so that save games still fit the Amiga ([why](#why-four-errors-stay-with-101-and-107)) |

Of the 29 errors in the tables, the port fixes 18 always and 4 with the files
of 1.22; 7 are not fixed. 1.22 fixes 19 of the 29, and 5 of its other 10 are
corrected in Pyrdacor's source since then.

**How the port fixes an error.** The column "Fix" says which way:

- **F1 to F40:** `tools/thalion_fixes.py` changes single lines in *copies* of
  Thalion's files while building ([chapter 13](13-deviations.md), D16).
  Thalion's own files stay as they are, and `THALION_FIXES=NO` builds without
  these fixes.
- **our library, D11:** the error lies in the library, which is our own code
  here, so it is fixed there (D11: chapter 13).

## Why four errors stay with 1.01 and 1.07

**To stay compatible with the original on the Amiga.** A save game of 1.01 or
1.07 can move from the Amiga to the Atari and back, and the game goes on as if
it had never left. That only works while both programs treat the numbers in it
alike. These four errors are in just those numbers, and the Amiga's 1.01 and
1.07 will always have them. If only the port were right, this would happen:

| Error | What a fix in the port alone would do to a save game |
|---|---|
| the years count twice (F11 to F14) | Someone who began at 20 is 30 on the Amiga after five years, and 25 in the port. A character who is well in the port could die of old age on the Amiga |
| the penalty of an item goes to the wrong skill (F7 to F10) | The item is put on with the Amiga: the wrong skill goes down. It is taken off in the port: the right skill goes up. Both skills then stay wrong for good |
| a disease lowers the wrong value (F6) | The lowered value is saved. The same disease would harm a character in one way on the Amiga and in another in the port |

**With the files of 1.22 the port fixes all four.** 1.22 on the Amiga counts the
years, puts items on and handles diseases correctly too, so there is no old
behaviour to match.

All other fixes leave the meaning of the saved numbers alone. They are in the
port with every version, 1.01 and 1.07 included.

## Crashes and broken pictures

| What goes wrong in Thalion's game | Fixed in this Atari port | Fixed in Pyrdacor's 1.22 | Fix | Place in the code |
|---|---|---|---|---|
| Leaving a conversation without taking the offered items breaks the next one | fixed | fixed | F1 | `DIALOGUE.S` |
| The eagle's graphics are never given back: after some flights "out of memory handles" | fixed | fixed | F2, F3 | `ACTIONS.S`, `MAGIC.S` |
| Automap and magic map show garbage in the airship (maps 435 to 437), whose map has a wall that its wall data lack | fixed | fixed | F4, F5 | `AUTOMAPP.S`, `MINIMAP.S` |
| Plain walls in 3D maps show the windows or pillars of others: the copy that is painted on is also handed out as the plain wall. In the game files it can happen on 25 maps | fixed | fixed | our library | library: `Load_unique_subfile` in `FILES_SUP.S` |
| After about ten minutes of standing still the 2D map takes no step any more, for as long again | fixed | **not fixed** | D11 | library: `Bibliothek_vbl` |
| The animations of 3D objects are mixed with the word at address 4 instead of the map's width | fixed | fixed | F27 | `MAP/3D_MAP.S` |

## The numbers of the characters

| What goes wrong in Thalion's game | Fixed in this Atari port | Fixed in Pyrdacor's 1.22 | Fix | Place in the code |
|---|---|---|---|---|
| A disease lowers the wrong value: the step from one attribute to the next is 6 bytes instead of 8 | only with the files of 1.22 | fixed | F6 | `TIME.S` |
| Putting on an item takes its penalty from the wrong skill (again 6 bytes instead of 8) | only with the files of 1.22 | fixed | F9, F10 | `INVENTOR.S` |
| Taking off an item gives its penalty back to the wrong skill | only with the files of 1.22 | **not fixed**; fixed later in the source | F7, F8 | `INVENTOR.S` |
| The years count twice: characters age and die twice as fast | only with the files of 1.22 | fixed | F11 to F14 | `DIALOGUE.S`, `ACTIONS.S`, `INVENTOR.S`, `TIME.S` |
| The youth spell and potion make characters under 18 older | fixed | fixed | F28 | `MAGIC.S` |
| Random rewards, a wishing well for example, give 0 to one below the maximum instead of 1 to the maximum | fixed | fixed | F15 to F18 | `EVENTS.S` |

"Only with the files of 1.22" keeps save games of 1.01 and 1.07 compatible with
the Amiga ([why](#why-four-errors-stay-with-101-and-107)).

The two rows about penalties belong together. In 1.01 and 1.07 both
directions make the same mistake, so taking an item off undoes what putting
it on did. 1.22 fixes only one of them: there, each time an item with a
penalty is put on and taken off, one skill is lower and another higher than
before. The port fixes both when it is built with the files of 1.22.

## Gold, items and spells

| What goes wrong in Thalion's game | Fixed in this Atari port | Fixed in Pyrdacor's 1.22 | Fix | Place in the code |
|---|---|---|---|---|
| With more than 32767 gold, trainer, healer, sage, inn and shops say there is not enough | fixed | fixed | F19 to F26 | `PLACES.S` |
| With more than 32767 gold, the enchanter says there is not enough | fixed | fixed | F38 | `PLACES.S`, `Enchant_item` |
| With more than 32767 gold, the food merchant and the seller of horses and ships sell nothing: the button stays off | fixed | **not fixed** | F39, F40 | `PLACES.S`, `MerchFOOD_CIL_evaluate`, `MerchTRANS_CIL_evaluate` |
| The enchanter takes one price per charge for every item | **not fixed**, it would need a new variable | fixed | – | `PLACES.S`, `Enchant_item` |
| The spell "remove curse" looks for the items in the wrong place and removes nothing | fixed | fixed | F37 | `MAGIC.S`, `Remove_curse` |
| The jump spell passes locked doors, places and riddle mouths | **not fixed**, it would need a new routine | fixed | – | `MAGIC.S` |
| The automap shows traps that are walls or objects without the spell that reveals them | **not fixed** | **not fixed**; fixed later in the source | – | `AUTOMAPP.S` |
| Dead characters can use items outside of combat | fixed | fixed | F29 | `INVENTOR.S` |
| An item shows its curse before it is identified | **not fixed** | fixed | – | `INVENTOR.S` |
| If the events of a conversation have already removed an item, giving it leaves an empty slot with 255 pieces and a wrong weight | **not fixed**, it would need a new variable | **not fixed**; fixed later in the source | – | `EVENTS.S`, `Dia_execute` |
| A companion can be sent away in the hangar on Morag and in the prison of S'Angrila (maps 439, 440), because these maps are marked as Lyramion | **not fixed** | **not fixed**; fixed later in the source | – | `DIALOGUE.S` |

## Combat

| What goes wrong in Thalion's game | Fixed in this Atari port | Fixed in Pyrdacor's 1.22 | Fix | Place in the code |
|---|---|---|---|---|
| Parading works the wrong way round: the blow is deflected when the roll *fails*. The higher the skill, the less it helps; with a skill of 0 every blow is deflected | fixed | **not fixed** | F34, F36 | `COMBAT/COMBAT.S`, `Do_close_range`, `Do_long_range` |
| Against a shot, the skill of the *attacker* is rolled | fixed | **not fixed** | F35 | `COMBAT/COMBAT.S`, `Do_long_range` |
| The party's shield spell protects the one who is attacked by the party: the monsters | fixed | **not fixed**; fixed later in the source | F31 | `COMBAT/COMBAT.S` |
| Spell points stolen: the victim loses the wrong amount, the globes have the wrong size | fixed | fixed | F32, F33 | `COMBAT/COMBAT_M.S` |
| When a monster chooses the row for a spell, only the first square of the back row counts, so that row is hardly ever chosen | fixed | fixed | F30 | `COMBAT/MONSTER_.S` |
| A monster can cast a spell left over from another one (in 1.07 only Drek the mage and S'Lorwin can get there) | **not fixed** | **not fixed** | – | `COMBAT/MONSTER_.S`, `Try_magical_attack` |

No version for the Amiga fixes the parade, so **fights feel different
in the port**: whoever parades badly is hit more often, whoever parades well
less. This holds for the monsters too. How a blow is worked out step by step:
[G3](game-3-combat.md).

## Errors of the Amiga's library

These lie in the part Thalion never released. The port has a library of its
own in that place, so none of them can happen in it. 1.22 fixes them as well.

- A 68000 crashes when a packed file has an odd length.
- More than ten pieces of free memory at the start are written behind their
  table.
- A save file that the disk takes only in parts counts as an error.

## Without effect

Nobody notices these two in the game. The port leaves them as they are.

- The event that lets a companion leave the party (type 24) is wrong in
  several places, but no map uses it. 1.22 fixes it.
- A monster that walks towards the party looks at the wrong row when it
  chooses between left and right (`Offensive_left_or_right`). It gets there
  all the same.

## In the game files

Many errors lie in the data: a chain of events that does not fit, a wall
one can walk through, a wrong number in an item, a misspelt word. Pyrdacor's
1.22 fixes a great many of them. The port reads the game files as they are,
so **these errors are gone when you play with the files of 1.22, and still
there when you play with those of 1.01 or 1.07**.

## How this was checked

Every error was read in Thalion's source. Whether 1.22 fixes it was read in
its compiled game program `AM2_CPU`, by comparing the programs of the versions
instruction by instruction. The ten errors that 1.22 still has were looked up
there a second time, and in Pyrdacor's source of December 2026. Nothing here
was played through on an Amiga. The errors in the game files are those named in
the notes of 1.22; they were not checked one by one. Two further points, the end of a combat in which nothing
can happen any more and a message of the clairvoyance spell, stand in chapter
13, D16.
