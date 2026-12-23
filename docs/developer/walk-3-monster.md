# W3. A monster in the combat picture

![A monster, from the file to the screen](walk-monster.svg)

This walkthrough follows one monster from its file to the screen: how it
gets its size, how it is shrunk, and why that is done only twice and not
in every frame. What a fight is and who strikes whom is in
[G3](game-3-combat.md); the colour banks are in C2.

**The example:** Grandfather's cellar once more, map 259 in the game files of
1.07. The party meets monster group 2: one big spider, on square 4/1 of the
board, that is in the fifth column and the middle one of the monsters' three
rows. From the spider we follow the line 113 of the screen, and in it the 16
points from x = 208 to 223.

## 1. Once per fight: the spider comes into memory

Thalion's `Combat_ModInit` (`COMBAT/COMBAT.S`) loads for every monster of
the group its data and its picture:

- **The data** (`Monster_char_data.amb`, entry 2) say what we need for the
  drawing: the picture is number 16 of `Monster_gfx.amb`; it is 80 × 54
  points large; it is to appear 40 × 27 points large when it stands right in
  front (the **display size**); and in which order its frames follow each
  other when it stands, moves or strikes.
- **The picture** comes through `Load_subfile` of our library, unpacked at
  run time (C3): 32 400 bytes, that is **12 frames** of 2 700 bytes. A line
  has 50 bytes, five planes of 10 bytes one behind the other, exactly as the
  Amiga has it.

`Recolour_monsters` then gives a monster that uses another one's picture its
own colours. Our spider keeps those of the file.

Every monster gets a **COMOB**, a "combat object": a record with its place in
space, its picture and its size. Arrows and fireballs are COMOBs too.
`Calculate_3D_coordinates` puts the spider at X = 60, Z = 128: a column is 40
units wide, a row 128 deep.

## 2. Every frame: where, and how large

`Draw_combat_screen` (`COMBAT/COMOBS.S`) calls `Process_COMOB` for each
object. It is a division by the distance, as in the 3D view:

```
d      = Z + 512                     = 640
foot x = 160 + X × 512 / d           = 208
foot y =  80 + 57 × 512 / d          = 125      (the camera is 57 high)
width  = 40 × 512 / d                = 32
height = 27 × 512 / d                = 21
```

The place is where the feet are, so the upper left corner is at (192, 104).
In the front row the spider is 40 × 27 points large, in the last 26 × 18.

**Only what has changed.** `Process_COMOB` also computes the rectangle the
object covers, widened to blocks of 16 points: x 192 to 223, y 104 to 124. If
the object has moved or shows a new frame, `Add_combat_CA` puts the rectangle
(joined with that of the last frame) on a list. For every rectangle on the
list Thalion then sets it as the clip area and draws the background and
**all** objects in it, sorted by distance. So a spider that sits still is
drawn again as soon as an arrow flies past it, but only the piece that the
arrow's rectangle covers. This will matter below.

**Which routine?** `Draw_all_COMOBs` compares the size on the screen with that
of the picture. Equal: `Put_masked_block`, like any other block. Our spider
has 80 × 54 points in the file and 32 × 21 on the screen, so Thalion calls
`Draw_zoom_shape`:

| a0 | d0, d1 | d2 | d3 | d4, d5 | d6, d7 |
|---|---|---|---|---|---|
| frame 0 of the picture | 192, 104 | −1: in colour, no silhouette | 0: not mirrored | 80, 54 | 32, 21 |

This is the border: here the library begins.

## 3. Which point of the picture goes where

The first part of the routine is Thalion's own code, taken from `AM2_CPU` at
build time (chapter 13, D2). It cuts the shape at the clip area and calls
`Zoom_tabellen`, which writes two lists of **steps**: by how many columns, by
how many lines to go on in the picture for the next point on the screen. No
division per point, only an addition and a comparison:

```
lines    0  2  5  7 10 12 15 18 20 23 25 28 30 33 36 38 41 43 46 48 51
columns  79 77 74 72 69 67 64 62 59 57 … 7 4 2        from right to left
```

The steps are 2 and 3, mixed so that the shape comes out even. Line 113 is the
tenth of the shape and shows line 23 of the picture.

