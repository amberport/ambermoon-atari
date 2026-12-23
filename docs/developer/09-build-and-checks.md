# 9. Build and checks

![The steps of the build](build.svg)

## The builds

| Script | Builds | Needs |
|---|---|---|
| `tools/build_all.sh` | all, one after the other (Falcon, ST, TT, mono): the one build | everything below |
| `tools/build_falcon.sh` | the Falcon programs | `a56` only if the mixer changed: without it the build takes the assembled `musik/musik_dsp.dsp` |
| `tools/build_st.sh` | the ST programs, on its own | no `a56`: under `ZIEL_ST` the mixer drops out |
| `tools/build_tt.sh` | `ENGINETT.TOS`, on its own: the Falcon's sources with `-DZIEL_TT=1`, 68030 | no `a56`: the TT has no DSP, its mixer runs on the processor |
| `tools/build_mono.sh` | the SM124's programs, on its own: the ST's sources with `-DZIEL_ST=1 -DZIEL_MONO=1`, 68000 | as the ST |

Each takes the game files on the command line (`sh tools/build_all.sh
FILE`), which wins over `AMBER_DATEN`. `TESTBUILDS=1` adds the test builds
(below).

All deliver into **one folder, `ATARI/`**, laid out like `Amberfiles/` on
the Amiga: the loaders on top, everything else in
`ATARI/AMBFILES/`. Game files and save games are the same for every
machine, so one folder plays on each, and a save game from one continues
on another. The program names are unique per machine:

| | Falcon | ST | TT | SM124 (ST high) |
|---|---|---|---|---|
| loader (top) | `AMBER.TOS`, one for all (cookie `_MCH`) | the same | the same | the same (`Getrez` 2) |
| engine | `ENGINE.TOS` | `ENGINEST.TOS` | `ENGINETT.TOS` | `ENGINEMO.TOS` |
| fantasy intro | `FANTASY.TOS` | `FANTSYST.TOS` | `FANTSYTT.TOS` | `FANTSYMO.TOS` |
| intro, extro | `INTRO.TOS`, `EXTRO.TOS` | `INTROST.TOS`, `EXTROST.TOS` | `INTROTT.TOS`, `EXTROTT.TOS` | `INTROMO.TOS`, `EXTROMO.TOS` |

Beside the loader lies `CREDITS.TXT`, copied from `tools/credits.txt`
(40 columns, for low resolution); every build delivers it.

`AMBER.TOS` skips a missing program silently. Only the ST and mono builds deliver
`STPAL.DAT`, the precomputed ST palettes (`tools/st_palettes.py build`; deviation D1 in
[chapter 13](13-deviations.md)).

**What a build removes.** Before delivering, each build empties
`ATARI/` and `ATARI/AMBFILES/` except `*.INF` (desktop and music settings
belong to the player) and the files the other builds delivered last time
(`build/delivered_falcon.txt`, `build/delivered_st.txt`,
`build/delivered_tt.txt`, `build/delivered_mono.txt`). A Falcon build alone
thus leaves the other machines' programs of their last builds in place and says so at the end.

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
   `build/am2cpu_daten.i`; `text_labels.py` checks `Text.amb` and writes
   the slots of the text names → `build/textmarken.i` (chapter 8,
   "Text.amb"); `am2cpu_code.py` → `build/am2cpu_code.i` (needs an m68k
   `objdump`).
3. **Constants against Thalion's source** (`ambchest.py`).
4. **YM music from the SNDH**, only with the YM SNDH file: `ym_extract.py
   --sndh` → `build/MUSIK_YM.BIN`.
5. **Delivery** (`deliver_data`, in each machine's step "Game files and
   delivery"): game files renamed to 8.3 (the table is in
   `game_names.py`), save game folders from
   `Save.nn/`, the YM music, `BUILD.TXT`; `*.INF` left alone.

Under `build_all.sh` steps 1–4 and the source checks run once.

## Which version of the game

`AMBER_DATEN` may hold 1.01 German, 1.07 English, 1.20 German, 1.21
German, English or French, or 1.22 German, English, French, Czech or
Polish; the build needs no switch. An engine fits every language of the
version it was built for (chapter 8, "Text.amb"). Czech and Polish 1.22
bring an intro and an extro that are not Thalion's program: before
rebinding either, the Falcon, ST and TT builds ask `thalions_program` in
`build_common.sh` (`amiga_programm.py --thalions`, exit 3 with the reason),
and for such a language they make no intro or extro and go on; the loader
starts the engine without them, and a release package gives these
languages the English ones. All places in our tables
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

