# Installing, updating, YM music

For players and testers of the release packages
([amberport/ambermoon-atari-packages](https://github.com/amberport/ambermoon-atari-packages)).
The package's `README.TXT` is the short form; this page adds the details.
Starting, the settings window `AMBERCFG.PRG` and what each setting does:
[playing.md](playing.md).

## Installing

A package holds the programs for one game version, never the game files.
Package and game files must match: otherwise the engine names both
versions at start, waits for a key and returns to the desktop.

In the unpacked package folder, on the PC:

```
python3 install.py GAME_FILES
```

`GAME_FILES` is the Amiga folder `Amberfiles`, a folder above it, a zip, or
the disk images (ADF, DMS, IPF). For the YM music put `ambermon.snd`
(`big_alec/ambermon.snd` from the SNDH archive) beside `install.py`, or name
it with `--ym ambermon.snd`. The tool writes `MUSIK_YM.BIN`; the game reads
only that file, never the `.snd`.

The tool checks everything first and copies afterwards. It reports one
line per step, then what you now have on each machine. A fresh install
with `ambermon.snd` beside it:

```
  ok       Programs     Falcon, TT, ST
  ok       Game files   ambermoone.zip
  ok       Version      matches the programs
  ok       YM music     from ./ambermon.snd
  new      Save games   Thalion's start: the game begins in the character editor
  ok       Copy         111 files
What you have now
  Falcon      game and intros, Thalion's music (DSP)
  TT          game, YM music; intros silent for now
  ST          game and intros, YM music
  Save games  Thalion's start (character editor)
  Settings    AMBER.INF new (defaults)
Next: copy the folder ATARI to the Atari and start AMBER.TOS.
```

The word in front says what happened:

| Word | Meaning |
|---|---|
| `ok` | found, checked or copied |
| `missing` | not found; the game runs without it. For the YM music the line lists the folders searched: TT and ST then stay silent |
| `kept` | already there and left as it was (e.g. `MUSIK_YM.BIN` from an earlier run) |
| `new` | not there before: Thalion's start, a new party in the character editor |
| `taken` | from the old installation (`--saves`, below) |
| `backup` | save games about to be replaced, copied to `saves-DATE-TIME` first |
| `FAIL` | this step failed, with the reason; nothing has changed |

On a terminal the word is coloured (`ok` green, `missing`, `kept` and
`backup` yellow, `FAIL` red); with `NO_COLOR` set, or written to a file,
it is plain text.

"What you have now" follows `AMBER.INF`: with `VARIANT=ST` the Falcon and
TT lines name the ST's game and intros with the YM music, and on the
Falcon `MUSIC=OFF`, `CPU` or `YM` show there.

Then copy `ATARI/` to the Atari and start `AMBER.TOS`, or `AMBERCFG.PRG`
to choose the settings first.

## Updating

Unpack the new package into a new folder, then:

```
python3 install.py GAME_FILES --saves OLD_ATARI
```

- It takes from the old `AMBFILES` the save games (`SAVES`, `SAVE.00` to
  `SAVE.10`), `AMBER.INF` and `MUSIK_YM.BIN`.
- It checks that the save games are from the same game version; if not, it
  asks (`--force` takes them without asking).
- Before it replaces save games, it copies them to `saves-DATE-TIME` beside
  `ATARI/`.
- `MUSIK_YM.INF` is not taken: the new one stays. If the old one differs,
  the tool says so in a `kept` line; copy a table you changed yourself by
  hand.

By hand: copy `SAVES` and the folders `SAVE.00` to `SAVE.10` from the old
`AMBFILES` to the new one. Copying a new release over an old folder skips
the version check and overwrites a changed `MUSIK_YM.INF`.

## Fault reports

Name the machine, TOS and monitor, and send `ATARI\AMBFILES\START.TXT`:
the engine writes its start page there at every start (the build, the game
files it was built for, where the program lies, the settings).

**After bombs on an ST, STE or Mega STE:** start
`ATARI\AMBFILES\BUGREPRT.TOS` from the desktop right away. If the desktop
hangs, press the reset button (a warm reset; do not switch the machine
off) and start it then. It shows a short report on screen (a key ends it)
and writes `BUGREPRT.TXT` beside itself: the registers and the place of
the crash, the machine and the lines of `START.TXT`. Send `BUGREPRT.TXT`
with your report. A second start says "no new record": each crash is
reported once, so start it only after the crash you mean.

## `MUSIK_YM.INF`: which YM piece plays where

The YM plays on the ST, the STE and the TT, and on the Falcon with `MUSIC=YM` in
`AMBER.INF`.

Thalion's game has 32 pieces. Big Alec's YM version has 14 of them; in
`ambermon.snd` they are the subtunes 1 to 18 (15, 16 and 17 are second parts
of 11, 18 and 2; 18 has no title).

The table in `ATARI\AMBFILES\MUSIK_YM.INF`, one line per piece:

```
;Th YM  title
  9  3 ; Don't look Bach
```

- First Thalion's number (1-32), then the YM piece (1-18); 0 is silent.
- `;` starts a comment. A line without two valid numbers is ignored.
- A number not listed is silent. If a number comes twice, the last line
  counts.
- The file is read once, when the game starts.
- Without the file the template built into the game applies (the same as
  the one in the package).

**Example: Grandfather's house is silent.** Map 258 plays Thalion's piece 31,
*Owner of a lonely sword*, which has no YM version. The line

```
 31  3 ; Owner of a lonely sword -> Don't look Bach
```

plays YM piece 3 there instead. Piece 9 also plays YM 3, so it is then heard
in both places. Piece 31 is used on maps 258, 340, 344 and 406 (byte 3 of
the map headers, game version 1.20).
