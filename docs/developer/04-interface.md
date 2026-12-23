# 4. The interface

![The name boundary and the two translation units](interface.svg)

## A name is a contract

Thalion's code says `jsr Put_unmasked_block` or reads `Mouse_X`. The
linker only checks *that* the name exists. Whoever defines it takes on
its whole contract:

- input and output registers, and which registers survive;
- the section: data or code. A data name that Thalion addresses with
  `lea` must not lie among routines, or a write through it overwrites an
  `rts`;
- structure length, step width, the behaviour of a macro. `Get` and
  `Free` must not change `d0` and must stay short, because Thalion
  branches over them with `bxx.s`.

The same holds the other way round: when our code calls a name that
moves from our side to Thalion's, our call has to meet Thalion's
contract.

**Where to find a contract:**

1. **At the call sites.** What Thalion's code sets before the call and
   reads after it. Usually that is enough.
2. **In `AM2_CPU`**, when the call sites leave it open:
   `tools/am2cpu_read.py dis <Name>` disassembles Thalion's library
   routine. Places are given as *hunk:offset* (`dis 0:C4A2 -n 8`). What
   counts is the CPU version behind `tst.b Blitter_or_CPU`.

Contracts that are easy to get wrong: `Draw_box` takes two
corners, not position and size; `Put_text_line` returns `a0` behind the
terminating zero; `a5` is not reserved, so every library entry
loads `lea vars,a5` itself; Thalion's rasterisers save no
registers, not even `a5`/`a6`; `Default_MA` is a data record in the
original, not a routine.

## What Thalion hands to the library

| Thalion | Meaning | Ours |
|---|---|---|
| `Screen_depth` = 5 | depth of Thalion's **data** | stays 5. Our screen depth is `PLANES` / `Schirm_ebenen` = 8 |
| `d5` | planes of the source, 1–5; 8 means our own screen format | decides how the source is widened (chapter 6) |
| `d4` | colour offset for the planes from `d5` up | part of the colour |
| `Work_screen` | where to draw | one of our two screens |
| `Raster_list_ptr` of a module | palettes per screen area | colour banks (chapter 6) |
| `Icon_size` = 160 | distance between icons in **Thalion's data** | not the size on our screen |

## Two translation units

As at Thalion: `engine/engine.s` (the library: Thalion's `HULL/`, our
layer, the pieces of `AM2_CPU`) and `engine/spiel.s` (the game: all other
files of Thalion except `FAIRY.S`). It has to be two, because Thalion
defines `Number` and `Control_list_ptr` twice, privately in `HULL`
files.

- `tools/einheiten_verbinden.py` writes the export lists
  (`build/xdef_*.i`). It stops the build if a name is defined in both
  units or in neither.
- Across the units only `jsr`, never `bsr`.
- vasm does not compute with a name from the other unit (`#Name/2-1`).