It appears in the build's overview and last line and in
`ATARI/AMBFILES/BUILD.TXT`. The start page of `ENGINE.TOS`,
`ENGINEST.TOS` and `ENGINETT.TOS` shows it as its first line without the
language (`… 26-3-1994`), because the engine fits every language of the
version (chapter 3).

**The check at the start.** `Check_game_files` (`MAIN.S`, after
`D3_einrichten`, before the screen opens) compares Thalion's
`Version_string1/2` in the loaded `Text.amb` with those the build was made
for (`build/build_name.i`): version and date, without control bytes and
without the language. If they differ, or `Lade_texte` took nothing,
the engine says on the text screen what it was built for and what it found
(`Find_version` in `WORDS_SUP.S` reads that from any `Text.amb`), asks for
`install.py` with the game files of this version or a build from these,
waits for a key and goes back to the desktop.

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

**The engine** (`tools/build_engine.sh`, called by every build):
step 0, `tools/thalion_fixes.py` (D16, chapter 13), writes the corrected
copies of up to 13 of Thalion's game files into `build/thalion_fixed/`, which
both `vasmm68k_mot` calls and `einheiten_verbinden.py` search before
`AMBER_URCODE`; it reads the game version from the game files and for 1.01 and 1.07 leaves out the nine fixes that change what a saved value means (F6 to F14, chapter 13; the build line says "9 left out"); it stops if a line it expects is not there, and with
`THALION_FIXES=NO` in the environment it leaves the folder empty, so
Thalion's files are assembled unchanged;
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
Thalion's `dc.l <label>` would not run. Then the places of the text
names (chapter 8, "Text.amb"): `engine.s` once more with
`-DTEXT_SCHRITT=168` and a second link, `text_places.py` compares the two
programs and writes the list `build/textstellen.i` (empty for the first
link; its room is fixed, so nothing else moves), `engine.s` a third time
with the list, the final link, and `text_places.py --check` reads the list
back from the program. Only `engine.s` changes in these steps; its
messages go to a log, they are those of the first pass. The ST build sets
`VASM_CPU=68000` and `-DZIEL_ST=1`, the TT build `-DZIEL_TT=1` (68030,
like the Falcon), the mono build the ST's switches and `-DZIEL_MONO=1`.

