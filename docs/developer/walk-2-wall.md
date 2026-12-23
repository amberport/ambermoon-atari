# W2. One column of a 3D wall

![One wall column, from the map to the screen](walk-wall.svg)

This walkthrough follows eight neighbouring columns of one wall, from the
byte in the map to the pixels on the screen, with the numbers as the code
computes them. Why the loops look as they do is in C4; who owns which
routine is in chapter 7.

**The example:** Grandfather's cellar, map 259 in the game files of 1.07.
A human stands in the middle of square 10/4 and looks north. Square 10/3 is
free, square 10/2 is a wall. Its face is one and a half squares away. We
follow the columns 40 to 47 of the 3D window, and in them the row 60.

## 1. Once per map: the wall comes into memory

Thalion's `Load_3D_map_data` (`MAP/3D_MAP.S`) reads the map's **labyrinth
data**, a list of objects and walls. Every wall entry names a picture. The
wall of our example is the first of the list, and its picture is number 77.
Walls with something painted on them (a picture, a niche, a lever) name
their overlays too; ours has none.

`Load_batch_of_unique_subfiles` in our library loads all walls of the list
in one go. For the maps 257 to 299 the file is `2Wall3D.amb` (C3). What
arrives is 5 120 bytes: 128 × 80 texels, 64 bytes a row. A texel has four
bits, and they do not lie side by side. **A longword holds eight texels**,
and each of its four bytes is one plane:

```
byte 0   plane 0 of texels 0 to 7        texel 0 is bit 7 of every byte
byte 1   plane 1
byte 2   plane 2
byte 3   plane 3
```

Thalion calls it the MOVEP format, after the instruction that writes such a
longword into a planar screen. The whole 3D view is kept in it until the
last step.

Also once: `Init_zoom_table` prepares a **step list** for every wall height
from 1 to 320 rows. The list for 85 rows says, for each row, how many bytes
to go on in the picture: 64 for the next texel row, 0 to show the same one
again. 80 texel rows on 85 screen rows make five zeros.

## 2. Every frame: which walls, and where

`M3_DisUpd` runs once per frame. It fills the background above and below
the horizon, from a 68020 on with a textured ceiling and floor (D9 in C4), and
calls `Draw_dungeon`, which works in four steps:

1. `Rotate_points` takes the corners of the map squares near the player,
   turns them by the viewing angle and computes for each its column on the
   screen. (`rotate_y` in the middle of it is ours, D13.)
2. `Get_faces` looks at every square around: a wall next to a free square
   shows a **face**. A face whose left end lies right of its right end is
   seen from behind and dropped.
3. `Quicksort` (ours, too) sorts the faces by distance.
4. `Draw_faces` goes through them twice: from near to far to find out which
   columns are already closed by a nearer wall (`cx1`, `cx2` for each
   face), then from far to near to draw.

A map square is 512 units wide. Seen from the player, our face runs from
x = −256 to +256 at the distance z = 256 + 512 = 768. The screen position
of a point is

```
column = 72 + x × 256 / (z + 256)
```

so the face covers the columns 72 − 64 = 8 to 72 + 64 = 136.

**Height.** `Calculate_camera_height` puts the eyes at the height of the
active character. A human is 180 cm tall, the walls of this cellar 300 cm:
that is 45 units above the middle of a wall that is 340 units high. The same
division, with the horizon at row 48, gives row 17 for the top edge and row
101 for the bottom edge.

`Get_wall_address` finds the block of the wall, and Thalion calls the
rasteriser: `jsr put_dpoly`, with the texture in `a0`, the corners in
`dpoly_koos3d` and the allowed columns in `cx1`, `cx2`. From here on it is
our code.

## 3. put_dpoly: from corners to columns

`put_dpoly` (`D3_WALLS.S`) carries Thalion's name. Its head does what
Thalion's does, and calls Thalion's own three pieces for it:

| Piece | What it gives in our example |
|---|---|
| `put_dpoly_nearclip` | nothing to cut, both ends lie in front of the player |
| `put_dpoly_project` | the four corners on the screen, as above |
| `put_dpoly_edges` | the **edge list**: top and bottom row of every column. The wall stands square to the view, so all 129 columns say 17 and 101 |

Then it needs the texel column for every screen column. 128 texels on 129
columns make a step of 65 024 / 65 536, a little less than one, starting at a
half:

| Column | Texel column |
|---|---|
| 40 | 32.25 → 32 |
| 41 | 33.24 → 33 |
| … | … |
| 47 | 39.20 → 39 |
| 104 | 95.75 → 95 |

## 4. The Falcon: eight columns in one group

`Wall_columns` divides the wall into **groups**: the columns that share a
longword of the buffer. The columns 40 to 47 are the sixth longword of a
row, at offset 20, and the wall covers all eight.

`WC_HEAD` then compares the edges of the first and the last column. The rows
that both cover are the **block** of the group; in our example it is the
whole height, 85 rows, because the edges are level.

Inside the block, four times two columns are gathered. `wc_pair` prepares
both columns (`WC_SETUP`):

- **Where to start.** Column 40 needs texel column 32: the longword at
  offset 16 of a texel row. Column 41 needs texel 33, in the same longword.
- **How far to shift.** Texel 32 is bit 7 of its bytes, and column 40 is
  bit 7 of the buffer's. The shift is 0. That is luck, and it holds for the
  whole group. Column 104 is bit 7 again but shows texel 95, which is bit 0:
  there every texel moves 7 bits to the left.
- **Which step list.** The one for 85 rows.

Then the loop runs. This is one row of it, and it stands there eight times
in a row; `\1` and `\2` are the directions of the two shifts, `\3` is `move`
for the group's first pair and `or` for the others:

<!-- excerpt engine/src/HULL/D3_WALLS.S wpl\@ 17 -->
```
wpl\@:
        REPT    8
        move.l  (a4),d0
        IFNC    '\1','none'
        \1.l    d5,d0
        ENDC
        and.l   d6,d0
        move.l  (a5),d2
        IFNC    '\2','none'
        \2.l    d1,d2
        ENDC
        and.l   d4,d2
        or.l    d2,d0
        \3.l    d0,(a6)+
        adda.w  (a3)+,a4
        adda.w  (a2)+,a5
        ENDR
```

For row 60 of the window, the 44th row of the wall, the step lists have
walked to texel row 40. The loop reads the longword at 40 × 64 + 16 = 2 576
of the picture, keeps the bit of column 40 in all four bytes, reads the
same longword for column 41, keeps that bit, joins the two and writes them
to `wall_column`, a column of longwords of our own. Three more pairs add
the columns 42 to 47 to the same place.

When all four pairs are through, `wall_column` holds 85 finished
longwords, and the group goes into the 3D buffer. All eight columns are
ours, so nothing in the buffer must be kept, and it is a plain copy, eight
rows at a time:

<!-- excerpt engine/src/HULL/D3_WALLS.S wcw_f4\@ 11 -->
```
wcw_f4\@:       move.l  (a6)+,(a4)
        move.l  (a6)+,WC_ROW_BYTES(a4)
        move.l  (a6)+,WC_ROW_BYTES*2(a4)
        move.l  (a6)+,WC_ROW_BYTES*3(a4)
        move.l  (a6)+,WC_ROW_BYTES*4(a4)
        move.l  (a6)+,WC_ROW_BYTES*5(a4)
        move.l  (a6)+,WC_ROW_BYTES*6(a4)
        move.l  (a6)+,WC_ROW_BYTES*7(a4)
        lea     WC_ROW_BYTES*8(a4),a4
        dbf     d3,wcw_f4\@
        ENDM
```

Row 60 lands at 60 × 72 + 20 = 4 340. Then the next group, columns 48 to 55.

**If the wall were at an angle,** its top and bottom edges would slope. The
rows that not all eight columns share, above and below the block, are then
drawn point by point (`wc_points`), as Thalion's loop does everywhere.

## 5. The ST: two texels with one look

The ST walks the same way down to `Wall_columns`. There it asks
`Tex_wall_form` whether the wall has a **form**: a second copy of the
picture, laid out for the loop (C4). Forms are made one per frame while the
player stands still, so after a moment in the cellar our wall has one.

In the form each texel is a number, already multiplied so that two of
them, joined with an `or`, are the place in a table where both points lie
ready, in the right bits of all four planes and in the ST's colours. And
since all eight columns of our group have the same top and bottom, they
share one step list and even one pointer. `Tc_uniform` makes the whole row
of the group in one pass:

<!-- excerpt engine/src/HULL/D3_WALLS.S tcun_row 18 -->
```
tcun_row:
        move.w  (a4),d0
        or.b    0(a4,d1.w),d0
        or.w    #6*1024,d0
        move.l  0(a0,d0.w),d2
        move.w  0(a4,d4.w),d0
        or.b    0(a4,d5.w),d0
        or.w    #4*1024,d0
        or.l    0(a0,d0.w),d2
        move.w  0(a4,d6.w),d0
        or.b    0(a4,a1.w),d0
        or.w    #2*1024,d0
        or.l    0(a0,d0.w),d2
        move.w  0(a4,a3.w),d0
        or.b    0(a4,a5.w),d0
        or.l    0(a0,d0.w),d2
tcun_put:
        move.l  d2,(a6)
```

Four looks into the table, one longword, and it goes straight into the
buffer. `wall_column` is not needed. If the step to the next row is 0, the
same longword is written again without reading anything.

**Without a form** (just arrived, or memory is short) the wall goes through
the Falcon's loops above. The texture then is not Thalion's block but its
**colour copy**: the library hands out, during a 3D frame, a copy whose
points are already ST registers (`ST_COPIES.S`). Both ways write the same
values, so walls with and without a form can stand side by side in one
picture.

## 6. From the buffer to the screen

When all faces are drawn, `M3_DisUpd` calls `Show_MOVEP_screen`. The
window's corner on the screen is (32, 49), so our row 60 becomes screen line
109, and the columns 40 to 47 become x = 72 to 79: the right half of the
block of 16 points that starts at x = 64.

**On the Falcon** (`D3_SUP.S`) the routine takes the two longwords of a
block, eight points each, and turns them into four plane words. That is only
a swap of bytes, done in registers (`PLANE_WORDS`). Planes 5 to 7 get
the colour bank of the line. The 3D window lies in bank 0, and in a dungeon it
has no colour gradient, so they get zeros:

<!-- excerpt engine/src/HULL/D3_SUP.S sms_null 8 -->
```
sms_null:
        move.l  (a0)+,d0
        move.l  (a0)+,d3
        PLANE_WORDS
        move.w  d2,10(a2)
        move.l  d2,12(a2)
        lea     TROW(a2),a2
        dbf     d4,sms_null
```

Plane 4 is left alone: it carries the stars of the towns' night sky, and
colours from 16 on do not occur in the buffer.

**On the ST** (`St_abschrift_zeigen`, `ST_COPIES.S`) the buffer already
holds register numbers, so every longword goes to the screen with one
`movep.l`, just what the format was made for.

`Switch_screens` then shows the picture, as in W1.

**Where is the light?** Not in any of these steps. A torch or a dark cellar
changes the palette: `Set_D3_light_level` darkens the first 16 colours, the
ones the 3D view uses, and the texels stay as they are.

## What it costs

Memory accesses for one row of our group, eight points:

| | reads and writes |
|---|---|
| Thalion's loop | 48 |
| ours, in pairs through `wall_column` (Falcon) | 25 |
| ours, from the form, level edges (ST) | 14 |

Measured times for whole frames are in C4 and in chapter 12.

## Try it

- **`-DD3CHECK=1`** draws every frame twice, with our loops and with
  Thalion's, and compares the two buffers.
- **`-DD3_THALION=1`** draws everything with Thalion's loops: the way back.
- **`COARSE_WALLS=YES`** in `AMBER.INF`: while you walk, each pair of columns
  shows the texel of its left one. It is easy to see on this wall.

## In the code

| Step | Routine | File |
|---|---|---|
| load | `Load_3D_map_data` → `Load_batch_of_unique_subfiles` | Thalion's `MAP/3D_MAP.S` → `engine/src/HULL/FILES_SUP.S` |
| scene | `M3_DisUpd`, `Draw_dungeon`, `Get_faces`, `Draw_faces` | Thalion's `MAP/3D_MAP.S` |
| rotation, sort | `Rotate_grid`, `Sort_faces` | `engine/src/HULL/D3_GEOM.S` |
| head | `put_dpoly` with `put_dpoly_nearclip`, `_project`, `_edges` | `engine/src/HULL/D3_WALLS.S`; the three pieces from `AM2_CPU` |
| columns | `Wall_columns`, `WC_HEAD`, `wc_pair`, `WC_WRITE` | `D3_WALLS.S` |
| form | `Tex_wall_form`; `Wall_codes`, `Tc_uniform` | `D3_TEX.S`; `D3_WALLS.S` |
| output | `Show_MOVEP_screen`; `St_abschrift_zeigen` | `D3_SUP.S`; `ST_COPIES.S` |
