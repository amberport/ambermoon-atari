# 9. Build and checks

![The steps of the build](build.svg)

## The builds

| Script | Builds | Needs |
|---|---|---|
| `tools/build_all.sh` | all three, one after the other (Falcon, ST, TT): the one build | everything below |
| `tools/build_falcon.sh` | the Falcon programs | `a56` only if the mixer changed: without it the build takes the assembled `musik/musik_dsp.dsp` |
| `tools/build_st.sh` | the ST programs, on its own | no `a56`: under `ZIEL_ST` the mixer drops out |
| `tools/build_tt.sh` | `ENGINETT.TOS`, on its own: the Falcon's sources with `-DZIEL_TT=1`, 68030 | no `a56`: the TT plays YM, the mixer drops out |

Each takes the game files on the command line (`sh tools/build_all.sh
FILE`), which wins over `AMBER_DATEN`. `TESTBUILDS=1` adds the test builds
(below).

All deliver into **one folder, `ATARI/`**, laid out like `Amberfiles/` on
the Amiga: the loaders on top, everything else in
`ATARI/AMBFILES/`. Game files and save games are the same for every
machine, so one folder plays on each, and a save game from one continues
on another. The program names are unique per machine:

| | Falcon | ST | TT |
|---|---|---|---|
| loader (top) | `AMBER.TOS`, one for all (cookie `_MCH`) | the same | the same |
| engine | `ENGINE.TOS` | `ENGINEST.TOS` | `ENGINETT.TOS` |
| fantasy intro | `FANTASY.TOS` | `FANTSYST.TOS` | none |
| intro, extro | `INTRO.TOS`, `EXTRO.TOS` | `INTROST.TOS`, `EXTROST.TOS` | none |

Beside the loader lies `CREDITS.TXT`, copied from `tools/credits.txt`
(40 columns, for low resolution); every build delivers it.

`AMBER.TOS` skips a missing program silently. Only the ST build delivers
`STPAL.DAT`, the precomputed ST palettes (`tools/st_palettes.py build`; deviation D1 in
[chapter 13](13-deviations.md)).

**What a build removes.** Before delivering, each build empties
`ATARI/` and `ATARI/AMBFILES/` except `*.INF` (desktop and music settings
belong to the player) and the files the other builds delivered last time
(`build/delivered_falcon.txt`, `build/delivered_st.txt`,
`build/delivered_tt.txt`). A Falcon build alone thus leaves the ST and TT
programs of their last builds in place and says so at the end.

