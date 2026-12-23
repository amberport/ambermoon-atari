# G2. Maps and events: how the world is described

Ambermoon's code knows no grandfather, no cave-in and no burning chimney.
All of that is **data**: a map says what lies on every square, and a
square can start a **chain of events**, small records such as "show this
text", "if quest bit 3 is not set", "change that tile". The code only
carries them out. Whoever wants to know why something happens in the game
looks into the map's chains, not into the source.

Version 1.07 has 441 maps with 1911 chains, and 360 more chains in the
conversations. The code for the maps is in Thalion's `MAP/`, for the
events in `EVENTS.S`. [Appendix E](appendix-e-events.md) lists the 24
types of event with every field.

![A map file, and the way from a square to its events](map-file.svg)

## The map file

A map is one entry of `1Map_data.amb`, `2Map_data.amb` or
`3Map_data.amb`; the texts of the same number are in `nMap_texts.amb`.

| Part | Size | What it holds |
|---|---|---|
| flags | word | light, dark, resting allowed, automap allowed, city, world map … |
| kind | byte | 1 = 3D, 2 = 2D |
| music, width, height | 3 bytes | |
| tiles, character pictures, background, palette, world | 5 bytes | which files belong to the map; in 3D the first is the labyrinth data (walls and objects) |
| characters | 32 × 10 bytes | persons, monsters, things: number, kind and way of moving, chain, picture |
| squares | from `$14C` | 2D: 4 bytes: underlay, chain, overlay (word); 3D: 2 bytes: wall or object group, chain |
| chains | word + words | how many; for each the number of its first event |
| events | word + 12 bytes each | the events of all chains |
| ways of the characters | per character | 288 squares, one for every five minutes of the day; for monsters and for persons who walk at random just the first square |
| Goto points | word + 20 bytes each | places the automap can lead to |
| automap icons | 1 byte per chain | 3D only |

`Calculate_map_data_offsets` walks through the file once and keeps where
each part begins, because everything behind the squares moves with the
size of the map. Coordinates and chains count from 1, events from 0.

**The four kinds of map.** `Init_map` loads the entry, looks at the kind
and two flags and pushes one of four modules (G1): 2D city, 2D world map,
3D dungeon, 3D city. All four do the same in their `ModInit`: load the
pictures and the palette, repeat the changes the player has made there
(below), set up the characters, show the screen, and carry out the event
of the square the party arrives on.

**The world maps** are 50 × 50 squares and lie side by side: 16 × 16 of
them for Lyramion (maps 1 to 256), 6 × 6 for the forest moon (from 300),
4 × 4 for the desert moon (from 513). Four neighbours are in memory
(`Quad_map`), so the view can reach over an edge. After each step
`Quad_evaluate` moves the party into the neighbour if it crossed the edge
and loads the next maps when it comes near one. World maps have no
characters.

## One step

![One step, from the key to the event](map-step.svg)

A key, an arrow button or a mouse click ends in `Make_2D_move` or
`Try_3D_move`. Both follow the same order: may the party move, may it go
there, move it, and then `After_move`, everything that comes with a step.

**May it go there?** `Get_location_status` gives one longword for a
square: the bits of a character standing there, else of the overlay, else
of the underlay; in 3D those of the wall. It holds one bit per travel mode
("blocked for ships"), whether one can see through, whether it is
poisonous, and in the top four bits which background a combat has here.
If the way is blocked, a diagonal step in 2D tries the two straight ones, a
step in 3D slides along the wall.

**Time** goes on with the steps, every few of them by five minutes
(`Update_time`). On each hour the party may tire or suffer from poison,
on each day from disease, on the new year it ages. It also goes on while
nobody does anything: `Realtime` counts fiftieths of a second, and ten
seconds count as one step on the spot (`Zzz`), **including the event of the
square**. So a text without a memory comes again if the player waits.

**The characters** move in the map's `DisUpd`, not in the step
(`NPC_manager_2D`, `NPC_manager_3D`): a person with a way stands where the
time of day puts them, others wander, monsters hunt. A monster on the
party's square sets `Combat_req`; at the end of `Map_DisUpd`
`Combat_check` asks whether to fight. "No" is a roll of dexterity and
luck; if it succeeds, the party stands on its last square again.

## A chain runs

```
Event_handler:                                 the last thing in a step
    flying (eagle, broom)? then nothing happens
    Find_event(x, y)                           a character's chain, else the square's
    the chain's bit in the save game is set?   then nothing happens
    Handle_event_chain

Handle_event_chain:
    Success = off
    repeat
        Handle_event                           the routine of this type
        stop if Break_event is set
        Chain_to_next_event                    fetch event number "next"
    until next is $FFFF
    if the screen is dark: Init_display        the map is built again
```

The event being carried out is a **copy**, `Current_event_data`. That
makes branching simple: `Query`, `Chance` and `Requester` write their
other way (`w8`) into the copy's `next` if the answer is no, and a door or
a chest does so when its trap goes off. The loop does not know about it.