The second part was the blitter's work on the Amiga; there is no version for
the processor in Thalion's program. It is ours, in `COMBAT_SUP.S`. `zm_body`
turns the list of columns into one that is quicker to use: for every column of
the screen the byte in the line and the bit in the byte (`zm_spalten`). For x =
223 that is byte 9, bit 0; for x = 222 byte 9, bit 2.

## 4. The Falcon draws the spider for the first time

Per line, `zm_punkt` goes through this list from right to left. For each
point it looks into the five planes and collects the bits in five registers;
the excerpt is in [G3](game-3-combat.md#where-our-library-comes-in). After 16
points the registers hold a finished group. For ours, x = 208 to 223 of line
113, they are:

```
colours   15 10 14  6  1 14 14 15 14 14 14 15 11  1  .  .
plane 0   $891C     plane 1   $F7F8     plane 2   $B7F0
plane 3   $E7F8     plane 4   $0000     mask      $FFFC
```

The mask is the OR of the five: a point of colour 0 is transparent, and the
last two are. `zm_schreiben` puts the group on the screen: where the mask has
a 1 the planes, elsewhere what was there. Planes 5 to 7 carry the colour bank
of the line. The combat picture lies under the second palette of its raster
list, that is bank 0, and they get zeros. The place is 113 × 320 + 13 × 16 =
36 368 bytes into the back screen.

## 5. The second time, and from the third time on

A shrunk point costs seven reads: two from the list, five from the planes.
Our small spider has 672 points, a dragon many times that. And the same
pictures come again and again. While a monster waits for its turn, Thalion
lets it move now and then; the spider's sequence is

```
0 4 5 6 7 6 5 4 0 8 9 10 11 10 9 8
```

Sixteen steps, nine different pictures, seven of them twice. Therefore
`Zoom_shape_try` stands in front of the loop, the **shape cache**:

1. **First time:** only a note (which picture, which size, where: 64 notes in a
   ring), and the loop draws as described. A monster that walks up to the
   party has a new size in every frame; keeping those would only push out the
   others.
2. **Second time:** the loop runs once more, but writes into a buffer
   (`zk_buf`), group by group: the mask and the five planes. This is stored
   and then drawn from there.
3. **From the third time on:** only drawn from there.

**The whole shape is kept, not the piece.** When an arrow's rectangle covers
only the spider's left half, the call asks for 16 columns out of 32. The cache
always builds the full spider, cut only at the edge of the screen, and
`zk_replay` takes the window it needs.

**Is it still the same picture?** The address alone does not prove it. So the
room in the cache holds a copy of the source, and `Zk_take` compares it on
every call, all 2 700 bytes:

<!-- excerpt engine/src/HULL/COMBAT_SUP.S zkp_cmpl 9 -->
```
zkp_cmpl:
        cmpm.l  (a5)+,(a3)+
        bne     zkp_fill
        cmpm.l  (a5)+,(a3)+
        bne     zkp_fill
        cmpm.l  (a5)+,(a3)+
        bne     zkp_fill
        cmpm.l  (a5)+,(a3)+
        bne     zkp_fill
```

That is 675 pairs of longwords, the largest part of what a hit has to read. It
is still much less work than taking 672 points out of five planes.

The kept spider has 21 lines of three groups (the third is empty; the loops
always hand over one at the end when the shape begins on a block's edge),
12 bytes each. With its key that makes 782 bytes, and the copy of the source
beside it. The pool is 256 KB, used as a ring.

**The bank is not kept.** Planes 5 to 7 are added while drawing, line by line.
The same goes for the **silhouette**, the one-coloured shape Thalion uses for
some spells: the cache holds only its masks, and the colour comes in while
drawing. A group without transparent points needs no look at the screen
at all:

<!-- excerpt engine/src/HULL/COMBAT_SUP.S zkf_opaque 7 -->
```
zkf_opaque:
        move.l  (a4)+,(a3)
        move.l  (a4)+,4(a3)
        move.w  (a4)+,8(a3)
        move.l  (a6),10(a3)
        move.w  4(a6),14(a3)
        lea     -TROW(a3),a3
```

## 6. The ST: one line, prepared once

On the ST a colour is a register, and which one depends on the line of the
screen (C6). The five planes cannot simply be copied: every point must become
a number, go through the table, and be spread over four planes again. That
is what `zst_punkt` does, and it is slow. The usual way is `zr_row`
(`COMBAT_ST.S`), in two preparations:

- **The picture becomes numbers.** `Zoom_rows_fill` converts all 54 lines of
  the frame, one word per point: its colour × 32. The result (8 856 bytes)
  goes into the central cache of the ST (`St_cache_take`).
- **Each colour becomes a small program.** `Zoom_rows_slots` writes for every
  colour 32 bytes of code, its *slot*: put the point's bits into exactly those
  planes that its register has. Register 6 has planes 1 and 2, so its slot
  consists of two `or` and the jump to the next point.

So the word of a point is at the same time the way to its code:

<!-- excerpt engine/src/HULL/COMBAT_ST.S zr_point 5 -->
```
zr_point:
        move.w  (a3)+,d0
        move.w  (a3)+,d2
        move.w  0(a2,d0.w),d1
        jmp     0(a4,d1.w)
```

The slots end with the same four instructions, so nothing ever returns to a
loop. When the shape is enlarged, several columns showing the same point are
one step.

The shape cache lies in front of this as on the Falcon: from the second time
on the finished groups are kept, here a mask and **four** planes, already in
registers. Because of that, the key also contains the colour table of every
line; if a palette changes, the shape is made anew. `zkr_st` writes the group
of our example to 113 × 160 + 13 × 8 = 18 184, two planes at a time.

A shape that is shrunk to less than a quarter of its width is not worth the
preparation; it stays with `zst_punkt`.

**On the SM124** the same code runs, only that a colour is not a register but
a pattern of 2 × 2 points.

## 7. On the screen

`Update_combat_screen` draws the board and its icons below and calls
`Switch_screens`, as in W1. The next frame begins with `Duplicate_block`: the
rectangles that have just been drawn are copied from the shown screen into the
other one, so that both agree again.

## What it costs

What the Falcon reads for the whole spider, 672 points, counted from the
loops:

| | reads |
|---|---|
| the loop: 2 from the list, 5 from the planes per point | 4 704 bytes and words |
| from the cache: comparing the source | 1 350 longwords |
| from the cache: masks and planes, at most | 378 words |

Writing the groups to the screen is the same in both cases. The first two
drawings cost a little more than without the cache, because of the note and
the storing.

## Try it

- **`-DCOMBAT_SHAPES_OFF=1`** builds without the shape cache: the difference is
  largest with many monsters and a spell in the air.
- **`-DCOMBAT_SHAPES_CHECK=1`** draws every hit twice, from the cache and with
  the loop, and compares the screens; `zkc_hits` and `zkc_diff` count.
- **In the debugger:** `zk_firsts`, `zk_stores` and `zk_hits` count in every
  build. Leave the spider alone for a while: once it has gone through its
  sequence twice, only `zk_hits` goes up.

## In the code

| Step | Routine | File |
|---|---|---|
| load | `Combat_ModInit` → `Load_subfile` | Thalion's `COMBAT/COMBAT.S` → `engine/src/HULL/FILES_SUP.S` |
| place, size, rectangles | `Process_COMOB`, `Add_combat_CA`, `Draw_all_COMOBs` | Thalion's `COMBAT/COMOBS.S` |
| cutting, steps | `Draw_zoom_shape`, `Zoom_tabellen` | from `AM2_CPU` at build time |
| the loop | `Zoom_zeichnen`, `zm_body`, `zm_punkt`, `zm_schreiben` | `engine/src/HULL/COMBAT_SUP.S` |
| shape cache | `Zoom_shape_try`, `Zoom_shape_store`, `Zk_take`, `zk_replay` | `COMBAT_SUP.S`; the ST's `St_cache_take` in `ST_CACHE.S` |
| the ST's lines | `Zoom_rows_prepare`, `Zoom_rows_fill`, `Zoom_rows_slots`, `zr_row`, `zkr_st` | `engine/src/HULL/COMBAT_ST.S` |
| swap | `Update_combat_screen` → `Switch_screens` | Thalion's `COMBAT/COMBAT_M.S` → `engine/src/HULL/LIBRARY.S` |
