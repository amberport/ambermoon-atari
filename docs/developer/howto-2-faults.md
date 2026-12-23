# H2. How to find a fault

Recipes for four faults: a wrong colour, a wrong or old picture, a crash, a menu
that takes no input. Each starts with the question that splits the possible
causes in half.

**First, for all of them:** does the original do it too? Look in [chapter
14](14-original-errors.md), and if you can, at the same place on an Amiga or in
an Amiga emulator. What Thalion's game does wrong there is not ours to find.

**A misspelled switch is silent.** `-DNO_BLOKCACHE=1` builds without a word
and changes nothing. If a switch has no effect, compare its name with chapter 9
before you draw a conclusion. The end of the build names the switches it was
given.

- [A wrong colour](#a-wrong-colour)
- [A wrong or old picture](#a-wrong-or-old-picture)
- [A crash](#a-crash)
- [A menu that takes no input](#a-menu-that-takes-no-input)

## A wrong colour

The shape is right, the colour is not. The question: **is the number in the
picture wrong, or the colour behind the number?**

### 1. What should it be?

After an ST build, `build/st_palettes/listing.txt` lists every palette of the
game with Thalion's colours, also for the other machines. Which palette a map
has:

```
awk '/^===/{p=$2" "$3} /used:.* map 258$/{print p": "$0}' build/st_palettes/listing.txt
```

prints `pal 7:     used: 2D map 258`. Which palette stands on which screen
lines, and where Thalion fills it, is in [chapter
6](06-graphics-and-colour.md), "The palettes and who uses them".

### 2. Which number is in the picture?

Stop in the emulator's debugger, or read a savestate. The symbol map ([below](#2-the-map-of-the-same-build)) gives
the offset of `Schirm_vorn`; added to "Program at $…" on the start page it is
the address of a pointer to the picture that is shown. The point x, y is in the
group of words at

| | Address of the group | Words |
|---|---|---|
| Falcon, TT | picture + y × 320 + (x / 16) × 16 | 8 |
| ST | picture + y × 160 + (x / 16) × 8 | 4 |

(x / 16 without the remainder.) Bit 15 − (x mod 16) of the first word is bit 0
of the number, of the second word bit 1, and so on.

### 3. Falcon and TT: read the number

The number is **bank + Thalion's colour** (C2): the upper three bits are the
bank, the lower five the colour.

| Lines | Bank |
|---|---|
| 0 to 36, the first palette of the raster list | 64 |
| from 37, the second (a screen without one keeps 64) | 0 |
| from 133, the third, only in combat | 32 |
| a gradient: colour 25 behind the portraits, colour 9 in the sky | 96 to 255, one number per line |
| colour 0, on every line | 0 |

| What you find | The fault is | Look at |
|---|---|---|
| bank and colour as they should be | behind the number: the register | was the palette set? `Set_fade`, `Platz_setzen`; does Thalion's buffer hold the right 32 words (`Current_pal`, `Combat_pal`)? |
| the colour right, the bank wrong | the drawing routine asked for another line, or did not ask | does it go through `Zeilenfarbe` or `Farbbank_spanne`? A limit from `Farbbank_spanne` holds for one drawing call only. Was the picture drawn at one height and copied to another? |
| the colour wrong | the source | the number of planes (`d5`), the colour offset (`d4`), the address. Then [a wrong or old picture](#a-wrong-or-old-picture) |
| 32 or 64 where nothing should be | the bank was added to colour 0 | the routine lacks the rule "0 stays 0" |
| 96 or more outside a gradient | a stored background was put back on another line | `Bereich_rueck`, `Bereich_nacharbeiten` (`RASTER.S`) |

On the TT the monitor shows a copy of that picture. If the numbers in
`Schirm_vorn` are right and the monitor is not, the copy is missing:
`Tt_new_front`, `Tt_spot`, `SHOWN_DRAWN` (chapter 6, "The TT").

### 4. ST: ask the palette editor first

Thalion's 32 colours share 16 registers, so many colours are a little wrong by
design (C6). Open `build/palette_editor/index.html`, which every ST build
writes, and look at the same palette.

- **The editor shows the same colour.** Then the code is right and the grouping
  is not to your liking. Change it there and put the lines into
  `tools/st_palettes.txt`
  ([its README](../../tools/palette_editor/README.md)).
- **The editor shows it right.** Then compare the number from step 2, which is
  a register here, with the register in `listing.txt`:

| What you find | The fault is | Look at |
|---|---|---|
| the register as listed | its value on this line | the palette change at a border comes late or not at all (`St_raster_int`), or a fade is not finished (`st_regs_bauen`) |
| another register, and only this object | a kept copy, made with another table | [a wrong or old picture](#a-wrong-or-old-picture) |
| another register, everywhere | the palette did not come from the file | is `STPAL.DAT` in `AMBFILES\`, and from this build? Otherwise `St_bauen` groups at run time, unweighted and without your corrections |

If it is wrong only on a plain ST, set `PLAIN_ST=YES` in `AMBER.INF` on an STE:
it then shows the values for three bits per channel.

On the SM124 there are no colours but patterns, and none of this applies
([C9](concepts-9-mono.md)): look at the value (`ST_TAB`), its pattern
(`ST_MUSTER`) and where the point was converted.

### What goes wrong

- **Trusting a screenshot of a raster effect.** Hatari does not show a palette
  that changes inside a Falcon frame. There only the hardware is evidence.
- **Correcting the palette because one object is wrong.** Every other object on
  that map changes with it. One wrong object is almost never the palette.
- **Fantasy intro, intro and extro** have a way of their own
  ([chapter 10](10-amiga-layer.md)); none of the tables above holds there.

## A wrong or old picture

A tile from the last map, a wall with a window that is not there, a monster
with a piece missing. The question: **is it drawn wrong, or kept wrong?** What
is kept and why it should be right is in
[C8](concepts-8-caches.md).

### 1. When does it appear?

| When | Suspect |
|---|---|
| at once, always, at the same place | not a cache: the drawing. For 3D, build with `D3_THALION`, which draws with Thalion's own loops |
| only after a load, or on coming back to a map | a kept file block, or on the ST a parked copy |
| only after another graphic was seen | a block that was painted on without a word to the memory manager |
| only after a fade, at night, or in another part of the screen | a result kept under a key without that thing |
| only in a fight, when a monster changes its distance | the shape cache |

### 2. Take the caches away, one at a time

If the fault is gone without a cache, the cache is involved. Each line is one
build, with `VASM_EXTRA="-D…=1"`:

| Cache | Machine | Without it |
|---|---|---|
| shapes in combat | all | `COMBAT_SHAPES_OFF` |
| central cache | ST | `NO_BLOCKCACHE` |
| tile pairs | ST | `NO_TILEPAIRS` |
| tiles | ST | no switch; for a trial put `addq.w #1,Data_change_count` first in `Main_loop` (`MAIN.S`): every tile is made anew each time round |
| kept file blocks; on the ST also parks and wall forms | all | no switch; for a trial set `MEM_RESERVE` in `tools/originalcode/vorspann.i` to `16*1024*1024`: no machine has that much ST-RAM free, so nothing is kept |

The tile cache of Falcon and TT has no switch and hardly needs one. It
compares the whole tile on every use, so it can only be wrong if something the
picture depends on is missing in its key.

For example, for the ST:

```
VASM_EXTRA="-DNO_BLOCKCACHE=1" sh tools/build_st.sh
```

Everything is slower in such a build. That is no finding.

### 3. Let the program find it

If the fault is rare, a build that compares finds it for you. It draws every
hit a second time from the source and counts what differs:
`COMBAT_SHAPES_CHECK` (`zkc_diff`) on every machine, `BLOCKCHECK`
(`bchk_diffs`) on the ST. The counters are read in the debugger, at "Program at
$…" plus their offset in the symbol map. Play the place and look: anything but
0 is a hit that should not have been one.

### 4. Repair the reason

| The reason | The repair |
|---|---|
| somebody writes into a loaded block | `Invalidate_memory` with the block's handle, before anybody can ask for the same file entry again |
| the picture depends on something the key does not hold | put it into the key |
| graphics come into memory on a new way | count it in `Data_change_count`, as `Load_subfile` and `Get_block` do |

Then build **without** the switch or the trial line, and play the place again.

### What goes wrong

- **Emptying the cache at the place where the fault was seen.** It helps there,
  and the next place that paints on a block has the same fault.
- **Leaving the trial in.** `git diff` before the commit: neither
  `MEM_RESERVE` nor `Data_change_count` may be in it.
- **Two builds, two changes.** Take one cache at a time, or you do not know
  which it was.

## A crash

Bombs on the desktop. The question: **which line of the source was it?** You
need two numbers and the build that crashed.

### 1. The two numbers

- **Where the program lay:** "Program at $…" on the engine's start page, also
  in `AMBFILES\START.TXT`.
- **Where it stopped, the PC:** on an ST, STE or Mega STE start
  `AMBFILES\BUGREPRT.TOS` right after the bombs. Its `BUGREPRT.TXT` holds the PC,
  the registers, the stack and the lines of `START.TXT`. Elsewhere take the PC
  from the debugger or a savestate.

The number of bombs is the kind of crash:

| Bombs | Exception | Usual reason |
|---|---|---|
| 2 | bus error | a wild pointer: a register that a call destroyed, a handle used as an address |
| 3 | address error | on a 68000 a word at an odd address: an `even` is missing; on every processor a jump to an odd address |
| 4 | illegal instruction | the program ran into data |
| 8 | privilege violation | user mode where supervisor mode was expected |

The example in the next steps is an ST build with `ABSTURZTEST`, which crashes on
purpose, loaded at `$0002E604` and stopped at `$0002E9F6`. The offset is the
difference:

```
printf '%08x\n' $((0x0002E9F6 - 0x0002E604))
```

gives `000003f2`. An offset below 0 or above the program's length means that the
PC is not in our program; go on with step 5.

### 2. The map of the same build

It must be the build that crashed: the same commit, the same game files, the
same switches. `START.TXT` names the first two. Build it again if it is gone,
then link once more with a map:

```
vlink -b ataritos -s -tos-flags 7 -N Program .text -N Fast_DATA .data \
  -N Fast_BSS .bss -N Longword_BSS .bss -N Chip_BSS .bss \
  -M -o build/x.TOS build/st/engine.o build/st/spiel.o > build/crash.map
cmp build/x.TOS ATARI/AMBFILES/ENGINEST.TOS
```

`cmp` must stay silent. Where the object files lie:

| | Objects | Program |
|---|---|---|
| Falcon | `engine/` | `ENGINE.TOS` |
| ST | `build/st/` | `ENGINEST.TOS` |
| TT | `build/tt/` | `ENGINETT.TOS` |
| SM124 | `build/mono/` | `ENGINEMO.TOS` |

### 3. The routine

The last name at or before the offset:

```
grep ' reloc,' build/crash.map | sort | awk '$1 <= "0x000003f2"' | tail -1
```

```
  0x000003d8 Absturz_pruefen: local reloc, size 0
```

Write the offset with eight digits and in small letters, as the map does. Take
only lines with `reloc`: the others are constants that happen to have such a
value.

### 4. The line

The assembler can write a listing with the offset of every instruction:

```
eval "$(python3 tools/paths.py --sh)"
cd engine
vasmm68k_mot -m68000 -Fvobj -esc -align -I../build/thalion_fixed \
  -I"$URCODE" -I../tools/originalcode -I../build -DZIEL_ST=1 -DABSTURZTEST=1 \
  -L ../build/crash.lst -o ../build/crash.o engine.s
cd ..
grep -n '^00:000003F2' build/crash.lst
```

```
3985:00:000003F2 4AFC                      449:         illegal
```

Here the offset is in capitals. The number before the instruction is the line
in the source file; the file is the last `Source:` line above it in the
listing. The switches are those of the build:

| | Processor and switches |
|---|---|
| Falcon | `-m68030` |
| ST | `-m68000 -DZIEL_ST=1` |
| TT | `-m68030 -DZIEL_TT=1` |
| SM124 | `-m68000 -DZIEL_ST=1 -DZIEL_MONO=1` |

**If the crash is in the game half,** assemble `spiel.s` instead, and subtract
where that half begins. The map says it at the top:

```
grep 'spiel.o:' build/crash.map
```

```
  spiel.o:  .text 15042(1ff96), …
```

So offset 27ee8 of the program is 27ee8 − 15042 = 12ea6 in the listing of
`spiel.s`. An offset below 15042 is in `engine.s`.

`BUGREPRT.TXT` also shows the 64 bytes around the PC. Compare them with the
listing: apart from addresses, which TOS has moved, they must be the same. If
not, it is not the build that crashed.

### 5. Who called it?

The line that crashed is often innocent, and its caller handed it the wrong
register. The stack in the report holds the return addresses: every long word
that lies in the program's code may be one. Subtract and
look it up as in step 3.

This is also the way when the PC lies outside the program: in the ROM (a TOS
call with a bad argument), or anywhere at all (a `jmp` through a bad pointer).

### What goes wrong

- **A 68000 stops late.** After a bus or address error the PC lies up to a few
  words behind the instruction. Look at the lines before it as well. The
  report's line "address" gives the address that was asked for.
- **The start page of another start.** The address can be another one each
  time. `START.TXT` holds that of the last start.
- **The crash is where the damage shows, not where it was done.** If the
  routine is Thalion's and has run a thousand times before, ask what of ours
  ran before it: a register it did not save, a buffer that was too short.
  `python3 tools/register_pruefen.py` finds some of the first kind
  (chapter 9, "The checks").

## A menu that takes no input

A screen is there, and a click or a key does nothing. The question: **does the
input not arrive, or does nobody want it?** Every screen is a module with a list
for the mouse and one for the keys ([G1](game-1-modules.md)).

### 1. What still works?

| What you see | Go on with |
|---|---|
| the pointer stands still too | the machine hangs. [A crash](#a-crash), step 1: where is the PC? |
| the pointer moves, but no click and no key does anything | step 2. A moving pointer proves little: it is drawn by the interrupt, even if the program itself waits for ever |
| keys work, the mouse does not, or the other way round | step 3 |
| only one button or one part of the screen is dead | step 4 |
| it is the same in **every** screen | the input itself, which is ours: `Mouse_int` and `Maus_vbl` (`LIBRARY.S`), `Read_Mev` and `Read_key` (`VARIOUS_SUP.S`) |

### 2. Does the program ask at all?

You need a debugger and the [map of the same build](#2-the-map-of-the-same-build).
Set a breakpoint on `Handle_input`. The loop of every module calls it once a
frame.

- **It is not reached.** The program is somewhere else, waiting or in an endless
  loop. Stop it: the PC and the return addresses on the stack say where
  ([a crash](#a-crash), steps 3 and 5).
- **It is reached.** The loop runs, and the module on top is asked. Go on.

### 3. Which module is on top?

`Module_Sp` holds its address. Read the 56 bytes there. Every longword in them is
an address in the program; minus "Program at $…" it is an offset for the map:

| Offset | Entry | |
|---|---|---|
| 2 | `DisUpd` | its name mostly tells the module; [appendix D](appendix-d-modules.md) lists them |
| 14 | the mouse list | 0: this module takes no mouse |
| 18 | the key list | 0: this module takes no keys |
| 22 | `ModInit` | names the module as well |

(`Module_Sp` − `ModStack_start`) / 56 is its place in the stack; 0 is the default
module, which belongs to no screen.

| What you find | The fault is |
|---|---|
| the module you see on the screen | its list; step 4 |
| the one below it | yours was popped too early: a `Pop_Module` too many |
| another one, perhaps without a picture | that one was never popped. A module that only holds the mouse button, as `Continuous_Mod`, looks like the one below it |
| both lists 0, the other entries 0 as well | the record is empty: a name was made as a placeholder. It takes no input, so it can never be left |

### 4. What arrives, and which entry should take it?

Set a breakpoint on `Handle_list`. It stops in every frame; without a click `d0`
begins with `$80`, so let it stop only when that byte is another one, and
click. `d0` is the event, `a0` the list. In the first byte stand the mouse
buttons: `$01` left, `$10` right, `$80` none. The next three are the parts of the
screen, from the large to the small one.

The list has three longwords for each entry: mask, value, routine. The first one
with `d0 and mask = value` is called. For "yes or no":

```
Req_Mev: dc.l $01ff0000,$01010000,Req_Yes
         dc.l $01ff0000,$01020000,Req_No
         dc.l 0
```

A left click on the first button is `$0301…` at first (`$02` is added in
the frame in which the button goes down), and `$0101…` while it is held. Both
fit the first line.

| What you find | The fault is |
|---|---|
| only `$80…`, although you click | no click arrives: the queue between `Maus_vbl` and `Read_Mev`, or it was emptied: `Push_Module` throws away what was clicked before |
| the button, but 0 in the other bytes | the point is in no rectangle: the object tree (`Tree_Sp`) is another one, or its edges are wrong. The pointer's place is in `Mouse_X`, `Mouse_Y` |
| the event is right, and no entry fits | mask or value |
| an entry further up fits as well | the order: the first one wins |
| the right routine is called | the input is innocent. Follow the routine: it may find a condition that is not met |

### What goes wrong

- **Looking at the record in the source only.** The stack holds a *copy*, made
  when the module was pushed. −1 in the record means that the entry was taken
  from the module below.
- **A stack that is full.** `Push_Module` then does nothing and says nothing: the
  new screen never comes, and the caller reads an old answer. 15 modules fit.
- **Forgetting the key's form.** The list compares the **Amiga's** key code in the
  second byte and the character in the last. `Read_key` turns the Atari's code
  into it.
