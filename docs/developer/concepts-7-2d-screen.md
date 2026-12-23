# C7. The 2D screen: what is written when

![The 2D screen: what is written once, what on a change, what in every frame](2d-screen.svg)

## The problem

On the Amiga the screen of the 2D map costs little to keep up. The
blitter copies tiles, and Thalion's code can afford to redraw the whole
map window in every frame. On the Atari every drawing call goes through
our library (C1, C2), and a call costs more: a tile is widened from five
planes, a pixel gets its bank or its register. To see where the time goes,
and why some caches pay and others would not, one has to know **what
Thalion's code writes, in which order, and how often**.

Two facts shape all of it. The screen has two buffers, one shown and one
behind. And Thalion's code does not redraw the whole picture in every
frame, only the part that moves.

## What is written once

When the 2D map is entered, the module's `DisInit` (`M2_DisInit`, `MAP/2D_MAP.S`)
builds the screen:

1. `Show_layout` draws the layout, one unmasked block from the line under
   the status bar (line 37) to the bottom: the frames and panels of the
   interface. The layout is a file; the library only copies it. At its end
   it calls `Init_map_layout`, which clears the panel for spells and items
   (a box of 96 × 80 pixels at the right).
2. `Print_headline` writes the map's name above the map window.
3. `Init_map_CIL` draws the nine **buttons** in the 3 × 3 block at the
   bottom right: each is the button graphic with a 13 × 12 icon on it,
   and a disabled one is covered with a chequered silhouette.
4. The light is evaluated, every special item is marked as changed, and
   `Update_display` runs once. That one frame draws the **map window**,
   the **status bar** at the top (`Update_status_block`: the portraits and
   their bars, 48 pixels apart from x = 16) and the empty spell slots, so
   the first picture is complete.
5. `Fade_in_bottom` shows the screen and fades the bottom part in. Its
   `Update_screen` copies the finished screen into the other one, so both
   screens start with the same picture (see "Why a change is drawn twice").

![Entering the 2D map: what each call writes into the back screen](2d-screen-entry.png)

The picture was measured in an emulator (STE, ST build): the back screen
was cleared to an unused colour (dark grey) when `M2_DisInit` was entered,
and its contents were read at the entry of each following call. In each
panel the bright pixels are the ones the named routine wrote; the dimmed
ones are what was already there. Numbers of changed pixels: layout block
52 160 (lines 37 to 199), item panel 7 680, headline 316, buttons 4 851,
map window about 25 300 (a part of it equals the black the layout left
there), status bar 1 629.

## What is written in every frame

The main loop calls `Update_display`, which runs the module's `DisUpd`
(`C2_DisUpd` in a city, `W2_DisUpd` in the world). It fills the map
buffers, lets the persons move, and then calls `Display_2D_map`, which
draws the **map window**, 11 × 9 tiles of 16 × 16 pixels at (16, 49), in
this order:

| Step | What | Note | Cycles |
|---|---|---|---|
| 1 | in complete darkness: one box over the window, then only the party | the other steps are skipped | not measured |
| 2 | **underlay** and **ground overlay**, tile by tile, row by row | together about 200 blocks a frame; this is what the tile cache is for | 415 000 |
| 3 | **transports**, if the map has them | one tile more on every side | 7 000 (none here) |
| 4 | **persons**, row by row, and the **party** in its own row (unless it travels in the sky) | whoever stands lower in the picture is drawn later and covers the one above | 13 000 (party row 6 500) |
| 5 | **sky overlays** (overlays whose icon is flagged "in the sky") | after the persons, so they cover them | 86 000 |
| 6 | the party, when it travels in the sky (instead of in step 4) | so it flies over the sky overlays | 40 (not flying) |
| 7 | the **night circle** | | 114 000 (see below) |
| 8 | "OUCH!" when the party bumped into something | | 500 to 6 000 (end of the routine, varies by frame) |

The cycles are measured (see "What a frame costs"). The picture below the
table shows the same steps on a real map: each panel is the window after
the step, the bright pixels are what the step wrote.

![The map window after each step; new pixels bright](2d-layers-measured.png)

