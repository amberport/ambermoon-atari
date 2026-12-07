# 11. Tools

![The tools in seven groups](tools.svg)

Everything in `tools/` runs on the host, not on the Atari, except the
small Atari programs in their own folders (`tools/st_rand/`,
`tools/ambercfg/`, `tools/bugreport/`). The Python tools need Python 3.9 or newer and the
standard library only; `PIL` is loaded only where a tool writes a picture. Most of them are
German inside, comments and messages; their header says what they are
for.

The tools fall into seven groups:

1. **Paths and build**: where the outside material lies, and the build
   scripts.
2. **Build-time extracts**: what the build takes out of Thalion's files,
   so that nothing of Thalion's has to go into the repository.
3. **Reading the game data on the host**: the formats, for looking and
   for checking.
4. **Checks**: what runs after every build and what you call by hand.
5. **Testing, hardware and measuring**: the emulator, the test package,
   crash reports, save games, measuring versions.
6. **The ST's own tools**: palettes and the ST intros.
7. **Programs on the Atari**: the settings dialog beside the loader.

Chapter 9 says what the build does step by step and what each check
guarantees. This chapter is the index: what each tool is for, how to
call it, what it needs.

**Outside material.** Most tools read Thalion's source (`AMBER_URCODE`)
or the game files (`AMBER_DATEN`). They ask `tools/paths.py` for both
(chapter 1). Whatever a tool writes from them goes to `build/` or to a
folder you name, never into the repository.

## 1. Paths and build

