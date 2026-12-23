# G1. Modules: how Thalion's game is put together

Every screen, window and question of Ambermoon is a **module**: the 2D
map, the inventory, a shop, "yes or no", the item hanging on the mouse
pointer. A module is a record of 56 bytes that names its routines, its
input and its colours. The program keeps the open ones on a **stack**; the
top one draws, takes the input and has its timers run. Whoever
understands this stack can find any piece of the game: look for the
module, then for its routines.

The 67 records are in Thalion's `MODULES.S`, the stack in
`HULL/MODULE_C.S`. [Appendix D](appendix-d-modules.md) lists every module
with what it is, its hooks and who opens it.

![The module stack and the calls that hold it](module-stack.svg)

## The record

Two bytes and thirteen longwords. The offsets are ours to define
(`tools/originalcode/vorspann.i`), because Thalion's include file was
never released; the order is that of the records in `MODULES.S`.

| Offset | Field | What it holds |
|---:|---|---|
| 0 | flag | bit 0: local (1) or global (0) |
| 1 | `Module_ID` | a number to ask for the module by, or 0 |
| 2 | `DisUpd_ptr` | *display update*: called in every pass of the loop |
| 6 | `VblQ_ptr` | a list of routines for every 1/50 s: clocks and counters |
| 10 | `ScrQ_ptr` | a list of routines for after every shown frame |
| 14 | `Mev_ptr` | the list of mouse events |
| 18 | `Kev_ptr` | the list of key events |
| 22 | `ModInit_ptr` | called once, when the module is pushed |
| 26 | `ModExit_ptr` | called once, when it is popped |
| 30 | `DisInit_ptr` | builds the whole screen and fades it in |
| 34 | `DisExit_ptr` | fades the screen out |
| 38 | `Raster_list_ptr` | which palette holds from which line (chapter 6) |
| 42 | `Mouse_ptr` | the pointer's shape |
| 46 | `PA_ptr` | the print area: where text goes, and in which colours |
| 50 | `MA_ptr` | the mouse area: where the pointer may move |

Two values are special, and they do not mean the same in every field:

| Value | Fields 2 to 38 | Pointer shape, print area, mouse area |
|---|---|---|
| 0 | none; the step is left out | the default one |
| -1 | *transparent*: the entry of the module below is copied | nothing is pushed, the one in force stays |

So a small window writes only what it needs. The "wait for a click"
module takes everything from below and brings its own two input lists and
its own pointer.

## Global and local

This is the difference that shapes the program:

- **A global module is a change of screen.** `Push_Module` sets it up and
  comes back at once. The loop outside goes on, now with another top
  module.
- **A local module is a call.** `Push_Module` runs a loop of its own and
  comes back when the module has been popped.

```
Push_Module(record):
    empty the keyboard and mouse buffers
    take the next slot; if the stack is full, return and do nothing
    slot.flag = local, if any local module is open, else record.flag
    copy the ID and the ten entries; -1 = the entry of the slot below
    copy pointer shape, print area, mouse area as they are
    if record.flag is global: clear all memory claims, mark the slot
    push the three areas, call ModInit
    if slot.flag is local:
        repeat
            Update_display      the top module's DisUpd
            Handle_input        one mouse event, one key
            Switch_screens      show the frame
        until this module has been popped
```

The loop is asked after **every** step whether its module is still there,
so a key handler can pop the module and nothing of it is drawn again.

**Above a local module everything is local.** The inventory is global: on
the map its `Push_Module` returns at once. Opened from a chest it must
not, because the chest's loop is waiting underneath, so its slot is
marked local whatever the record says. The picture above shows that case.

**Why Thalion has both.** Event screens are local: a door, a chest, a
shop, a combat are steps of an event chain, and the chain goes on when the
screen closes ("if the chest was opened, then …"; [G2](game-2-maps-and-events.md)). With a local
module the chain is simply a routine that calls the next event. The screens the
player opens with a button are global: nothing is waiting for them.

## The four hooks

| | runs | what Thalion's modules do there |
|---|---|---|
| `ModInit` | once, on push | load files, set variables, then build the screen, often by calling the module's own `DisInit` |
| `DisInit` | whenever the screen has to be built again | layout, pictures, buttons, fade in |
| `DisExit` | before another screen comes | fade out |
| `ModExit` | once, on pop | free what `ModInit` loaded, often with a fade out |