![The layers of the map window and the order of persons and party](2d-layers.svg)

![One frame of the standing map: map window, spell slots, mouse pointer](2d-screen-frame.png)

Measured the same way, with the back screen cleared at the start of a
frame while the party stands still: `Display_2D_map` writes 25 344 pixels
(the whole window, 176 × 144), `Display_spells` 2 304 (six slots of
16 × 24), and the library's mouse pointer 80 at the swap
(`Zeiger_hinten_zeichnen`). **Nothing else** is written: not the status
bar, not the buttons, not the special items. The marked changes of the
section below do not occur in a standing picture.

Everything is drawn into the back screen (`Work_screen`). The library
adds two things at the swap: the **mouse pointer** and the free-floating
objects (HDOBs), which it draws into the back screen just before the
swap and takes out again afterwards.

The other thing written in every frame on the right side is the row of
**six spell slots** (`Display_spells`): a slot without a spell is erased
with a box, one with a spell gets its icon and two bars. These boxes are
among the fills the ST's blitter takes over (below).

## What is written only on a change

Everything else on the screen is written when it changes. `Map_DisUpd`
(after `Display_2D_map`) calls `Basic_DisUpd` and the display routines for
the special items and the spells. They all keep a **shadow**, a copy of
what the screen shows, compare against it, and draw only the difference:

- the **portraits** and the **bars** under them: a portrait when the
  member changes, the life and magic bars when their heights change
  (`Update_status_block`, `Update_member_status`);
- the **buttons** (`Update_control_icons`): the list of the nine buttons
  is evaluated again, compared with the one before, and only a button
  whose state changed is drawn; pressing a button shows it down, letting
  go shows it up;
- the **compass**, the day and night picture and the wind chain
  (`Display_special_items`): a flag word is compared with the one before.

### Why a change is drawn twice

There are two screens, and the map loop swaps them without copying the
shown one into the back one. The back screen is therefore **two frames
old**. A change drawn once would be missing from the screen shown two
frames later, and the part would flicker.

Thalion's code solves this in its display routines: when a change is
found, it is drawn and **marked**; in the next frame the marked part is
drawn once more and the mark is cleared. The portraits and the bars use a
bit per member, the buttons remember the changes of the frame before
(`Icon_update`), and the special items do the same (`Previous_SIF_changes`).
So every change is drawn in two successive frames, once into each
screen. The library does nothing for this; it only has to offer two
screens that behave as the Amiga's do.

Thalion also calls `Update_screen`, which differs from `Switch_screens`
by copying the shown screen into the back one (`Copy_screen`), so that
both screens hold the same picture again. The loops of the map, of 3D and
of combat use `Switch_screens`.

## What a frame costs

Measured in an emulator (STE, 8 MHz, ST build, the map standing still on
Lyramion, tile cache and tile pairs warm). A cycle count here is the time
between two breakpoints, so it includes the share of the VBL interrupt
(music, raster); five runs at different phases agree to about 1 %. One
VBL is 160 256 cycles.

| Part of the frame | Cycles | Share |
|---|---|---|
| `Display_2D_map` (map window) | 640 000 | 92 % |
| `Display_spells` and `Check_overweight` | 33 000 | 5 % |
| `Basic_DisUpd` and `Display_special_items`, nothing changed | 8 000 | 1 % |
| the mouse pointer at the swap (`Zeiger_hinten_zeichnen`) | 8 000 | 1 % |
| the rest of the loop, `Combat_check`, `Draw_HDOBs` | 7 000 | 1 % |
| **work of one frame** | **about 697 000** | about 4.35 VBL |

Inside `Display_2D_map` (640 000):

- **underlay and ground overlay: 415 000.** With the overlay step switched
  off in the emulator, the underlay alone took about 281 000; the ground
  overlays add about 134 000. This is the only part the tile cache and the
  tile pairs can shorten.
