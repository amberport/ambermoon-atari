# Release notes

## 0.9.8

### Monochrome: the SM124 (new, experimental)

- **Ambermoon on the SM124**, in ST high (640x400), on an ST, STE or Mega STE with 4 MB. The same `AMBER.TOS` starts it when the desktop runs in monochrome. [Screenshots](SCREENSHOTS.md).
- **A version of its own, not a converted colour picture:** each colour gets a pattern of 2x2 dots by its brightness. The user interface looks the same everywhere, outlines stay black, floor, ceiling and sky in 3D are gradients.
- **With fantasy intro, intro and extro.** With the Czech and Polish game files the English intro and extro play.
- **Big Alec's YM music**, as on the colour ST. In the game, fades are cuts.
- **On a Falcon with the SM124** the same version starts, whatever `VARIANT` says. Tried in the Hatari emulator only.

### ST/STE: faster

- **Windows, menus, the load and save dialog** open and close sooner. Without a blitter boxes fill faster too.
- **Text** draws about twice as fast, and **the automap** scrolls about twice as fast.
- **Combat:** only what has changed is drawn again, and zooming monsters and spell effects need less work. Where the machine still cannot keep up, single pictures of a movement are left out instead of slowing it down.
- **The intro:** the clouds before the menu move at Thalion's pace, and the black pause before the stars is shorter.

### ST/STE: more stable, better colours

- **New palettes:** reworked in the palette editor. At night in the 3D cities light and dark keep apart, combat windows keep their colours across the border to the tactic field, and a plain ST gets the nearest of its 512 colours as the eye sees them. The fantasy intro and the intro's menu have better matching colours too.
- **The sky in the 3D cities** no longer bleeds into the picture at the edges of its colour steps.
- **No more endless key click** after quitting.
- **68020/68030 cards under TOS 1.00 to 1.04** (no `_CPU` cookie): the programs find out the processor themselves. They used to stop at the start. Tried in the Hatari emulator only.

### Atari TT

- **Thalion's original music** through the TT's DMA sound, in the game, the intro and the extro; Big Alec's YM version by choice (`MUSIC=YM`).
- Still tested in the Hatari emulator only.

### All machines

- **A few known bugs of the original game corrected,** most of them after Pyrdacor's work on the Amiga version: leaving a conversation without taking the offered items, the giant eagle, the airship's automap, gold above 32767, the spell "remove curse" and some smaller ones. **Parrying works the right way round:** a high skill now deflects more often, not less, so fights are harder for characters who parry badly. Save games still go back and forth with the Amiga. The list: [docs/developer/13-deviations.md](docs/developer/13-deviations.md), D16.
- **3D walls:** a plain wall no longer shows windows or pillars that belong to another wall with the same graphic.
- **Every program starts sooner.**
- **English messages throughout.** A start error names its reason, and a program on the wrong machine says which one it needs.
- **`AMBERCFG.PRG`** has Thalion's logo and a page with system information; music on Falcon and TT is chosen as OFF, AMIGA or YM. It also knows what time of year it is.

### Packages: one per version, more languages

- **Three packages:** Thalion's 1.01 (German), Thalion's 1.07 (English) and Pyrdacor's 1.22 with German, English, French, Czech and Polish.
- 1.20 and 1.21 get no package any more; 1.22 is available from Pyrdacor.
- **`install.py`** finds the game files beside itself and starts with a double click.

### Documentation and tools

- The [developer docs](docs/developer/) have grown a lot: how Thalion's game works (modules, maps and events, combat), the errors of the original and where they are corrected, walkthroughs from the game file to the screen, how-to recipes, and new pages on music without a Paula, thirty-two colours on sixteen registers, the 2D screen, the caches and the SM124.
- New [screenshots](SCREENSHOTS.md), now with the SM124.
- The palette editor shows what the build makes of each palette.

## 0.9.7

### The Atari TT (new, third machine)

