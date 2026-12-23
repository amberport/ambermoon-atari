# Playing: starting, settings, the screen

For players and testers. How to install a package and how to update it:
[install-and-music.md](install-and-music.md).

## Starting

`ATARI\` holds two programs to start:

| Program | What it does |
|---|---|
| `AMBER.TOS` | starts the game: the start page, the fantasy intro, the intro with its start menu, the game and, once the game is finished, the extro. The same program on the Falcon, the ST and the TT; it finds out which machine it runs on. The TT plays Thalion's music in the game, the intro and the extro. The TT version has run in an emulator, not yet on a real TT, and nobody has heard its music on one yet. An ST or STE with the monochrome monitor SM124 gets programs of its own ([below](#on-the-sm124)). |
| `AMBERCFG.PRG` | shows the settings first, then starts `AMBER.TOS` without the start page |

The settings are kept in `ATARI\AMBFILES\AMBER.INF`. Without the file,
or without a line in it, every setting has its default.

Between the programs the screen stays black; when the game ends, the
desktop gets its colours back. After the extro `AMBER.TOS` asks "See the
ending again? (Y/N)".

If a program cannot start, `AMBER.TOS` says which and why and waits for a
key: "There is not enough free memory." (Ambermoon needs 4 MB; take out
desk accessories and AUTO programs) or that the file may be damaged
(copy the `ATARI` folder from the package again). If the game says the
game files in `AMBFILES\` are not the ones it was built for, run
`install.py` again with the game files of the package's version.

## On the SM124

An ST, STE or Mega STE with the monochrome monitor SM124 (ST high,
640×400) runs a version of its own: fantasy intro, intro with its start
menu, game and extro. Start the same `AMBER.TOS`; it looks at the screen
mode. Each of the game's colours becomes a pattern of 2×2 dots, darker or
brighter as the colour is. Where the picture fades in colour, the mono game
cuts. The music in the game is the YM version, as on the colour ST.

With the Czech and Polish 1.22 the intro and the extro come in English,
as on the other machines.

This version is new and experimental; its intro has run in an emulator only
so far.

## The settings window: `AMBERCFG.PRG`

![AMBERCFG.PRG on the Falcon, at RGB (Hatari)](ambercfg-falcon.png)

![AMBERCFG.PRG on an STE (Hatari)](ambercfg-ste.png)

![AMBERCFG.PRG on a TT, at VGA (Hatari)](ambercfg-tt.png)

At the top is the Ambermoon logo in black and white, with "Settings"
under it.

Below are the settings this machine reads, each with its value on the
right and a line below that explains the value; the machine's default
says "(default)".

- **A click on a value** switches to the next one.
- **Start** (or Return) saves the settings to `AMBFILES\AMBER.INF`, if
  anything changed, and starts `AMBER.TOS`. The start page is left out,
  as the window has shown the same lines; the game still writes them to
  `AMBFILES\START.TXT` for a bug report.
- **Info** shows the system information (below).
- **Quit** ends without saving.

![The system information on the Falcon (Hatari)](ambercfg-info.png)

The system information names the machine as it reports itself (model,
processor, FPU, TOS, the screen and on the Falcon the monitor, the
memory and how much of it is free). Below the line it shows the build,
the game files the build is for, whether the YM music is installed and
whether the floor and ceiling in 3D are textured (68020 or faster) or
plain (68000). Please add these lines to a bug report. OK (or Return)
closes it.

Falcon, TT and ST share `AMBER.INF`. A setting the machine does not use
is not shown and keeps its value. Saving writes the whole file anew, with
the comments of the template; comments you added yourself are lost.

## What each setting does

| Setting | Values | Machine | What it does |
|---|---|---|---|
| Game variant, `VARIANT=` | `OWN` (default), `ST` | Falcon, TT | Which variant of the game runs; the window shows `OWN` as `FALCON` ("256 colours, Amiga music") or `TT` ("256 colours, Amiga music"). `OWN`: the machine's own version, 32 colours per screen area in the 256-colour mode (fantasy intro, intro, game, extro). `ST`: the ST's fantasy intro, intro, game and extro, which run there as on an STE, in 16 colours; the game plays the YM music for every `MUSIC` but `OFF`, the intros and the extro are silent; on the Falcon and the TT the window then shows only `YM` and `OFF` for Music and keeps your choice for the way back. |
| Music, `MUSIC=` | `DSP` (Falcon and TT default), `CPU`, `YM`, `OFF` | all | Falcon: `DSP` plays Thalion's music, mixed by the DSP; `CPU` the same, mixed by the processor; `YM` Big Alec's YM version; `OFF` no sound. The window shows `AMIGA`, `YM` and `OFF` on the Falcon: `AMIGA` is Thalion's music and writes `DSP` ("Amiga music, DSP mixes"); `CPU` is left to `AMBER.INF`, as the DSP mixes well and takes less of the processor. If the file says `CPU`, the window shows `AMIGA` with "Amiga music, CPU mixes" and keeps it. The TT has no DSP: its processor mixes Thalion's music and plays it on the STE/TT DMA sound (8-bit stereo, a little coarser than the Falcon's 16 bit), so `DSP` and `CPU` in the file both mean the processor there. The window shows `AMIGA` ("Amiga music, CPU mixes"), `YM` and `OFF`, as on the Falcon, and writes `DSP` as well, so that a Falcon reading the same file keeps its DSP. The ST always plays the YM version (default `YM`), or nothing with `OFF`; the window shows only these two there. The YM version needs `MUSIK_YM.BIN` (install-and-music.md). |
| Coarse 3D walls, `COARSE_WALLS=` | `NO` (default), `YES` | both | `YES`: while the view moves in 3D, the walls are drawn coarser, and faster; standing still, they are sharp as always. |
| Lower border (intros), `LOWER_BORDER=` | `OPEN` (default), `CLOSED` | ST | `OPEN`: the fantasy intro and the intro open the lower border and use the lines below the normal 200. `CLOSED`: they keep to 200 lines, for screens that do not show more, such as an LCD panel (STacy). With a 68020 or faster the intros always keep to 200 lines. See below. |

`AMBER.INF` may also hold `PLAIN_ST=`, a switch for developers: `YES`
makes an STE or Mega STE behave like a plain ST. The window does not show
it and keeps its value.

## Coarse 3D walls

With `COARSE_WALLS=YES` the opaque walls are drawn in pairs of columns
while the view turns or moves in 3D, which takes less time per picture.
Once the view stands, they are drawn sharp again. A turn to the left
close to the walls of Spannenberg, on an STE at 8 MHz:

![Spannenberg during a turn, COARSE_WALLS=NO and YES](coarse-walls-ste.png)

## One place on each machine

Screenshots from Hatari: a Falcon030 with TOS 4.04; an STE with EmuTOS
and its 68000 at 8 MHz; the same STE with a 68030 at 32 MHz and TT-RAM.
The Falcon and the TT show 32 colours per screen area, the ST 16. Floor and ceiling
textures need a 68020 or faster, as in Thalion's code on the Amiga: the
Falcon, the TT and an accelerated ST draw them, an ST with its 68000 fills floor
and ceiling with one colour each. Floor and ceiling can also be switched
off in the game's options window; the save game keeps the choice.

![The old crypt on the Falcon030, an STE and an STE with a 68030](machines-crypt.png)

In a city like Spannenberg the sky takes the place of the ceiling; the
floor is textured as in the crypt.

![Spannenberg on the Falcon030, an STE and an STE with a 68030](machines-spannenberg.png)

## The lower border on the ST

Thalion's intro pictures are 256 rows high, made for an Amiga screen. An
ST shows 200 lines. With `LOWER_BORDER=OPEN` the ST intros open the lower
border and fill the lines below them as well: the intro down to row 247,
the fantasy intro down to row 255. How many of these lines a monitor
shows depends on the monitor; a typical one shows about 230.

An LCD panel, like the STacy's, shows exactly 200 lines and nothing of
the opened border. With `LOWER_BORDER=CLOSED` the intros keep the border
shut and show 200 lines of each picture instead:

- **Intro.** Each scene gets its own 200 rows:
  - the logo, the meteor, and from Gemstone on the cities and the space
    between them: rows 0 to 199, as with the open border;
  - the space scene with the credits, up to the first city: rows 40 to
    239, so the credits below the stars stay readable; the top 40 rows of
    stars are lost. After the logo the picture glides up these 40 rows
    while the stars stand still, so they do not jump;
  - Twinlake: rows 32 to 231, the picture with its name below it;
  - the clouds and the start menu: rows 24 to 223, so the menu sits in
    the middle when CONTINUE is there; the top 24 rows of sky are lost.

  At the cut to Gemstone and to Twinlake the new rows come with the new
  picture.
- **Fantasy intro.** The picture stays where it is and shows rows 22 to
  221; below them, the lower part of Thalion's crystal is hidden, and so
  is the fairy when she flies low.

The pictures show each scene as the Falcon shows it, all 256 rows. The
dashed frame is what the ST fills with `OPEN`, the solid yellow frame
what it shows with `CLOSED`; dimmed rows are not shown at all.

![The intro: rows shown with OPEN and CLOSED](../developer/lower-border-intro.png)

![The fantasy intro: rows shown with OPEN and CLOSED](../developer/lower-border-fairy.png)

On an accelerated ST (68020, 68030) the intros always behave as with
`CLOSED`, whatever the setting says: the border is opened by timing made
for the ST's own 68000.

The setting changes only the two intros. The game and the extro use 200
lines on the ST either way, and the Falcon programs ignore it.

## By hand: `AMBER.INF`

`AMBER.INF` is a text file, one `KEY=VALUE` per line, case does not
matter, `;` starts a comment:

```
MUSIC=DSP
COARSE_WALLS=NO
LOWER_BORDER=CLOSED
```

A line left out keeps the default; a value the game does not know counts
as the default too. The package brings an `AMBER.INF` with every key and
its comments; `install.py --saves` takes your own from the old folder.