`Push_Module` calls only `ModInit`, `Pop_Module` only `ModExit`. The other
two belong to the caller, through `Init_display` and `Exit_display`, which
call the hook of the module that is on top at that moment. That gives the
standard way to another screen and back, which can be read all over the
source:

```
Exit_display            the map fades out         (DisExit of the map)
Push_Module(Camp_Mod)   camp loads and fades in   (ModInit of camp)
   …
Pop_Module              camp frees and fades out  (ModExit of camp)
Init_display            the map is built again    (DisInit of the map)
```

At the end of an event chain `Handle_event_chain` looks whether a picture is
faded in, and makes that last call only if not.

`Pop_Module` takes the slot away **before** it calls `ModExit`. In
`ModExit` the module below is already the top one: drawing there uses its
colours, and a module pushed there lies on it. The combat uses this: its
`ModExit` opens the screen with the loot.

## Input: two lists, first match wins

`Handle_input` turns what the player did into one longword and compares
it with the module's list. An entry has three longwords: a **mask**, a
**value** and the **routine**. The first entry whose masked value fits is
called, with the longword in `d0`; a zero ends the list.

| | Bits 24–31 | 16–23 | 8–15 | 0–7 |
|---|---|---|---|---|
| Mouse | buttons: `$01` left, `$10` right, `$80` none, the pointer is only there | part of the screen, first level | second level | third level |
| Key | shift, control, alt, Amiga … | the Amiga's key code | 0 | the character |

The three levels come from the **object tree** (`Find_object`,
`HULL/OBJECT.S`): rectangles with numbers, each with a rectangle list of
its own. In the 2D map, `$01` `02` `02` means "left button, the part below
the portraits, map window". A module needs no coordinates in its lists, and a mask of
`$00ffff00` says "this part, whatever the button", which is how the
pointer changes over the map and an item's name appears under it.

In one pass one mouse event and one key are carried out. The rest of the
buffer is thrown away, so input does not pile up behind a slow frame.

With a zero in `Mev_ptr` or `Kev_ptr` the module takes no input of that
kind at all.

## Four ways to use a module

**1. A screen.** Exit, push, … pop, init, as above: inventory, camp,
automap, shops.

**2. A question.** The caller puts the parameters into variables, pushes a
local module and reads the answer from a variable, as if it were a
function:

```
Prompt_req(number):                      "Really leave?"
    ReqText_ptr = the text
    Push_Module(Req_Mod)                 returns after yes or no
    return Req_result
```

`InputNr_Mod` (how many), `TacticSel_Mod` (which field),
`MemberSel_Mod` (who), the item selectors and `WSelW_Mod` (which word)
all work like this. Choosing a target and a spell in combat is a row of
such calls.

**3. A grip on the mouse.** `Continuous_Mod` and `Mousemove_3D_Mod` have
no picture. Their `DisUpd` and their colours are -1, so the map goes on
drawing as before; their own mouse list repeats the step while the button
is held and pops the module when it is let go.

**4. A job.** The record is used only for its colours, queues and closed
input, and the work happens in `ModInit`. `CombatDisplay_Mod` is a whole
combat round: `Do_combat_round` is its `ModInit`, plays the round with
drawing calls of its own and pops the module at the end. When the combat
is decided, it pops twice, the round and the combat below it. Both loops
then find their module gone and return, one after the other, to the event
that started the fight.

## Which module opens which

![Which module opens which](module-tree.svg)

There is no list of transitions. A module opens another because a button's
routine, an event or a hook says so. The nine kinds of place and the four
kinds of map are chosen from small tables in `PLACES.S` (`Places`) and
`MAP/MAP.S` (`Init_map`).

## Where our library comes in

Thalion's stack runs unchanged. The library does four things for it.

**The outer loop.** Thalion's source has the loop for local modules only;
the one for the map was in the unreleased part. Ours is the same three
steps:

<!-- excerpt engine/src/MAIN.S Main_loop 5 -->
```
Main_loop:
        jsr     Update_display
        jsr     Handle_input
        jsr     Switch_screens
        bra.b   Main_loop
```

