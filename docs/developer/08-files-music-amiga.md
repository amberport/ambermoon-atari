# 8. Files, music, intro and extro

![The three ways of the music](music.svg)

## Game files at run time

Thalion's game files lie in `AMBFILES\` as they ship, only renamed to
8.3 by the build (`tools/game_names.py`; the name table in `FILES_SUP.S`
is the other side of that renaming; both change together). Nothing is
converted in advance.

```
jsr Load_subfile         d1 = Thalion's file number, d0 = entry
  Teildatei_waehlen      1Map_data / 2Map_data / 3Map_data … by map number
  name table             8.3 name, "AMBFILES\" in front if the folder exists
  Eintrag_lesen          head and length table, Fseek, only the entry
  JH_decrypt             Jurie Horneman's XOR stream: Thalion's Crypt_block
  Decompress             LOB, in place: Lob_core (AM2_CPU) unpacks
```

The formats are reverse-engineered in `tools/ambtool.py`. The chain in
`FILES_SUP.S` is ours; the two inner loops are Thalion's: `Crypt_block`
from `HULL/VARIOUS.S` and `Lob_core`, the loop of Thalion's `Decompress`,
taken from `AM2_CPU` at build time. Both were checked
against `ambtool.py` over the whole game data. Pyrdacor's format
descriptions were the starting point.

**Memory** works with Thalion's **handles**, not pointers: `Allocate_*`
returns a handle, `Claim_pointer` an address, `Free_pointer` lets go.
Nothing moves in our memory, but the handles stay, because more than a
hundred call sites use them, and the claim counters behave as in the
original: Thalion's `Out_of_memory` lives on them.

**Loaded entries are shared and kept, as in `AM2_CPU`**.
Each block of a file entry carries its key `MEM_KEY` (container << 16 +
entry). `Load_subfile` and `Load_file` first ask `Reallocate_memory`: an
entry already in use gives the same handle again, so the eight equal
monsters of a combat share one graphic and `COMBAT.S` recolours it once;
an entry freed before comes back without reading the disk. That is
because `Free_memory` keeps a valid file block instead of giving it back
(its handle lets go, its memory stays as a *kept* entry). The disk pointer
shows only when the disk is read. Kept blocks are the first
revisit items to go when memory runs short, oldest first, and they leave
`MEM_RESERVE` of ST-RAM free (`Mem_make_room`; one clock `mem_uhr` for
the kept blocks and the ST's parks: `Mem_alt_weg`). Writing a file (`Save_subfile`,
`Datei_sichern`) drops what is kept of it (`Mem_geschrieben`), so a later
load reads what was written. On TOS 1.00 to 1.04, which have no
`Mxalloc`, every request goes to `Malloc` (`Mxalloc_or_Malloc`).