`engine/engine.s` only includes. The path tells the kind:
`INCLUDE "HULL/FADE.S"` is Thalion's file, found through `-I
$AMBER_URCODE`; `INCLUDE "src/HULL/FADE_SUP.S"` is ours. The order
matters (`start` must come first), and after each of Thalion's files
stands `SECTION Program,code`, because Thalion's files end in BSS.
`engine.s` is also one of the two places in our code that ask for
the machine (`IFD ZIEL_ST`, `IFD ZIEL_TT`): it includes `FALCON_LIB.S`
and `FALCON.S`, `FALCON_LIB.S` and `TT.S`, or `ST.S` and `ST_LIB.S`. The other place is the switch block of
`vorspann.i` (below); chapter 5 has the split.

## `vorspann.i`: Thalion's include file, rebuilt

`tools/originalcode/vorspann.i` replaces the include file Thalion did not
release. It holds:

- **constants and structure offsets** that Thalion's code uses but
  `GAME_OFF.S` does not define;
- **macros**: `Get` and `Free` (memory handles), `Push` and `Pop`
  (`Push Module,Name` becomes `lea Name,a0 / jsr Push_Module`), `LOCAL`
  and `rseven` (Devpac features vasm lacks), `R_palette`, `R_range`,
  `R_end` (raster lists), `music` (entry into the music player's jump
  table), `waitblit`;
- **our extensions**: file number 45 for `Button_graphics`, and the
  **switch block** per machine (`IFD ZIEL_ST`, `IFD ZIEL_TT`, else the
  Falcon): `Schirm_ebenen` (8 on the Falcon and the TT, 4 on the ST), `SCHIRM_RAND`, `MACHINE_NAME` and `MACHINE_YM_ONLY` (the start page,
  chapter 3), `POINTER_PER_LINE`
  (the pointer image per line on the ST, preshifted per position on the
  Falcon), `MEM_RESERVE` (the largest free block of ST-RAM the caches leave,
  chapter 5: 576 KB on the ST, 256 KB on the Falcon and the TT) and the six memory hooks
  through which `MEMORY.S` calls the machine: `MEM_ADDRESS` (the address
  `Claim_pointer` hands out), `MEM_FREE_HOOK` (a handle's block goes),
  `MEM_KILL_HOOK` (all of them), `MEM_FULL_HOOK` (memory ran short after
  the kept blocks went: give some back), `MEM_OLD_HOOK` and
  `MEM_OLD_GO_HOOK` (the machine's oldest revisit item, its age and its
  going). Each keeps every register except a stated `d0`; none may call
  the memory list. What each machine puts there: chapter 5.
  `COLOUR0_REG` is the register of colour 0 for Thalion's diagnostic
  flash (`Farbe0_flackern`): the Videl's long at `$FFFF9800`, the ST's
  word at `$FFFF8240`, the TT's word at `$FFFF8400`.
  `Screen_depth` stays 5 on every machine.
- **the TT's display hooks**, empty on the Falcon and the ST, so that
  both their engines stay as they are. TT low shows 480 lines and cannot
  double lines, so the library keeps drawing into its two screens of 200
  lines and `TT.S` shows a line-doubled copy (chapter 6, "The TT"):
  `SCREEN_RAM` (the `Mxalloc` mode of the two screens in
  `Bildpuffer_anlegen`: 0 ST-RAM, on the TT 3, TT-RAM first, since the
  shifter never reads them), `SHOWN_ROWS` (monitor lines per screen line:
  the screen shake moves the video base by that many), `SHOWN_BASE`
  (`d0` = the address the video base points at for line 0, in
  `Basis_setzen`), `SHOW_NEW_FRONT` (a new `Schirm_vorn`, in
  `Anzeige_setzen` before the base is written), `SHOWN_SPOT x,y` (the
  pointer spot changed in `Schirm_vorn`, in `Zeiger_nachfuehren`; changes
  `d0`–`d1`), `SHOWN_DRAWN` (the library draws into `Schirm_vorn`, in
  `Zeichenliste`; only the flags change) and `MACHINE_VBL` (first thing
  in `Bibliothek_vbl`). Except where stated, each keeps every register.
- **The video base at a swap** (all machines). The hardware reloads the
  base once a frame; if that falls between the writes of its high and its
  middle byte, one frame shows memory 64 KB away (a torn video base).
  `Base_on_swap` (`LIBRARY.S`, from `Anzeige_setzen`) writes only the
  middle and the low byte when the high byte stays. For a new high byte it
  asks `BASE_WRITE_OK` (`d0.l` = the new base; Z clear: write now, Z set:
  not now, the VBL writes it and the swap takes one frame more): the
  Falcon asks the Videl's line counter (`Falcon_base_write_ok`), the ST
  its video counter (`St_base_write_ok`), the TT always writes, since it
  shows a copy. `SCREEN_SAME_HIGH` = 1 (the ST) places the two screens so
  that every base they can have shares the high byte; then the question
  never comes up.

A constant there means what Thalion meant, not what the Falcon has:
`Pal_size` is 32.

Appendix B lists all of it with the number of Thalion's uses.

## Our variables: `FALCON_OFF.S`

`engine/src/FALCON_OFF.S` holds our constants and the variable block that
our routines address relative to `a5` (`p_*`, `v_*`). It is not Thalion's
`GAME_OFF.S`; `engine.s` includes both. Variables that Thalion's code
reads are absolute labels with Thalion's names (`Mouse_X`,
`Button_state`, `VBL_counter`), defined where they belong in our layer.

## Writing a routine of the library

- Read the call sites first, then `AM2_CPU` if needed.
- Save every register the contract does not name as output.
  `tools/register_pruefen.py` checks this in every build; real return
  values go into its `AUSNAHMEN`.
- Call TOS only through the macros `Gemdos`, `Bios`, `Xbios`
  (`FALCON_OFF.S`). TOS 4.04 destroys `d0`–`d2`/`a0`–`a2`; Hatari and
  EmuTOS often do not, so the emulator hides the bug.
- Begin the header comment with **`; Name -- one sentence.`**; that
  sentence becomes the description in appendix B.
- Data that Thalion addresses goes into a data or BSS section
  (`tools/platzhalter_pruefen.py`).

## Traps

Mistakes that are easy to make and hard to find:

- **A contract the call sites do not show is in `AM2_CPU`:** read it with
  `tools/am2cpu_read.py dis <Name>`. Thalion's rasterisers save no
  registers, `a5` and `a6` included; Thalion's callers know that, ours
  must too.
- **A name commits to its whole contract**: registers, section (data or
  routine), structure length, macro behaviour, step width. The linker only
  checks that the name exists. `Get` and `Free` must not change `d0` and
  must stay short; `Put_text_line` returns `a0` behind the end zero;
  `PA_`/`MA_`/`CA_` records are X1, X2, Y1, Y2. Fix a structure offset
  only on a record from Thalion's source, never on an access sequence.
- **A module descriptor left as a zero placeholder** (`ds.b
  Module_data_size` in `AM2_CPU_STUBS.S`) locks every key: when Thalion
  pushes it there is no input list, no `DisInit`, no exit. A module that
  is not built yet needs a real descriptor whose `ModInit` pops it again
  at once.
- **A call can be missing instead of a name.** Thalion's `Push_Module`
  calls no `DisInit` (the caller does), `Pop_Module` no `DisExit`;
  `Reset_PA_stack` must come before `Reset_module_stack` (chapter 3).
- **A record Thalion hands over can still change afterwards**:
  `Init_module` pushes the mouse area, then `ModInit` computes it. The
  library keeps pointers, not copies.
- **`Screen_depth` is 5 and means Thalion's data**, also where Thalion
  uses it for screen buffers. Our screen depth is `Schirm_ebenen` /
  `PLANES`. `Icon_size` (160) is the distance between icons in Thalion's
  data, not on our screen.
- **The block routines clip against the top clip area**, as the
  original does; `Put_unmasked_icon` does not. To draw outside a pushed
  clip area, take it down first.
- **`d5 < 8` means Amiga format** (line-interleaved), `d5 = 8` our screen
  format, for `Put_unmasked_block`, `Put_masked_block2` and `Get_block`.
  Colour 0 stays 0 in every drawing routine; otherwise a background saved
  with five planes comes back in another colour (C1).
- **The bank depends on the place of the `R_palette` in the raster list**
  (first place bank 2, second bank 0, third bank 1), never on what a bank
  holds; the mouse pointer too (C2).
- **The span from `Farbbank_spanne` holds for one drawing call only**;
  afterwards module, raster list or `Work_screen` can change. Code in the
  VBL takes `Rasterbank_spanne`.
- **An entry of the tile cache holds only for the same content**:
  `Get_block` stores backgrounds again and again at the same address, and
  Thalion writes memory without a library call (C1).
- **The time base is inherited** from the desktop mode (`MD_VGA`), never
  fixed: the program runs at RGB (50 Hz) and VGA (60 Hz) (chapter 6).
  Thalion counts VBLs as 1/50 s; at 60 Hz the library holds the VblQ and
  `My_vsync` to that clock (`Tick50_due`, chapter 3).
- **TOS destroys `d0`–`d2`/`a0`–`a2`**; Hatari and EmuTOS often do not.
  Hence only `Gemdos`, `Bios`, `Xbios` (above).
- **vasm warning 2028 is an error** ("signed operand as unsigned"):
  `moveq #Pal_size-1` became `moveq #-1`, and a `dbra` copied 128 KB. The
  build stops on it (chapter 9).
- **vasm runs with `-align`**, as Thalion's assembler aligned `dc.w`/`dc.l`
  and `rs.w`/`rs.l` by itself; a new warning 58 in our code means a
  missing `even` (chapter 9). `opt t-` stands only around Thalion's
  `ACTIONS.S`.
- **Hatari shows no palette changes within a Falcon frame**: for raster
  effects on the Falcon only the hardware is evidence.
- **Redrawing is not rebuilding**: `DisUpd` refreshes, `DisInit` builds
  with a fade.