**Output: one line per step.** `build_common.sh` gives
the scripts `step NAME` (closes the step before with a tick and its
seconds, opens the next), `note TEXT` (the short note on the step's line)
and `warn TEXT` (shown with `!` under the step and counted in the closing
line). The script that starts first sends its own output and that of every
build it calls into `build/build.log`; only the step lines reach the
terminal, and `VERBOSE=1` shows everything. A step ends badly only by an
exit: the trap on `EXIT` then marks it `✗ FAILED` and shows the last 25
lines of the log, where a path check's "MISSING" line also appears. The
closing line gives the time, the number of warnings, the YM state and the
diagnostic switches; the last line names the build.

The shared part is `tools/build_common.sh` (sourced, not run). **While it
is sourced**, before the first step, it settles what the steps read:

- `ambermoon_gamedata/bin/` and `ambermoon_gamedata/vbcc/bin/` go in front
  of the `PATH`, and it is exported, so every script finds the same tools.
- A name on the command line is checked first, so that a wrong one stops
  before anything is downloaded.
- `tools/fetch_source.py` fetches Thalion's source, only if it is missing
  and its path is the default.
- `tools/game_files.py` finds the game files in what names them, a folder,
  a zip or disk images, and unpacks zips and disks into `build/game_files/`
  (`adf_read.py`; DMS through `dms_to_adf.py`, IPF through `ipf_to_adf.py`).
- `tools/fetch_vbcc.py` fetches vasm and vlink, only if one is missing,
  into `ambermoon_gamedata/bin/` (Linux x86-64).
- `tools/thalion_prepare.py` writes **`build/thalion/Amberfiles`** for
  Thalion's disks (below); from there on `AMBER_DATEN` points at that
  folder. For 1.2x it does nothing.

`AMBER_DOWNLOAD=NO` forbids both downloads. The steps:

1. **Sources and switches** (`prepare`): shows where Thalion's source, the
   game files, the `objdump`, vasm, vlink and the YM SNDH file come from;
   stops if a required one is missing. `a56` is shown, for the Falcon, and
   its absence is no stop. A vasm other than 1.9a, or `VASM_EXTRA` set,
   warns; without the YM SNDH there is a hint. `build_name.py` writes the
   build's name.
2. **Library data from `AM2_CPU`:** `am2cpu_extract.py` →
   `build/am2cpu_daten.i`; `text_labels.py` → `build/textmarken.i`;
   `am2cpu_code.py` → `build/am2cpu_code.i` (needs an m68k `objdump`);
   `intro_auszug.py` → `build/intro_daten.i`.
3. **Constants against Thalion's source** (`ambchest.py`).
4. **YM music from the SNDH**, only with the YM SNDH file: `ym_extract.py
   --sndh` → `build/MUSIK_YM.BIN`.
5. **Delivery** (`deliver_data`, in each machine's step "Game files and
   delivery"): game files renamed to 8.3 (the table is in
   `game_names.py`), save game folders from
   `Save.nn/`, the YM music, `BUILD.TXT`; `*.INF` left alone.

Under `build_all.sh` steps 1–4 and the source checks run once.

## Which version of the game

`AMBER_DATEN` may hold 1.01 German, 1.07 English, 1.20 German or 1.21
German, English or French; the build needs no switch. Polish and Czech
1.21 build the engine and the fantasy intro and stop at the intro, because
their `Ambermoon_intro` is a different program. All places in our tables
and sources are those of **German 1.20**. Three layers carry them to the
other versions, each proved against the file it reads; a version the
tables do not know stops the build, with a message naming the tool that
makes the table.

**`AM2_CPU`.** `am2cpu_places.py` finds the places of 1.20 in a 1.2x
`AM2_CPU`, from anchors the tools already know, with no bytes of Thalion's
code in the repository; for 1.20 every shift is 0. `am2cpu_old.py` lays
Thalion's 1.0x `AM2_CPU` (6 hunks, imploded) out as a virtual 1.21 file (14
hunks), by the ranges in `am2cpu_old_maps.py`, numbers only. `am2cpu_code.py`
checks that every piece it takes comes from Thalion's file, not from a gap
of the virtual image.

**The files 1.0x lacks.** Thalion's disks keep the texts, the item table
and the button graphics inside `AM2_CPU`. `thalion_prepare.py` makes
`Text.amb` in the 1.20 layout, `Objects.amb` and `Button_graphics` from it,
copies `Dict.amb` and `Monster_char.amb` under the 1.2x names, writes
`Saves` (392 zero bytes) and `Save.00`–`Save.10` (copies of `Initial/`), all
into `build/thalion/Amberfiles`. The engine reads them as for 1.2x
(deviation D7, [chapter 13](13-deviations.md)).

**Intro, extro, fantasy intro.** `amiga_places.py` and its map: chapter 10.

The engine stays Thalion's 1.20 source on the older data. Where Thalion
changed a format between 1.01 and 1.20, only a test shows it.

**A new version of the data:** `am2cpu_old_generate.py` (only for an
imploded 1.0x `AM2_CPU`) and `amiga_places_generate.py` write the tables;
both take the 1.20 or 1.21 `Amberfiles` as the reference and are not part
of the build.

**The build's name.** `build_name.py` makes it from the file `VERSION`, the
git commit (`+` for changed files, none without git) and the two version
lines of `Text.amb`:

```
Ambermoon Atari 0.8 (65202f9) for Ambermoon v1.07 26-3-1994 / English
```

