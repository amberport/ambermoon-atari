# 6. Graphics and colour

![The raster list, the screen areas and the eight colour banks](colour-banks.svg)

## Thalion's data and our screen

| | Thalion's data | Our Falcon screen |
|---|---|---|
| Layout | Amiga bitplanes, line-interleaved: per line all words of plane 0, then plane 1 … | Atari format, word-interleaved: 16 pixels = 8 words in a row |
| Depth | 1 to 5 planes, colours 0–31 | 8 planes, 256 colour registers |
| Tiles | 16×16, `Icon_size` = 160 bytes | widened on demand, cached |
| Palette | 32 Amiga colour words `$0RGB` per palette, several per frame through the copper | 8 banks of 32 Videl registers |

The Videl knows 1, 2, 4 or 8 planes, not 5, so the screen has 8.
320×200 on RGB and VGA monitors. Of the desktop's mode only the time
base is inherited (`MD_VGA`); the rest follows from it:
on RGB `Open_screen` sets `MD_PAL` (50 Hz), because Thalion counts VBLs
for 50 Hz (`Realtime`, `VBLs_per_step`, `Delay`; at VGA's 60 Hz the
library keeps that clock, chapter 3); on VGA
`MD_VERTFLAG`, 320×240, and `Vga_200_lines` (`FALCON.S`) narrows the
Videl's display window by 20 lines at the top and at the bottom, so our
200 lines stand in the middle on a black border.

## Widened while drawing

**Thalion's data stays in memory as it is; the library widens it while
drawing.** One rule holds for every drawing routine (`Zeilenfarbe`):

```
colour = bank of the line + (bits of d4 from plane d5 up) + source value
         0 stays 0
```

- The planes below `d5` come from the source.
- Every higher plane is the mask "source value ≠ 0" where its bit is set
  in `d4`, otherwise zero. Example: Thalion's layouts have 3 planes and
  come with `d4` = 24; they land on colours 24–31.
- Planes 5–7 carry the bank, which replaces the copper (below).
- `d5` = 8 means the source is already in our screen format.

**Why while drawing:** Thalion's code computes with its data. It saves
backgrounds with `Get_block` (`d5` = 5) and puts them back later. That
round trip is lossless only if every routine keeps the rule: the bank is
dropped on saving and comes back from the line on restoring. A graphic widened in advance would break it.

**Speed**. The widening is work of our library, not of Thalion's code:
Thalion hands over five planes as on the Amiga, and the conversion costs
time only here. Thalion redraws the 2D map in every frame,
about 200 tiles. `Kachel_holen` widens each tile once and afterwards
only copies. An entry is valid only for identical source contents,
because Thalion keeps restoring backgrounds at the same address.
`Farbbank_spanne` returns the bank together with the line from which it
may change, so a routine asks again only at that border.

**Double buffer as at Thalion.** `Schirm_vorn` is shown, `Off_screen` is
behind, `Work_screen` is where Thalion draws. `Switch_screens` draws
Thalion's HDOBs (free-floating objects) into the back screen, swaps, waits
for the frame and removes the HDOBs again.

**The mouse pointer** is a hardware sprite on the Amiga. Here it is part
of the picture: drawn into the back screen before every swap, and in every
VBL moved within the shown screen (save background, draw, restore). It takes the bank of its line. Every pixel of it writes
all planes, so it is drawn whole: its 16 shift positions are made the
first time each is needed, after a change of shape (`Zeiger_position`; on the ST only the mask, because its image changes per
line with the colour set, `POINTER_PER_LINE`), and a move composes the new
spot's background in a free buffer and writes the screen once instead of
copying it back and forth (`Fleck_mischen`). While the
library loads a file or makes room in memory, it shows Thalion's disk or
memory chip pointer, as `AM2_CPU` does.

**Clipping:** the block routines clip against the topmost clip area, as
the original does (`Block_beschneiden`); `Put_unmasked_icon`
does not.

## Palettes: from the copper to colour banks

