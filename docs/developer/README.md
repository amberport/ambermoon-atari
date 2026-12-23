# Developer documentation

Ambermoon for the Atari Falcon030, ST/STE and TT: a port of Thalion's Amiga
role-playing game (1993) that assembles **Thalion's own source code,
unchanged**, on top of a library layer written for the Atari, and reads
**the original game files at run time**. No emulator, no remake.

Thalion never released one part of the game: the library underneath,
which on the Amiga talks to the hardware. It shipped only inside the
compiled file `AM2_CPU`. This project writes that library again, for the
Atari; the game above it does not know it is not on an Amiga.

This documentation describes the current state of the code. It has five
parts:

- **Concepts** (C0–C9) explain the library one problem at a time, in
  three steps: the problem (what the Amiga does that the Atari cannot),
  the idea (how the library solves it, and which other ways there were),
  and the routines in the code. They can be read without knowing 68000
  assembler. Start with C0.
- **Thalion's game** (G1–G3) explains how the game above the library is
  built: names, call trees and tables, no source text.
- **Walkthroughs** (W1–W3) follow one thing from its file to the screen,
  with real numbers, through Thalion's code and ours on every machine.
- **How-to** (H1–H4) gives the steps for a task: change something, find a
  fault, measure, start at a given place.
- **Reference** (chapters 1–14) is for working on the code: building,
  entry points, interfaces, every source file, graphics, 3D, files and
  music, the checks, the tools, the deviations from the project's two
  goals.

![Architecture](architecture.svg)

## Concepts

| | Chapter | The problem in one line |
|---|---|---|
| C0 | [The big picture](concepts-0-big-picture.md) | what Thalion released and what not, where the hardware begins, and the four ways the gap is filled |
| C1 | [Five planes on a machine that has eight](concepts-1-five-planes.md) | the Amiga draws in 32 colours with five bitplanes; the Falcon knows 1, 2, 4 or 8 |
| C2 | [The copper becomes colour banks](concepts-2-colour-banks.md) | the Amiga changes the palette in the middle of the picture; the Falcon would need an interrupt for that |
| C3 | [Files unpacked while playing](concepts-3-files-at-run-time.md) | Thalion's game files are packed, encrypted containers, and only the unreleased library knew how to open them |
| C4 | [The 3D renderer: fast paths and forms](concepts-4-3d-fast-paths.md) | Thalion's 3D loops write the buffer point by point; ours gather the points of a longword and, on the ST, read walls from a form of their own, and still draw Thalion's picture |
| C5 | [Music without a Paula](concepts-5-music.md) | Thalion's music player writes the Amiga's sound chip, which no Atari has; the ST cannot even play samples |
| C6 | [Thirty-two colours on sixteen registers](concepts-6-st-colours.md) | Thalion's palettes have 32 colours, several per screen; the ST has 16 registers and no banks |
| C7 | [The 2D screen: what is written when](concepts-7-2d-screen.md) | Thalion draws the map window in every frame and the interface only on a change, and twice; where the cost is, and what the blitter could take |
| C8 | [The caches](concepts-8-caches.md) | the library keeps what it has converted; the hard question is how it knows that a kept result still holds. All caches of all machines in one place |
| C9 | [Thirty-two colours in black and white](concepts-9-mono.md) | the SM124 has dots and no colours; every point of the game becomes a pattern of 2×2 dots, and the question is where and how often that is computed |

## Thalion's game

| | Chapter | Read it for |
|---|---|---|
| G1 | [Modules](game-1-modules.md) | every screen, window and question as a module: the record, the stack, input, who opens whom, and where our library comes in |
| G2 | [Maps and events](game-2-maps-and-events.md) | the map file, one step from the key to the event, how a chain of events runs, what starts one, how the world remembers |
| G3 | [Combat](game-3-combat.md) | the board, the orders, one round, one blow with its formulas, what a monster thinks, spells, the zoom and the pace |

## Walkthroughs

| | Chapter | What it follows |
|---|---|---|
| W1 | [One tile of the 2D map](walk-1-tile.md) | an animated tile in Spannenberg: icon data, the tile cache, the ST's pair of tiles |
| W2 | [One column of a 3D wall](walk-2-wall.md) | eight columns of a cellar wall: projection, texels, our loops, the 3D buffer |
| W3 | [A monster in the combat picture](walk-3-monster.md) | a spider in the cellar: its size by distance, the zoom, the shape cache |

## How-to

| | Chapter | The recipes in it |
|---|---|---|
| H1 | [How to change something](howto-1-changes.md) | a new setting in `AMBER.INF`, an error of the original, a routine of the library, a diagnostic switch, a piece from `AM2_CPU`, an ST palette by hand |
| H2 | [How to find a fault](howto-2-faults.md) | a wrong colour, a wrong or old picture, a crash, a menu that takes no input |
| H3 | [How to measure speed](howto-3-measuring.md) | two builds at the same place, and how to read the frame clock |
| H4 | [How to start at a given place](howto-4-start-anywhere.md) | a save game moved to any map, for a test or a comparison |

