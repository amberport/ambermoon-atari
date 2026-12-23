# 13. Deviations from the two goals

![The deviations by area, time and goal](deviations.svg)

The project has two goals of equal rank (chapter 2): **(1)** take
Thalion's source unchanged and write only the library layer; **(2)** read
the original game files at run time instead of converting them in
advance. This chapter lists every place where the code departs from them:
**what** happens, **why**, **where** it is, and how to **go back**.

Every place carries a comment `DEVIATION (goal N) Dn` (or `(goals 1 and
2) Dn`), the number on the same line right behind it; the source checks
of every build stop on any other form (chapter 9):

```
grep -rn "DEVIATION (goal" engine shared tools lader intro extro fantasy amiga musik fantasy_st intro_st extro_st
```

## Overview

| Nr | Goal | What | Machine | Where |
|---|---|---|---|---|
| D1 | 2 | ST palettes reduced at build time, `STPAL.DAT` loaded once at start | ST/STE | `ST_LIB.S`, `tools/st_palettes.py`, `tools/st_palettes.txt`, `tools/build_st.sh` |
| D2 | 1, 2 | Library data, pure memory routines and the music player of `AM2_CPU` taken at build time; `AM2_CPU` is never read at run time | all | `tools/am2cpu_extract.py`, `am2cpu_code.py`, `am2cpu_read.py`, `engine/engine.s` |
| D3 | 1, 2 | Fantasy intro, intro, extro: Thalion's programs taken apart at build time and bent (K1, K2), own routines at the bottlenecks (K3) | Falcon, ST | `fantasy/`, `intro/`, `extro/`, `amiga/`, `fantasy_st/`, `intro_st/`, `extro_st/`, their tools |
| D4 | 1, 2 | Our own start menu when `ENGINE.TOS` is started alone, with Thalion's four English texts in our source | all | `HULL/STARTMENUE.S` |
| D5 | — | Taken back: the positions of the library's texts inside `Text.amb` are worked out at run time; no longer a deviation | all | `HULL/WORDS_SUP.S`, `tools/text_labels.py`, `tools/text_places.py` |
| D6 | 1, 2 | YM music: Big Alec's arrangement and player from an SNDH file, extracted at build time | ST; Falcon and TT with `MUSIC=YM` | `tools/ym_extract.py`, `HULL/MUSIK_YM.S` |
| D7 | 2 | Versions 1.01 and 1.07: `Text.amb`, `Objects.amb`, `Button_graphics` made from `AM2_CPU` at build time | all | `tools/thalion_prepare.py` |
| D8 | 1 | Our `put_dpoly` with our column loop for opaque 3D walls; same picture | all | `HULL/D3_WALLS.S`, `HULL/D3_TEX.S`, `tools/am2cpu_3d.py` |
| D9 | 1 | Our `Draw_floor`/`Draw_ceiling` with our texel loop; same picture | Falcon, TT | `HULL/D3_FLOOR.S`, `tools/am2cpu_3d.py` |
| D10 | 1 | Coarse walls while the view moves; a switch, off by default | all | `HULL/D3_WALLS.S`, `HULL/D3_FRAME.S` |
| D11 | 1 | `Timer` capped in the VBL, against a bug of the original | all | `HULL/LIBRARY.S` |
| D12 | 1 | Our `draw_zoomshape` with our loops for 3D objects; same picture | all | `HULL/D3_ZOOM.S`, `tools/am2cpu_3d.py` |
| D13 | 1 | Our rotation of the 3D point grid and our sort of the faces instead of Thalion's `rotate_y` and `Quicksort`; same results | all | `HULL/D3_GEOM.S`, `HULL/D3_FRAME.S` |
| D14 | 1 | ST intros with `LOWER_BORDER=CLOSED`: the lower border stays shut, 200 lines of each picture, the intro's window moved per scene; from a 68020 on always so | ST/STE | `intro_st/INTRO_ST.S`, `SHOW_ST.S`, `intro_st_defs.i`, `fantasy_st/FANTASY_ST.S` |
| D15 | 1 | Combat pace: while a combat round plays, a frame is shown no sooner than 1/25 s after the one before | all | `HULL/LIBRARY.S` |
| D16 | 1 | Bug fixes of the original: 40 corrected places in 13 of Thalion's game files, applied to copies at build time (crashes, record sizes, ageing, unsigned gold, random rewards, the parade, remove curse); 31 of them for 1.01 and 1.07 (save game exchange with the Amiga); `THALION_FIXES=NO` turns them all off | all | `tools/thalion_fixes.py`, `tools/build_engine.sh`, `tools/einheiten_verbinden.py` |
| D17 | 1 | Combat on the colour ST: when drawing a step of a round took 4/50 s or more, the next step is worked out by Thalion's code but its picture is not drawn; no effect, sound or step is lost | ST/STE, colour | `HULL/ST_STEPS.S` |

Not deviations: the 8.3 names of the game files (the contents stay as
they are) and the save-game folders `SAVE.nn` (copies of the original
save games). The caches of our layer (converted tiles, the ST's colour
copies, wall forms) are not deviations either: they are made at run time
from the data as loaded, and Thalion's code and data stay untouched.

**`AM2_CPU` and the two goals.** `AM2_CPU` is Thalion's compiled program,
not source. What comes from it may be replaced by our code or prepared
at build time for speed; prepared data go into `ENGINE.TOS` /
`ENGINEST.TOS`, not into a file of their own. Each such place is still a
Dn here, so that it stays known what is ours and what is Thalion's.
Thalion's source and the game files (walls, objects, overlays) stay under
both goals.

## D1: precomputed ST palettes (goal 2)

**What.** The ST has 16 colour registers; Thalion's palettes have 32
colours. `ST_LIB.S` reduces a palette to 15 groups plus colour 0 and
keeps a table colour → register (chapter 6). `St_bauen` can compute this
at run time. The build does the same computation in advance for every
palette the game puts into a raster list and writes
`ATARI/AMBFILES/STPAL.DAT` (`tools/st_palettes.py build`, called by
`tools/build_st.sh`):

- `Palettes.amb` 1–49 (maps, event pictures);
- `Main_pal`, `Tactic_pal`, `Automap_pal` (from `AM2_CPU`, as D2);
- the combat palettes: `Palettes.amb` *N* with colours 26–31 from
  `Tactic_pal`, as Thalion's `Set_layout_colours` makes them.

65 distinct palettes, 11,448 bytes. Per palette the file holds the key
(the palette as Thalion has it), the table, and the 15 register values
twice: for the STE (4 bits per channel) and the plain ST (3 bits). The
engine loads the file once when the screen opens (`St_load_palettes`) and
looks a palette up there before it would compute one (`St_from_file`).