**The original.** Every module names a **raster list**: which palette
applies from which screen line, and where a colour runs through a
gradient. The map, for instance, has the interface palette `Main_pal` at
the top, a gradient of colour 25 behind the portraits in lines 1–35, and
the map palette `Current_pal` from line `Middle_Y`+1. The Amiga's copper
switches them in the middle of the frame: two palettes of 32 plus a
gradient on one screen.

**The Falcon: in space instead of in time.** Instead of rewriting the
registers in the middle of the frame (a Timer B interrupt, "in time"),
every palette of the raster list gets a bank of its own, and every pixel
carries the bank of its line ("in space"). No interrupt is needed.

```
raster list of the top module          colour registers     screen lines
1st R_palette (Main_pal)          →    bank 2 (64–95)   ←   0 … Middle_Y
2nd R_palette (Current_pal)       →    bank 0 (0–31)    ←   Middle_Y+1 …
3rd R_palette (combat: Tactic)    →    bank 1 (32–63)
R_range gradients                 →    banks 3–7 (96–255), one slot per line
colour 0                          →    register 0, in every line
```

- **The bank depends on the place of the palette in the list**
  (`Platzbank`), never on what a bank holds at the moment.
  Otherwise a pixel would change colour when a fade loads the bank anew.
- If the top module has no raster list, the one below applies: on the
  Amiga the copper list would simply stay.
- **Fading:** Thalion's `HULL/FADE.S` calls `Set_fade` with a range of
  lines. Our `Set_fade` sets or fades every place whose palette starts in
  that range, gradient slots included. The copper fades along the frame;
  we fade in place, so `Wait_4_fade` has nothing to wait for. The light
  level in 3D is computed by Thalion's `Fade_colour` from `AM2_CPU`.

## The palettes and who uses them

**Raster lists.** They are data in Thalion's `MODULES.S`; each module
descriptor points to one (`Raster_list_ptr`), or to none, and then the
list of the module below applies. `R_palette <line>,<palette>` holds a
*pointer* to the palette, so the library reads the colours when it fades,
not when the module is pushed. `Combat_RL` spells its
second entry out by hand (`Combat_pal_ptr: dc.l Combat_pal`) so that
`COMBAT.S` can swap that pointer. `Middle_Y` is 36: the second palette
starts at line 37.

| Raster list | Line 0 → bank 2 | Line 37 → bank 0 | Third place → bank 1 | Gradients | Modules |
|---|---|---|---|---|---|
| `Main_RL` | `Main_pal` | `Main_pal` | – | colour 25, lines 1–35 | camp, shops, trainers, chests, doors, riddle mouth, battle order, after combat; the default module |
| `Inv_RL` | `Main_pal` | `Main_pal` | – | colour 25, lines 1–35 and from line 49 | `Inv1_Mod`, `Inv2_Mod` |
| `Dialogue_RL` | `Main_pal` | `Main_pal` | – | colour 25, lines 1–35 and from line 43 | `Dialogue_Mod`, `Dialogue2_Mod` |
| `Map_RL` | `Main_pal` | `Current_pal` | – | colour 25, lines 1–35 | 2D maps (`C2Map`, `W2Map`), 3D dungeons (`D3Map`) |
| `C3_RL` | `Main_pal` | `Current_pal` | – | colour 25; colour 9 (sky) from line 49 (`Map3D_Y`) with `Current_sky` | 3D cities (`C3Map_Mod`) |
| `Combat_RL` | `Main_pal` | `Combat_pal` (through `Combat_pal_ptr`) | `Tactic_pal` from line 133 | colour 25, lines 1–35 | `Combat_Mod`, `CombatDisplay_Mod` |
| `Automap_Mod` `.RL` | `Main_pal` | `Automap_pal` | – | colour 25, lines 1–35 | automap |
| `Chared_Mod` `.RL` | `Main_pal` | – | – | colour 25 from line 62 (`Chared_Y`+13) | character editor |
| `ShowPicTxt_RL` | `Main_pal` | `Batch` | – | colour 25, lines 1–35 | event pictures, game over |

The bank follows the **place** in the list, not the palette: `Main_pal` in the first place always lands in bank 2, whatever
palette stands in the second place lands in bank 0.

**Where the colours come from.** Every palette is 32 Amiga colour words
(`Pal_size` = 32, also for the Falcon).

