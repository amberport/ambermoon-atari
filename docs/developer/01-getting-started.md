# 1. Getting started

![What the build needs and what it makes](getting-started.svg)

## What you need

**Thalion's material, not in this repository:**

| What | Where it comes from | Key (default below `ambermoon_gamedata/` next to the repository) |
|---|---|---|
| Thalion's released 68000 source, its `src/` folder with `GAME_OFF.S`, `HULL/`, `MAP/` … | [jhorneman/ambermoon](https://github.com/jhorneman/ambermoon); if it is missing at its default place, the build fetches it (`tools/fetch_source.py`) | `AMBER_URCODE` (`ambermoon-main-asm/src`) |
| The game files of one version: 1.01 German, 1.07 English, 1.20 German, 1.21 German, English or French, 1.22 German, English, French, Czech or Polish. A folder, a zip or disk images (ADF, IPF, DMS) | your own copy of the game | `AMBER_DATEN`, for a folder the one *above* `Amberfiles/` (`ambermoon_german_1.20_extracted`), or on the command line; unset and missing, the one set in `ambermoon_gamedata/` |
| Optional: Big Alec's YM arrangement as an SNDH file (released by PHF/Nokturnal in 2019 as the *Ambermoon Music Demo*, linked into one file by Grazey) | `big_alec/ambermon.snd` from the SNDH archive | `AMBER_YMSNDH` (`ambermon.snd`); if it is set and the file is missing, the build stops |
| Optional: a TOS image for Hatari | your own | `AMBER_TOS` (`TOS404.IMG`) |

Every tool asks `tools/paths.py` for these paths, key by key: first the
environment variable of that name, then the file `build.cfg` (the first
one found from the repository root upwards, so that several checkouts
can share one; it holds personal paths and is never committed, template
`build.cfg.example`), then the default folder. `python3 tools/paths.py`
shows what it finds and where from; the first step of every build,
"Sources and switches", checks the same, with the details in
`build/build.log`. `AMBER_OBJDUMP` works the same way and has no
default (below). `AMBER_DOWNLOAD=NO` forbids the build every download.

The build finds out by itself which version it has. Our code is written
against 1.20; for the others the build moves each place it needs and
makes the files Thalion's older disks lack (chapters 9 and 10). A build
fits the game files it was built from: the engine checks that at start.

The rights to Thalion's games are unclear; the source is published for
study. That is why nothing of Thalion's ever goes into this repository,
neither source nor game data nor anything extracted from them.

**Tools:** `vasmm68k_mot` 1.9a and `vlink` 0.17a (Volker Barthelmann,
Frank Wille; vasm 2.0f does not build this project), on Linux x86-64
fetched by the build when they are missing (`tools/fetch_vbcc.py`), an
m68k `objdump` (`AMBER_OBJDUMP`, `PATH`, or the VS Code extension
`atari-st-dev`), Python 3, a POSIX shell. `a56` (the DSP56001 assembler;
Debian/Ubuntu package `a56`) only to change the music mixer: without it
the build takes the assembled `musik/musik_dsp.dsp`. `node` only for the
ST build's check of the palette editor's page; without it the build warns
once. Hatari for emulator runs.

**Hardware it runs on:** a Falcon030 (tested with 14 MB, TOS 4.04, RGB and
VGA; a CT60 in 68030 mode). On a CT60 with its own processor the game
runs. Every engine puts its program and what the processor alone reads
into TT-RAM where there is TT-RAM (Alt-RAM), which makes 3D visibly
smoother.
The ST build targets an STE with
8 MHz and 4 MB; it uses the blitter where there is one
and keeps the CPU path for a plain ST. It also runs on a Mega STE, but
nothing is laid out for it; 16 MHz and the cache are switched on by hand,
not by the program. At 16 MHz the intro and the fantasy intro switch to
8 MHz without cache while they run and give the clock back at the end.
The ST programs also run on an ST or STE with a 68020/030 accelerator
(chapter 6). The TT engine (`ENGINETT.TOS`) uses TT low with 256
colours and plays Thalion's music, which the processor mixes onto the
STE/TT DMA sound (the YM version by choice); it has run in Hatari as a TT,
not yet on a real TT. The TT's fantasy intro, intro and extro
(`FANTSYTT.TOS`, `INTROTT.TOS`, `EXTROTT.TOS`) are the Falcon's, built for
TT low; intro and extro have the same music (chapter 10). An ST, STE or
Mega STE with the SM124 has a program row of its own, drawn in black and
white patterns (chapter 2, "The SM124"). Minimum memory and other TOS versions are
not measured yet.

## Build

```
sh tools/build_all.sh          all: Falcon, ST, TT and the SM124's programs
sh tools/build_all.sh FILE     the same, from these game files
sh tools/build_falcon.sh       the Falcon only
sh tools/build_st.sh           the ST only
sh tools/build_tt.sh           the TT only
sh tools/build_mono.sh         the SM124's programs only
TESTBUILDS=1 sh tools/build_all.sh   also the test builds (chapter 9)
```