**Success** is the one thing an event tells the next. Combat, chest, door,
shop, trap and riddle set it when they went well, and `Query` can ask for it:
"if the combat was won, then …". The flag is cleared at the start of
the chain and before each of these events, so it always speaks of the last
one.

**What ends a chain early:** a map exit, because the map of the chain is
gone; and a text whose conditions do not hold, for example "only when
looking". An event that names itself as the next one ends the program with
`ENDLESS_EVENT`. Larger circles are not noticed.

**A map exit inside a chain** loads the new map and carries out the event of
the arrival square, a chain inside the chain. That is safe: the inner one
leaves `next` at the end mark, or has set `Break_event`, and either stops
the outer one.

### What starts a chain

| | From | The first event must be | The rest of the chain can ask with |
|---|---|---|---|
| a step, or ten seconds of waiting | `Event_handler` | any; what makes no sense is skipped | – |
| arriving on a map, a jump, a teleporter | `Event_handler` | any | – |
| the eye | `Look` | door, chest, text, riddle mouth, `Query` *seen* | `Seen` |
| the hand | `Touch` | door, chest, riddle mouth, `Query` *touched* | `Touched` |
| the mouth | `Talk` | riddle mouth, `Query` *word spoken* | `Word_spoken` |
| an item is used in the inventory | `Use_item` | `Query` *item used* | `Item_used` |
| the levitation spell | `Levitation` | `Query` *levitate* | `Levitate` |
| a conversation | `DIA_event_handler` | `Dia_action` | – |

In 2D the player picks the square for eye, hand and mouth; in 3D it is
the party's own square, then the one in front. A person on the square
comes before its chain: the eye reads their description, the mouth
begins a conversation.

The third column explains the shape of many chains: 637 of the 1911
begin with a `Query`, and 213 of those ask "touched?". Such a chain runs
on every step too, gets "no" as an answer and ends.

## How the world remembers

Nothing is stored in the map files. What the player has changed is in the
save game, in **bit fields** that `Access_bit_array` reads and writes:

| Field | One bit for | Number of the bit |
|---|---|---|
| `Event` | each chain: do not run it any more | (map − 1) × 64 + chain − 1 |
| `CD` | each character on a map: taken away | (map − 1) × 32 + place in the map's list |
| `Door_open`, `Chest_open` | each door, each chest | named in the event |
| `Quest` | everything else; 8192 bits without a meaning of their own | named in the event |
| `WD`, `New_words` | each word: known, just learnt | number in the dictionary |
| `Goto_points` | each place the automap can lead to | named in the Goto point |

and in a list, `Modifications`: map, square and new tile of every
`Change_icon`. It is repeated each time a map is loaded. It holds 750
entries, one per square however often it changes, and is
never full: the chains of 1.07 can change about 700 different squares.

**A chain does not tick itself off.** As a rule it does so with an event
of its own, a `Modify` that sets the chain's own event bit; 449 chains do
it. The one exception is a pile of things: when it has been emptied, the
code sets the bit.

## Two examples

**A picture that comes once.** Map 258 is the grandfather's house. On
the squares round the bed lies chain 3:

| Event | Type | Fields | |
|---:|---|---|---|
| 2 | `Show_pictxt` | picture 1, text 1, when walking | the grandfather in his bed |
| 3 | `Modify` | event bit 16450, set | (258 − 1) × 64 + 3 − 1: this chain |

**A fire that can be put out and lit again**, on the same map. Two
squares, two chains, one quest bit:

| Chain 15, on 10,14 | Chain 16, on 10,13 |
|---|---|
| `Query`: touched? | `Query`: touched? |
| `Query`: quest bit 3 not set? | `Query`: quest bit 3 set? |
| `Modify`: set quest bit 3 | `Modify`: clear quest bit 3 |
| `Modify`: set the event bit of chain 15 | `Modify`: clear the event bit of chain 15 |
| `Change_icon`: 8,13 becomes tile 462 | `Change_icon`: 8,13 becomes tile 505 |
| `Show_pictxt`: a text | |

After "no" every `Query` here goes to `$FFFF`, the end. No line of code
knows of the chimney: the two chains switch each other on and off.

`tools/ambmap.py` reads a map with its chains and events into Python
(chapter 11).

## Conversations

A bit in the map's list says which kind of person it is. Someone for
**small talk** has one text of the map to say, and their number is the
number of that text. Everybody else opens the conversation, if the active
member shares a language with them.

A person's file (`NPC_char.amb`, for party members `Party_char.amb`) has
chains of its own, in the same format. Each begins with a `Dia_action`:
"a word was said", "an item was given", with the word or the item.
`Find_DIA_event` takes **the first chain whose head fits** and runs it.

Three things are different. There is no event bit; what may happen only
once has to ask a quest bit. `Break_event` ends the chain as on a map, but
a map exit, a combat and `Dia_end` first close the conversation, so that
they happen on the map. And taking the item is an event as well: without
`Dia_execute` in the chain the person has listened to the offer, but the
item stays with the player.