| Palette | Defined | Filled from | When |
|---|---|---|---|
| `Main_pal` | `AM2_CPU` hunk 4 `$5B18`, extracted at build time (`build/am2cpu_daten.i`) | fixed | – |
| `Automap_pal` | `AM2_CPU` hunk 4 `$5B58` | fixed | – |
| `Tactic_pal` | `AM2_CPU` hunk 4 `$5B98` | fixed | – |
| `Current_pal` | Thalion's buffer (`MAIN.S`) | `Palettes.amb`, entry `Colourpal_filenr` of the map (`MAP.S`) | on entering a map |
| | | in 3D dungeons: a copy in `Backup_pal`, `Current_pal` = the copy faded to the light level (`3D_MAP.S`, Thalion's `Fade_colour` from `AM2_CPU`) | when the light changes |
| `Combat_pal` | Thalion's buffer (`MAIN.S`) | `Palettes.amb`, entry `Combat_palette_nr` (`COMBAT.S`); colours 26–31 from `Tactic_pal`; turned white and back for spell flashes (`COMBAT_M.S`) | combat |
| `Batch` | Thalion's scratch buffer | `Palettes.amb`, entry from `Event_pix_palette_table` (`EVENTS.S`) | event pictures |
| `Portrait_range` | Thalion's table (`DISPLAY.S`) | fixed: one colour word per line | – |
| `Current_sky` | Thalion's buffer (`MAIN.S`) | `Sky_ranges` (`AM2_CPU` hunk 4 `$5BD8`, three worlds), for the light level (`3D_MAP.S`) | 3D cities |

Thalion's code changes these buffers itself and then calls
`Reset_current_RL` or one of the fades; the library does not copy them,
it reads them through the raster list. Appendix C lists every piece taken
from `AM2_CPU` with its place.

Fantasy intro, intro and extro have their own palette path (copper list
→ two banks), described in chapter 10.

## Gradients (`R_range`)

A gradient gives one colour (25 behind the portraits, 9 for the 3D sky)
a different value in every line. On the Falcon every line of a gradient
gets a **slot**: a colour register of its own in banks 3–7.

- **Slots.** Slot *k* is colour 96 + (*k*/15)·32 + 1 + *k* mod 15, plus 16
  for the second kind. One kind has plane 4 = 0, the other plane 4 = 1,
  75 slots each. In the 3D window only the first kind is used, because
  plane 4 is cleared there in every frame (`Clear_1plane_block`, the
  stars).
  `Bereich_tabelle` (`RASTER.S`) assigns them per raster list into
  `Zb_tab`: per line the gradient colour and the slot.
- **After the gradient** the colour keeps its last value until the next
  palette, as on the copper: colour 25 in line 36 is black.
- **Drawing (2D).** The routines draw bank + colour as usual. Afterwards
  `Bereich_nacharbeiten` replaces, inside the drawn rectangle and only in
  gradient lines, bank + gradient colour by the slot of the line (a mask
  over the 8 planes per block and line). The tile cache stays valid,
  because it holds the picture before this step.
- **Drawing (3D).** `Show_MOVEP_screen` asks `Zeilenersatz` per line and
  writes the slot directly (chapter 7).
- **Reading back.** `Get_block` turns slots back into bank + gradient
  colour (`Bereich_rueck`), and so does `Get_pixel` (`Platz_rueck`), so
  that Thalion's code sees its own colour numbers.

## Amiga colours on the Videl

An Amiga colour word is `$0RGB`, 4 bits per channel. The Videl has 6
bits per channel. The library spreads 0–15 linearly over 0–63,
`min(63, round(n·63/15))`, stored in the upper six bits of a byte
(`Vid_stufe`: 0, 16, 32, 52 … 252). `Bank_setzen` writes 32 of them
through XBIOS `VsetRGB` (`$00RRGGBB`). The hardware registers at
`$FFFF9800` hold `$RRGG00BB` instead (measured, see `RASTER.S`);
`Amiga_nach_videl` converts for direct writes.

Hatari does not show palette changes inside a Falcon frame. For colours only the hardware is evidence.

## The TT: the Falcon's drawing on 480 lines

TT low is 320 pixels wide with 256 colours from 4096 and eight
interleaved planes: the Falcon's screen format. So the TT build draws
with `FALCON_LIB.S` as it is, colour banks included; the bank is in the
pixels, and one palette per frame is enough, without an interrupt.

**480 lines.** TT low always shows 480 lines and has no line doubling.
The library keeps drawing into its two screens of 200 lines, in TT-RAM
where there is some (`SCREEN_RAM`), where the processor draws fastest.
`TT.S` keeps two pictures of 480 lines in ST-RAM, since the shifter reads
only ST-RAM: the shown one (`Tt_shown`) and the hidden one
(`Tt_hidden`). Each shows our 200 lines doubled, 400 lines with 40 black
lines above and below, and edges for the screen shake. Three hooks
(chapter 4) keep the shown picture equal to `Schirm_vorn`:

- at a screen swap (`SHOW_NEW_FRONT` in `Anzeige_setzen`), `Tt_new_front`
  copies the new `Schirm_vorn` whole into the hidden picture, with
  `movem.l` from TT-RAM, and the two pictures change places; then
  `Basis_setzen` shows it;
- the pointer moves in `Schirm_vorn` every frame; `Tt_spot`
  (`SHOWN_SPOT`) copies the spot's lines into the shown picture;
- Thalion's code sometimes draws into the shown screen (`Work_screen` =
  `Schirm_vorn`); `Zeichenliste` notes it (`SHOWN_DRAWN`), and `Tt_vbl`
  copies the whole screen into the shown picture every frame until the
  drawing has moved elsewhere.