**The Falcon build** then adds a 68000 cross-check of both units, the
fantasy intro, intro and extro, the loader, the checks (below) and the
appendices of this documentation into `build/doku/`. **Test builds, only
with `TESTBUILDS=1`:** `FEEMESS`, `FEECHECK`, `INTROMES`, `INTROPRF`,
`INTRDIAG`, `EXTRDIAG`, `EXTROPRF` (chapter 10) and `FREQ.TOS`, the one tool
only they need; a player has no use for them. **The ST build** adds the ST palettes
(`STPAL.DAT`, and always the palette editor's page
`build/palette_editor/index.html`; without `node` its check of
`st_group.js` and `contrast.js` against `st_palettes.py` is left out with one warning, the
game files the same), the ST fantasy intro (`FANTSYST.TOS`), the ST intro
(`INTROST.TOS`), the ST extro (`EXTROST.TOS`), its loader and, when it runs alone, the
source checks. **The TT build** delivers `ENGINETT.TOS` (built in
`build/tt/`), the TT's fantasy intro, intro and extro (`FANTSYTT.TOS`,
`INTROTT.TOS`, `EXTROTT.TOS`: the Falcon's sources with `-DZIEL_TT=1`,
through `tools/tt_intros.sh`; chapter 10), the loader and, when it runs
alone, the source checks. **The mono build** delivers `ENGINEMO.TOS` (built
in `build/mono/`), `STPAL.DAT` and the three programs of
`tools/fantasy_mo_build.sh`, `intro_mo_build.sh` and `extro_mo_build.sh`.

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
| `NO_CPU_COOKIE` | every engine (`D3_SUP.S`): `Cpu_kennung` acts as if there were no cookie `_CPU` and tries the processor out (0, 10 or 20), as it must on TOS 1.00–1.04; it never gives -1. For testing that path on a machine that has the cookie (the Falcon and the TT always do) |
| `MEMZAEHLER` | counts what the memory list does into `Mem_zaehler` (`MEMORY.S`), for the debugger |
| `NO_TILEPAIRS` | ST: the 2D map without the tile pairs (`st_paar`, `ST_BLITTER.S`), the way back |
| `NO_BLITFILL` | ST: `Box_fuellen` fills on the CPU again instead of through the blitter (`St_blit_box`), the way back |
| `NO_MOVEMFILL` | ST: without a blitter (plain ST, `PLAIN_ST`, `NO_BLITFILL`) `Box_fuellen` fills in its old loop again instead of through `St_cpu_box` (the full blocks by `movem.l`), the way back |
| `NO_PM2DIRECT` | ST: the way back for `Pm2_direct`: masked blocks of Thalion's data go through `Quelle_aufweiten` and `Maskiert_setzen` again |
| `ST_BLIT`, `ST_BLIT_MIN=n` | ST, measuring: `st_maskiert_16` also through the blitter from n mixed rows on (default 10), the mask words in the blitter's halftone RAM |
| `TOS_IPL6` | ST: keeps TOS's MFP vectors, so TOS's handlers do not let Timer B in (the way back of `St_tos_vor_an`) |
| `COMBAT_ZOOM_OLD` | ST: the combat zoom without `zr_row`, only the old `zst_punkt` (`COMBAT_ST.S`) |
| `COMBAT_ZOOM_CHECK` | ST: every row of the combat zoom drawn both ways and compared; the screen keeps `zst_punkt`'s result (`zck_rows`, `zck_diff`). `tools/combat_check_build.sh` builds `ZOOMCHK.TOS` with it |
| `NO_BLOCKCACHE` | ST: without the central cache (`ST_CACHE.S`), the way back: large blocks and the combat zoom are converted on every call |
| `BLOCKCHECK` | ST: every hit of the central cache is converted as well and compared (`bchk_hits`, `bchk_diffs`: longwords that differ) |
| `POOLCHECK` | ST: the central cache compares even where it would skip the comparison (sets unchanged, source found equal in this frame, a twin), and counts where skipping would have been wrong (`pchk_bd`, `pchk_cd`, `pchk_pd`, `pchk_td`) |
| `CCMESS` | ST, measuring: hits, misses and fills of the central cache by caller, blocks pushed out, rounds, pieces taken and given back (`ccm_*` in `ST_VARS.S`) |
| `SGBCHECK` | ST: `Get_block` for Thalion's format converts point by point as well and counts the blocks that differ (`sgb_chk`) |
| `STE_DMA=1`, `=2` | ST, measuring: Thalion's music on the STE's DMA sound at 6 258 or 12 517 Hz instead of the YM (`MUSIK_STE.S`; chapter 8, "What DMA music would cost"). A normal ST build has none of it |
| `COMBAT_SHAPES_OFF`, `COMBAT_SHAPES_CHECK` | every machine: the combat without the cache of zoomed monsters, or with each replay compared against the point loop (`zkc_hits`, `zkc_diff`). `tools/combat_check_build.sh` builds `SHAPECHK.TOS` with the second |

`RASTER_VERFAHREN` is no
switch: `FALCON_OFF.S` fixes it to `RASTER_RAUM`, the colour banks
(chapter 6).

`THALION_FIXES=NO` is no switch of this table: it is an environment
variable, read by `tools/thalion_fixes.py` (`THALION_FIXES=NO sh
tools/build_all.sh`), not part of `VASM_EXTRA`. It builds the engines
without the bug fixes of D16 (chapter 13).

A diagnostic build overwrites `ATARI/` like a normal one: set it aside,
build normally, then copy it back under a name of its own.

## Release packages