**The method per palette.** A palette is grouped unweighted, exactly as
`St_bauen` does at run time, unless `tools/st_palettes.txt` names another
method for it (`<palette> method weighted N`). Weighted, the tool counts
how many points of each colour the game shows with the palette (the tiles
of every 2D map as often as they lie on the map, event pictures, combat
backgrounds, 3D maps by an estimate of the view, the tactic field) and
groups colours 1–25 by that weight; every colour counts at least N % of
the points, so rare bright colours keep a say. On Lyramion
(`Palettes.amb` 1) weighting lowers the mean deviation per point from
1.55 to 0.85 steps. The file can also put a colour into a register of its
own (`own`), limit the registers of the UI ramp 26–31 (`ramp`) and set
register values by hand, separately for STE and ST. The palette editor
(chapter 11) shows every palette under every method and writes these
lines. In a palette a 3D city uses, the sky colour 9 always gets a
register of its own, because the ST's Timer B steps the sky through it.

**On the SM124** (`ENGINEMO.TOS`, [C9](concepts-9-mono.md)) a colour becomes a
pattern of 2×2 dots, computed at run time from the palette's Amiga colours.
These choices are ours and not Thalion's: the brightness is stretched per
palette, the interface ramp and the mouse pointer have fixed patterns, and
floor, ceiling and sky of the 3D view are filled once more as a gradient
behind Thalion's fill. Patterns set by hand (`tools/mono_patterns.txt`, no
active line now) ride in `STPAL.DAT` behind the entries; the colour ST
reads no further than its entries.

**Why.** Speed and look. `St_bauen` costs about one second on an 8 MHz
ST for every new palette: at every map change, every combat, every event
picture. And a computed result cannot be corrected by hand.

**What stays at run time.** Thalion's colours still come from the
original files: Thalion's code loads `Palettes.amb` as before; the file is
only the key to find the entry. While Thalion fades, `st_regs_bauen`
scales each register per channel by how much the colours of its group
have faded, so a fade still ends in black. A 3D map entered in the dark
(Thalion dims colours 0–15 of `Backup_pal` into `Current_pal`) is looked
up through the bright `Backup_pal` and dimmed the same way. A palette not
in the file (a fade in between, Thalion's combat flashes, another game
version) is computed by `St_bauen`. Without `STPAL.DAT` the game runs as
before, only with the pauses.

**What the repository holds.** Only the corrections,
`tools/st_palettes.txt`. Everything that contains Thalion's colours is
computed at build time and stays out of the repository.

**Where.** `engine/src/HULL/ST_SETS.S` (`St_load_palettes`,
`St_from_file`, `srp_hand`), `engine/src/HULL/ST.S` (`Open_screen`),
`tools/st_palettes.py`, `tools/st_palettes.txt`, `tools/build_st.sh`. The
SM124: `MONO_SETS.S`, `MONO_FLOOR.S`, `tools/mono_patterns.py`,
`tools/mono_patterns.txt`.

**Going back.** Remove the `STPAL.DAT` line from `tools/build_st.sh` and
the file from the Atari: the engine computes every palette with
`St_bauen`. The corrections are then lost. On the SM124: `MONO_GAIN_MAX` = 256
(no stretch), no `st mono_ui` in `mono_patterns` (computed ramp), no
`st mono_fl_faellig` in `St_abschrift_bild` (flat floor and sky), the
`IFD ZIEL_MONO` block of `St_zeiger_bilder` out (pointer in the palette's
patterns), `mono_patterns.txt` empty.

## D2: AM2_CPU at build time (goals 1 and 2)

**What.** The build extracts the library data of `AM2_CPU` (`Main_pal`,
`Tactic_pal`, `Automap_pal`, window icons, `Status_*`,
`Button_up`/`Button_down`, `World_data`, the font, mouse pointers, tables;
`tools/am2cpu_extract.py` → `build/am2cpu_daten.i`) and its pure memory
routines (`tools/am2cpu_code.py` → `build/am2cpu_code.i`, with Thalion's
internal variables as a BSS block in the original layout):

- the 3D pieces: `put_dpoly` with its edge list, `draw_zoomshape`,
  `Insert_horizon`, `Draw_floor`/`Draw_ceiling` (68020 code, which
  Thalion calls only on a 68020 or better). Our renderer replaces
  `put_dpoly`, `draw_zoomshape`, `Draw_floor` and `Draw_ceiling` whole
  (D8, D9, D12); Thalion's stay in the program as `<name>_thalion`, the
  way back;
- the front part of the combat zoom (`Draw_zoom_shape`,
  `Draw_zoom_silhouette` up to the blitter part, which `COMBAT_SUP.S`
  replaces) and its tables;
- `Recolour_block`, `Fade_colour`, and `Lob_core`, the inner loop of
  Thalion's decompressor, called by our `LOB_decompress`;
- Thalion's Sonic Arranger player (`Music_routine`, here `Sa_spieler`).
  It touches the sound hardware, so `am2cpu_code.py` bends its operands
  onto our shadow registers (`Paula_schatten`, CIA dummies; table
  `UMBIEGEN`), and the mixer turns the shadow into sound.

The build checks every piece and stops at a relocation without a name, a
jump out of the piece, a hardware address not in `UMBIEGEN` or an
instruction the 68000 does not know. Where the pieces lie is in
`tools/am2cpu_read.py` (`STUECKE`, `NAMEN`) and, for the other game
versions, `tools/am2cpu_places.py`. Appendix C lists every piece.

**Why.** Library data that Thalion's code expects at fixed names, and
code that only works in memory: it is Thalion's own and better than a
rewrite. Nothing of it goes into the repository; the repository holds
the tools and the places they read.

**Where.** `tools/am2cpu_extract.py`, `tools/am2cpu_code.py`,
`tools/am2cpu_read.py`, the INCLUDE lines in `engine/engine.s`.

**Going back.** Strike `INCLUDE "am2cpu_code.i"` in `engine/engine.s` and
the call of `am2cpu_code.py` in `tools/build_common.sh`. The linker then
names the missing routines and variables; write them after their
contracts, which our routines of the same names in `D3_*.S` already meet
(chapter 7, appendix B). `build/am2cpu_code.i` and `am2cpu_read.py dis`
remain useful for comparison. A piece can also be replaced alone: take it
out of `STUECKE` and put ours behind the same name.

## D3: fantasy intro, intro, extro (goals 1 and 2)

**What.** The three non-interactive programs are Amiga programs; two have
no source. They run on an emulation of the Amiga hardware they touch
(chapter 10), and Thalion's code in them is taken over at build time and
bent:

- *Build time:* `Ambermoon_intro` and `Ambermoon_extro` are split into
  hunks (`tools/amiga_programm.py`; the extro unpacked first by
  `tools/imploder_exe.py`). `FAIRY.S` is assembled unchanged; the rest of
  `Fantasy_intro` (graphics, variables, hunk-1 code) is extracted by
  `tools/fantasy_auszug.py`. None of the three files is read at run time.
- *K1:* hardware operands (`$DFFxxx`, `$BFE001`, ExecBase) are bent onto
  our shadow block: in `FAIRY.S` after linking (`tools/fairy_umbiegen.py`),
  in intro and extro at build time, in Thalion's music player at run time
  (`amiga/AMIGA_MUSIK.S`).
- *K2:* every write to BLTSIZE becomes `trap #8`; the blit runs in
  software.
- *K3:* at a bottleneck one of Thalion's instructions becomes a `jmp`
  into our routine. On the Falcon 29 places in the intro (zoom, picture
  switch, logo, clouds, menu, the writers of the target screens) and 3 in
  the extro; the table is in `amiga_programm.py`, the list in chapter 10.
  The ST builds have their own (below).
- *Rewritten:* Thalion's main sequence of the fantasy intro (hunk 1
  $110–$2B0, tied to copper, CIA and DMA) is `Fee_ablauf`
  (`fantasy/FEE_SUP.S`) on the Falcon and `Fairy_flow` on the ST, in
  Thalion's order and with Thalion's values.
- *Atari format:* screens in Falcon or ST format are shown directly; the
  fantasy intro's graphics are prepared at build time
  (`tools/fantasy_st_data.py`, with `--falcon` for the Falcon).

**Why.** Pure playback without input: it has to run smoothly, and the
programs touch the hardware directly, so there is no library to replace.
Thalion's sequence, texts, colours and timing stay; the start menu in the
intro stays Thalion's code. For the game goal 1 holds without this
exception.

**Going back.** Delete a K3 entry (`PROGRAMME` in
`tools/amiga_programm.py`, `HOOKS` in `tools/intro_st_program.py` and
`tools/extro_st_program.py`) and its routine: Thalion's code runs there
again, slower. K1, K2 and the build-time extraction have no way back
without giving up the programs.

### The fantasy intro on the Falcon

- `make_funkel` plots through `plot_jmptab`, which points to
  `Plot_falcon0..31`; `Blitter_warten` does Thalion's two blit kinds
  (`$CA` star, `$E2` logo column) in Falcon format.
- `Magic_falcon` and `Dust_falcon` (`fantasy/STARS_FALCON.S`) replace
  Thalion's `make_magic` and `make_funkel2`, with Thalion's logic,
  buffers, tables and random numbers; the stars through compiled routines.
  `FEECHECK.TOS` compares both frame by frame: 497 of 497 frames equal.
- Background, fairy, logo and stars come from the build (8 planes, the
  Amiga colours, no reduction); nothing is converted at run time.