The copy runs only at swaps and stays well below the frame time of
Thalion's own drawing, so copying only the changed lines would save
nothing that shows.

**The palette.** 256 words from `$FFFF8400`, `$0RGB` with four plain
bits per channel: the Amiga's format, so Thalion's colour words go in
unchanged and the colours are the Amiga's exactly (only the ST registers
at `$FFFF8240` use the STE's bit order). `Bank_setzen` hands its 32
words to `Colours_write` (`TT.S`), which puts them into a shadow;
`Tt_vbl` (`MACHINE_VBL`, first in `Bibliothek_vbl`) writes the shadow at
the start of the next frame, in the border. The colours of `Drugged_FX`
come from inside the VBL and go through `Colours_vbl` into shadow and
registers at once. The gradients (`R_range`) take the Falcon's way
through `Bank_setzen`. `Open_screen` saves the desktop's mode and all
256 colours; `Close_screen` puts them back.

## The ST: 32 colours on 16 registers

Why the ST takes this way: [C6](concepts-6-st-colours.md).

The ST has 16 colour registers and no banks. **The picture data stays;
the palette is reduced** (`ST_SETS.S`):

1. Per place of the raster list the library computes 16 replacement
   colours and a table colour number → register: k-means over the 31
   colours, Thalion's grey interface ramp (26–31) kept apart, register 0
   for colour 0 alone, so 0 stays transparent.
2. Where the Falcon adds the bank, the ST looks up the table: register →
   4 planes.
3. **Timer B** reloads the 16 registers of the next area at every border
   (`St_raster_int`), once per border and frame. Here it is "in time"
   after all; with 16 colours there is no other way. TOS's own MFP
   handlers (Timer C, keyboard) let Timer B in, so a border is never a
   line late (`St_tos_vor_an`; switch `TOS_IPL6` keeps TOS's
   vectors). Where ST low is shown with doubled lines, the count differs
   by machine (`St_zfaktor`, set in `Open_screen`, `ST.S`): the Falcon at
   VGA counts each doubled pair once, as at RGB (measured), so the factor
   is 1; the TT (31 kHz monitors) is taken to count each line twice,
   factor 2, assumed, not measured.
4. Back through `Get_block` goes through a representative: register *r*
   becomes a colour whose table entry is *r* again.