The short way, with the versions and how far each is tested, is the
[Quickstart](../../QUICKSTART.md). What the build
looks for and where, the tools, and the way on macOS and Windows:
[building it yourself](building.md).

`build_all.sh` is the one build. It shows one line per step and writes
everything else into `build/build.log` (`VERBOSE=1` shows all); its first
step, "Sources and switches", stops it if a required source is missing.
Its last line names the build: our version (the file `VERSION`), the
commit, and the game files it was built for. The builds of all machines
write into one folder:

```
ATARI/AMBER.TOS           the loader for all: start this on Falcon, ST/STE or TT
ATARI/CREDITS.TXT         who did what, 40 columns (tools/credits.txt)
ATARI/AMBFILES/           ENGINE.TOS, FANTASY.TOS, INTRO.TOS, EXTRO.TOS
                          (Falcon), ENGINEST.TOS, FANTSYST.TOS, INTROST.TOS,
                          EXTROST.TOS (ST), the same four for the TT (ENGINETT.TOS,
                          FANTSYTT ...) and the SM124 (ENGINEMO.TOS, FANTSYMO ...),
                          Thalion's game files under 8.3 names, save games, BUILD.TXT (the build's
                          name), MUSIK_YM.BIN (with AMBER_YMSNDH)
build/                    everything intermediate, never versioned
```

Copy `ATARI/` to the Atari and start the loader of the machine. Game files
and save games are shared, so the same folder plays on each. Every program
also runs alone, for instance `AMBFILES\ENGINE.TOS` without intro.

**A build overwrites** `ATARI/` and `ATARI/AMBFILES/` except `*.INF` and
the programs of the other machines, including the save games: copy yours
away first.

Partial builds for quick work on one part (they do not deliver to
`ATARI/`): `sh tools/fantasy_bauen.sh`, `sh tools/amiga_bauen.sh
intro|extro`. A diagnostic switch goes in through `VASM_EXTRA`, for
example `VASM_EXTRA="-DZEIGERTAKT=1" sh tools/build_falcon.sh`; chapter 9
lists them.

## Run-time switches

| File in `AMBFILES\` | Effect |
|---|---|
| `AMBER.INF` | the one settings file (`shared/SETTINGS.S`): `MUSIC=OFF`, `DSP` (default, also without the file), `CPU`, `YM`; on the ST only `OFF` counts (it plays YM otherwise), on the TT `DSP` means `CPU`, since it has no DSP. `PLAIN_ST=YES` (ST build only), a developer test switch: an STE or Mega STE behaves like a plain ST (three bits per channel, so its colours are a little darker than on a real ST); `AMBERCFG.PRG` does not show it. `COARSE_WALLS=YES` (every engine): opaque 3D walls are drawn in pairs of columns while the view moves, sharp again when it stands (chapter 13, D10); `NO` turns it off; no line keeps the built-in value, off unless built with `-DCOARSE_WALLS=1`. `LOWER_BORDER=CLOSED` (ST intros): the intros leave the lower border closed and show 200 lines, for LCD screens such as the STacy's; `OPEN` (default) opens it, 230 lines (chapter 13, D14); from a 68020 on the intros always keep it closed. `VARIANT=ST` (Falcon and TT, read by the loader; the first key): the game variant, the loader starts the ST's programs instead of the machine's own; `OWN` (default) the machine's own. `AMBERCFG.PRG` beside `AMBER.TOS` shows and changes these settings, then starts the game |
| `MUSIK_YM.INF` | which of Thalion's song numbers plays which YM song; delivered as a template when none is there |

## Where things are

```
engine/       the engine: engine.s and spiel.s (the two units), src/ (our layer)
lader/        the loader AMBER.TOS
fantasy/      the fantasy intro: our layer under Thalion's FAIRY.S
intro/ extro/ start code and hand-over for Thalion's intro and extro binaries
amiga/        the Amiga layer for intro and extro: OS calls, copper, software blitter
fantasy_st/ intro_st/ extro_st/   the same three programs for the ST
tools/        build, extraction from AM2_CPU, checks (Python, sh)
tools/originalcode/vorspann.i   replaces Thalion's unreleased include file
docs/         this documentation (developer/), install notes for players (testers/), screenshots
```

## Where to start reading

C0 for the big picture, chapter 2 for the architecture, then chapter 4
(the interface and its traps) before touching any of our routines.
Chapter 9 says what each check proves and what it does not.
For a task at hand, H1 to H3 give the steps
([changes](howto-1-changes.md), [faults](howto-2-faults.md),
[measuring](howto-3-measuring.md),
[starting anywhere](howto-4-start-anywhere.md)).