It appears in the build's overview and last line, in
`ATARI/AMBFILES/BUILD.TXT`, and on the start page of `ENGINE.TOS`,
`ENGINEST.TOS` and `ENGINETT.TOS` as its first line (chapter 3).

**The check at the start.** `Check_game_files` (`MAIN.S`, after
`D3_einrichten`, before the screen opens) compares Thalion's
`Version_string1/2` in the loaded `Text.amb` with those the build was made
for (`build/build_name.i`). If they differ, or `Lade_texte` took nothing,
the engine says on the text screen what it was built for and what it found
(`Find_version` in `WORDS_SUP.S` reads that from any `Text.amb`), waits for
a key and goes back to the desktop.

## Inside a build

**A new piece from `AM2_CPU`** (step 2). Data goes into the table
`PIECES` of `am2cpu_extract.py` (name, hunk, offset, length, evidence),
Thalion's routines into `STUECKE` of `am2cpu_code.py` (entry name, hunk,
from, to, embedded tables, evidence). A name a routine refers to goes
into `NAMES` in `am2cpu_read.py`, whose disassembler `am2cpu_code.py`
uses. `am2cpu_code.py` stops on
a relocation without a name, a jump out of the piece, a hardware address
or an instruction the 68000 lacks. A piece Thalion calls only on a
68020 (`Draw_floor`/`Draw_ceiling`) goes into `CPU_020` with the evidence,
and may use what `ERLAUBT_020` allows: 32-bit division and multiplication,
nothing else. To read a contract in `AM2_CPU` before that:
`am2cpu_read.py dis <Name>`, or a place as hunk:offset (`dis 0:C4A2 -n
8`, `data 4:76A8 -l 40`, `who 4:76BA`).

**The engine** (`tools/build_engine.sh`, called by all three builds):
`tools/musik_dsp.sh` assembles the DSP mixer with `a56` and requires the
result to equal `musik/musik_dsp.dsp`, or without `a56` takes that file
(Falcon only; a changed mixer means `cp build/musik_dsp.dsp
musik/musik_dsp.dsp`, committed with the source); `einheiten_verbinden.py`
writes the export lists;
`vasmm68k_mot -m68030 -Fvobj -esc -align` assembles both units, `spiel.s`
a second time without `opt t-` to check the one expected message (`-esc`
turns C escapes in strings on, so a path in a string is written
`"AMBFILES\\"`); `vlink
-b ataritos` links and writes the relocation table, without which
Thalion's `dc.l <label>` would not run. The ST build sets `VASM_CPU=68000`
and `-DZIEL_ST=1`, the TT build `-DZIEL_TT=1` (68030, like the Falcon).

**The Falcon build** then adds a 68000 cross-check of both units, the
fantasy intro, intro and extro, the loader, the checks (below) and the
appendices of this documentation into `build/doku/`. **Test builds, only
with `TESTBUILDS=1`:** `FEEMESS`, `FEECHECK`, `INTROMES`, `INTROPRF`,
`INTRDIAG`, `EXTRDIAG`, `EXTROPRF` (chapter 10) and `FREQ.TOS`, the one tool
only they need; a player has no use for them. **The ST build** adds the ST palettes
(`STPAL.DAT`, and always the palette editor's page
`build/palette_editor/index.html`; without `node` its check of
`st_group.js` against `st_palettes.py` is left out with one warning, the
game files the same), the ST fantasy intro (`FANTSYST.TOS`), the ST intro
(`INTROST.TOS`), the ST extro (`EXTROST.TOS`), its loader and, when it runs alone, the
source checks. **The TT build** delivers `ENGINETT.TOS` (built in
`build/tt/`), the TT's fantasy intro, intro and extro (`FANTSYTT.TOS`,
`INTROTT.TOS`, `EXTROTT.TOS`: the Falcon's sources with `-DZIEL_TT=1`,
through `tools/tt_intros.sh`; chapter 10), the loader and, when it runs
alone, the source checks.