- **sky overlays: 86 000**: the masked draws of the flagged overlays (here the roof and the tree tops) and the walk over the 99 overlay positions.
- **night circle: 114 000, with nothing drawn.** In this scene the light
  level is 200 (day). The routine only returns early at level 0, so it
  runs the circle algorithm for a radius of 200, which lies outside the
  window, and every line it would draw is clipped away. The clipping
  happens in Thalion's own `Draw_two_lines` before any `Draw_hline` or
  `Draw_box` call, so no library routine runs: the 114 000 cycles are
  Thalion's loop, not our layer.
- persons and party 13 000, transports 7 000, the end of the routine 500
  to 6 000.

The frame's whole time is 5 VBL (800 000 cycles): the work is about 4.35
VBL and the rest is the wait for the next VBL.

Building the screen on entry costs, once: `Show_layout` 6.0 M cycles (it
loads and unpacks the layout file; the emulator's disk is not a real
one), `Init_map_CIL` 1.25 M, the first `Display_2D_map` with a cold tile
cache 5.4 M, `Update_status_block` 0.17 M, `Fade_in_bottom` 3.3 M: about
16 M cycles, 2 s at 8 MHz.

## What it means for the library

- **The map window is the cost.** About 200 blocks every frame, all
  through the library. That is why the 2D map has a tile cache (C1) and on
  the ST a tile pair (underlay and overlay of one position as one block).
- **The right side changes little from frame to frame.** It is written on
  a change, and then for two frames. What it writes in every frame are
  the six spell slots.
- **The mouse pointer** is part of the picture on the Atari, drawn into
  the back screen at every swap (chapter 6); on the Amiga it is a sprite.

### Could the blitter write the right side?

Thalion's switch `Blitter_or_CPU` concerns the 3D renderer and the combat
zoom (C4). The blocks of the 2D screen go through library routines, whose
machine part is ours. For the Atari:

- **Falcon:** the library draws with the processor only.
- **ST with a blitter (STE, Mega ST, Mega STE):** boxes are **filled** by
  the blitter (`Box_fuellen` calls `St_blit_box`: four blits for a run of
  rows, one per plane). In the emulator (STE, 8 MHz) this took the fills
  of the 2D map from about 38 800 to 13 800 processor cycles a frame while
  standing. **Copies stay on the processor**, because on the ST the
  blitter takes the processor's bus slots, so a copy gains nothing. Masked
  tiles through the blitter gave 36 700 → 35 400 cycles and are not in the
  delivered build. The whole gain is about 3.5 % of the frame's work. Whether
  the emulator's blitter timing holds on a real STE is not proven.
- **The buttons and panels** are copies of a few blocks, written on a
  change. A blitter would save nothing measurable there. The fill of the
  spell slots is the one place on the right side where it does.

## In the code

| Routine | File | What it does |
|---|---|---|
| `M2_DisInit`, `Show_layout`, `Init_map_layout`, `Print_headline`, `Init_map_CIL` | Thalion's `MAP/2D_MAP.S`, `DISPLAY.S`, `MAP/MAP.S` | build the screen once |
| `C2_DisUpd`, `W2_DisUpd`, `Display_2D_map` | Thalion's `MAP/2D_CITY.S`, `MAP/2D_WILD.S`, `MAP/2D_MAP.S` | the map window, in the order above |
| `Map_DisUpd`, `Basic_DisUpd`, `Update_status_block`, `Update_control_icons`, `Display_special_items`, `Display_spells` | Thalion's `MAP/MAP.S`, `MODULES.S`, `DISPLAY.S`, `HULL/CONTROLS.S` | the right side and the status bar: shadow, change, mark |
| `Update_screen`, `Switch_screens`, `Copy_screen` | `HULL/LIBRARY.S` | the two screens: with and without copying back |
| `Box_fuellen`, `St_blit_box` | `FALCON_LIB.S`, `ST_DRAW.S`, `ST_BLITTER.S` | the fills; on the ST with a blitter |
| `Kachel_holen`, `st_paar` | `LIBRARY.S`, `ST_BLOCKS.S`, `ST_BLITTER.S` | the tile cache; the tile pair of the ST |

Easy to get wrong: do not read "drawn only on a change" as "drawn once".
Everything marked twice must be drawn twice, or one screen will lack it.