- The fairy is put in every VBL from 16 preshifts made at start, with a
  save-under (50 Hz, as the Amiga's sprites).
- Plane 5 is the colour bank, in the data (0 above row 134, 1 from
  there), so the copper split needs no interrupt.

Way back: call Thalion's `make_funkel2` and `make_magic` again in
`Fee_ablauf`; `Blitter_warten` draws their blits, slower.

### The three programs on the ST

The ST builds the three programs itself (`fantasy_st/`, `intro_st/`,
`extro_st/`), independent of the Falcon's files; only the emergency exit
`amiga/AMIGA_NOTAUS.S` is shared. Thalion's code stays: `FAIRY.S`
(flight path, fairy animation, sparks, the stars' logic, the 3-VBL
frame), all seven hunks of `Ambermoon_intro` with K1 and K2 (every scene,
text, timing, the start menu), all six hunks of `Ambermoon_extro` with K1
and K2 (flow, texts, fades, timing).

| Program | On the Amiga (Thalion) | On the ST (ours) | Same result |
|---|---|---|---|
| fantasy | `make_magic`: logo column and up to 165 stars a frame through the blitter | `Magic_st`, same logic, buffers, tables, random numbers, straight into the ST screen | `CHECK_STARS`: 350 of 350 frames equal |
| fantasy | `make_funkel2`: dust | `Dust_st` | the same check |
| fantasy | 32 plot routines through `plot_jmptab` | `Plot_st0..15`, one per register | same places |
| fantasy | the fairy: 8 attached hardware sprites | `Fairy_draw` from 16 preshifts | same frame and place, see below |
| fantasy | copper: seven colours at row 134 | Timer B `Tb_split` | yes |
| intro | the zoom (a blit per row and per column) | `Zoom_st`: fold through a spread table, the fold written as code for each call (`Zoom_generate`) | `CHECK_ZOOM`: 98 of 98 zooms equal |
| intro | the blitter | `Amiga_blit` in software, fast paths for clear, copy, `$CA` | `CHECK_BLIT`: 579 of 579 |
| intro | copper list, bitplane DMA, sprites | target screens in ST format for every scene, written by our writers at the Falcon's K3 places; `Display_update` reads copper list and registers | see below |
| intro | the four cloud blits a frame | `Clouds_draw`: both clouds shifted into 16 positions, one line in each turn of Thalion's hold loop (`Hold_step`, a K3 place in the hold, calls `Cloud_step`), the rest when the clouds scene begins (`Clouds_begin`, only if the clouds play); put by the CPU | yes |
| extro | the scroll text: five blits a step | `Text_scroll`: screen = A xor (X and mask), all four planes at once, A and X from the build | yes |
| extro | two VBL waits after each step | `Step_wait`: a fixed 4 VBL since the last step | see below |
| fantasy, intro | lower border closed at line 200 | opened by Timer B (`Tb_border`); with `LOWER_BORDER=CLOSED` shut (D14) | more lines visible |

**What looks or behaves different from the Amiga.**

*Fantasy intro:* 16 colours in each of two bands instead of 32, split
where Thalion's copper splits (row 134); each register shows the fade of
its representative Amiga colour, so Thalion's fades work. Between 1.3 %
(background above row 134) and 10.1 % (stars) of the pixels show another
colour than on the Amiga; visible is the tip of the Thalion "V" below row
134, which is lighter. ST line 0 is Amiga row 22. The fairy moves at
16.7 Hz instead of 50 Hz: she is drawn once a frame with the rest. The
preshift makes the run about 0.5 s longer. The plain ST has three bits a
colour channel instead of four.

*Intro:* four-plane pictures as on the Amiga (register n = colour n).
In five-plane pictures (logo, PRESENTS, menu) plane 4 goes into one
register, in one colour. In the menu the text takes register 15, which
the menu picture leaves unused in every version, always in colour 31;
the highlight (colour 30, cycled red to gold by Thalion) takes register 9,
and the picture's colour 9 shows as colour 8 (`MENU_NINE`). ST line 0 is
raster line $2C; with the opened border lines down to about 230 show, so
the lowest rows of the 256-row pictures are cut (with
`LOWER_BORDER=CLOSED` 200 lines, D14). Copper colour changes
show only where one falls on ST line 200. The mouse pointer's colours
come out a little off: no register is free in the menu, so each sprite
colour takes the nearest one shown. Where Thalion changes the format of
its screens, the picture shown is held until the next scene's table
shows. There is no music: no YM version of the intro music is known.
Speed: Twinlake runs at Thalion's pace (4 VBL a picture), the space scene
at 3.9 VBL on average, the meteors at Thalion's pace with their longest
pictures at 8 VBL.

*Extro:* 16 representative Amiga colours per picture instead of 32,
chosen for the picture and its text colours alike, so small accents can
lose their hue; the text colour of a pixel never equals the pixel's own
register where Thalion's differs, so the text cannot vanish. Rows 28–227
of 256 show. No music. The mixing takes about 1.1 VBL a step on an 8 MHz
STE and varies with the text; `Step_wait` therefore waits a fixed 4 VBL
since the last step (the closing text 3). On the Amiga the blits add an
estimated 1.6–2.5 VBL to Thalion's 2, so 3 to 4 there.

*On the SM124* (`FANTSYMO.TOS`, `INTROMO.TOS`, `EXTROMO.TOS`) the pictures are
black and white dots prepared at build time, text and sparks white with a
black rim, and fades leave out more and more dots instead of dimming
colours. The changing colours of the sun's flames and of the highlighted
menu entry are left out; the entry stands on a white plate. 200 lines show,
as with `LOWER_BORDER=CLOSED` (D14). Where: `fantasy_st/DRAW_MO.S`,
`intro_st/SCENES_MO.S`, `ZOOM_MO.S`, `extro_st/TEXT_MO.S`,
`tools/mono_hatch.py` and the three `*_mo_data.py`.

**Going back (ST).** Delete a `HOOKS` entry and its routine. Without
`Zoom_st` the intro does not get past the logo; without `Text_scroll` the
extro's text stays empty (the K2 trap does no blit there). In the fantasy
intro, calling Thalion's `make_magic` and `make_funkel2` again in
`Fairy_flow` makes the logo phase 5 VBL a frame instead of 3. The ST
format and the drawing hooks have no way back short of the Falcon's
general Amiga layer, which is too slow on the ST.

## D4: start menu (goals 1 and 2)

**What.** `HULL/STARTMENUE.S` is a menu of our own, used instead of
Thalion's menu in `Ambermoon_intro`, whose source is missing: our font, a
black background, x positions computed for our font. The four texts
(CONTINUE, START NEW QUEST, VIEW INTRO, QUIT) and their y positions are
those of Thalion's English intro and stand in our source. The menu is
English for every language of the game files, and nothing is loaded for
it. It runs only when `ENGINE.TOS` is started alone, or with `-`
(chapter 3), which is a developer's way in; a player starts `AMBER.TOS`,
and then Thalion's menu in the intro runs, in the game's language. In
both cases the choice goes through Thalion's `Intro_menu_choice`.

It stays a deviation from both goals: the menu is ours, and Thalion's
texts are copied into our source.

**Where.** `HULL/STARTMENUE.S` (`Menue_texte`).

**Going back.** Delete the menu and start the game through `AMBER.TOS`,
where Thalion's menu runs; `ENGINE.TOS` started alone then needs `0` or
`1` on its command line.

## D5: positions in Text.amb (taken back)

No longer a deviation; the number stays free. In 1.1x and later
`Text.amb` holds texts that the original keeps in `AM2_CPU`, and Thalion's
code reaches them through fixed labels (`Race_names`, `Age_txt` …). Where
each lies in the file depends on the language, so `Lade_texte` works it
out at run time and writes the addresses into Thalion's code, the way TOS
relocates a program (chapter 8, "Text.amb"). One engine fits every
language of a version.

## D6: YM music (goals 1 and 2)

**What.** Big Alec's YM version of the music is not one of Thalion's game
files, and with it Big Alec's player runs instead of Thalion's: what
sounds is Big Alec's arrangement, not Thalion's data from `Music.amb`.
`tools/ym_extract.py` takes it at build time from `big_alec/ambermon.snd`
of the SNDH archive (`AMBER_YMSNDH`, chapter 1 and `building.md`). The
block (player and 18 songs, 241,630 bytes) is taken with one change: the
36 bytes that drive the player by Timer B are bound back to Timer D,
because Timer B is the ST's raster; every place is checked, and the
result is compared by SHA-256. At run time the game loads `MUSIK_YM.BIN`
and `MUSIK_YM.INF` (`ym_install` in `MUSIK_YM.S`); `MUSIK_YM.INF` maps 14
of Thalion's 32 songs to YM songs, the others stay silent (chapter 8).
Neither the SNDH file nor the block goes into the repository or a
package.

**Why.** Thalion's music needs four sample channels, the ST has the
YM2149; Big Alec's arrangement for the YM exists.

**Where.** `tools/ym_extract.py`, `engine/src/HULL/MUSIK_YM.S`,
`tools/musik_ym.inf`, the call in the build scripts.

**Going back.** Without the SNDH file the build goes on and the YM stays
silent; the Falcon and the TT then play Thalion's songs through the
mixer, the ST has no music.

## D7: text, items and buttons of Thalion's disks (goal 2)

**What.** Thalion's 1.01 and 1.07 keep the texts, the item table and the
button graphics inside `AM2_CPU`; 1.2x has them as `Text.amb`,
`Objects.amb`, `Button_graphics`. For 1.0x the build makes these three
files from `AM2_CPU` (and copies `Dict.amb`, `Monster_char.amb` and the
save games from `Initial/` under the 1.2x names) and delivers them; the
engine reads them as for 1.2x.

**Why.** One engine for all versions, one way of loading.

**Where.** `tools/thalion_prepare.py`, `tools/build_common.sh`.

**Going back.** Read them from `AM2_CPU` at run time; the places are in
`tools/am2cpu_old.py`.

## The 3D renderer (D8, D9, D10, D12, D13)

Where our renderer touches one of Thalion's `AM2_CPU` routines, ours
replaces it whole and carries its name; Thalion's routine is emitted
unchanged as `<name>_thalion` (table `UMBENENNEN` in
`tools/am2cpu_3d.py`). No byte of Thalion's code is changed; ours uses
Thalion's pieces only at the names in `EINSPRUENGE`. The rules and the
frame start are in the head of `engine/src/HULL/D3_FRAME.S`; chapter 7
describes the renderer, chapter 12 the measurements behind it.

Two switches apply to all of it:

- `VASM_EXTRA="-DD3_THALION=1"` builds Thalion's whole renderer (the way
  back);