**Expected warnings, in every engine build:** vasm 22 in Thalion's
`HULL/NUMERIC.S` line 339 (`dc.l 10000000000`), vasm 58 four times in
Thalion's files (auto-aligned, because of `-align`), vlink 62 (`start` not
referenced). `engine_warnings` in `build_common.sh` counts them (1, 4, 1)
and does not show them; a changed count is a warning, and so is any other
message, shown under the step "Engine". Any of them points to a problem. **vasm warning 2028** ("signed
operand as unsigned") stops the build: once it turned `moveq
#Pal_size-1` into `moveq #-1`, and a `dbra` copied 128 KB.

**vasm 1.9a, not 2.0f:** with 2.0f the cross-check of `opt t-` stops
the engine step (why: [building.md](building.md#tools)).

**Why `-align`:** Thalion's assembler aligned `dc.w`/`dc.l` and
`rs.w`/`rs.l` on its own; without the switch `Search_layer` read a pointer
one byte off. A new warning 58 in our code means a missing
`even`.

## The checks

| Tool | Guarantees |
|---|---|
| 68000 cross-check | no 68020+ instruction in the shared library |
| `am2cpu_code.py` | every extracted piece: named relocations only, no jump out, no hardware address, 68000 instructions (except the 68020-only floor/ceiling) |
| `einheiten_verbinden.py` | no name in both units, none missing |
| `trap_pruefen.py` | our code calls TOS only through `Gemdos`/`Bios`/`Xbios` |
| `register_pruefen.py` | no routine of ours destroys a register it does not declare; return values listed in `AUSNAHMEN`. It does not see macros |
| `vars_pruefen.py` | no two `a5` variables in `FALCON_OFF.S` overlap |
| `platzhalter_pruefen.py` | no placeholder addressed with `lea` in a code section |
| `amiga_names_convert.py --check` | no place of Thalion's intro or extro left in the old form `<label><hunk>+$hex`, which would keep the 1.20 offset in every other version without an error (chapter 10) |
| deviation markers (`grep` in `build_common.sh`) | every `DEVIATION (goal N)` comment carries its number Dn on the same line right behind it (chapter 13) |
| `platzhalter_karte.py`, `vollprobe.py` | which call paths still lead to a placeholder; the complete list of names Thalion never released |

## Diagnostic switches

`VASM_EXTRA="-D<switch>=1" sh tools/build_all.sh` (or `build_falcon.sh`, `build_st.sh`, `build_tt.sh`)

| Switch | Effect |
|---|---|
| `ZEIGERTAKT` | a bar at the top left shows the VBLs per frame |
| `ENDETEST=n` | an end without its own return value counts as ending *n* |
| `SPEICHERTEST=n` | the *n*th memory request after `Init_program` fails once |
| `LADEFEHLERTEST` | the first `Load_subfile` in the game fails |
| `ABSTURZTEST` | an `illegal` about 250 VBL (five seconds) after `Init_program`, four bombs (`Absturz_pruefen` in `MAIN.S`, from `Switch_screens`); the emergency exit must then give back the desktop with its colours, its mouse and no sound |
| `ENTPACKPRUEF`, `RASTERPRUEF` | self-tests of unpacking and raster list; `RASTERPRUEF` writes the Videl's palette, so a TT build with it stops |
| `D3_THALION` | the way back for the whole 3D renderer at once: each of our routines takes Thalion's (`<name>_thalion`, chapter 7); the other half of a measurement with `FRAME_CLOCK` |
| `D3CHECK`, `D3CHECK_PROBE=n` | every 3D frame is drawn ours and Thalion's way and the two buffers compared byte for byte (`D3_FRAME.S`); counters `d3c_*` in the map (frames compared, frames and longwords that differed, first and last difference, both buffers of the first bad frame; `d3c_ways`, Thalion's ways taken). `D3CHECK_PROBE=n` flips one bit of our buffer in frame n: exactly one frame must differ. `tools/d3check_build.sh` builds `D3CHK.TOS` (Falcon), `D3CHKST.TOS` (ST), `probe` also `D3PRB.TOS`. Use `COARSE_WALLS=NO` in `AMBER.INF`: D10 is not pixel exact |
| `SEETHRU_ALL` | with `D3CHECK`: every wall see-through, so the check compares the see-through loops |
| `COARSE_WALLS` | D10 built on: coarse 3D walls while the view moves (a line `COARSE_WALLS=` in `AMBER.INF` still decides) |
| `COARSE_ALWAYS` | every frame coarse, for measuring |
| `PACE_THALION` | the way back for the pace: no 50 Hz clock (`Tick50_due`; the VblQ runs in every VBL, `My_vsync` waits one VBL, so at 60 Hz the game runs a fifth too fast) and no combat pace (`Combat_pace`, chapter 13, D15) |
| `FRAME_CLOCK`, `FC_LIGHT` | a clock for the frame, every engine (`HULL/FRAME_CLOCK.S`): at the start it binds the routines of its sections (3D items, 2D map build and block routines, the VBL in its parts: raster, pointer, Thalion's VblQ, music; on the TT also the copy of a new screen into the shown picture, `Tt_new_front`, as work), then counts each section's own time and the work per frame in Timer C steps, per window of 10 s, with a histogram of the frame times; a window ends early at another map (in 3D also another field) and keeps place, direction and how many frames turned or moved; at the exit it is written as text to a file named after the program (`T89SL.TOS` writes `T89SL.TXT`). The clock never goes back: a time read below the last one is the Timer C tick that is due but not yet counted, and the file's head says how often that happened. `FC_LIGHT` stamps only frame, waiting and VBL, so its frame times are those of play (the full build's wrappers put words on the stack, which turns off the ST's tile pairs). `tools/frameclock_build.sh NAME...` builds the measuring programs |
| `MEMZAEHLER` | counts what the memory list does into `Mem_zaehler` (`MEMORY.S`), for the debugger |
| `NO_TILEPAIRS` | ST: the 2D map without the tile pairs (`st_paar`, `ST_LIB.S`), the way back |
| `NO_BLITFILL` | ST: `Box_fuellen` fills on the CPU again instead of through the blitter (`St_blit_box`), the way back |
| `ST_BLIT`, `ST_BLIT_MIN=n` | ST, measuring: `st_maskiert_16` also through the blitter from n mixed rows on (default 10), the mask words in the blitter's halftone RAM |
| `TOS_IPL6` | ST: keeps TOS's MFP vectors, so TOS's handlers do not let Timer B in (the way back of `St_tos_vor_an`) |
| `PARKCHECK`, `CC_GIERIG` | ST, tests: the checksums of the parks' keys computed on every key; the central cache takes every piece TOS has (Hatari only) |
| `COMBAT_ZOOM_OLD` | ST: the combat zoom without `zr_row`, only the old `zst_punkt` (`COMBAT_SUP.S`) |
| `COMBAT_ZOOM_CHECK` | ST: every row of the combat zoom drawn both ways and compared; the screen keeps `zst_punkt`'s result (`zck_rows`, `zck_diff`). `tools/combat_zoom_build.sh` builds the three programs |
| `COMBAT_SHAPES_OFF`, `COMBAT_SHAPES_CHECK` | ST: the combat without the cache of zoomed monsters, or with each replay compared against the point loop (`zkc_hits`, `zkc_diff`). `tools/shapes_build.sh` builds the programs |

`RASTER_VERFAHREN` is no
switch: `FALCON_OFF.S` fixes it to `RASTER_RAUM`, the colour banks
(chapter 6).

A diagnostic build overwrites `ATARI/` like a normal one: set it aside,
build normally, then copy it back under a name of its own.

## Release packages

`python3 tools/make_packages.py GAME_FILES... [--repo DIR] [--ref REF]
[--out DIR]` builds the packages for testers and players: the programs
without the game. One zip per game version, named
`ambermoon-atari-<VERSION>-for-<game version>-<de|en|fr>.zip`, by default
in `ambermoon_gamedata/packages/`; a folder inside the repository is
refused.

- It clones the repository into a temporary folder and checks out one
  commit (default `HEAD`), so `BUILD.TXT` names that commit; changes not
  committed are not in the packages, and the tool says so.
- It runs `build_all.sh` there with nothing of the caller's setup but
  Thalion's source, `objdump` and the vasm/vlink folders of
  `ambermoon_gamedata/`: no `build.cfg`, no `TESTBUILDS`, no `VASM_EXTRA`,
  no YM SNDH, and `AMBER_DOWNLOAD=NO`.
- A zip holds `README.TXT` (from `tools/package_readme.txt`, with the
  build's name and the game version filled in), `install.py`, the tools
  `install.py` needs, and of `ATARI/` only the programs, `CREDITS.TXT`, `STPAL.DAT`,
  `MUSIK_YM.INF`, `AMBER.INF` and `BUILD.TXT`. Game files and
  `MUSIK_YM.BIN` stay out; the player brings them.
- Then it unpacks each zip and runs its `install.py` with the same game
  files, as a player would. It stops if the result is not the delivered
  `ATARI/` byte for byte (a new file of the build must be named in
  `PROGRAMS` or in `game_names.py`), if a program equals a game file, or
  if `BUILD.TXT` carries a `+` (the build changed a tracked file).

On the player's PC, `python3 install.py GAME_FILES [--ym FILE] [--saves
OLD_ATARI] [--force]` puts the game files and the YM music next to the
programs (chapter 11). The zips never go into this repository.

**Published:** four packages, 1.01 de, 1.07 en,
1.21 de, 1.21 en, as assets of a GitHub release in
`amberport/ambermoon-atari-packages`; that repository holds only the
players' README. For a release `--repo` is the release checkout, so
`BUILD.TXT` names the public commit.

## Symbol map

```
cd engine && vlink -b ataritos -s -tos-flags 6 -N Program .text \
  -N Fast_DATA .data -N Fast_BSS .bss -N Longword_BSS .bss -N Chip_BSS .bss \
  -M -o /tmp/x.TOS engine.o spiel.o > karte.map
```

Exactly the call of `build_engine.sh`, the same for every engine (6 loads
the program into TT-RAM and lets its `Malloc` give TT-RAM, on a TT or a
CT60; a machine without TT-RAM ignores the flags);
`/tmp/x.TOS` must equal `ATARI/AMBFILES/ENGINE.TOS`. After a crash: PC
minus the address in "Program at $…" on the start page (or in
`AMBFILES\START.TXT`) is the offset in this map (chapter 3).

## Emulator and hardware

- `sh tools/hatari/teste.sh [-m rgb|vga]` runs the delivered build in
  Hatari.
  Hatari is good for logic and ratios; it does not show palette changes
  inside a Falcon frame, and TOS there spares registers that TOS 4.04
  destroys. Real hardware decides.
- Hardware tests come in **test rounds**, one round when a topic is
  done, not one test per change. `tools/testpaket.py` packs a round: the
  fixed walkthrough `tools/walkthrough.txt` (every machine, every round)
  on top of one `TESTS.TXT`, then the rows of the working trees (what
  changed, where to look closer) and the builds their tables
  `tools/testpaket_*.tab` name; it uploads the folder to the Falcon
  (uIPtool) or copies it to an SD card.
- Real hardware and the emulator measure speed differently: Hatari rounds
  to whole VBLs and is good only for ratios.
- **Every Hatari run for timing uses the accuracy switches**: `--cpu-exact on --compatible on`, on the Falcon also
  `--data-cache on`; `teste.sh` sets them explicitly instead of relying
  on `~/.config/hatari/hatari.cfg`.
  `--fast-forward on` is harmless for measurements: it only changes the
  speed on the host, not the cycles per VBL; no vsync switch changes the
  emulated machine. Even so, Hatari was 1.7x (2D) to 2.2x (3D) too fast
  against the Falcon, about 4x for the 3D floor (62 instead of 15 cycles
  per pixel on the hardware), because it hardly models the bus wait
  states.