## Where our library comes in

Maps and events run unchanged, and no event routine touches the hardware.
The library gives them four things.

**The right container.** Thalion's code always asks for `Map_data_file`.
Which of the three files holds the map follows from its number; the same
goes for texts, tiles, labyrinths and walls:

<!-- excerpt engine/src/HULL/FILES_SUP.S tw_gefunden 14 -->
```
tw_gefunden:
        move.w  Map_nr,d0
        cmp.w   #257,d0
        bcs.b   tw_eins
        cmp.w   #300,d0
        bcs.b   tw_zwei
        cmp.w   #400,d0
        bcs.b   tw_drei
tw_zwei:
        move.w  2(a0),d1
        bra.b   tw_out
tw_drei:
        move.w  4(a0),d1
        bra.b   tw_out
```

`a0` points to the file numbers of the three parts. Maps 1–256 are in part
1, 300–399 in part 3, all others in part 2.

**The three worlds.** Size, first map, dawn and dusk of each world
(`World_data`) were never released as source; the build takes the table
from `AM2_CPU` (appendix C), like the travel speeds.

**The clock.** `Realtime` hangs in the map's VBL queue and counts to 500.
Our VBL works the queue off every 1/50 s, also where the screen runs at 60 or 71
Hz, so ten seconds stay ten seconds (`Tick50_due`, `LIBRARY.S`).

**The end.** The last map exit sets `Return_value` and leaves through
`Exit_program`, from the middle of a chain, two loops deep. Ours takes a
fresh stack, gives the machine back and hands the value to the loader,
which starts the right ending:

<!-- excerpt engine/src/MAIN.S quit 6 -->
```
quit:
        jsr     Cache030_zurueck
        bsr     Leave_supervisor
        move.w  Return_value+2,-(sp)
        move.w  #Pterm,-(sp)
        Gemdos
```

How a map gets onto the screen is another matter: C7 for 2D, C4 and
chapter 7 for 3D.

## Things to know when working on it

- **Something does not happen?** In this order: does the square have a
  chain (a character on it comes first)? Is its bit in `Event` set? Does
  the first event suit the start (table above)? Which way does each
  `Query` take? Only then look at the code.
- **A chain may run a hundred times unseen.** Every step onto a square
  with "touched?" goes through `Find_event` and one `Query`. A breakpoint
  on `Handle_event` stops there too; `Current_event_entry_nr` and
  `Current_event_map_nr` say which chain it is.
- **Three exits put the party back.** Leaving a door, a chest or a shop
  calls `Restore_coordinates`: back to the square it came from, else
  the event would start again at once. What counts as "came from" was
  noted before the last step. The eye notes the party's own square first
  (`Save_coordinates`), the hand does not: by the source, leaving a door
  that was touched moves the party back by one step.
- **`Change_icon` finds the layer itself.** A bit in the tile's data says
  whether it is an underlay or an overlay; tile 0 always removes the
  overlay. A change on another map only goes into the list.
- **`Modify` can only take gold and food away.** Giving is `Dia_give`.
- **Type 24, `Remove_member`, is not used** by any map or person, in no
  version we have (1.01, 1.07, 1.22). Its two loops over the items count
  with the wrong register; whoever writes new data must not use it as it
  is.
- **The numbers of chains and events are those of the data.** They
  differ between the versions: 1.22 has two chains less and 123 events
  more than 1.07.

## In the code

| Routine | File | What it does |
|---|---|---|
| `Init_map`, `Exit_map`, `Calculate_map_data_offsets` | `MAP/MAP.S` | load a map, choose its module; leave it |
| `After_move`, `Game_after_move`, `Get_location_status` | `MAP/MAP.S` | what comes with a step; what a square is |
| `Save_coordinates`, `Restore_coordinates` | `MAP/MAP.S` | remember the square, go back to it |
| `Make_2D_move`, `Quad_evaluate`, `Try_3D_move` | `MAP/2D_MAP.S`, `MAP/2D_WILD.S`, `MAP/3D_MAP.S` | the move itself |
| `Update_time`, `Realtime`, `Zzz` | `TIME.S` | the clock |
| `NPC_manager_2D`, `NPC_manager_3D`, `Battle_check` | `PERSONS.S` | the characters |
| `Event_handler`, `Handle_event_chain`, `Find_event`, `Chain_to_next_event` | `EVENTS.S` | above |
| `DIA_event_handler`, `Find_DIA_event` | `EVENTS.S` | the same for conversations |
| `Look`, `Touch`, `Talk` | `ACTIONS.S` | eye, hand, mouth |
| `Access_bit_array`, `Make_modifications`, `Enter_modification`, `Do_change_icon` | `MAIN.S` | the memory of the world |
| `Teildatei_waehlen` | `engine/src/HULL/FILES_SUP.S` | which of the three containers |
| `Exit_program` | `engine/src/MAIN.S` | the way out |
