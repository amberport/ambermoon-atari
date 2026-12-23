Ambermoon for the Atari Falcon030, TT030 and ST/STE
@BUILD@
Programs for: @GAME@
in @LANGUAGES@

An unofficial fan project. It is not affiliated with Thalion or with the
current rights holders. Source and documentation:
https://github.com/amberport/ambermoon-atari

This package holds the programs only, not the game. You need your own copy of
the Amiga game files, of exactly the version named above, in one of the
languages named. A small tool on your PC puts them into place.


WHAT YOU NEED

- An Atari Falcon030, or an ST/STE with 4 MB, and a hard disk.
  New and experimental: the ST/STE with the monochrome monitor SM124.
  Tried in an emulator only so far: an Atari TT030, and a Falcon with the
  SM124.
- A PC with Python 3 (https://www.python.org).
- The game files, in any of these forms: the zip as downloaded, the disk images
  (ADF, IPF or DMS), or the folder Amberfiles.


INSTALLING

1. Unpack this zip on the PC.

2. Put your game files (the zip, the disk images or the folder Amberfiles)
   beside install.py.

3. Double-click install.py, or start it in a terminal, in the unpacked folder:

       python3 install.py

   On Windows the command is usually "py" instead of "python3". The tool finds
   the game files by itself, checks them and their version first and copies
   them into ATARI\AMBFILES under the short names the programs ask for. Your
   copy stays as it is. After a double click it waits for Enter at the end, so
   you can read what it did.

   If the game files lie somewhere else, or if the tool finds more than one
   set, name them:

       python3 install.py PATH_TO_YOUR_GAME_FILES

4. Copy the folder ATARI to the Atari's hard disk.

5. Start ATARI\AMBER.TOS. The one folder serves the Falcon, the TT and the ST.
   To choose the settings first, start ATARI\AMBERCFG.PRG instead.


MUSIC

The Falcon and the TT play the game's own music. The ST plays Big Alec's YM
version, which is not in this package either. Without it the ST stays silent.
Download the file of the entry "Big Alec: Ambermoon" (ambermon.snd or
Ambermoon.sndh) from

    https://sndh.atari.org/?ID=5364

and put it beside install.py before you run the tool; it finds the file there.
It can also come later, on its own:

    python3 install.py --ym "Ambermoon.sndh"

Settings, such as MUSIC=YM on the Falcon and the TT: ATARI\AMBERCFG.PRG shows
them for the machine it runs on, saves them to ATARI\AMBFILES\AMBER.INF with
Start and then starts the game. The file can also be edited by hand.


PLAYING

AMBER.TOS plays the fantasy intro, then the intro with its menu, then the game,
as on the Amiga. Your save games stay in ATARI\AMBFILES.

What each machine gets:

- Falcon030: the full picture, the game's own music, the textured 3D floor
  and ceiling. Runs on RGB and VGA monitors.
- TT030: 32 colours per screen area, textured floor and ceiling in 3D,
  the game's own music.
- ST and STE: the picture in 16 colours at a time, the YM music. The blitter
  of the STE and Mega STE is used. The 3D floor and ceiling are one colour,
  as Thalion drew them on machines without a 68020.
- ST and STE with the SM124: start AMBER.TOS from the monochrome desktop
  (ST high). The picture in black and white patterns, the YM music. A Falcon
  with the SM124 plays this version too, whatever VARIANT says.
- Falcon and TT can also play the ST's version: the setting VARIANT=ST
  (AMBERCFG.PRG).
- STacy or another LCD screen: if the bottom lines of the intros are cut off,
  set Lower border to Closed in AMBERCFG.PRG.

Save games go between the Amiga and the Atari in both directions. This version
corrects bugs of the original game (a conversation left without taking the
offered items, the giant eagle, the airship's automap, gold over 32767 and
more). With the game files of 1.01 and 1.07 the corrections that would change
what a save game means (skills, attributes, ageing) are left out, so a save
game behaves the same on the Amiga and here. With 1.22 they are in, as in the
Amiga's 1.22.

If a program cannot start, it says why on the screen and waits for a key.


UPDATING

Your save games are in ATARI\AMBFILES. For a new release, copy the folder ATARI
from the Atari back to the PC, unpack the new package into a new folder and
name the old ATARI folder too:

    python3 install.py PATH_TO_YOUR_GAME_FILES --saves PATH_TO_THE_OLD_ATARI

The tool takes your save games and settings (AMBER.INF, the YM music) from
there. Then replace the folder ATARI on the Atari with the new one.

If the tool finds save games it would replace, it asks first. On yes it copies
them to a folder saves-DATE-TIME beside ATARI before it replaces them.


PROBLEMS

Known limitations are listed in the README of the repository above. To report a
bug, open an issue there, name your machine, TOS and monitor, and add
ATARI\AMBFILES\START.TXT.

Not enough memory: take out desk accessories and AUTO programs. The ST needs
4 MB.


WHOSE WORK THIS IS

These programs are not only my work. They contain Thalion's code, assembled from
Thalion's source, and parts of Thalion's Amiga programs, including graphics; the
versions 1.20, 1.21 and 1.22 also carry Pyrdacor's work on them. I offer them
so that people who cannot build the port themselves can play it on their Ataris.

It is unknown who holds the rights to the games published by Thalion Software.
If you can make a credible claim to these rights and do not want these programs
offered, open an issue in the repository above and I will take them down.

No rights are claimed, explicitly or implicitly, except the moral rights of the
developers of Ambermoon, and of the authors of this port, to be identified as
such. This is not a license, and no rights are granted.