## Reference

| | Chapter | Read it for |
|---|---|---|
| 1 | [Getting started](01-getting-started.md) | what you need, how to build, where things are |
| | [Building it yourself](building.md) | what the build looks for and where, the tools, other systems, when it stops |
| 2 | [Architecture](02-architecture.md) | the layers, the two goals, the three targets, traces through every layer |
| 3 | [Entry points and flow](03-entry-points.md) | `start`, the main loop, the VBL, the program chain, the emergency exit |
| 4 | [The interface](04-interface.md) | names as contracts, two translation units, `vorspann.i` |
| 5 | [Our layer, file by file](05-our-layer.md) | what each of our source files does |
| 6 | [Graphics and colour](06-graphics-and-colour.md) | planes, colour banks, gradients, Amiga colours on the Videl, the TT's 480 lines, the ST's 16 registers |
| 7 | [3D](07-3d.md) | Thalion's rasterisers, our renderer, the 3D buffer, the sky |
| 8 | [Files, music, intro and extro](08-files-music-amiga.md) | run-time unpacking, save games, the three music paths |
| 9 | [Build and checks](09-build-and-checks.md) | what `build_all.sh`, `build_falcon.sh`, `build_st.sh`, `build_tt.sh` and `build_mono.sh` do, what each check guarantees; the release packages and `install.py` |
| 10 | [The Amiga layer](10-amiga-layer.md) | fantasy intro, intro, extro: Thalion's binaries on an emulated Amiga, K1/K2/K3, display, colours, blitter, music |
| 11 | [Tools](11-tools.md) | every tool in `tools/`: what for, how to call it, what it needs |
| 12 | [3D measurements](12-3d-measurements.md) | A500, STE, Falcon 030 and CT60 at the same places: how we measure, where a frame's time goes |
| 13 | [Deviations](13-deviations.md) | every place where the code departs from the two goals: what, why, where, the way back |
| 14 | [Errors of the original, and where they are fixed](14-original-errors.md) | the known errors of Thalion's game: which are fixed in this port, which in Pyrdacor's 1.22 |

## Appendices (generated)

| | Appendix | |
|---|---|---|
| A | [Thalion's source files](appendix-a-source-files.md) | which unit includes which file, our companion files |
| B | [Symbols](appendix-b-symbols.md) | every name Thalion's code uses but never released, and where we define it |
| C | [What the build takes from AM2_CPU](appendix-c-am2cpu.md) | data and code pieces with their location |
| D | [Thalion's modules](appendix-d-modules.md) | every module: what it is, kind, hooks, raster list, who opens it |
| E | [Thalion's events](appendix-e-events.md) | the 24 types of event: where they run, what every field means; what `Query` asks and `Modify` changes |

`tools/doku_listen.py` writes A–C from the code: every build to
`build/doku/`, `python3 tools/doku_listen.py --docs` into this folder.
`python3 tools/doc_tables/module_table.py` writes D from Thalion's
source, `event_table.py` beside it E, and `excerpts.py` the pieces of our
code in the chapters.

## The machines in one table

| | Amiga (the original) | Falcon030 | ST/STE |
|---|---|---|---|
| Processor | 68000, 7 MHz | 68030, 16 MHz | 68000, 8 MHz |
| Screen | 320×200, 5 bitplanes, 32 colours | 320×200, 8 planes, 256 colours | 320×200, 4 planes, 16 colours |
| Palette changes in the picture | the copper, for free | colour banks (C2) | Timer B at each border |
| Graphics help | blitter | none used | blitter on STE and Mega STE, for filling boxes |
| Sound | Paula, four sample channels | DSP56001 and DMA sound | YM2149 |

## Conventions

- **Thalion** is the studio; "Thalion's code" means the released source,
  never ours.
- File references are relative to the repository root. Thalion's files are
  named as in their source tree (`HULL/FADE.S`, `MAP/3D_MAP.S`); ours carry
  their path (`engine/src/HULL/FADE_SUP.S`).
- Offsets in Thalion's programs and in `AM2_CPU` are those of the German
  version 1.20; the build moves them to where they lie in 1.01, 1.07 and
  1.21.
- Many of our identifiers and some comments are German. The words that
  come up most:

| Word | Meaning |
|---|---|
| *Bank*, *Farbbank* | colour bank: a group of 32 of the Falcon's 256 colour registers |
| *Ebene* | plane (bitplane) |
| *Farbe* | colour |
| *Kachel*, *Kachelspeicher* | tile, tile cache |
| *Platz* | place, slot (of a palette in a raster list, of a gradient line in a bank) |
| *Quelle* | source (the graphic being drawn) |
| *Schirm* | screen |
| *Spanne* | span: the lines over which something holds |
| *Zeile* | line (of the screen) |
| *aufweiten* | to widen (five planes to eight) |
| *nacharbeiten* | to rework afterwards |
| *Abschrift* | copy (the ST's coloured copy of a graphic) |
| *Einstellungen* | settings |
| *Spielstand* | save game |
| *Lader* | loader |
