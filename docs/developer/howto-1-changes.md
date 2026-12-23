# H1. How to change something

Recipes: the steps in order, how to see that it worked, and what goes wrong
most often. The reasons are in the chapters they point to.

All commands run from the repository root. A build empties `ATARI/`: copy
your save games away first.

- [A new setting in `AMBER.INF`](#a-new-setting-in-amberinf)
- [An error of the original](#an-error-of-the-original)
- [A routine of the library](#a-routine-of-the-library)
- [A diagnostic switch](#a-diagnostic-switch)
- [A piece from `AM2_CPU`](#a-piece-from-am2_cpu)
- [An ST palette by hand](#an-st-palette-by-hand)

## A new setting in `AMBER.INF`

**When:** the player, or you as a tester, should choose something without a
new build. For a choice only you need, a [diagnostic
switch](#a-diagnostic-switch) is less work.

The example adds `START_PAGE=LONG|SHORT`: the engine's start page stays 5
seconds or 1.

### 1. The reader: `shared/SETTINGS.S`

Every program that reads `AMBER.INF` includes this one file. Four places:

```
; the values, counted from 0
SET_LONG        equ     0               ; START_PAGE
SET_SHORT       equ     1

; set_table, last entry before dc.w -1
        dc.w    Settings_start_page-Settings
        dc.b    "START_PAGE",0,"LONG",0,"SHORT",0,0
        even

; set_help, at the same place in the order
        dc.b    SET_LONG,SET_LONG,SET_FOR_BOTH
        dc.b    "Start page",0
        dc.b    "stays 5 seconds",0
        dc.b    "stays 1 second",0,0
        even

; the results, before Settings_found
Settings_start_page:    dc.b    SET_NONE
```

- `set_table`: the key and its values, each at most 15 characters. The first
  value is number 0, the second 1.
- `set_help`: the default on the Falcon, the default on the ST, the machines
  that show the key (`SET_FOR_*`), the title, and one text of at most 34
  characters per value. `SET_FOR_NONE` hides a developer's key from the
  settings window.
- Add the key to the list in the file's head as well.
- `SET_TEXT_LEN` must hold the line `Settings_text` writes, with every key and
  its longest value. Raise it by the length of your ` KEY=VALUE`.

### 2. The template: `tools/amber.inf`

One line with the default, and its comment behind it:

```
START_PAGE=LONG     ; how long the engine's start page stays: LONG 5
                    ; seconds, SHORT 1 second.
```

The programs read only the first 2 048 bytes of the file. `wc -c
tools/amber.inf` must stay below that.

### 3. The program that obeys

It asks the result byte after `Settings_read` has run. In the engine that
happens once at the start, in `Einstellungen_lesen` (`MAIN.S`):

```
        move.l  #SP_WAIT,d7             ; LONG, and no line at all
        cmp.b   #SET_SHORT,Settings_start_page
        bne.b   .long
        move.l  #SP_SHORT,d7
.long:
```

Compare with the value that changes something, never with the default. A line
that is missing gives `SET_NONE` (-1), so everything else is the default by
itself.

Each program has its own copy of the results: the loader, the intros and the
engine each read the file anew. What the loader reads does not reach the
engine.

### 4. Build and look

`sh tools/build_all.sh`, not a single machine: the reader is in the loader, in
the settings window, in the engines and in most intros.

| Look at | It should |
|---|---|
| `ATARI/AMBFILES/AMBER.INF` | hold the new line. **It will not if the file was already there**: the build keeps an existing one. Add the line, or delete the file before the build |
| the engine's start page | not say "AMBER.INF: unknown …" |
| `AMBERCFG.PRG` | show the title, both texts and "(default)" at the right value; after Start the line is in the file |
| the program with the value, with the other value, and without the line | do what each says; without the line, the default |

### 5. The documentation

The key belongs into [chapter 1](01-getting-started.md), "Run-time switches",
and, if players see it, into the table of
[playing.md](../testers/playing.md), "What each setting does".

### What goes wrong

- **The entry in `set_help` is missing, or stands in another order.** The
  build says nothing. `AMBERCFG.PRG` walks through both tables side by side,
  so from there on it shows texts that belong to another key, or garbage.
- **The line in `tools/amber.inf` is missing.** The game obeys a line written
  by hand, but `AMBERCFG.PRG` writes the whole file anew from this template,
  and the player's line is gone.
- **An `even` is missing** behind an entry: the next offset is read from the
  wrong byte.
- **More than eight keys.** `AMBERCFG.PRG` has room for `KEY_MAX` (8) and
  ignores the rest.
- **An old program beside a new file.** An engine built before the change
  shows the key as unknown and plays on.

## An error of the original

**When:** Thalion's own code does something wrong, on the Amiga as well.
[Chapter 14](14-original-errors.md) lists what is known; look there first.

Where the error lies decides what to do:

| The error is in | Then |
|---|---|
| Thalion's source, the game or `HULL/` | this recipe |
| the library | the code is ours: correct it in `engine/src/`, and add the row to chapter 14 |
| the game files: a map, an item, a text | not in the port. It reads the files as they are; 1.22 corrects many of them |
| fantasy intro, intro, extro | [chapter 10](10-amiga-layer.md): there is no source, only places in a program |

**The limit:** a correction changes lines that are there. If it needs a new
routine, a new variable or a new feature, it is not one: write it into chapter
14 as "not fixed", with the reason.

### 1. Be sure

- Read the lines until you can say what they do and what they should do. Name
  the register, the offset or the branch that is wrong.
- What does the correction rely on? F37, the spell "remove curse", takes the
  character from `a1`, because `Update_weight` leaves it there. So every
  routine between the two had to be read, **Thalion's and ours**.
- Does 1.22 correct it, and in the same way? That is a good sign, but no
  proof: 1.22 corrects only one half of the penalties for items.

### 2. Look for the same error elsewhere

An error of this kind is rarely alone. Gold was compared as a signed number in
11 places of `PLACES.S`: trainer, healer, inn, enchanter and so on, each with
its own copy of the same lines. Search for the variable, not for the line you
know:

```
eval "$(python3 tools/paths.py --sh)"
grep -an 'Total_price' "$URCODE"/*.S
```

This finds ten of the eleven. The last one compares with the price of a single
item, under another name, and turns up only when you go through the file merchant
by merchant.

Always `grep -a`: grep takes some of Thalion's files for binary and then says
nothing.

### 3. Does it change what a save game means?

If a number that is saved would mean something else afterwards, another skill or
another age, add the Fn to `SAVE_GAME_FIXES` in `tools/thalion_fixes.py`. It is
then left out for the game files of 1.01 and 1.07, so that save games still
move between the Amiga and the port.

### 4. The row in `tools/thalion_fixes.py`

Thalion's files are never changed. The tool corrects copies of them in every
build. One row in `FIXES` for each place, for example:

```
    ("F40", "PLACES.S", 1494, ["bpl.s .Ok"],
     [T + "bcc.s" + T + ".Ok" + T + "; FIX F40: gold is unsigned"],
     "(horses and ships: the button stayed off)"),
```

| Field | |
|---|---|
| number | the next free Fn |
| file | as in Thalion's source tree, with the folder: `COMBAT/COMBAT.S` |
| line | the first line, counted in **Thalion's** file. Other fixes in the same file do not move it |
| expected | the code that stands there, one entry per line, without comment; spacing does not matter |
| new | the lines that replace them, with `T` for a tab and `; FIX Fn` in the comment. More or fewer lines than before are fine |
| what | what the player saw |

```
python3 tools/thalion_fixes.py --check
```

must count one place more than before. It checks every row, whatever the game
version.

### 5. Build and play it both ways

| Build | It should |
|---|---|
| `THALION_FIXES=NO sh tools/build_all.sh` | show the error. If it does not, you have not found the place where it happens |
| `sh tools/build_all.sh` | not show it. `grep -rn 'FIX F40' build/thalion_fixed` finds your line in the copy the build used |

To begin right at the place, move a save game there, **after** the build
([H4](howto-4-start-anywhere.md)):

```
python3 tools/set_save_game.py --target ATARI/AMBFILES --slot 1 --map 259 \
  --x 10 --y 9 --direction 3 --name "CELLAR A" --saves ATARI/AMBFILES/SAVES
```

### 6. The documentation

Chapter 14: the row, and whether Pyrdacor's 1.22 fixes it too. Chapter 13,
D16: the effect, and the number of places, which stands there several times.

### What goes wrong

- **"… line 1493 is …, expected …".** The line number is off, or two rows want
  the same line. The message shows what stands there.
- **The fix is there and does nothing.** With 1.01 or 1.07, is it in
  `SAVE_GAME_FIXES`? `build/build.log` says how many were left out.
- **Corrected where it shows, not where it is.** If the value arrives wrong, the
  error is in the caller, and other callers have it too.
- **The rules of the game change.** Turning the parade round made fights feel
  different. That can be right, but it has to stand in chapter 14, or the next
  player reports it as a fault.

## A routine of the library

**When:** a routine is too slow, or cannot do what a new machine needs. Measure
first ([H3](howto-3-measuring.md)): most routines are not worth it.

Whose routine is it? Appendix [B](appendix-b-symbols.md) says where a name is
defined, [C](appendix-c-am2cpu.md) what comes from `AM2_CPU`.

| The routine is | Then |
|---|---|
| ours (`engine/src/`) | change it in place; steps 1, 4, 5 and 6 |
| Thalion's, taken from `AM2_CPU` by the build | ours takes over its name; all steps |
| Thalion's, in the released source | leave it. Only two routines of the 3D view, `rotate_y` and `Quicksort`, are replaced that way, through the table `d3_binds` ([chapter 7](07-3d.md), "The rules of the renderer") |

The example is `draw_zoomshape`, which draws a 3D object: Thalion's comes from
`AM2_CPU`, ours stands in `D3_ZOOM.S`.

### 1. Write down the contract

Before the first line of code, and as the header of the routine: what comes in,
in which register; what goes out; which registers stay; what it writes in
memory. The sources, in this order:

1. every caller. What does it read afterwards without setting it anew?
2. Thalion's routine itself: `build/am2cpu_code.i` after a build, or
   `tools/am2cpu_read.py dis NAME`. The names and places there are those of the
   German 1.20, so give it that file with `--file`; from another version it
   shows the wrong lines, or stops.

If you find nothing about a register, save it.

### 2. Give Thalion's routine another name

One line in the table `UMBENENNEN`, for the 3D view in `tools/am2cpu_3d.py`, for
everything else in `tools/am2cpu_code.py`:

```
    "draw_zoomshape": "draw_zoomshape_thalion",
```

The build still takes Thalion's routine along, unchanged, under the new name.
Thalion's callers now reach yours.

### 3. Begin with the way back

<!-- excerpt engine/src/HULL/D3_ZOOM.S draw_zoomshape 16 -->
```
draw_zoomshape:
        D3_ENTRY
        move.l  sp,fl_caller
        IFD     FRAME_CLOCK
        FC_DIRECT       9,dz_timed
dz_timed:
        ENDC
        IFD     D3_WAYS
        tst.b   D3_thalion
        beq.s   dz_ours
        IFD     D3CHECK
        addq.l  #1,d3c_ways+4
        ENDC
        jmp     draw_zoomshape_thalion
dz_ours:
        ENDC
```

`D3_ENTRY` is for the 3D view only: it notices that a new frame has begun.
`FRAME_CLOCK` makes the routine a section of its own in a measurement. What
matters is the block `IFD D3_WAYS`: in a test build the flag `D3_thalion` leads to
Thalion's routine. In a normal build `D3_WAYS` is not set, and none of it is
there.

Outside the 3D view a switch of its own does the same, as `NO_MOVEMFILL` in
`ST_DRAW.S` keeps the old loop of `Box_fuellen`. Name it after what is taken
away, and give it a row in [chapter 9](09-build-and-checks.md), "Diagnostic
switches".

**Which processor?** What stands in a file that every machine shares must run on
a 68000. The ST build stops at anything else.

### 4. Prove that it does the same

Looking at the screen is not enough. Let the program compare, on the same input:

| | The comparison |
|---|---|
| 3D view | `VASM_EXTRA="-DD3CHECK=1"`: every frame drawn both ways, the buffers compared byte for byte. `d3c_bad` must stay 0, and the place in `d3c_ways` must not: 0 there means that the routine never ran |
| combat zoom | `COMBAT_ZOOM_CHECK`, `COMBAT_SHAPES_CHECK` |
| central cache of the ST | `BLOCKCHECK` |
| anything else | build one after this pattern: old way into a second buffer, compare, count |

The counters are read in the debugger, at "Program at $…" plus their offset in
the symbol map ([H2](howto-2-faults.md#2-the-map-of-the-same-build)).

Look for the edges, not for the usual case: cut off on the left and on the
right, one point wide, nothing at all.

### 5. Measure both ways

The same switch gives you the other half of the measurement:
[H3](howto-3-measuring.md). If the gain is not there, take the routine out again.
A second way that brings nothing is only a second place for errors.

### 6. The documentation

- A routine of ours in place of one of Thalion's is a deviation. It is decided
  before it is built, gets a number Dn and its paragraph in [chapter
  13](13-deviations.md), and the code carries the marker
  `DEVIATION (goal 1) Dn` on one line.
- [Chapter 5](05-our-layer.md): what the file does.
- `python3 tools/doku_listen.py --docs` writes the appendices B and C anew.

### What goes wrong

- **"label <…> redefined".** Step 2 is missing. The many "branch destination out
  of range" behind it only follow from the first error.
- **The build stops and names your routine.** The other way round: renamed, but
  ours is not there, or in a file `engine.s` does not include.
- **"beschreibt ungesichert"** ("writes unsaved") from `register_pruefen.py`:
  the routine changes a register it did not save. If that register is a result,
  it goes into `AUSNAHMEN` in the tool. A macro hides its registers from this
  check.
- **It works in the emulator only.** After a call of TOS, `d0`–`d2` and
  `a0`–`a2` are gone on a real machine; Hatari often leaves them as they were.
- **Right in one place, wrong in another.** A caller reads a register you
  thought was free. Thalion's rasterisers save nothing, and their callers know
  it; other routines keep everything, and theirs rely on that.

## A diagnostic switch

**When:** you want to build the program in two ways: with and without a new
routine, with a counter, or with a fault made on purpose. The player never sees
a switch. For something the player chooses, take [a
setting](#a-new-setting-in-amberinf).

The example adds `NO_KEPT`: `Free_memory` gives a file block back at once instead
of keeping it for the next load ([C8](concepts-8-caches.md)).

### 1. The name

Name it after what it does when it is set. There are three kinds:

| Kind | Name | Example |
|---|---|---|
| the way back: the new code is away | `NO_…` | `NO_BLOCKCACHE` |
| a check or a counter is there | what it checks or counts | `D3CHECK`, `MEMZAEHLER` |
| a number instead of the usual one | the number's own name | `ST_BLIT_MIN=n` |

Search for it first: `grep -rnw NO_KEPT engine shared tools` must find nothing.

### 2. The place

In our own files only, never in Thalion's. In `Free_memory` (`MEMORY.S`):

```
        IFND    NO_KEPT
        MEM_KEEP_HOOK
        bsr     Mem_halten              ; keep the block
        bra.b   fm_out
        ENDC
fm_weg: MEM_FREE_HOOK
        bsr     Mem_weg                 ; give it back
```

**Without the switch the code must be what it was.** So a way back is an `IFND`
around the new code, a check an `IFD` around the check. Variables that only the
check needs go into the same `IFD`.

A number gets its usual value where no other is given:

```
        IFND    ST_BLIT_MIN
ST_BLIT_MIN     = 10
        ENDC
```

A switch that several files ask belongs into `tools/originalcode/vorspann.i`,
which both halves of the program include.

### 3. Build both

```
sh tools/build_falcon.sh
cp ATARI/AMBFILES/ENGINE.TOS build/normal.tos
VASM_EXTRA="-DNO_KEPT=1" sh tools/build_falcon.sh
```

| Look at | It should |
|---|---|
| the normal build against the one before your change: `cmp -l OLD NEW \| wc -l` | the same size and fewer than a hundred bytes. They are the build's name, in which the commit stands |
| the build with the switch against the normal one | differ. If the two are equal, the switch does not reach your code |
| the end of the build | "diagnostic switches: -DNO_KEPT=1" |
| every machine whose files you touched | build, with the switch as well: a branch can be too short only with it |

### 4. The documentation

A row in [chapter 9](09-build-and-checks.md), "Diagnostic switches": for which
machine, what it does, which counters to read. A way back also belongs to the
deviation it takes back ([chapter 13](13-deviations.md)).

### What goes wrong

- **`-DNO_KEPT=0` switches it on.** `IFD` asks whether the name is there, not for
  its value. To switch it off, leave it out.
- **A misspelled name builds without a word** and changes nothing. That is why
  step 3 compares.
- **A program without a label.** Neither `BUILD.TXT` nor the start page names
  the switches. Copy such a program away under a name of its own and build
  normally again, or the next test runs with it.
- **The switch stays for ever.** When the new way has proved itself and nobody
  needs the comparison, take out the switch, the old code and the row.

## A piece from `AM2_CPU`

**When:** Thalion's code calls a routine or reads a table that is in no released
file. It is then in the library, and the library is only in the Amiga program
`AM2_CPU` ([chapter 13](13-deviations.md), D2). The build can take the piece from
there. No name is missing today, so this recipe is for a new comparison, or
for replacing a routine of ours.

| The piece is | Then |
|---|---|
| a table, a picture, a palette | `tools/am2cpu_extract.py`; step 5 |
| a routine that only reads and writes memory | `tools/am2cpu_code.py`; all steps |
| a routine that touches the screen, the blitter, a chip or the operating system | write it yourself, after what Thalion's does; steps 1 and 2 |

The example is `Copy_memory`: `d0` bytes from `(a0)` to `(a1)`.

**All places are those of the German version 1.20**; the build moves them for the
other versions. So you need the `AM2_CPU` of that version, called `$A` here.
From any other the tool shows wrong lines.

### 1. Find it

Look for a caller in Thalion's source whose lines cannot be mistaken, and
search for its bytes. `Relocate_zoom_buffer` in `3D_MAP.S` begins with
`movem.l d0/d7/a2,-(sp)` and `jsr Copy_memory`:

```
python3 tools/am2cpu_read.py --file $A find 48e781204eb9
python3 tools/am2cpu_read.py --file $A dis 0:10AAA -n 2
```

```
0:$10AAA
  10aaa  moveml %d0/%d7/%a2,%sp@-
  10aae  jsr 0x247c4                             ; -> 0:$247C4
```

The name is often called from many places. `who 0:247c4` lists them; a second one
that fits the source is the proof.

### 2. Read it

```
python3 tools/am2cpu_read.py --file $A dis 0:247C4
```

The last lines are `24834 moveml %sp@+,%d0-%a4` and `24838 rts`. So the piece
goes from `$247C4` to `$2483A`, the first byte **behind** the `rts`. Now write
down the contract, as for [any routine](#1-write-down-the-contract). Here:

- all registers stay; the areas may overlap;
- it moves **words**: a 68000 stops with an address error when one of the
  addresses is odd, and an odd length is rounded up.

Ours copies between odd addresses as well. So Thalion's could not simply
take its place, although it would build without a word.

A 3D routine tests `Blitter_or_CPU` first and has two bodies. The right piece is
the one for the CPU.

### 3. The row in `tools/am2cpu_code.py`

In `STUECKE`:

```
    ("Copy_memory", 0, 0x247C4, 0x2483A, [],
     "jsr in Relocate_zoom_buffer (3D_MAP.S), 0:$10AAE"),
```

name, hunk, from, to, tables inside the piece, and the proof. A new variable or
a jump target outside gets its name in `NAMES` (`am2cpu_read.py`). If a routine
of ours has the name already, give Thalion's another one in `UMBENENNEN`,
`"Copy_memory": "Copy_memory_thalion"`. Both are then in the program and can be
compared ([a routine of the library](#a-routine-of-the-library)).

### 4. Try it on 1.20 first

```
python3 tools/am2cpu_code.py --datei $A --out build/try.i
```

Here the messages are exact:

| Message | Meaning |
|---|---|
| "does not end with rts/rte/jmp/bra" | the end is wrong; the message shows the last instruction it read |
| "relocation to … has no name" | the piece uses a variable or calls a routine: name it, or take that piece too |
| "target … outside the piece" | a branch leaves it: the piece is longer, or the start is wrong |
| "absolute address without relocation" | it touches a chip of the Amiga. It is no memory routine |
| "not a 68000 instruction" | a table between the instructions that is not listed, or code for a 68020 |

Then the normal build with the game files you use, and one with files of 1.01,
1.07 and 1.22 each: the place must be found in all of them.

### 5. A table

One row in `PIECES` of `tools/am2cpu_extract.py`: name, hunk, offset, length and
what it is. One row in `CODE_PROOFS`: the place of an instruction that loads the
table's address. The build then stops if that instruction ever points somewhere
else. `am2cpu_read.py --file $A data 4:76A8 -l 32` shows the bytes.

### 6. The documentation

The piece belongs to deviation D2 in [chapter 13](13-deviations.md).
`python3 tools/doku_listen.py --docs` writes it into
[appendix C](appendix-c-am2cpu.md).

### What goes wrong

- **"no shift of hunk 9 lets every piece fit"** with the files of another version.
  The message names the wrong place: the new piece does not fit. Do step 4,
  which says why.
- **"label <Copy_memory> redefined".** Ours is still there. The many "branch
  destination out of range" behind it only follow from that.
- **Bytes in the repository.** `build/am2cpu_code.i` and `build/am2cpu_daten.i`
  hold Thalion's code and graphics. They stay in `build/`; only the places go
  into the tools.

## An ST palette by hand

**When:** on the colour ST a map, a fight or a screen has a colour that does not
please: a brown bridge in the green of the meadow, a grey with a tint. The ST
shows 16 colours for Thalion's 32, so something always gets lost;
here you decide what ([C6](concepts-6-st-colours.md)). Is it only one
object, or only sometimes? Then it is a fault:
[H2](howto-2-faults.md#a-wrong-colour).

### 1. Which palette is it?

After an ST build, for map 258:

```
awk '/^===/{p=$2" "$3} /used:.* map 258$/{print p": "$0}' build/st_palettes/listing.txt
```

prints `pal 7:     used: 2D map 258`. The portraits and the inventory are `main`,
the lower half of a fight is `tactic`, its picture `combat NN`.

Look in the same file what else uses the palette. Palette 1 is the whole world map
of Lyramion.

### 2. Change it in the palette editor

Open `build/palette_editor/index.html`, which every ST build writes, and choose
the palette. Try the means in this order, from the coarse to the fine:

| | What it does | Use it when |
|---|---|---|
| **method** | groups all colours anew | the whole picture is wrong |
| **UI registers** | takes registers from the window frames for the map | the map has too few colours |
| **own register** | keeps a colour apart | one colour is lost in another: the bridge |
| **ignore** | a colour no longer counts | a colour that is never seen pulls a register away |
| **register value** | sets the colour itself | the groups are right and the shade is not |

The first four still hold when you choose another method. A register
value holds only for the group it was made for, so take it last.

Compare at both settings, STE and ST: a plain ST has 8 steps for each of red,
green and blue, an STE 16.

### 3. Into the file

**Copy lines**, and put them into `tools/st_palettes.txt` **in place of** the lines
this palette has there. The head of the file explains every form.

### 4. Build and look

After one full ST build, the palettes alone take about half a minute:

```
python3 tools/st_palettes.py build -o build/STPAL.DAT
```

Copy that file into `AMBFILES\` on the Atari and start the game again. It reads
the file once, at the start; the program stays the same.

| Look at | Because |
|---|---|
| the map, and another one with the same palette | the change is in both |
| in a 3D map: by day and at night, with and without a torch | the light dims colours 1 to 15, by hand or not |
| a window over the map | it shares the palette |
| `PLAIN_ST=YES` in `AMBER.INF` | the values of a plain ST, shown on an STE |

At the end the normal build, `sh tools/build_st.sh`.

### What goes wrong

The tool stops and names the line:

| Message | Reason |
|---|---|
| "cannot read 'pal 7 ste 3 A8'" | a value has three digits, 0 to F for `ste` and 0 to 7 for `st`; colours are 1 to 31, registers 1 to 15 |
| "pal 7 and pal 8 are the same palette; correct it under one name only" | the game has it twice; use the first name |
| "names palettes the game does not have" | the number is wrong |
| "a combat palette takes the UI ramp of tactic; no ramp line" | change it at `tactic` |
| "own group …: on a 3D map only colours 1..15" | the others are not dimmed with the light and have registers of their own |

And without a message:

- **Nothing changes in the game.** The old `STPAL.DAT` is still on the Atari, or
  the game files there are of another version. A palette that is not in the file
  is computed while the game runs, without your lines.
- **A register value sits on the wrong colour.** The groups changed after it was
  set, and the number now means another group. Open the palette in the editor
  again.

On the SM124 this file has no effect; there a colour is a pattern
([C9](concepts-9-mono.md)).