5. Gradients stay flat, except the sky of 3D
   cities: the 72 lines above the horizon are cut into `Sky_steps`
   steps (default 8), each a Timer B record that writes only the sky's
   register with the mean of its part of `Current_sky`. Only the sky that
   shows counts: lines hidden by Thalion's horizon picture weigh nothing.
   The sky colour keeps a register of its own in its area's palette, or
   walls in the sky lines would take it.
6. `Drugged_FX` shifts the colours on the ST too: each register
   takes its representative colour's offset, drawn anew a frame and set
   at the next VBL (`Drogen_farben`).
7. The tables come precomputed: the ST build reduces every palette of the
   game the same way and writes `STPAL.DAT`, which the engine loads once
   at start (`St_load_palettes`, `St_from_file`); hand corrections per
   machine are in `tools/st_palettes.txt`. Only a palette not in the file
   is computed at run time (`St_bauen`, about a second on 8 MHz). A 3D
   map entered in the dark is looked up through its bright form,
   `Backup_pal` (colours 0–15 undimmed) with `Current_pal` 16–31
   (`sff_hell_suchen`): it gets the file's groups like a map entered
   at full light, and `srp_hand` dims the registers. Grouping the dimmed
   palette instead put ceiling and floor of Grandfather's cellar into one
   near-black register; the Amiga shows them in two browns. This is
   deviation D1 from goal 2 ([chapter 13](13-deviations.md)).
   On the palettes of 3D maps no register holds a colour of 1..15
   together with one of 16..31: Thalion dims only colours 0..15, and a
   register holding both shows one value for both (a map colour in a
   ramp register stayed bright at night). There the UI ramp 26..31 keeps
   its registers, colours 16..25 share one register around colour 17
   (the input prompt's ink, seen over the 3D view) or join the nearest
   ramp register, and 1..15 are grouped among themselves in the
   registers left (`st_split` in `tools/st_palettes.py`). A register of
   1..15 then dims with its colours, one of 16..31 stays.
8. **Per palette, `tools/st_palettes.txt` can steer the build's grouping**
   (format in its head):
   - `method`: `unweighted` (as `St_bauen`, the default) or `weighted N`
     (by how many points of each colour the game shows, every colour at
     least N %; the worlds need it, e.g. Lyramion's sea). Either may end in
     ` oklab`: the distance of two colours is measured in OKLab, hue and
     saturation counting double, instead of RGB; the register values stay
     the RGB means. Build time only, `St_bauen` stays RGB.
   - `weighted oklab contrast` and `weighted oklab contrast accent`: a
     search instead of a grouping (`tools/st_contrast.py`). It starts from
     five of the groupings above, sets the register values of the STE and
     the plain ST in OKLab, and moves colours that are free to move from
     one register to another, so that the colours the game shows most, and
     the neighbours that meet often in its pictures (joints, shadows,
     outlines), keep their difference. `accent` lets rare saturated
     colours weigh more and keeps the RGB mean of an own group with a
     vivid colour (a red mushroom, a fire). Own, `ramp` and hand lines
     steer it as with the other methods; it needs no hand values of its
     own. The statistics it reads are those of the palette editor's
     pictures, which the build computes from the game files.
   - `own C …`: these colours (1..25) form a register of their own, which
     no other colour joins (e.g. a bridge's brown that a method puts with
     the meadow's green). On a 3D map's palette only colours 1..15.
   - `ramp N`: Thalion's UI ramp 26..31 takes at most N registers (1..5,
     default 5); the rest go to the map colours.
   - `colour`, `ste`, `st`: a colour into a register, a register's value
     by hand. On a 3D map's palette a `colour` line that puts a colour of
     1..15 together with one of 16..31 stops the build.

   The palette editor (`build/palette_editor/index.html`, chapter 11)
   sets these lines by click and recomputes the palette at once in the
   browser; the ST build checks that its computation gives what
   `STPAL.DAT` holds. Its tab "Compare with T133" sets the current
   settings beside a fixed hand-tuned file that was tested on the
   hardware.

   Without an `st` line the plain ST shows the one of its 512 colours
   that lies nearest in OKLab (L ×100, a and b ×145) to the register's
   Thalion colours, weighted as for the STE value; with an `ste` line,
   the one nearest to that value. It is not cut from the STE value: per
   channel the cut is the nearest level, but as a whole colour about one
   in six of Thalion's colours has a nearer ST colour (`EDC` shows as
   `666`, not `766`). Palettes dimmed or faded at run time still take the
   upper three bits of the STE value. Where the channels of a colour
   differ by one Amiga step, that step becomes nothing or two, and no ST
   colour lies nearer: Thalion's UI ramp is a warm grey
   (`main`: `222 443 665 887 AA9 CCB`, red and green equal, blue one step
   lower), which turns olive on the ST (`221 332 443`). The editor's
   button "UI ramp neutral on the ST" writes `st` lines with grey of the
   same lightness (`main`: `111 222 333 444 555`).

Colour words: the ST has 3 bits per channel, the STE 4, with the lowest
bit stored as bit 3 of each nibble (`st_ste_wort`). The program detects
the STE by the cookie `_MCH`.

**The 2D map on the ST** has a tile cache of its own (`St_kachel`, 1024
places): a tile converted once through the table is copied
afterwards, with the hit taken inline in `Unmasked_icon` and
`Masked_icon`. Underlay and overlay of a place in Thalion's map
loop are kept as one finished tile (`st_paar`): only for that loop,
known by its return addresses, at the same place and in the same frame
(`Frame_stamp`), with no tile rebuilt between; any other caller draws as
before. Way back: `-DNO_TILEPAIRS=1`.

**3D on the ST:** chapter 7, "On the ST" (colour copies of the 3D
graphics, the renderer's wall forms).

## Caches on the ST

![The caches of the ST build](st-caches.svg)

Every cache below holds converted graphics: Thalion's data (five planes,
32 colours) turned into the ST's (four planes, 16 registers through the
register set of a screen area), so that the same conversion does not run
again every frame. All of them are in the `ST_*.S` files (`ST_VARS.S` holds the variables) except the wall forms
(`D3_TEX.S`) and the kept file blocks (`MEMORY.S`).