**Save games** as in the original: working files in `AMBFILES\`,
`SAVE.00`–`SAVE.10` as Thalion ships them are plain and all "new game",
what the game saves into `SAVE.01`–`SAVE.10` is JH-encrypted, `SAVES`
holds the names and the last save game. Whether the game continues or
starts a new quest is decided by Thalion's `Init_program` from
`Intro_menu_choice`, which the loader or our start menu sets.

The build delivers `Saves` **unchanged**. Its last save
game is 0, so Thalion's `Init_program` puts up the character editor
(`Chared_Mod`) for a new game, as on the Amiga. To start a
test at a later place, `tools/set_save_game.py` moves a copy of a
save game to another map, and with `--saves` it writes a copy of `SAVES`
whose last save game is that one, so "continue" loads it. The copy stays
in the form of its source, plain or JH-encrypted. It changes only copies
of the save game files, never the game code. To change the characters
themselves (values, spells, backpack), the save game editor
`tools/save_editor/` writes a page into `build/save_editor/`
(chapter 11).

File names in our strings are written with a double backslash,
`"AMBFILES\\"`, `"SAVE.00\\PARTYCHR.AMB"`: the build assembles with
`-esc` (chapter 9), so `\\` becomes one backslash and a single one would
start an escape.

### Text.amb

The library's texts (messages, names, templates) are in `Text.amb`, and
Thalion's code reaches them through fixed labels (`lea.l Race_names,a0`,
`lea.l Age_txt,a0`). Where each lies in the file depends on the language
("ALTER:012" against "AGE:012"), so the labels cannot be fixed at build
time. Instead:

- **At build time** `tools/text_labels.py` checks the structure of the
  build's `Text.amb` and gives every text name a *slot* of `TEXT_SCHRITT`
  bytes in `Textdaten`, in an order that does not depend on the language
  (`build/textmarken.i`). Thalion's code is assembled against these slot
  addresses.
- **After the link** `tools/text_places.py` finds every place in the
  program that holds a slot address: each longword of the TOS relocation
  table that points into a slot. A second link with another slot width
  must give the same list and differ in these longwords only, which proves
  the list complete. The list goes into the program (`Text_stellen`,
  `build/textstellen.i`), and a final link reads it back (`--check`;
  chapter 9, step 4 of `build_engine.sh`).
- **At start** `Lade_texte` (`WORDS_SUP.S`) loads `Text.amb` into
  `Textdaten`, takes it apart (`Parse_text_amb`, the same walk as
  `text_labels.py`) and writes the real address of each name into each of
  its places (`Write_text_places`), as TOS does with a program it loads.
  Thalion's instructions stay as they are; only the addresses in them
  change.

So one engine fits every language of a version. If the file does not work
out, every name is an empty text and the version check at start stops
(chapter 3).

## Music: three ways to the speaker

Why the music takes these ways: [C5](concepts-5-music.md).

```
Thalion's Set_music (HULL/VARIOUS.S)
  → macro music → Music_routine (MUSIK_YM.S, our switch)
      ├ Sa_spieler: Thalion's Sonic Arranger player from AM2_CPU
      │   writes "Paula" and "CIA", rebound at build time to
      │   Paula_schatten / Cia_b_attrappe (shadow registers in memory)
      │   Musik_vbl → Mischer_vbl (musik/MISCHER.S): the player's tick
      │   once per 1/50 s, then the mixer reads Paula_schatten:
      │     DSP  MUSIK_DSP.A56, samples of the song inside the DSP,
      │          output over SSI → matrix → DAC
      │     CPU  DMA sound (Setbuffer/Buffoper)
      │     16 bit stereo, 12 292 Hz; the sound sets the pace, not the VBL
      └ YM: Big Alec's arrangement from the SNDH file (MUSIK_YM.BIN),
            Thalion's song number → YM song via MUSIK_YM.INF,
            MFP Timer A and D; Timer B stays free for the ST's raster