| Tool | What for | Call |
|---|---|---|
| `paths.py` | where Thalion's source, the game files, the YM file, the TOS image and `objdump` lie, and the test Falcon's network address (`AMBER_FALCON`): environment variable, then `build.cfg`, then `ambermoon_gamedata/` next to the repository. Every other tool imports it; `paths.amberfiles()` and `paths.daten()` give the game files' folder for every form of `AMBER_DATEN`, a zip or disk images through `game_files.py` into `build/game_files/` | `python3 tools/paths.py` shows each key, `found`/`missing` and where from; `--sh` gives shell assignments |
| `build_all.sh` | the one build, all three machines into `ATARI/` | `sh tools/build_all.sh [GAME_FILES]`; `TESTBUILDS=1` adds the test builds |
| `build_falcon.sh`, `build_st.sh` | one machine each | `sh tools/build_falcon.sh [GAME_FILES]`, `sh tools/build_st.sh [GAME_FILES]` |
| `build_common.sh` | the shared part: sources, extracts, delivery, source checks, and the output (one line per step, the rest into `build/build.log`, `VERBOSE=1` shows all). Sourced by the two, not run | — |
| `game_files.py`, `adf_read.py`, `dms_to_adf.py`, `ipf_to_adf.py` | the game files in what `AMBER_DATEN` or the command line names: a folder, a zip, disk images, into `build/game_files/`; `adf_read.py` reads an ADF, `dms_to_adf.py` and `ipf_to_adf.py` turn a DMS or an IPF into one. `dms_to_adf.py` is pure Python and reads the methods NONE, SIMPLE and HEAVY 1 and 2 (Thalion's English 1.07 uses HEAVY 2 and gives the same ADF as `xdms`); for any other method `game_files.py` asks the program `xdms` | called by `build_common.sh`; `python3 tools/adf_read.py IMAGE.adf` lists the files, `python3 tools/dms_to_adf.py IN.dms OUT.adf`, `python3 tools/ipf_to_adf.py IN.ipf OUT.adf` |
| `fetch_source.py` | Thalion's source when it is missing: a clone or zip in `ambermoon_gamedata/`, else the tested commit from GitHub; checked by SHA-256. `AMBER_DOWNLOAD=NO` forbids the download | called by `build_common.sh` |
| `fetch_vbcc.py` | vasm 1.9a and vlink 0.17a when they are missing, out of the vbcc package into `ambermoon_gamedata/bin/`, Linux x86-64 only; checked by SHA-256. `AMBER_DOWNLOAD=NO` forbids the download | called by `build_common.sh` |
| `build_name.py` | the build's name from `VERSION`, the commit and the version lines of `Text.amb` | writes `build/build_name.i` and `build/BUILD.TXT`; called by `build_common.sh` |
| `game_names.py` | the one table: Amiga name of a game file → 8.3 name. Read by the delivery in `build_common.sh`, `install.py` and `set_save_game.py`. The other side is `dn_tabelle` in `FILES_SUP.S` and `sp_tabelle` in `SPIELSTAND.S`; both change together | `python3 tools/game_names.py files\|saves` prints one pair per line |
| `make_packages.py` | not part of the build: the release packages, one zip per game version, the programs without the game (chapter 9). Builds a clean clone of one commit, writes the zip with `README.TXT` from `package_readme.txt` and `install.py`, then installs it as a player would and stops if the result differs from the build | `python3 tools/make_packages.py GAME_FILES... [--repo DIR] [--ref REF] [--out DIR]`, default `ambermoon_gamedata/packages/`; for a release `--repo` is the release checkout |
| `install.py` | not part of the build: for a package of ready-built programs, which holds no game files. In a package it lies at the top, the tools it needs in `tools/` below it. Copies your game files (folder, zip, ADF, DMS or IPF images) into `ATARI/AMBFILES/` under their 8.3 names, on the PC, and writes `MUSIK_YM.BIN` from Big Alec's SNDH through `ym_extract.py` (`--ym FILE`, or it looks for a `*.snd`/`*.sndh` naming Ambermoon beside itself, in the current folder and beside the game files). Checks first: all files there, the version the programs were built for (`BUILD.TXT`). Save games and settings that would change: it asks, and on yes backs them up to `saves-DATE-TIME` beside `ATARI/`; `--force` replaces them without the question, after the same backup. `--saves OLD_ATARI` takes the save games, `AMBER.INF` and `MUSIK_YM.BIN` of an older installation, for a new release. Thalion's disks go through `thalion_prepare.py` (D7). Reports one line per step with a status word (`ok`, `missing`, `kept`, `new`, `taken`, `backup`, `FAIL`; coloured on a terminal unless `NO_COLOR` is set), then what each machine now has, read from `BUILD.TXT`, `MUSIK_YM.BIN` and `AMBER.INF`; a `FAIL` changes nothing and exits with 1 | `python3 tools/install.py GAME_FILES [--ym FILE] [--saves OLD_ATARI] [--target DIR] [--force]` |
| `package_readme.txt` | the `README.TXT` of a release package, for the player: what to bring, installing, music, updating, problems; `@BUILD@` and `@GAME@` are filled in by `make_packages.py` | read by `make_packages.py` |
| `build_engine.sh` | the engine from its two units: export lists, vasm, vlink | `sh tools/build_engine.sh ZIEL.TOS [OBJEKTORDNER]`; called by the builds |
| `musik_dsp.sh`, `dsp_lod.py` | the DSP mixer `musik/MUSIK_DSP.A56` with `a56`, and its output turned into the image `Dsp_ExecBoot` loads (at most 512 words, P memory only). The result must equal `musik/musik_dsp.dsp`; without `a56` the build takes that file | called by `build_engine.sh` and `amiga_bauen.sh` |
| `fantasy_bauen.sh` | the fantasy intro alone, into `build/`; with `TESTBUILDS=1` also its test builds | `sh tools/fantasy_bauen.sh` |
| `amiga_bauen.sh` | intro or extro alone, into `build/` | `sh tools/amiga_bauen.sh intro\|extro` |
| `tt_intros.sh` | the TT's fantasy intro, intro and extro: the Falcon's sources with `-DZIEL_TT=1` into `build/FANTSYTT.TOS`, `INTROTT.TOS`, `EXTROTT.TOS` (chapter 10); called by `build_tt.sh` | `sh tools/tt_intros.sh` |
| `einheiten_verbinden.py` | the export lists between `engine.s` and `spiel.s`; stops on a name in both units or in neither | called by `build_engine.sh` |
| `doku_listen.py` | appendices A–C of this documentation | every Falcon build writes them to `build/doku/`; `--docs` writes them here |
| `doc_pictures/` | the pictures of this documentation: `svgkit.py` draws boxes and arrows in the style of `architecture.svg`, one script per picture; `architecture.svg` and `st-caches.svg` are drawn by hand. `lower_border.py` draws `lower-border-intro.png` and `lower-border-fairy.png` (chapter 13, D14) from Hatari frames of the Falcon intros at RGB, which show all 256 rows; its header names the frames | `python3 tools/doc_pictures/make.py` (writes into `docs/developer/`); `python3 tools/doc_pictures/lower_border.py FRAMES [OUT]` |
| `originalcode/vorspann.i` | not a tool but the stand-in for Thalion's unreleased include file (chapter 4) | included by the build |

The partial builds write to `build/` only; only `build_falcon.sh` and
`build_st.sh` deliver to `ATARI/`.

## 2. Build-time extracts

Thalion's source does not contain the library, its data, the intro and
extro programs or the music player; they exist only as translated Amiga
programs in the game files. These tools take out what the build needs,
each piece at a place they check, and write it to `build/`. None of it
is read at run time, and none of it is committed. The places in their
tables are those of German 1.20; for 1.01, 1.07 and 1.21 they are moved
first (chapter 9). If a check fails, the tool stops the build: a version
the tables do not know would otherwise build into something wrong. Each
deviation from the two goals behind them is in [chapter 13](13-deviations.md).

| Tool | Takes | From | Writes |
|---|---|---|---|
| `am2cpu_extract.py` | the library's data: main palette, window tiles, status bar, font … (table `PIECES`) | `AM2_CPU` | `build/am2cpu_daten.i` |
| `am2cpu_code.py` | Thalion's pure memory routines: the 3D rasterisers, `Fade_colour`, `Lob_core` …, disassembled with `objdump` and checked (named relocations only, no jump out, no hardware address, 68000 only) | `AM2_CPU` | `build/am2cpu_code.i` |
| `am2cpu_3d.py` | not a tool of its own: the 3D renderer's tables that `am2cpu_code.py` reads `UMBENENNEN`: Thalion's routines our renderer replaces by name, emitted as `<name>_thalion`; `EINSPRUENGE`: the entries inside Thalion's pieces ours may call, and the names of Thalion's loops ours stand in for; `EINGRIFFE` stays empty (no byte of Thalion's code is changed; chapter 7) | — | — |
| `am2cpu_read.py` | the reader under both: hunks, relocations, disassembly, the names (`NAMES`); also by hand, group 3 | `AM2_CPU` | — |
| `text_labels.py` | where each of the library's texts lies in `Text.amb` (D5) | `Text.amb` of any of the versions | `build/textmarken.i` |
| `thalion_prepare.py` | Thalion's disks (1.01, 1.07) laid out as 1.2x: `Text.amb`, `Objects.amb`, `Button_graphics` made from `AM2_CPU`, the other files they lack copied (D7). For 1.2x it does nothing | `AM2_CPU`, `Initial/` | `build/thalion/Amberfiles` |
| `am2cpu_places.py` | the 1.20 places of `AM2_CPU` in a 1.2x file; for 1.20 every shift is 0. A module of the two extracts above | `AM2_CPU` | — |
| `am2cpu_old.py`, `am2cpu_old_maps.py` | Thalion's 1.0x `AM2_CPU` read as a virtual 1.21 file; the maps are numbers only | `AM2_CPU` | — |
| `amiga_places.py`, `amiga_places_maps.py` | the 1.20 places of intro, extro and fantasy intro in another version (chapter 10); the maps are numbers only | the three programs | — |
| `intro_auszug.py` | the texts of the start menu (D4) | `Ambermoon_intro` | `build/intro_daten.i` |
| `ym_extract.py` | Big Alec's YM player and pieces, Timer B bound back to Timer D, checked by SHA-256 against the block tested on the hardware | `ambermon.snd` (`AMBER_YMSNDH`) | `build/MUSIK_YM.BIN` |
| `amiga_programm.py` | intro and extro: hunks, K1 (hardware operands), K2 (`BLTSIZE` → trap), K3 (our hooks); every place is in `PROGRAMME` | `Ambermoon_intro`, `Ambermoon_extro` | `build/<name>_hunks.i` |
| `musik_k1.py` | K1 for the music player that intro and extro load at run time: its 27 hardware operands | `Intro_music`, `Extro_music` | a table for the intro and extro build |
| `fantasy_auszug.py` | the fantasy intro's graphics, data and constants, checked against Thalion's `FAIRY.S` | `Fantasy_intro` | `build/fantasy_*.bin`, `build/fantasy_*.i` |
| `fairy_umbiegen.py` | K1 after linking: the ten `$DFFxxx` operands of `FAIRY.S` in `FANTASY.TOS`, put on `Amiga_register` and into the relocation table | the linked program | `FANTASY.TOS` in place |
| `imploder_exe.py`, `imploder.py` | the Imploder unpacker: whole programs (`Fantasy_intro`, `Ambermoon_extro`) and `IMP!` data blocks, carried over instruction by instruction from Thalion's intro | — | used by the tools above; by hand `imploder_exe.py FILE FOLDER` writes `hunkNN.bin` and `relocs.txt` |
| `ambchest.py` | not an extract: checks our item offsets against the `rsreset` in Thalion's `GAME_OFF.S` | Thalion's source | — |

Chapter 9 says how to add a new piece from `AM2_CPU`; appendix C lists
all of them with their places. Chapter 10 explains K1, K2 and K3.

Three developer tools stand outside the build. `am2cpu_old_generate.py`
and `amiga_places_generate.py` write the maps for a new version of the
data. `amiga_names_convert.py` turns the old form `Intro_h5+$12148` into
`Intro_h5_12148`, any number of times; with `--check` it is a source check.

## 3. Reading the game data on the host

| Tool | What for | Call |
|---|---|---|
| `ambtool.py` | the containers (`AMNC`, `AMNP`, `AMPC`, `AMBR`), JH, LOB, Amiga hunks, palettes, planar graphics. The reference the Atari code was checked against over all game data (C3); most other tools import it | `python3 tools/ambtool.py info FILE …`, `extract FILE DIR`, `hunks FILE [DIR]`, `palettes FILE [--json F] [--png F]`, `gfx FILE DIR --width W --planes N --palette-file Palettes.amb [--palette n] [--height H]` |
| `am2cpu_read.py` | read a contract in `AM2_CPU` when the call sites do not show it | `hunks`; `dis NAME`; `dis 0:C4A2 -n 8`; `dis 0:20000 --to 0:2E000`; `who 4:76BA` (who jumps there); `find HEXBYTES`; `data 4:76A8 -l 40`; `--file F` reads another file than `AM2_CPU` |
| `ambmap.py` | the map format (`nMap_data.amb`): header, tiles, events; a module, imported by others | — |
| `ambchest.py` | chests, items and their icons; a module, and the offset check of group 2 | `python3 tools/ambchest.py` runs the check |
| `sa_auszug.py` | Thalion's 32 songs from `Music.amb` as Sonic Arranger files, to listen to on the PC (UADE, for instance); not for the build | `python3 tools/sa_auszug.py [--amberfiles DIR] [--out build/sa] [--roh]` |
| `save_editor/save_editor.py`, `editor.html`, `editor.js`, `check.mjs` | the save game editor: one self-contained page `build/save_editor/ambermoon_save_editor.html` (about 440 KB, can be passed on) that opens a save game (the folder `AMBFILES` with its slots, a `SAVE.nn`, or `PARTYCHR.AMB` alone, also by dropping) and changes the party's characters: name, sex, race, class, portrait, level, experience, gold, food, points, LP and SP, attributes and skills, conditions, languages, spell classes and spells, the backpack (items from a list with their icons and names). What the body wears goes to the backpack the way Thalion's `Remove_item` and `Auto_move_to_backpack` do it; gold, food and items change `Weight_normal` as Thalion's code does. It writes `PARTYCHR.AMB` back in the form it came, plain or JH-encrypted, after a copy to `PARTYCHR.BAK` (Chrome, Edge: into the folder; Firefox: as a download). In the page, per game version (1.01, 1.07, 1.20, 1.21 de/en/fr; 1.0x through `thalion_prepare.py`; versions with the same data, 1.20 and 1.21 German, are one entry): the item table and the names of `Text.amb`; once for all: portraits, item icons, `Main_pal`, Thalion's `Portrait_range` when `AMBER_URCODE` is there. A save game does not name its version: opened through `AMBFILES`, the page reads it from `BUILD.TXT`, else from the version line of `Text.amb`, else from `AM2_CPU` and `Dictionary.<language>`; then it checks every save game against the item tables (weight, hands and fingers are Thalion's running sums and must add up), switches to a version that fits or warns. The version matters for 20 items Thalion changed between 1.0x and 1.2x; otherwise only for the names. `check.mjs` (node or gjs) runs the page's scripts: on real save games, writing back without a change gives the same bytes, taking off all body items keeps the weight, and which versions fit; on game folders, which version the page finds. Contains Thalion's graphics and texts: stays in `build/` | `python3 tools/save_editor/save_editor.py [GAME_FILES …]` (default `AMBER_DATEN`); `gjs -m tools/save_editor/check.mjs build/save_editor/ambermoon_save_editor.html PARTYCHR.AMB … [FOLDER[=LABEL] …]` |
| `ussref.py` | Amiga memory dumps (FS-UAE/WinUAE `.uss`) as an independent reference: the picture from the copper list, the colours, which map is loaded | a module; `find_sprites` and the readers are called from scripts |

Start with `am2cpu_read.py dis` close to the place you want: from `0:0`
the disassembly loses its step. A name you add goes into `NAMES`.

## 4. Checks

The four source checks read only our code. `build_common.sh` runs them
after every build; each also runs on its own, without a build:

| Tool | Finds |
|---|---|
| `trap_pruefen.py` | a bare `trap #1/#13/#14` in `engine/src` outside the `Gemdos`/`Bios`/`Xbios` macros; TOS destroys d0–d2/a0–a2 |
| `register_pruefen.py` | a routine of ours that writes a register it did not save; return values are listed in `AUSNAHMEN`; it does not see macros |
| `vars_pruefen.py` | two `a5` variables in `FALCON_OFF.S` on the same place |
| `platzhalter_pruefen.py` | a placeholder in the code block of a `*_STUBS.S` that Thalion addresses with `lea` |

Two more need the XDEF lists of a Falcon build in `build/` and write
their report there:

| Tool | Says | Writes |
|---|---|---|
| `platzhalter_karte.py` | which call paths of Thalion's code still lead to a placeholder | `build/platzhalter.txt` |
| `vollprobe.py` | all of Thalion's files assembled together: which names are still missing, the full list of what Thalion never released | `build/vollprobe.txt` |

All are called as `python3 tools/<name>.py` from the repository root.

## 5. Testing, hardware and measuring

| Tool | What for | Call |
|---|---|---|
| `hatari/teste.sh` | runs the delivered build in Hatari without a window and takes screenshots; good for "does it crash" and "is the picture right", not for timing on the Falcon or for the mouse (`hatari/LIESMICH.txt`) | `sh tools/hatari/teste.sh [-m rgb\|vga] [-v 800,2000] [-p PROGRAM]`; needs `AMBER_TOS` |
| `testpaket.py` | the test package of a test round: the fixed walkthrough `tools/walkthrough.txt` on top of one `TESTS.TXT`, then the rows and test builds named in the tables `tools/testpaket_*.tab`, in one folder `ATARI/` | `zeigen`; `ordner [PATH]`; `karte TARGET [--echt]`; `falcon [--echt] [--pruefen]` (over uIPtool). Acts only with `--echt`; save games and `*.INF` are never touched |
| `set_save_game.py` | moves a copy of a save game to another map, place and direction, to start a test there; with `--saves` also a copy of `SAVES`, so "continue" loads it. Reads plain save games (Thalion's `Save.nn`) and JH-encrypted ones (what the game wrote); the copy stays in the form of its source. Without `--source` it takes `Save.00` of the game files of `AMBER_DATEN`, or `Initial/` where there is no `Save.00` (Thalion's 1.0x) | `python3 tools/set_save_game.py --target DIR --slot 9 --map 260 --x 28 --y 8 --direction 0 --name "NAME" [--source DIR] [--saves FILE]` |
| `musik_messbau.sh` | three measuring versions of the engine, without music, mixer on the CPU, mixer on the DSP; each writes frames, VBLs and the time in `Musik_vbl` to `MESS_OHN.TXT`, `MESS_CPU.TXT`, `MESS_DSP.TXT` | `sh tools/build_falcon.sh && sh tools/musik_messbau.sh` |
| `mess_auswerten.py` | reads the file of an intro or fantasy intro measuring version (`*.MES`: where Timer A found the program, per second blits, display and the rest) with its link map | `python3 tools/mess_auswerten.py FILE.MES build/NAME.map [--verlauf]` |
| `d3check_build.sh` | the check builds of `D3CHECK` (chapter 9) into `build/`: `D3CHK.TOS` (Falcon), `D3CHKST.TOS` (ST), each with its map; `probe` also `D3PRB.TOS`, the counter-check | `sh tools/build_falcon.sh && sh tools/d3check_build.sh [probe]` |
| `frameclock_build.sh` | the measuring programs with `FRAME_CLOCK` into `build/` (ours, and Thalion's with `D3_THALION`; the light builds with `FC_LIGHT`), each with its map; with names, only those | `sh tools/build_falcon.sh && sh tools/frameclock_build.sh [NAME …]` |
| `phase2_build.sh` | this checkout against a git reference (default `HEAD`), Falcon and ST, with `ZEIGERTAKT` | `sh tools/build_falcon.sh && sh tools/phase2_build.sh [REF]` |
| `shapes_build.sh` | ST programs for the cache of zoomed monsters: with it, without it (`COMBAT_SHAPES_OFF`), the check (`COMBAT_SHAPES_CHECK`), and two with `ZEIGERTAKT` | `sh tools/shapes_build.sh` |
| `combat_zoom_build.sh` | three ST programs into `build/`: `T79ST.TOS` (the new combat zoom), `T79ST0.TOS` (`COMBAT_ZOOM_OLD`), `T79CHK.TOS` (`COMBAT_ZOOM_CHECK`), each with `ZEIGERTAKT` or the check and its map; does not touch `ATARI/` | `sh tools/combat_zoom_build.sh` |
| `d3mess_build.sh` | `T73HOST.TOS`: how fast the DSP host port is (`musik/HOSTMESS.S`, `HOSTMESS.A56`); needs `a56` | `sh tools/d3mess_build.sh` |

The diagnostic switches (`VASM_EXTRA="-D…"`, chapter 9) are the other
half of this group: they build a version that measures or provokes one
thing.

A save game played from `ATARI/AMBFILES/` is gone after the next
build; copy it away first.

## 6. The ST's own tools

These belong to the ST: palettes (chapter 6, chapter 13 D1) and the
ST's intros (chapter 10).

| Tool | What for |
|---|---|
| `st_palettes.py` | the ST palettes: Thalion's 32 colours on 16 registers, recomputed like `St_bauen` in `ST_LIB.S`. `build` writes `STPAL.DAT` with the lines of `st_palettes.txt` (deviation D1; called by `build_st.sh`). The methods: `unweighted` (as `St_bauen`), `weighted N` (by how many points of each colour the game shows), either with ` oklab` (colour distance in OKLab, hue and saturation counting double; the register values stay the RGB means). `py_sum` writes out CPython's compensated `sum()`, because many weighted means lie exactly on a half step, so `STPAL.DAT` does not hang on the Python version. `sheet` only points to the palette editor; `ramp`, `screen`, `measure` compare with and without the ramp protection (the first two write pictures and need Pillow) |
| `st_palettes.txt` | ST's file, read by `st_palettes.py build` and the palette editor; its head gives the format. Per palette: `colour C R` (Thalion colour into a register), `ste R RGB` and `st R RGB` (a register's value by hand), `method M` (above), `own C …` (colours 1..25 forming a register no other colour joins), `ramp N` (Thalion's UI ramp 26..31 takes at most N registers, 1..5, default 5) |
| `palette_editor/palette_sheet.py`, `st_group.js` | the palette editor: a page `build/palette_editor/index.html` with every palette as Thalion has it and as STE and ST show it, beside pictures from the game: the 2D and 3D layout with Thalion's nine control buttons (`M2_CIL`, `M3_CIL`; the frame `Button_up` from the extract, the symbols from `Button_graphics`, for 1.0x out of `AM2_CPU` as `thalion_prepare.py` takes them), the whole world of a 2D palette with the cut at full size beside the overview, every texture of a 3D palette and a mock-up of its view for each pair of sky and floor colour among its maps (a palette like pal 6 serves 50 maps with eight pairs), the tactic field, for `main` the inventory with item icons in Thalion's slots, its control buttons (`Inv2_CIL`) and the portrait bar at the top (six portraits from `Portraits.amb` where `Display_portrait` puts them, between the bar ends `Status_TB`), a sheet of all 188 item icons and a sheet of all portraits (32×34, five planes), where a click shows one four times enlarged as Thalion, STE and ST have it. Per palette it sets by click the method, the number of UI registers (`ramp`), own registers (`own`) and register values by hand (`ste`, `st`; a button sets the ST's UI registers to grey of the same lightness, and the page warns when other `ramp` or `own` lines move colours under a hand value), recomputes at once with `st_group.js` (inlined) and recolours every picture; it writes the lines of `st_palettes.txt` and offers the whole file to download; "Open st_palettes.txt" reads a newer file without a new build. The pictures go as zlib-packed colour numbers into one `<slug>_view.js` per palette (a browser with `DecompressionStream`). Before writing the page it runs `st_group.js` through `node` against `st_palettes.py` for every palette and method, with the file's lines and with made-up `own` and `ramp` lines, and stops on a difference; without `node` it says so on the page. So whoever changes the grouping in `st_palettes.py` changes `st_group.js` the same way. Called by `build_st.sh` every time; by hand `python3 tools/palette_editor/palette_sheet.py [NAME …] [--file FILE] [-o DIR]`; needs the extract `build/am2cpu_daten.i` of a build. Contains Thalion's graphics: stays in `build/` |
| `farbreduktion.py` | the first study of 32 to 16 colours (`messen`, `bild`); `st_palettes.py` still imports it |
| `fantasy_st_build.sh`, `fantasy_st_data.py` | the ST fantasy intro `FANTSYST.TOS`: Thalion's unchanged `FAIRY.S`, graphics in ST format; called by `build_st.sh` |
| `intro_st_build.sh`, `intro_st_program.py` | the ST intro `INTROST.TOS` with its own K3 hooks; called by `build_st.sh` |
| `extro_st_build.sh`, `extro_st_program.py`, `extro_st_data.py` | the ST extro `EXTROST.TOS`: Thalion's hunks with K1, K2 and its own K3 hooks, the pictures and the scroll text's data in ST format at build time; called by `build_st.sh` |
| `st_shot.py` | `SHOTnn.RAW` of the ST intro's test build (key S) as a PNG |
| `st_rand/` | probe programs for the lower border on the ST, at three delays |

## 7. Programs on the Atari

| Tool | What for | Call |
|---|---|---|
| `ambercfg/AMBERCFG.S`, `build.sh` | `AMBERCFG.PRG`, beside `AMBER.TOS` in `ATARI\`: the settings in a GEM dialog, then the game. At the top the machine as it reports itself: the cookies `_MCH`, `_CPU`, `_FPU` (no cookie jar: ST, 68000), the TOS version from the ROM header (with EmuTOS its own version from the extended header, `OSXH` at offset `$34`, instead of the TOS version it acts as), ST-RAM total (`phystop`) and its largest free block, TT-RAM or Fast RAM when `ramvalid` is set, otherwise Alt-RAM's largest free block from `Mxalloc(-1, 1)` when GEMDOS knows it and there is any, the Falcon's monitor (`VgetMonitor`), the build and the game version from `AMBFILES\BUILD.TXT`. Below, the keys of `AMBFILES\AMBER.INF` that this machine reads (`SET_FOR_*` in `set_help`: every machine, the Falcon alone, the ST family alone, or the Falcon and the TT, such as `VARIANT`; the TT otherwise goes with the ST: its defaults, `MUSIC` only `OFF` and `YM`), without the developer switches (`SET_FOR_NONE`, such as `PLAIN_ST`; their value is kept on save): keys, values and the current state from `shared/SETTINGS.S` (`set_table`, `Settings_read`), the defaults on the Falcon and on the ST, the machines, the title and one explanation per value from `set_help` (assembled with `SETTINGS_HELP`); the explanation of this machine's default says "(default)", and a click on a value takes the next one. `VARIANT`'s value `OWN` shows as `FALCON` or `TT`, with that machine's explanation in place of the one from `set_help` (the file keeps `OWN`, one file for every machine); on the Falcon with `VARIANT=ST`, `MUSIC` shows only `OFF` and `YM`, as on the ST, and keeps the Falcon's value for the way back. A missing line or a value the table does not know shows this machine's default. On the ST, `MUSIC` shows only `OFF` and `YM`; switched on it writes the value the file had, else the Falcon's default, so the Falcon's music stays. Start (Return) writes `AMBER.INF` anew from the template `tools/amber.inf` (built in; its comments stay, in their column where the value leaves room; the file's own comments, unknown keys and unknown values are lost) if a value changed, a line was missing or a value unknown, so that every key stands in it; then starts `AMBER.TOS` from the same folder through `Pexec` with the line `C`, so the loader leaves out the start page (mouse off, `v_enter_cur`); Quit ends without writing. No resource file: the object tree is built in code and converted by `rsrc_obfix`; the machine lines and the explanations are `G_TEXT` in the small system font. At most 38 characters wide, so it fits ST low. 68000 only; TOS 1.00 to 4.0x | `sh tools/ambercfg/build.sh [OUT]` (default `build/AMBERCFG.PRG`) |
| `bugreport/` (`bugreprt.s`, `baue.sh`, `crash.s`, `run.py`) | `BUGREPRT.TOS`, the bug report program for the ST, STE, Mega STE and accelerated STs (68000 to 68030), in `ATARI\AMBFILES\`. Started from the desktop after bombs (or after a warm reset, which keeps the record), it reads TOS's crash record at `$380`: d0–d7, a0–a7, exception number, USP and 16 stack words; the exception frame decoded for a 68000 or, with `_longframe` set, for a 68010 and up (format $A/$B: SSW and fault address of a 68030 bus error); 64 bytes around the PC, which find the place in the program file without its load address. It then clears the record's magic, so a record shows only once. Then the machine: TOS header, system variables, the cookie jar, MFP registers, vectors, GEMDOS version, free memory, resolution, blitter, and `AMBFILES\START.TXT` (or `START.TXT` beside it), the engine's start page, whose load address turns the PC into an offset in the symbol map of the same build (chapter 9). It writes `BUGREPRT.TXT` beside itself at once, then probes with interrupts off and its own catchers for bus error, address error, illegal instruction, privilege violation, line A and line F (VBR and CACR from `_CPU` 10 or 20; TC, TT0, TT1 of the 68030 MMU; three STE registers a plain ST answers with a bus error) and writes the file again. A short version stays on screen until a key. `CRASH.TOS` is the test helper, a bus error in user mode. `run.py` runs both in Hatari from `AUTO\` with a made-up `START.TXT`, sends the keys through `--cmd-fifo` and keeps report, console output and screenshot in `build/bugreport/runs/NAME/`; `examples/` holds four such reports (ST and STE with 68000, ST with a 68030 with and without a crash). Standalone, without Thalion's source or game files; 68000 code | `sh tools/bugreport/baue.sh` (into `build/bugreport/`); `python3 tools/bugreport/run.py NAME st\|ste CPULEVEL MHZ TOS_IMAGE [HATARI_ARGS…]` (`CRASH=0`: without the crash) |