- `VASM_EXTRA="-DD3CHECK=1"` draws every frame both ways and compares
  the 3D buffers (the check of "same picture").

## D8: the column loop of opaque walls (goal 1)

**What.** Our `put_dpoly` does Thalion's head instruction for instruction
(with Thalion's subroutines `put_dpoly_nearclip`, `put_dpoly_project`,
`put_dpoly_edges`), then `Wall_columns` draws opaque walls. The columns
that share a longword of the 3D buffer are gathered in a column of our
own, and each row is written once, where Thalion does two
read-modify-writes per point; two neighbouring columns go through the
gather loop together. See-through walls go on in Thalion's loop
(`put_dpoly_seethru`). The same code runs on Falcon, TT and ST.

**On the ST, from the renderer's forms.** Where the renderer keeps a form
of a wall (`D3_TEX.S`: colour codes made from Thalion's block, which stays
as loaded), `Wall_columns` reads the form instead, on every path of the
wall; the colours come through tables. A wall without a form is drawn as
above. The Falcon makes no forms: measured on the 68030, the wall columns
take the same time with and without them, and making them costs.

**Same picture.** `D3CHECK`: 0 differences, but for one known point:
where a column has u = 128 (one texel behind the right edge) in the last
texel row, Thalion's `(u >> 3) * 4` reads the memory behind the block of
5120 bytes, whatever lies there. The form keeps the same arithmetic, and
behind its last row lies its own next quarter, a texel of the same wall.
One point at the bottom edge of a wall, in an oblique close view.