```

The mixer is a module, `musik/MISCHER.S` (with `mischer_daten.i`,
`mischer_bss.i`, `mischer_chip.i`), shared by the game, the intro and the
extro. The caller hands it a parameter block: the shadow block, the tick
routine, the "music on" byte and the choice; four more fields let the DSP
keep the samples of Thalion's player in AM2_CPU. `MUSIK_SUP.S` fills the
block for the game. `Mischer_remove` stops the DSP and writes back the
sound registers saved at start, so the desktop clicks again afterwards.
The CPU's DMA ring is a block of ST-RAM (`Mxalloc` mode 0, the sound DMA
reads nothing else), taken once per run in `mu_ring_holen` and cleared
there, because the DMA plays it at once and free memory from TOS holds
the bytes of the program before.

**On the TT** the processor mixer plays on the STE/TT DMA sound, which has
neither the Falcon's 16-bit sound nor the sound system's functions: 8-bit
stereo at 12 517 Hz, 250 samples per tick (the tick runs at 50.07 Hz), a
ring of 8 pieces of 500 bytes in ST-RAM. `MISCHER.S` writes the DMA
registers directly (`mx_tt_dma`: start and end at `$FF8903` to `$FF8913`,
mode `$FF8921`, control `$FF8901`) and reads the playback counter for the
tick as the Falcon's mixer does. A byte volume table lets two channels per
side add up without clipping. The cookie `_SND` must have bit 1 (8-bit DMA
sound), else the TT stays silent; `Mischer_remove` stops the DMA and writes
`$FF8921` back. In Hatari (TT, 32 MHz) the mixer and Thalion's player take
about 2.6 % of the time; a real TT has not been tried yet. The
intro and the extro play through the same code.

`MUSIC=` in `AMBFILES\AMBER.INF` (`shared/SETTINGS.S`, read once by
`MAIN.S`) chooses at start: `OFF`, `DSP` (default), `CPU`, `YM`. The ST
always plays YM (`MACHINE_YM_ONLY`, the mixers are left out of its build);
there only `OFF` counts. The TT has no DSP: `CPU` is its default and `DSP`
in the file means `CPU`; `YM` stays the choice for Big Alec's version. The YM block (player and
pieces) comes at build time from the SNDH archive's
`big_alec/ambermon.snd` (`tools/ym_extract.py --sndh`, `AMBER_YMSNDH`).
The SNDH version drives the player with MFP Timer A and B, but Timer B
is the ST's raster, so the tool binds its 36 bytes back to Timer D, as in
the Music Demo, checking each against its expected value. The result must
match by SHA-256 the first 241 630 bytes of the demo block that was
tested on the hardware; only piece 18, which `MUSIK_YM.INF` does not
play, ends earlier. Without the file the YM stays silent. 14 of Thalion's 32 songs
have a YM version. At start `ym_install` loads `MUSIK_YM.BIN` into a
block that asks for TT-RAM first (`Mxalloc_or_Malloc` mode 3): the
processor plays it, nothing reads it by DMA.

`MUSIK_YM.INF` (`ym_inf_lesen` in `MUSIK_YM.S`, once at start): one
line per piece, Thalion's number (1-32), then the YM subtune of
`ambermon.snd` (1-18, 0 silent); `;` comments. A number not listed is
silent, of two lines the last counts. Without the file the template
`tools/musik_ym.inf`, assembled in as `ym_inf_vorgabe`, applies. For
players: `docs/testers/install-and-music.md`.

### What DMA music would cost on an STE or Mega STE

The ST programs play the YM. What Thalion's own music would cost there on the
DMA sound has been measured with a program of its own, `DMAMESS.TOS`
(`tools/dmamess/`, mixer `MUSIK_STE.S`); it is not part of the game or of a
package.

Measured on a real Mega STE (TOS 2.06, 4 MB, 50 Hz), Thalion's song 14, ten
seconds per value. The first table is the share of the processor the whole
music takes, interrupts included, found from how far an idle loop gets with and
without it:

| Mode | YM | DMA 6 258 Hz stereo | DMA 12 517 Hz stereo | idle loop, against 8 MHz |
|---|---|---|---|---|
| 8 MHz | 2.4 % | 20.8 % | 31.8 % | 1.00 |
| 16 MHz, no cache | 2.3 % | 20.1 % | 31.2 % | 1.00 |
| 16 MHz, cache | 1.4 % | 12.2 % | 17.8 % | 2.02 |

The time per tick, 50 ticks a second, mean and maximum in µs:

| Mode | Thalion's player (at 6 258 Hz) | mixer, 6 258 Hz | mixer, 12 517 Hz |
|---|---|---|---|
| 8 MHz | 805, 1 796 | 3 043, 3 489 | 5 276, 6 067 |
| 16 MHz, no cache | 747, 1 848 | 3 058, 3 619 | 5 159, 5 833 |
| 16 MHz, cache | 476, 1 250 | 1 761, 2 291 | 2 843, 3 333 |

- **The mixer is the cost**, about four to seven times the player. The YM needs no
  mixer.
- **16 MHz without the cache gives a Mega STE nothing**, for this program, as
  one would expect of code that waits for the 8 MHz bus at every access. Only
  the cache doubles its speed.
- **Hatari's Mega STE agrees with the hardware** within 0.3 percentage points in
  every value of the first table.
- The mixer never fell behind playback.

The limits: this is one song, and in the measured stretch only three of its four
channels play, so it is lighter than the average. And it was measured outside
the game, with nothing else running.

## Fantasy intro, intro, extro

These three are Amiga programs, two of them without source. They do not
run on our library but on an emulation of the Amiga hardware they touch:
hunks taken over at build time, hardware operands rebound (K1), blitter
starts turned into a trap (K2), and at a few bottlenecks our own routines
(K3). Intro and extro get their music from the same mixer module as the
game. All of it is in [chapter 10](10-amiga-layer.md).
