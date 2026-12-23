# Quickstart

**Prebuilt binaries and installation guide:** [amberport/ambermoon-atari-packages](https://github.com/amberport/ambermoon-atari-packages). This page is about building the port from source.

## What you need

**To play:** an Atari Falcon030 (tested: a real Falcon with 14 MB, and Hatari with 4 MB), an Atari TT030 (tried in Hatari only) or an Atari ST/STE with 4 MB (target: 8 MHz 68000), in colour or with the monochrome SM124 (new and experimental; a Falcon with the SM124 runs the same version, tried in Hatari only), and a hard disk.

**The game files of one Amiga version of Ambermoon.** They are not in this repository. Any of these forms works: the zip as downloaded, the disk images (ADF, IPF or DMS), or the folder `Amberfiles`.

| version | from | state |
|---|---|---|
| 1.20 German | Thalion's code, Pyrdacor's files | tested on hardware |
| 1.01 German, 1.07 English | Thalion's disks | tested in Hatari, on hardware in part |
| 1.21 German, English, French | Pyrdacor | tested in Hatari, on hardware in part |
| 1.22 German, English, French | Pyrdacor | the programs of 1.21, built for 1.22; started in Hatari |
| 1.22 Czech, Polish | Pyrdacor | started in Hatari; a build has no intro and no extro (theirs are different programs), the prebuilt package adds the English ones |

"In part": not every version marked this way, but several of them, on a Falcon and an ST, saving and loading included.

**To build:** Linux x86-64 (tested; macOS and Windows/WSL not yet), Python 3 and an m68k `objdump`. On Debian/Ubuntu:

```bash
sudo apt install python3 binutils-m68k-linux-gnu
```

**Fetched by the build itself** (network needed once, kept in `ambermoon_gamedata/`, so the next build needs none):

- Thalion's source code, the tested commit of [Jurie Horneman's repository](https://github.com/jhorneman/ambermoon). It is only read, never changed.
- `vasmm68k_mot` 1.9a and `vlink` 0.17a, the assembler and linker by Volker Barthelmann and Frank Wille, if they are in neither `ambermoon_gamedata/bin/` nor `PATH`: about 32 MB, the vbcc package [vbcc_linux_x64.tar.gz](http://www.ibaug.de/vbcc/vbcc_linux_x64.tar.gz). The two programs are checked against their SHA-256 and kept, the rest is thrown away. vasm 2.0f does not build this project yet. On another system, build them from their sources: [docs/developer/building.md](docs/developer/building.md).

**Optional:**

- node, only for the palette editor's check at build time (`sudo apt install nodejs`). Without it the build warns, the page is still written and the game is complete.
- Big Alec's YM music, to download by hand: `ambermon.snd` from the [SNDH archive](https://sndh.atari.org/?ID=5364) (the entry *Big Alec: Ambermoon*, file `big_alec/ambermon.snd`), into `ambermoon_gamedata/`. Without it the YM stays silent, and the ST has no music.
- `a56`, only if you change the Falcon's music mixer (`sudo apt install a56`). Without it the build takes the assembled mixer from the repository.

## Building

1. Put the game files (zip, disk images or folder) into a folder `ambermoon_gamedata/` next to the repository:

   ```text
   ambermoon_gamedata/ambermoone.zip      the game files
   ambermoon_gamedata/ambermon.snd        optional, Big Alec's YM music
   ambermoon-atari/                       this repository
   ```

2. Build:

   ```bash
   cd ambermoon-atari
   sh tools/build_all.sh
   ```

   If `ambermoon_gamedata/` holds more than one version, or the game files lie elsewhere, name them:

   ```bash
   sh tools/build_all.sh ambermoone.zip
   ```

   `build_falcon.sh`, `build_tt.sh`, `build_st.sh` and `build_mono.sh` (SM124) instead of `build_all.sh` build for one machine.

   The build shows one line per step and ends with the build's name:

   ```text
   Done in 0:53. No warnings. YM music on; diagnostic switches: none (release build).
   Built: Ambermoon Atari 0.9.8 (dfc07ba) for Ambermoon v1.07 26-3-1994 / English
   ```

   The rest of the output goes into `build/build.log` (`VERBOSE=1` shows all of it). If something is missing or fails, the build names the step and shows the last lines of the log.

To name the places for good, set variables or write them into `build.cfg` (template `build.cfg.example`):

```bash
export AMBER_DATEN=/path/to/ambermoone.zip   # or the disk images, or the folder above Amberfiles/
export AMBER_URCODE=/path/to/ambermoon/src   # Thalion's source, if you have it elsewhere
export AMBER_YMSNDH=/path/to/ambermon.snd    # Big Alec's YM music
export AMBER_DOWNLOAD=NO                     # never download anything
```

For measuring and checking the port itself, `TESTBUILDS=1 sh tools/build_all.sh` also builds the test versions of the intros and the extro.

`python3 tools/paths.py` shows what the build finds. Step by step, for Linux, macOS and Windows (WSL): [docs/developer/building.md](docs/developer/building.md).

## Installation

Copy the contents of `ATARI/` to the Atari's hard disk:

```text
AMBER.TOS        the start program, for Falcon, TT and ST/STE (colour or SM124)
AMBERCFG.PRG     the settings window, starts AMBER.TOS afterwards
CREDITS.TXT      who made the game and the port
AMBFILES\        game files, programs and saved games, shared by all
```

The same folder runs on every machine, and a saved game from one continues on the other.

**A build fits only the game files it was built from.** Always copy the whole `ATARI/` of one build. `AMBFILES\BUILD.TXT` names the build and its game files.

## Starting

Run `AMBER.TOS` on any of the machines; it finds out which one it runs on. It shows a start page, then leads through the fantasy intro, the intro with its start menu, the game and, once the game is finished, the extro.

The start page names the build, the machine and the game files:

```text
Ambermoon Atari 0.9.8 (dfc07ba)
Machine: ST(E)
Game files: Ambermoon v1.07
            26-3-1994 / English
```

The same text goes into `AMBFILES\START.TXT`; please add that file to bug reports.

If `AMBFILES\` holds the game files of another version, it says which version it was built for and which it found, and ends after a key, instead of showing wrong texts.

## Settings

The settings are kept in `AMBFILES\AMBER.INF`, one line `KEY=VALUE` each. The easiest way to change them is `AMBERCFG.PRG`: it names the machine, shows the settings this machine reads with their values, saves them and starts the game. Without the file, or without a line, every setting has its default.

| Setting | Values | Machine |
|---|---|---|
| `VARIANT=` | `OWN` (default, shown as `FALCON` or `TT`): the machine's own programs, 32 colours per screen area; `ST`: the ST's programs, which take the machine for an STE (16 colours, YM music) | Falcon and TT |
| `MUSIC=` | `DSP` original music mixed by the DSP (default), `CPU` mixed by the processor, `YM` Big Alec's YM music (needs `ambermon.snd`), `OFF` no music | Falcon and TT (the TT has no DSP, there `DSP` and `CPU` are the same); the ST always plays YM, there only `OFF` counts |
| `COARSE_WALLS=` | `NO` (default), `YES`: 3D walls in pairs of columns while the view moves, sharp again when it stands | all |
| `LOWER_BORDER=` | `OPEN` (default): the intros open the lower border and draw below line 200, a monitor shows about 230 lines; `CLOSED`: 200 lines, for LCD screens such as the STacy; on a 68020 or faster always 200 lines | ST in colour, intros only |

More on each setting, the settings window and the lower border: [docs/testers/playing.md](docs/testers/playing.md).