**Why.** The wall loop is the largest item of a 3D frame on the ST:
107 cycles a point with Thalion's loop. That loop is the processor
version of `AM2_CPU`, written for Amigas with fast RAM; on the ST it runs
on a 68000 at 8 MHz, and the A500 draws walls with the blitter instead
([chapter 12](12-3d-measurements.md), "Why Thalion's loops cost more
here"). One code base for every machine.

**Where.** `engine/src/HULL/D3_WALLS.S` (`put_dpoly`, `Wall_columns`),
`D3_TEX.S` (the forms), `UMBENENNEN` and `EINSPRUENGE` in
`tools/am2cpu_3d.py`.

**Going back.** `-DD3_THALION=1`. For good: delete the `put_dpoly` entry
of `UMBENENNEN`, our `put_dpoly` and `Wall_columns`.

## D9: the texel loop of floor and ceiling (goal 1)

**What.** Our `Draw_ceiling` and `Draw_floor` do what Thalion's do up to
the line table, instruction for instruction: lines, angles, the four
corner vectors, per line u and v at both edges. Then `Floor_texels` steps
through the texture with Thalion's arithmetic, carry for carry, but
gathers the 8 points of a longword of the 3D buffer in a register through
a table of 16 longwords, where Thalion writes each texel as a byte into a
line, reads it back and converts four at a time through a 64 KB table
that the 68030's data cache cannot hold. 68000 code; it runs on the
Falcon and the TT only, because Thalion draws floors only on a 68020 or
better.

**Hidden groups.** Floor and ceiling wait in a slot until the first
drawing call of pass 2 of `Draw_faces`, then skip the 8-column groups
that opaque walls paint over (`Floor_wall`, `Floor_zoom`, called by our
`put_dpoly` and `draw_zoomshape`; `Floor_flush` at the end of a frame
whose pass 2 draws nothing). On the ST each wall and object costs a flag
test, and the slots take about 5.2 KB of BSS.

**Why.** Floor and ceiling cost about 4 of 9 VBL of a 3D frame on the
Falcon 030, mostly in memory accesses: the 64 KB table does not fit the
68030's data cache, and the Falcon's memory is slow
([chapter 12](12-3d-measurements.md), "Why Thalion's loops cost more
here"). Measured on the 030: 2.90 → 2.55 VBL a frame standing in
Grandfather's cellar, 3.13 → 2.67 walking, 1.54 → 1.32 in Spannenberg
(12 to 15 %); the hidden groups save about 1 VBL a frame more near walls.

**Where.** `engine/src/HULL/D3_FLOOR.S`, `D3_SUP.S` (`jsr Floor_flush`),
`tools/am2cpu_3d.py`.

**Going back.** `-DD3_THALION=1`. For good: delete the `Draw_ceiling`
entry of `UMBENENNEN`, `Draw_floor_thalion`, `Floor_texels_thalion`, the
file and its include. The hidden groups alone: the calls of
`Floor_wall`/`Floor_zoom`, the `jsr Floor_flush` and the slot code.

## D10: coarse walls while the view moves (goal 1)

**What.** While the player turns, walks or the camera height changes,
`Wall_columns` (D8) draws opaque walls in pairs of columns: when columns
2k and 2k+1 both belong to the wall, both get the texel of the left one,
and the right one is skipped. An edge then steps in two points. See-
through walls, objects, floor and sky stay as they are. In the first
frame in which the view stands still, the picture is Thalion's again,
point for point. The first frame of a 3D map is always full.

Whether the view moved is decided at the frame start (`D3_begin` in
`D3_FRAME.S`): `d3_moving` says whether `Player_X`, `Player_Y`, `Y_angle`
or `head_height` differ from the frame before.

**Why.** Walls are about half of a 3D frame on the ST. Pairs cost about
a third less in the wall loop: Hatari STE 8 MHz, the same standing frames
full and coarse (`COARSE_ALWAYS`), Grandfather's cellar 10.75 → 9.71 VBL
a frame, Spannenberg 10.99 → 9.09.

**The switch.** Off by default: Thalion's picture always.
`COARSE_WALLS=YES` in `AMBER.INF` turns it on, `NO` off;
`VASM_EXTRA="-DCOARSE_WALLS=1"` builds it on (the byte `Coarse_walls` in
`D3_WALLS.S`). `D3CHECK` cannot check D10, whose picture differs on
purpose.

**Where.** `engine/src/HULL/D3_WALLS.S` (`wall_coarse`), `d3_moving` in
`D3_FRAME.S`.

**Going back.** Switch off. For good: delete `wall_coarse` up to
`wc_pairs_left`, the branch to it in `Wall_columns`, and the `\4` of
`WC_COLUMN`.

## D11: Timer capped, against a bug of the original (goal 1)

**What.** `Bibliothek_vbl` caps Thalion's long `Timer` at `TIMER_CAP`
($1000) right after `VblQ_handler`. Below the cap the counter runs as
before.

**Why.** Thalion's `Make_2D_move` (`MAP/2D_MAP.S`) asks whether a step is
due with a word compare of a long counter:

```
move.l  Timer,d2
move.w  #M2_movement_speed,d3   ; 8
sub.w   Time_warp,d3
cmp.w   d3,d2
bmi.s   .Exit
```

On the 2D map the VBL queue counts `Timer` up every tick of Thalion's
50 Hz clock (every VBL at 50 Hz, chapter 3), and only a step clears it.
After 32768 ticks of standing still the low word is negative,
`bmi` is taken every time, and no move is accepted (no click on the map,
no arrow icon, no cursor key) until the low word wraps again, 32768
ticks later. It begins after 10:55 minutes (without the 50 Hz clock, at
60 Hz, after 9:06). The Amiga original has the same bug: `AM2_CPU` 1.07 has the same
`cmp.w`, and its VBL calls the queue every frame.

**Why $1000.** Any value from `M2_movement_speed` (8) up acts the same in
2D. 3D clears `Timer` every frame (`M3_DisUpd`) and clips it at
`Max_3D_VBLs` (13) itself. No other code reads `Timer`.

**Where.** `engine/src/HULL/LIBRARY.S`: `TIMER_CAP` and the four lines
after `jsr VblQ_handler` in `Bibliothek_vbl`.

**Going back.** Delete those four lines and `TIMER_CAP`; the 2D map then
stops taking moves after 9–11 minutes of standing still, as on the Amiga.

## D12: the loops of 3D objects (goal 1)

**What.** Thalion's `draw_zoomshape` draws an object of the 3D view. When
the object is taller on the screen than in its graphic, it first scales
each source row across into `zoom_screen`, then makes a mask and copies
the rows down into the 3D buffer. Our `draw_zoomshape` does Thalion's
head instruction for instruction (clipping, the step tables through
`draw_zoomshape_steps`); behind it the loops are ours, planar on
Thalion's block (on the ST on its colour copy):

- `Zoom_small` for a shrunk object, in segments of destination columns
  that take consecutive source columns, straight into the 3D buffer;
- `Zoom_columns` for the first step of an enlarged one: the columns of
  each longword are cut into segments of columns that take the same or
  the next source point; per row a segment costs one or two fetches,
  shifts and masks and one write, where Thalion does two
  read-modify-writes per point;
- `Zoom_copy` for its mask and copy down: the first destination row
  taking a source row makes that row's mask on the way, and the longwords
  between the edges go by their mask (all eight points set: moved; none:
  skipped; else as Thalion's).

**Why.** With an object close by this step was the largest item of a 3D
frame on the ST. Hatari STE, standing, VBL a frame:

| Scene | Thalion | D12 | the step itself (cycles a frame) |
|---|---|---|---|
| a pillar close by (three places) | 14.08–15.15 | 11.11–12.20 | about 500 k → 54 k |
| the well | 10.99 | 10.10 | 208 k → 106 k |
| objects at middle distance | 11.76 | 11.11 | 69 k → 21 k |

Shrunk objects 113 k → 55 k cycles a frame; mask and copy 134 k → 100 k.

**Where.** `engine/src/HULL/D3_ZOOM.S`, `UMBENENNEN` and `EINSPRUENGE` in
`tools/am2cpu_3d.py`.

**Going back.** `-DD3_THALION=1`. For good: delete the `draw_zoomshape`
entry of `UMBENENNEN`, the four `draw_zoomshape_*` entries of
`EINSPRUENGE`, and `D3_ZOOM.S` with its include.

## D13: rotation of the point grid and sort of the faces (goal 1)

**What.** Two routines of Thalion's source file `3D_MAP.S` run as ours:

- `rotate_y`, called once a frame by `Rotate_points`, turns the point
  grid of the view (up to 16 × 16 points) by `Y_angle` with four `muls`
  per point. Our `Rotate_grid` takes the products of the first point as
  Thalion does and then adds per point and per row: the products of
  neighbouring points differ by `patt_size` × sin or cos, the sums are
  exact, so every word is Thalion's.
- `Quicksort`, called once a frame by `Draw_dungeon`, sorts `wall_list0`
  (faces and objects by depth). With Thalion's limit it always sorts by
  insertion, stable, and the list comes mostly in falling order, its slow
  case. Our `Sort_faces` is a merge sort, stable as well, so the order is
  the same, equal keys included.

Thalion's file stays unchanged. `D3_bind` (`D3_FRAME.S`, table
`d3_binds`) turns the first six bytes of `rotate_y` and of `Quicksort`
into a `jmp` to ours, in memory, once at start, and only if the bytes are
what Thalion's source assembles to; else Thalion's routines stay. Ours
hand any other caller (another grid, entries not 8 bytes, more than 200
entries) to Thalion's routine. Afterwards `Code_changed` (`D3_SUP.S`)
pushes the data cache and clears the instruction cache on a 68030 or
better.

**Why.** Hatari STE, standing, cycles a frame:

| | Thalion | D13 |
|---|---|---|
| sort, about 48 entries | 75 k | 37 k |
| rotation of the grid | 30 k | 9 k |
| a scene with a pillar close by, VBL a frame | 12.20 | 11.90 |

**Where.** `engine/src/HULL/D3_GEOM.S` (`Rotate_grid`, `Sort_faces`), the
two rows of `d3_binds` in `D3_FRAME.S`.

**Going back.** `-DD3_THALION=1`: ours hand every call to Thalion's two
routines. For good: delete the two rows of `d3_binds` and `D3_GEOM.S`
with its include.

## D14: the ST intros in 200 lines (goal 1)

![Which of the 256 rows the ST intro shows](lower-border-intro.png)

![Which of the 256 rows the ST fantasy intro shows](lower-border-fairy.png)

Each scene as the Falcon shows it at RGB, all 256 rows of Thalion's
picture; dashed, the lines the ST fills with the opened border; solid,
the 200 lines with `LOWER_BORDER=CLOSED`. The numbers are Amiga rows.
Drawn by `tools/doc_pictures/lower_border.py` from Hatari frames.

**What.** With `LOWER_BORDER=CLOSED` in `AMBER.INF` (`shared/SETTINGS.S`)
the two ST intros do not open the lower border and show 200 lines.

- *Intro.* It shows 200 lines from ST line `Window_top` on, a window
  per scene, each starting at a multiple of 8 lines:
  - rows 0–199 in the logo, the meteor and, from Gemstone on, the cities
    and the space between them (`Window_none`, `WINDOW_CITY`);
  - rows 40–239 in the space scene up to the first city (`WINDOW_LOW`),
    so the credits below the stars stay whole;
  - rows 32–231 for Twinlake (`WINDOW_TWINLAKE`): its picture and its name
    below it, also while the picture shakes at the meteor;
  - rows 24–223 in the clouds and the menu (`WINDOW_MENU`): the menu's
    four entries in the middle when CONTINUE is shown.

  The window is set at the start of a scene (`Window_none` in the hooks
  `Logo_begin` and `Meteor_begin`, `Window_menu` in `Clouds_begin` and
  `Menu_hold`). At the hard cuts inside a scene (`Window_next` in
  `City_text` and `Twinlake_before`) the new window is left pending and
  `Base_set` takes it with the next new picture, so the picture still on
  screen keeps its window. The space scene glides instead
  (`Window_glide` in `Space_begin`): its stars stand where the logo's
  stood, so its window starts at line 0 and the VBL moves it to 40 while
  the stars stand still, a line a frame on the STE, 8 lines every 8th
  frame on a plain ST; a jump by 40 lines would move all stars at once.
  `Base_set` adds `Window_offset` to the base the Shifter gets,
  `Base_now` stays the picture's base. The colour change
  of Thalion's copper list at ST line 200 (`Split_colours`, the credits'
  fade) comes by Timer B at window line 200 − `Window_top` (`Tb_split`)
  instead of in `Tb_border`. The mouse pointer's top line is kept within
  the window (`Mouse_vector`, `Pointer_line`).
- *Fantasy intro.* No window: the picture keeps its place, ST lines 0–199
  (Amiga rows 22–221). `Border_setting` reads the key; with `CLOSED`,
  `Tb_split` sets the lower band's colours and stops Timer B, so
  `Tb_border` and its switch to 60 Hz at line 199 never come. The shut
  border hides the lower part of Thalion's crystal and the fairy where she
  flies below it.

With `OPEN` or without the line, `Window_top` stays 0 and both intros
open the border as before. The Falcon programs, the game and the extro
ignore the key.

*Accelerated STs.* With a 68020 and up (cookie `_CPU` 20 or more) both
ST intros behave as with `CLOSED`, whatever `AMBER.INF` says
(`Border_setting`: `Cpu_cache` in `INTRO_ST.S`, `Cpu_fast` in
`FANTASY_ST.S`). The border is opened by `nop`s counted in 68000 cycles
(`DELAY_PRE`, `DELAY`) and a poll capped in rounds (`WAIT_BORDER`); on a
faster processor the switch to 60 Hz misses line 199 and the border
stays shut, without the window. The delays are not computed for the
faster processor instead: on an accelerator the instructions run from
the cache and only the bus accesses keep the ST's pace, so the time of a
`nop` depends on the board.

**Why.** LCD panels such as the STacy's show 320 × 200 and nothing of an
opened border. The credits of the space scene lie in ST lines 201–233,
below an LCD's last line; rows 40–239 keep them whole. The other windows
keep what each picture shows below the stars: a city's picture and name
(rows 36–191) with little black below, Twinlake's name at rows 203–224,
the menu's entries (rows 70–181) in the middle. The window starts
at a multiple of 8 lines, because a plain ST sets its screen base only on
256 bytes (40 lines = 6400 bytes).

**Where.** `intro_st/INTRO_ST.S` (`Border_setting`, `Window_set`,
`Window_next`, `Window_glide`,
`Tb_split`, `Mouse_vector`), `intro_st/SHOW_ST.S` (`Base_set`),
`intro_st/intro_st_defs.i` (`WINDOW_LOW`, `WINDOW_CITY`,
`WINDOW_TWINLAKE`, `WINDOW_MENU`, `WINDOW_LAST`),
`fantasy_st/FANTASY_ST.S` (`Border_setting`, `Tb_split`).

**Going back.** `LOWER_BORDER=OPEN`, or no line. For good: drop
`Border_setting` and its calls in both programs; `Window_offset` then
stays 0. For accelerated STs alone: the three lines after
`seq Border_closed` in both `Border_setting`s; then the border is tried
there as on a 68000. The glide alone: a `Window_set` to `WINDOW_LOW`
instead of `Window_glide` in `Space_begin`. The cuts alone: drop the two
`Window_next` calls; the cities and Twinlake then keep the space scene's
window.

## D15: the combat pace (goal 1)

**What.** While a combat round plays, `Schirmwechsel` shows a frame no
sooner than `COMBAT_TICKS` (2) ticks of Thalion's 50 Hz clock after the
one before: at most 25 frames a second. `Combat_pace` waits on `Tick50`
before the pointer is held; `Schirmwechsel` notes `Tick50` in
`cp_shown` once the frame is shown. Since `Anzeige_setzen` waits one
more VBL, the loop stops one tick early. Only within a round (Thalion's
`Fighting`, set from `Do_combat_round` to its `.Leave` in `COMBAT.S`):
choosing the actions, and everything outside combat, is not paced.

**Why.** Thalion's spell effects, hits, zooms and moving monsters count
frames: they loop over `Update_combat_screen`, which ends in
`Switch_screens`. So they play as fast as the machine draws. In the
same combat (the imps of map 449) an A500 takes 5.2 to 6.6 VBLs a frame,
an A1200 with a 68030 at 50 MHz and fast RAM 2.44, the Falcon 1.17, the
TT 1.11 at 60 Hz. On Falcon and TT the effects ran five to six times as
fast as on an A500. Two ticks, 25 frames a second, give the pace of a
fast Amiga: zooms, hits and dying monsters slower than without the pace,
the monsters' idle animation unchanged. The ST draws slower than this
and does not notice.

**Where.** `engine/src/HULL/LIBRARY.S`: `COMBAT_TICKS`, `Combat_pace`,
its call and the line `move.w Tick50,cp_shown` in `Schirmwechsel`, the
variable `cp_shown`.

**Going back.** Build with `-DPACE_THALION` (chapter 9); that also turns
off Thalion's 50 Hz clock (chapter 3). For good: delete `Combat_pace`,
its call, `cp_shown` and the line that sets it. A different pace: change
`COMBAT_TICKS`.

## D16: bug fixes of the original (goal 1)

**What.** `tools/thalion_fixes.py` copies the few of Thalion's files it
must touch into `build/thalion_fixed/` and corrects 40 places there (31 for
the game files of 1.01 and 1.07, see "Save games" below). The
build looks in that folder before `AMBER_URCODE` (`-I` order in
`build_engine.sh` and `einheiten_verbinden.py`, chapters 5 and 9);
Thalion's files stay as they are. A fix names file and line, the code it
expects there and the new lines; if Thalion's source is not in the tested
state, the build stops. Each place is marked `; FIX Fn` in the copy and
listed in the table in the tool. By effect:

- **Crashes and leaks:** F1 leaving a conversation without taking the
  offered items (`Dialogue_items` stayed set, the next conversation popped
  its own module); F2, F3 the eagle's fake graphics handle (read after
  `Remove_HDOB` had cleared it, so handle 0 was released and the real one
  never: "out of memory handles" after repeated flights); F4, F5 the
  automap and the magic map in the airship maps 435 to 437 read wall data
  behind the labdata (the wall byte 114 does not exist there): garbage
  icons.