| Cache | Variable (routine) | What it holds, with examples | Size | Kind |
|---|---|---|---|---|
| Tile cache | `st_kachel` (`St_kachel`) | a 16×16 map cell, converted from five planes to four with the register set of its line, plus its mask: Lyramion's grass; each frame of the water animation as an entry of its own; a tree as an overlay. Found by source address; valid only under the `Data_change_count` it was built with | 192 KB, 1024 places | fixed |
| Tile pairs | `st_paare` (`st_paar`) | one finished cell: underlay and overlay of a place in Thalion's map loop, mixed: grass with a tree, a path with a fence | 34 KB, 256 places | fixed |
| Memo list | `st_merk` (`St_block`) | one converted row of 16 points (five source words, four screen words): rows of a window frame, of the status bar, of a text window's background | 32 KB, 1024 places | fixed |
| Central cache | `st_cpool`, `cc_stuecke`, directory `st_cdir` (`St_block_cache`, `St_cache_take`) | large converted blocks, finished zoom rows and whole zoomed monsters ([C8](concepts-8-caches.md)): the combat background (320×96, 35 KB); each zoom step of a monster (about 18 KB for the desert lizards); monster animation frames; the layout picture at a map change (46 KB, rarely found again) | 256 KB fixed, plus up to 8 pieces of 64 KB | base fixed, pieces from TOS, TT-RAM first |
| Colour copies | `sab_tab`, `sab_block` (`St_abschrift_bild`, `St_abschrift_zeiger`) | a coloured copy of each 3D graphic Thalion claims, in the current map's register set, indexed by Thalion's handle: Spannenberg's half-timbered wall, a barrel, a lamp | per map, up to 4 pieces | from TOS, TT-RAM first |
| Parks | `sab_parks` (`sab_parken`, `sab_park_nehmen`, `sab_aus_park`) | the copies of a map left, indexed by file entry (or checksums) and register set: Spannenberg's walls while the party is in the tavern | up to 6 maps | from TOS, TT-RAM first |
| Wall forms | `tex_form`, `tex_all` (`D3_TEX.S`) | a wall in the renderer's own format: four quarters and two halves, coloured, for drawing columns fast (chapter 7). Made one per frame while the view stands | 30 KB each, up to 64 | from TOS, TT-RAM first |
| Kept file blocks | `memtab` (`Mem_halten`, `MEMORY.S`) | freed, unpacked file entries in Thalion's format, as `AM2_CPU` keeps them: Spannenberg's map data and wall graphics after the party enters a house; a monster graphic after a combat | no limit of their own | from TOS |
| Palettes | `st_cache`, `stp_puffer` (`St_bauen`, `St_from_file`) | register sets of 16 built from Thalion's 32-colour palettes, with their conversion tables: Lyramion by day, the same palette at dusk, the combat palette | 8 sets; a buffer of about 20 KB for `STPAL.DAT` (112 entries; 1.07 has 65) | fixed |
| Pointer images | `st_zg_vbilder` (`Zeiger_vbild`) | the mouse pointer per screen area (register set), preshifted for 16 positions: the sword over the map and over the portrait bar | 12 KB | fixed |