![From the release checkout to the player's ATARI/](packages.svg)

A release package holds the programs of one game version and never the
game files: the player brings those, and `install.py` puts them next to
the programs on the player's PC. Two tools do it, one on our side, one
on the player's.

### `make_packages.py`: building the packages

`python3 tools/make_packages.py GAME_FILES... [--repo DIR] [--ref REF]
[--out DIR]` writes one zip per game version, for every language of it,
named `ambermoon-atari-<VERSION>-for-<game version>.zip`, by default in
`ambermoon_gamedata/packages/`; a folder inside the repository is
refused. One zip serves all languages because the engines fit every
language of a version (chapter 8, "Text.amb"); only Thalion's intro and
extro differ by language.

- It clones the repository into a temporary folder and checks out one
  commit (default `HEAD`), so `BUILD.TXT` names that commit; changes not
  committed are not in the packages, and the tool says so.
- For every game file named it cleans the clone (`git clean -fdx`) and
  runs `build_all.sh` there with nothing of the caller's setup but
  Thalion's source, `objdump` and the vasm/vlink folders of
  `ambermoon_gamedata/`: no `build.cfg`, no `TESTBUILDS`, no `VASM_EXTRA`,
  no YM SNDH, and `AMBER_DOWNLOAD=NO`. A `+` behind the commit in
  `BUILD.TXT` (the build changed a tracked file) stops it.
- It groups the builds by version and date, read from "for the game files
  …" in `BUILD.TXT`. Within a group every program other than the intros
  and extros, and `AM2_CPU` itself, must be the same for each language;
  else it stops, as one package could not hold both.
- **Languages without Thalion's intro.** Some game versions bring an intro
  and an extro that are not Thalion's program (other code, more hunks).
  `amiga_programm.py --thalions intro|extro` tells (exit 3, the reason on
  stdout); `thalions_program` in `build_common.sh` asks it, and the
  Falcon, ST, TT and mono builds then make no intro or extro for that language
  instead of stopping. The loader goes on without them. The package gives
  such a language the English intro and extro, and its README says so; a
  version with neither its own nor English ones stops the tool.
- The zip holds one folder of that name:

  ```
  README.TXT       tools/package_readme.txt, @BUILD@, @GAME@ and @LANGUAGES@ filled in, CR LF
  PACKAGE.TXT      what install.py checks: the version and date, the SHA-256 of AM2_CPU,
                   one line per language with the folder of its intro and extro
  install.py       the player's tool
  tools/           only the modules install.py needs (TOOLS in make_packages.py):
                   game_files.py and the disk readers, thalion_prepare.py with the
                   AM2_CPU readers it uses, build_name.py, game_names.py, ym_extract.py …
  ATARI/           the files in PROGRAMS but the intros and extros: AMBER.TOS,
                   AMBERCFG.PRG, CREDITS.TXT, the engines and fantasy intros of
                   Falcon, ST, TT and SM124, STPAL.DAT, MUSIK_YM.INF, AMBER.INF, BUGREPRT.TOS,
                   and BUILD.TXT naming the version without a language
  languages/<code>/  INTRO*.TOS and EXTRO*.TOS of the same four, for each
                   language that has its own (de, en, fr …)
  ```

  Every entry carries the date of the commit, so the same commit gives the
  same zip.
- **The self-test.** It unpacks each zip into a temporary folder and runs
  its `install.py` once per language, with that language's game files,
  from the package alone, as a player would. It stops if the installed
  `ATARI/` is not, byte for byte, the folder that language's build
  delivered (with the English intro and extro where the build made none;
  a new file of the build must be named in `PROGRAMS` or in
  `game_names.py`, or it would be missing for the player), or if a
  program equals a game file (a game file in `PROGRAMS` by mistake).

### `install.py`: on the player's PC

`python3 install.py [GAME_FILES] [--ym FILE] [--saves OLD_ATARI]
[--target DIR] [--force]`, run from the unpacked package, or by a double
click on `install.py`: started without arguments from a terminal, it waits
for Enter at the end, so the window stays open. It uses only
Python's standard library and the modules in the package's `tools/`, so
it runs on Windows, macOS and Linux. **It checks first and copies
afterwards:** every step that can fail runs before the first file is
written, so a `FAIL` leaves the folder as it was.

1. **Programs.** `ATARI/AMBFILES/BUILD.TXT` must be there (else it was not
   run from an unpacked package); which engines are there gives the
   machines.
2. **Game files.** With nothing named (no game files, no `--ym`, no
   `--saves`) it looks beside `install.py` and in the current folder for a
   folder `Amberfiles` holding `AM2_CPU` (there or one folder below), a zip
   holding `AM2_CPU` or disk images (so a release package's zip is not
   taken), or disk images lying in the folder itself. Exactly one find is
   taken; none, or more than one, is a `FAIL` that names the folders
   searched or the finds, and asks for the name. `game_files.py` turns what
   the player names or the search finds into an
   `Amberfiles` folder: the folder itself, a folder above it, a zip, or
   disk images (ADF, DMS, IPF), unpacked into a temporary folder. For
   Thalion's 1.01 and 1.07 `thalion_prepare.py` lays the files out as
   1.2x, as the build does (D7).
3. **Version.** `build_name.game_files_version` reads the two version
   lines of that `Text.amb`: version and date, then the language. In a
   package `PACKAGE.TXT` decides: version and date must be its own (the
   comparison `ENGINE.TOS` makes at the start), the language one of its
   languages, and `AM2_CPU` the one the programs were built from, by its
   SHA-256. The language's intro and extro from `languages/<code>/` join
   the copies, and `BUILD.TXT` gets the line with the language, as a build
   for these game files would write it. Without `PACKAGE.TXT` (a build from
   the repository) the whole line, language included, must equal "for the
   game files" in `BUILD.TXT`. A package of another version stops here
   with both versions named.
4. **The copies.** The table in `game_names.py` gives each Amiga name its
   8.3 name: the game files, the save game folders `Save.00`–`Save.10` as
   `SAVE.00`–`SAVE.10`, and `Saves` with the files of `Save.00` beside it.
   A missing source stops it.
5. **YM music.** With `--ym`, that file; else it looks for a `*.snd` or
   `*.sndh` beside `install.py`, in the current folder and beside the game
   files whose SNDH header names Ambermoon (`SNDH` at offset 12,
   `TITLAmbermoon` in the first 256 bytes). An ICE-packed file
   (`ICE!`) is reported, not read. `ym_extract.py` takes Big Alec's player
   and pieces out of it and checks every place by SHA-256, as in the
   build, and the result becomes `MUSIK_YM.BIN`. If `MUSIK_YM.BIN` is
   already there, nothing is searched.
6. **The player's files.** Save games, `AMBER.INF` and `MUSIK_YM.BIN`
   belong to the player, not to the package. With `--saves OLD_ATARI`
   those of the old installation replace the package's in the copy list;
   from another game version only after a yes (or `--force`). A
   `MUSIK_YM.INF` of the old installation that differs is reported, not
   taken. Before the first installation (no `SAVES` yet) nothing of the
   player's is there; afterwards, any of the player's files the copies
   would change is copied first to `saves-DATE-TIME` beside `ATARI/`,
   after a yes, or with `--force`. Without a terminal there is no yes.
7. **Copy**, then the report.

**The report.** One line per step with a status word in a fixed column
(`ok`, `missing`, `kept`, `new`, `taken`, `backup`, `FAIL`), coloured
only on a terminal without `NO_COLOR` (on Windows after switching on the
terminal's escape sequences; plain text if that fails). Then "What you
have now", one line per machine read from the engines present,
`MUSIK_YM.BIN` and the `VARIANT` and `MUSIC` lines of `AMBER.INF`, the
save games and the settings. A `FAIL` names the step, says "Nothing
changed." and exits with 1; `make_packages.py` relies on that exit code.

The zips never go into this repository. **Published** as assets of a
GitHub release in `amberport/ambermoon-atari-packages`, one package per
game version; that repository holds only the players' README. For a release `--repo` is the release checkout, so
`BUILD.TXT` names the public commit.

## Symbol map

```
cd engine && vlink -b ataritos -s -tos-flags 7 -N Program .text \
  -N Fast_DATA .data -N Fast_BSS .bss -N Longword_BSS .bss -N Chip_BSS .bss \
  -M -o /tmp/x.TOS engine.o spiel.o > karte.map
```

Exactly the call of `build_engine.sh`, the same for every engine. The
program flags 7: bit 0 (fastload) makes TOS clear only the BSS at
`Pexec`, not the whole free memory, so memory from `Malloc` or `Mxalloc`
need not be zero when it is first used; bits 1 and 2 load the program into
TT-RAM and let its `Malloc` give TT-RAM, on a TT or a CT60 (a machine
without TT-RAM ignores them). `AMBER.TOS` and the fantasy intro, intro
and extro of every machine are linked with flags 1, fastload alone
(`build_loader` in `build_common.sh`, `fantasy_bauen.sh`,
`amiga_bauen.sh`, `fantasy_st_build.sh`, `intro_st_build.sh`,
`extro_st_build.sh`). So no program counts on zeroed memory from TOS: a
block is written whole before it is read, or cleared, as the CPU mixer's
DMA ring is (chapter 8).
`/tmp/x.TOS` must equal `ATARI/AMBFILES/ENGINE.TOS`; with other flags it
differs in the flags long of the header. After a crash: PC
minus the address in "Program at $…" on the start page (or in
`AMBFILES\START.TXT`) is the offset in this map (chapter 3). The objects of
the other machines lie in `build/st/`, `build/tt/` and `build/mono/`; the way
from the bombs to the source line: [H2](howto-2-faults.md), "A crash".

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