- **Record sizes:** F6 the disease took a value of the wrong attribute
  (`mulu #6`, an attribute record is 8 bytes); F7 to F10 the skill penalty
  of an item was added and removed at the wrong skill (the same error in
  four places).
- **Ageing:** F11 to F14 the years were added twice (`Time_data_year` on
  top of the age that is counted each year already): characters died of
  old age twice as fast.
- **Rewards:** F15 to F18 random values were 0 to max−1 and are 1 to max
  (wishing wells and the like).
- **Gold is unsigned:** F19 to F26 `cmp` then `bpl` refused a price when
  the party had more than 32767 gold (trainer, healer, sage, inn, shops);
  F38 to F40 the same at the enchanter, the food merchant and the seller
  of horses and ships.
- **The parade:** `Probe_100` returns plus for a success, but the blow went
  on after a successful parade and was deflected after a failed one. F34
  (close combat) and F36 (long range) turn the branch round; F35 rolls the
  defender's skill against a shot instead of the attacker's. No version of
  the Amiga corrects this, so fights feel different from there.
- **Remove curse:** F37 the spell looked for the character's items at `a0`,
  which had been overwritten by then, and removed nothing. The character is
  in `a1`, where `Update_weight` has left it; 1.20 and later read it there.
- **Other:** F27 `Map_width` is a structure offset in `GAME_OFF.S`; the
  hash of random object animations read address 4 (`Width_of_map` was
  meant); F28 the youth spell made characters under 18 older; F29 a dead
  character could use items outside of combat; F30 a monster's choice of
  target row summed the wrong squares; F31 the protection spell checked
  the attacker's side instead of the defender's; F32, F33 the SP stealer
  took the wrong amount (`d5` was left over from the LP stealer).