**Fixed caches** are the ones used every frame: the 2D map, windows,
pointer, palettes. Their sizes are measured: with 1024 tile places the
2D map standing has no miss (340 misses in 300 VBL with 512), and
walking draws as many frames with 1024 as with 2048. A tile table that
grows from TOS by use cost about 50 VBL once while walking and did not
fit on 2 MB. The central cache's base is fixed so that a combat
background with its zoom always fits.

**Caches taken from TOS** all follow one rule: the largest free block
of ST-RAM stays at least `MEM_RESERVE` (576 KB on the ST, `vorspann.i`),
because Thalion's memory requests have no way to fail, and the screens,
`Allocate_CHIP` and TOS need ST-RAM. One routine makes that room for
every cache (`Mem_make_room`, `MEMORY.S`): while the reserve is missing,
the oldest revisit item goes first, by one clock (`mem_uhr`): a kept file
block or a park (`Mem_alt_weg`); revisit items never push out the
central cache. The central cache's pieces and the colour copies are read
only by the processor, so they ask for TT-RAM first (`Mxalloc_or_Malloc`
mode 3, whatever the program header's flags say; `Malloc` on TOS 1.00 to
1.04); a new piece also needs its own block of that mode beside the
reserve, so `cc_wachsen` names its bytes and mode to `Mem_make_room`. The
kept file blocks and the parks ask for the reserve only (`Mem_halten`,
`sab_reserve`). The wall forms measure the largest block of mode 3
themselves (`Tex_new_block`, `TEX_RESERVE` = `MEM_RESERVE`) and give
back revisit items the same way. When a request still fails after every
revisit item has gone, `MEM_FULL_HOOK` (`St_speicher_abgeben`) gives
back one working cache's memory a call: the last piece of the central
cache, then the last wall form made, and last the colour copies of the
running 3D map (`sab_weg`, given back, not parked; the next 3D frame
makes them again). `sab_malloc`, which makes the copies, calls only the
working caches (`ssa_caches`), never the copies it is building. The
central cache grows by use: it takes a piece only
when it would push out a block that was found again (`CE_HIT`).

**Parks.** The copies of a map live in up to four pieces from TOS, laid
out together when the map's first 3D frame starts (`sab_verteilen`).
`sab_tab` indexes them by Thalion's handle, and handles are given out
again for the next map. When Thalion frees a block that has a copy
(`St_abschrift_weg`, through `MEM_FREE_HOOK`), all copies of the map end
at once: the pieces move to a park slot without copying (`sab_parken`),
and the park indexes each copy by the file entry it came from (`MEM_KEY`)
or, without one, by checksums, plus the register set it was coloured
with. On a return a park of the same set that holds copies of the picture
becomes the copies again, its pieces as they are (`sab_park_nehmen`):
nothing is copied, the park slot is free again, and the map is never in
memory twice. Copies the park lacks (what was not in view last time) get
a piece of their own and are coloured on first use. Only a park that
lacks something and already has all four pieces is not taken; then the
new copies are laid out in one block and filled from the park
(`sab_aus_park`).

**Wall forms** stay while their file block is kept for a way back and go
with it (chapter 7), so on a return to a 3D map its walls are drawn from
their forms at once.