**The two queues.** Nothing in Thalion's source calls `VblQ_handler` and
`ScrQ_handler`. Our VBL calls the first (`Bibliothek_vbl`, `LIBRARY.S`),
every 1/50 s also where the screen runs at 60 Hz; `Switch_screens` and
`Update_screen` call the second after the frame is shown (`Schirmwechsel`
swaps the two screens and waits for the picture). The two `STEP_` macros
around it are empty except on the colour ST, where they time a combat step
([D17](13-deviations.md#d17-a-late-combat-step-leaves-out-the-next-picture-goal-1)):

<!-- excerpt engine/src/HULL/LIBRARY.S Switch_screens 9 -->
```
Switch_screens:
        movem.l d0-d7/a0-a6,-(sp)
        lea     vars,a5
        tst.l   Schirm_vorn
        beq.b   ss_ende
        bsr     Schirmwechsel
        STEP_BEGIN
        jsr     ScrQ_handler
        STEP_END
```

**The colours.** On the Amiga the copper list of a screen stayed in force
when a window opened on it. The library gets the same by walking down the
stack from `Module_Sp` until a module has a raster list:

<!-- excerpt engine/src/HULL/LIBRARY.S zl_stapel 10 -->
```
zl_stapel:
        move.l  Module_Sp,d1
        beq.b   zl_raus
        move.l  d1,a0
zl_modul:
        move.l  Raster_list_ptr(a0),d1
        bne.b   zl_raus
        lea     -Module_data_size(a0),a0
        cmpa.l  #ModStack_start,a0
        bcc.b   zl_modul
```

`d1` is the raster list; from it and the screen line follows the colour
bank on the Falcon (C2) and the palette on the ST (C6). That is why a
requester over the combat picture has the right colours without naming
any.

**The three areas.** `Push_Mptr`, `Push_PA` and `Push_MA` are ours
(`AREAS.S`). They keep **pointers** to Thalion's records, not copies:
`Push_Module` pushes the mouse area first, and some modules compute it in
their `ModInit` afterwards.

## Things to know when working on it

- **The stack holds copies.** A change in the record does not reach a
  module that is already open. What the record points to is shared: a
  change in an event list or a raster list counts at once.
- **15 modules fit** above the default one (`Max_modules` is 16). On a
  full stack `Push_Module` returns without a sign; the caller then reads
  an old answer.
- **A global push drops all memory claims** (`Clear_all_claims`). Code
  that holds a pointer from `Get` must fetch it again afterwards. The pop
  of a global module removes all floating graphics (HDOBs).
- **IDs are for asking.** `Get_module_ID` gives the top module's,
  `Get_under_module_ID` the one below, `Find_module` says whether a module
  is open anywhere. Windows have ID 0, so with a window open
  `Get_module_ID` says 0 and not the screen below it.
- **`InputNr_Mod` names its two queues the wrong way round.** While the
  "how many" window is open, the clock for the status icons counts frames
  and the icons change in the VBL. It does no harm; the other modules have
  them right.
- **Which module is open in a crash?** `(Module_Sp - ModStack_start) / 56`
  is the slot, 0 is the default module. The longword at offset 2 is
  `DisUpd`, at 22 `ModInit`: look them up in the symbol map (chapter 9) and
  then in appendix D.
- **A module does not react?** Look at its record first: an empty
  `Mev_ptr`, a wrong mask, or an entry further up in the list that also
  fits.

## In the code

| Routine | File | What it does |
|---|---|---|
| `Push_Module`, `Pop_Module` | `HULL/MODULE_C.S` | above |
| `Reset_module_stack` | `HULL/MODULE_C.S` | empties the stack, default module into slot 0; at the start and after loading a game (chapter 3) |
| `Init_display`, `Exit_display`, `Update_display` | `HULL/MODULE_C.S` | the top module's `DisInit`, `DisExit`, `DisUpd` |
| `Handle_input`, `Handle_list` | `HULL/MODULE_C.S` | the two lists |
| `Find_object`, `Push_Tree` | `HULL/OBJECT.S` | the object tree; a window can put a tree of its own on top |
| `Basic_DisUpd`, `Basic_abort`, `Basic_exit` | `MODULES.S` | shared pieces: portraits and buttons, "close this", "close this and show the screen below" |
| `Main_loop`, `Restart_game` | `engine/src/MAIN.S` | the outer loop and what comes before it |
| `Zeichenliste` | `engine/src/HULL/LIBRARY.S` | the raster list that holds for a drawing |