**Why.** The aim is a game that does not crash or corrupt itself where
the Amiga's later versions do not either. The places come from the
`FIX:` comments of Pyrdacor's rebuilt source (`AmbermoonSource`,
github.com/Pyrdacor/Ambermoon), each checked against Thalion's own
lines. The fixes apply to every game version, since the code is the same;
the data fixes of 1.22 (maps, items, texts) come with its files, those of
1.01 and 1.07 stay as Thalion shipped them (goal 2). No fix adds a
feature, a routine or a variable.

**Not applied.** The jump spell over locked doors, the enchanter's price
per charge, the end of a combat on a stalemate, the clairvoyance message,
the curse shown only when identified and the width of two numbers in the
item window: each needs new routines or variables, or is cosmetic. A few
more are left as well. All known errors, corrected or not, and which of them 1.22 corrects:
[chapter 14](14-original-errors.md).

**Save games, and which fixes a game version gets.** No data structure
changes: the fixes contain no `ds`, `dc` or `rs`, `MAIN.S` and
`GAME_OFF.S` stay untouched, a save file keeps its size. F6 to F14 (the
attribute and skill record size, the ageing) do change what a saved value
*means* at run time: which attribute a disease hits, at which skill an
item's penalty is booked, how many years a character ages. A save game
moving between a program with them and one without would show an older or
younger character, or a skill off by the penalty of a worn item. For the
game files of 1.01 and 1.07 the save games stay exchangeable with the
Amiga original, so `tools/thalion_fixes.py` reads the version from the
game files (`AMBER_DATEN`; `AM2_CPU` in the old format means 1.01 or
1.07, as in `thalion_prepare.py`) and **leaves F6 to F14 out for them: 31
places in 12 files** (the build line says "9 left out"). 1.21 and 1.22
take all 40: the Amiga's 1.20 and later correct these places themselves,
except F7 and F8 (taking off an item), read in the compiled
programs. The other 31 fixes do not change what a saved value means.
`--check` verifies all 40 whatever the game files.

**Where.** `tools/thalion_fixes.py` (the table of fixes),
`tools/build_engine.sh` (step 0 and the three `-I` of the folder),
`tools/einheiten_verbinden.py`.

**Going back.** `THALION_FIXES=NO` in the environment (not in
`VASM_EXTRA`): the tool leaves `build/thalion_fixed/` empty, and the build
assembles Thalion's files unchanged. For good: delete the tool and the
`-I` of the folder.

## D17: a late combat step leaves out the next picture (goal 1)

**What.** While a combat round plays on the colour ST, the library
measures how long drawing a step takes, in ticks of `Tick50`. After a
step of `STEP_LATE` (4) ticks or more, Thalion's code works out the next
one as always, but its picture is not drawn; the one before stays for
that time. Never two in a row. Always drawn: a step that redraws the whole
window, texts and pauses (`Update_screen`), and everything outside a
round. Falcon, TT and the mono ST draw every step.

**Why.** Thalion's spell effects count steps, not time, so an effect that
is drawn slowly also lasts longer. On an ST at 8 MHz the zoomed ones, the
whirlwind above all, become tedious in a long fight. D15 is the
counterpart: it holds a fast machine back.

**What it brings.** In Hatari (STE at 8 MHz, the imps' fight) about 10 %
of the steps are not shown. A step takes 5.49 VBLs on average instead of
6.67, the whirlwind 155 VBLs instead of 202. A single slow picture does
not get faster.

**How.** For a step left out, Thalion's `Draw_all_COMOBs` runs and its
calls draw nothing. The areas that changed in it are kept and go into the
next step's list through Thalion's `Add_combat_CA`, so nothing of it stays
on the screen. This works on the passes of `HULL/ST_STAGE.S`, which takes
the unchanged part of the combat window from a finished picture; that
file alone shows the same picture as Thalion's code and is no deviation.

**Where.** `engine/src/HULL/ST_STEPS.S`. Its four hooks are macros in
`vorspann.i`, empty on every other machine: `STEP_BEGIN` and `STEP_END` in
`Switch_screens`, `STEP_DUPLICATE` in `Duplicate_block` (`LIBRARY.S`),
`STEP_CLAIM` in `Claim_pointer` (`MEMORY.S`).

**Going back.** `-DNO_STEPSKIP=1` draws every step, `-DSTEP_LATE=n` sets
another limit. `-DSTEPCHECK=1` draws the whole window again after each
step and compares. For good: delete the file, its include and the four
`STEP_` macros.