- **The game on the Atari TT030 with the Falcon's picture:** 32 colours per screen area in TT low's 256-colour mode (320x480). `ENGINETT.TOS` draws its 200 lines as on the Falcon and shows them line-doubled, with black borders above and below. The same `AMBER.TOS` starts it on a TT.
- **Floor and ceiling textures in 3D**, as on the Falcon.
- **Music: Big Alec's YM version**; the TT has no DSP.
- **Fantasy intro, intro and extro** as on the Falcon, still silent.
- **Tested in the Hatari emulator only.** We have no real TT; reports from TT owners are welcome.

### Falcon and TT: the game variant

- **New setting "Game variant"** in `AMBERCFG.PRG`: on a Falcon or a TT, choose the machine's own version (shown as `FALCON` or `TT`, the default) or the ST version (`ST`: the ST's fantasy intro, intro, game and extro, as on an STE, 16 colours, YM music). In `AMBER.INF` the line is `VARIANT=OWN` or `VARIANT=ST`. [Pictures and details](docs/testers/playing.md#the-settings-window-ambercfgprg).
- The ST's programs take a Falcon or a TT for an STE. With a 68020 or faster, 3D maps keep floor and ceiling textures; on a 68060 (CT60) they run without `movep`.
- They load into TT-RAM where there is some, and keep their caches and the YM music there.
- The ST's intros start on a Falcon in any screen mode, and the desktop gets its screen mode back after every program.

### Falcon

- **60 Hz** (VGA monitors, a 60 Hz RGB desktop): the game keeps Thalion's 50 Hz clock, so animations and waits no longer run a fifth too fast.
- **YM music in TT-RAM:** with `MUSIC=YM` the YM data go to TT-RAM where there is some (CT60).

### ST/STE

- **Faster combat:** monsters in the front row and the icons of the tactic field are drawn a faster way (a front monster in about a third of the time before), and monsters that zoom in and out are drawn from a cache.

### All machines

- **Combat pace:** on fast machines, spell effects, hits and zooms play at most 25 frames a second, the pace of a fast Amiga, instead of five to six times an A500's. Choosing actions is not slowed. Noticeable on fast Falcons, the CT60 above all.
- **No more torn pictures:** a rare frame of garbage when the game switched screens is gone.
- **Black between the programs:** the loader keeps the screen black from one program to the next and gives the desktop its colours back at the end.
- **`AMBERCFG.PRG`** knows the TT and the game variant, explains each choice per machine, and leaves the start page out when it starts the game (`START.TXT` is still written).
- **`install.py`** reports one line per step and, at the end, what each machine will play. [Sample](docs/testers/install-and-music.md).
- **Pyrdacor's 1.22** (German and English, 13-10-2026): packages for it. The programs are those for 1.21, built for the new game files. The fixes of 1.22 in the game files come along (the map texts at the borders of the world map, for example); the fixes in Pyrdacor's game program do not, as the port runs Thalion's source.

### Documentation

- Developer docs: the TT as third target, the 50 Hz clock and the combat pace, the game variant, a fifth guide page on the 3D renderer's fast paths. Player guide: the game variant, the installer's report, the settings window on the Falcon, the TT and the STE.

## 0.9.6

### ST/STE

- **Faster 3D:** precalculated data are cached longer, so a return to a 3D map is faster now.
- **The blitter fills boxes** (windows, text areas) on an STE or Mega STE; 2D maps need a little less work per frame.
- **STacy and other LCD screens:** the ST intros use a trick to show about 230 lines instead of the usual 200, so that more of Thalion's pictures fit. An LCD screen like the STacy's shows only 200 lines, and the bottom of the pictures (the credits, for example) is missing. Set "Lower border (intros)" to CLOSED in `AMBERCFG.PRG`: the intros then show 200 lines and move each picture so that its important part stays visible. On an accelerated ST (68020 or faster) they always do this.
- **Accelerated STs:** a crash on a 68030 at 40 MHz is fixed, and screen drawing is more stable, in 2D maps above all.

### Both machines

- **New settings window for the game's options:** `AMBERCFG.PRG` beside `AMBER.TOS` names the machine, shows its options (music, [coarse walls](docs/testers/playing.md#coarse-3d-walls), the [lower border](docs/testers/playing.md#the-lower-border-on-the-st)), saves them to `AMBER.INF` and starts the game. No more editing `AMBER.INF` by hand. [How it works](docs/testers/playing.md#the-settings-window-ambercfgprg).
- **Faster loading:** files are copied in longwords.
- **`AMBFILES\BUGREPRT.TOS`:** after bombs on an ST, STE, Mega STE, an accelerated ST or the Falcon, start it from the desktop; it writes `BUGREPRT.TXT` for the bug report.
- **`CREDITS.TXT`** beside `AMBER.TOS`.

### Documentation

- **A guide for players:** [docs/testers/playing.md](docs/testers/playing.md), the settings, [the machines compared](docs/testers/playing.md#one-place-on-each-machine), the lower border.
- **The developer documentation is rewritten** ([docs/developer/](docs/developer/)): the architecture, the Atari layer file by file, a short guide to the big ideas (five planes, colour banks, files at run time), diagrams, and the public list of where and why the port deviates from Thalion's code. Updated since 0.9.5.1.

### Not in this release

- **YM music for the intro and the extro.**

## 0.9.5.1 (bugfix)

- **ST/STE with a 68020/68030 accelerator:** the ST programs run again on an ST or STE with a 68020 or 68030 (and in emulators set up that way); 0.9.5 crashed there in the game, the intro and the extro. Nothing else changed.

## 0.9.5

### ST/STE

- **Sky gradient in the 3D cities:** the sky above the horizon is drawn in eight raster bars instead of one colour. Newlake at dusk is no longer violet.
- **Faster 3D:** up to a third less time per picture close in front of a wall, about 15 % less when walking through the crypt (Hatari, STE at 8 MHz).
- **Faster 2D maps**, a little.
- **The "drugged" effect** shows its colours.
- **Palettes fine-tuned** in the inventory and in the dungeons.
- **Intro:** the start menu now fades in and highlights its entries correctly.

### Both machines

- **Caches:** loaded files stay in memory while there is room, so a second visit to a map or a house loads faster.
- **Busy pointer:** a disk while the game loads or saves, a memory chip while it frees memory.
- **The start page comes first:** `AMBER.TOS` shows it before the fantasy intro, with the machine (Falcon or ST(E)). The same text is in `ATARI\AMBFILES\START.TXT`; please add it to bug reports.
- **Tested:** the end of the game into the extro; combat except the party's own spells; the game on a Mega STE at 8 and 16 MHz.

### Not in this release

- **YM music for the intro and the extro.**

## 0.9

### Falcon030: the game is complete

Every part of the game now runs on the Falcon: 2D and 3D maps with floor and ceiling textures, combat, inventory, saving and loading, the music, the fantasy intro, the intro and the extro. It has not been played through to the end yet, and some parts of combat are untested (see [Known limitations](README.md#known-limitations)).

- **3D is faster on the Falcon030:** floor and ceiling are drawn about 12–15 % faster, floor and ceiling hidden behind walls are no longer drawn, and the picture reaches the screen faster. Together that is about one screen refresh less per picture in Spannenberg, and near walls one more. There is still room for more.
- **CT60 (68060):** the game now uses TT-RAM (Alt-RAM) and runs smoothly. One `ENGINE.TOS` runs on every Falcon, with or without TT-RAM.
- **VGA monitors:** the display is fixed; the picture is now centred on the screen.

### ST/STE

- **Combat on the STE is much faster:** the monsters zoom in and out more quickly, and the background is put back faster.
- **Better colours, above all on the maps:** the ST's 16 colours per screen area are chosen anew, so paths, shores and the greens of the forests stay apart.

### Both machines

- **Text:** long texts scroll quickly, and all text is drawn faster.
- **Map texts:** the port fixes leftover characters after the last word of some map texts in the original versions 1.01 and 1.07 (for example the lizard on the desert map). 1.2x has them fixed already.
- **A start page:** before the game starts, it shows the build, the game version and where the program was loaded. The same text is in `ATARI\AMBFILES\START.TXT`. Please add it to bug reports.

### Not in this release

- **YM music for the intro and the extro** is being worked on. First tests went well, but it is not good enough yet, so it stays out of 0.9.

### For those who build it themselves

- A save game editor page: `tools/save_editor/` writes a page to view and change the party's characters.
- Documentation for testers: installing the packages and choosing the music.

## 0.8.5

### Faster 3D on both machines

To speed up 3D, some of Thalion's 3D code is now replaced by our own. What changed, how much it gains and how to switch each part back to Thalion's code at build time is in [docs/developer/13-deviations.md](docs/developer/13-deviations.md).

Optional: `COARSE_WALLS=YES` in `AMBER.INF` draws the walls coarser while the view moves and sharp again when it stands. Off by default.

### ST colours

- Combat: the tactic field is brown and no longer too bright.
- Most map and combat palettes are reduced by how much of each colour the game shows, so large areas keep their colour.
- Lyramion: the sea is blue instead of grey, and the greens are easier to tell apart.
- Entering a town at night no longer gives wrong colours at dawn.
- YM music: Grandfather's house stays silent, as the piece played there has no YM version. `AMBFILES\MUSIK_YM.INF` says which YM piece plays where and can be changed.
- A palette editor page for corrections of your own: the ST build writes it to `build/palette_editor/index.html`.

### Fixes and machines

- 2D maps: after about ten minutes of standing still the party could not move any more. This bug is in the original; the port now works around it.
- Mega STE at 16 MHz: the intro and the fantasy intro crashed. For now they switch to 8 MHz and set the clock back at the end; the game runs at the clock you set. Not tested on the hardware yet, and to be looked at again later.
- Falcon with a CT60: first test. The game runs, but 3D is about as fast as on the 68030. TT-RAM (Alt-RAM) is not used yet.

### Building and installing

- Prebuilt binaries, one package per game version. To install them, run the Python tool `install.py` from the package on a PC: it copies your own game files (a zip or disk images) next to the programs and adds the YM music if you have it. On an update it also takes over your save games. It needs only Python 3.
- Pillow is no longer needed. node is needed only for a check of the palette editor; without it the build warns.
- `objdump` is found under more names, with hints for macOS.

## 0.8

### More versions of the game

The port used to build only from the German 1.20. It now also builds from these versions:

| version | from |
|---|---|
| 1.01 German, 1.07 English | Thalion's disks |
| 1.21 German, English, French | Pyrdacor |

- All of them were tested in Hatari, and several on a real Falcon and ST, saving and loading included. The complete game has not been played through on any of them.
- 1.21 Polish and Czech do not work yet: their intro is a different program.
- A build fits only the game files it was built from. If the two do not match, the game says so at the start and names both versions.
- The start line and `AMBFILES\BUILD.TXT` name the build and its game files. Please quote that line in bug reports.

### A simpler build

- **Game files in any common form:** a zip as downloaded, disk images (ADF, IPF, or DMS with `xdms`) or a folder. With several versions at hand, name one: `sh tools/build_all.sh ambermoone.zip`.
- **Less to fetch by hand:** the build downloads Thalion's source code once. On Linux x86-64 it also downloads `vasm` and `vlink` if they are missing. Everything downloaded is checked against a checksum.
- **`a56` is optional:** the assembled music mixer for the Falcon is now in the repository.
- **A tidier `ATARI/` folder:** it holds only what a player needs. The measuring and test programs are built only with `TESTBUILDS=1`.

Still needed: Python 3 and an m68k `objdump`. `vasm` 2.0f does not build the project yet, so use 1.9a. Linux is tested; macOS and Windows/WSL are not.

The steps are in the [Quickstart](QUICKSTART.md).
