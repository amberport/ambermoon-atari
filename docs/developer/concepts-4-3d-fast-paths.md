# C4. The 3D renderer: fast paths and forms

![A wall column of the 3D view, Thalion's way and ours](3d-fast-paths.svg)

## The problem

The 3D view of Ambermoon is drawn by Thalion's code in `MAP/3D_MAP.S`,
which decides what is seen, and by rasterisers in `AM2_CPU`, which put
the walls, objects, floor and ceiling into a buffer point by point. The
rasterisers on the Atari are the processor versions behind Thalion's
switch `Blitter_or_CPU`. Thalion wrote them for Amigas with fast RAM; the
A500 draws its walls with the blitter instead. The ST and the Falcon have
no Amiga blitter, so both run the processor versions: the ST on a 68000
at 8 MHz, the Falcon on a 68030 whose memory is slow.

Taken over unchanged, they cost (chapter 12 has every figure):

- **On the STE** a frame in Grandfather's cellar took 11.6 VBL. The wall
  loop alone was 39 % of it; with an object close by, the objects came
  second.
- **On the Falcon 030** the same frame took 9 VBL. Textured floor and
  ceiling, which Thalion draws only on a 68020 or better, were the largest
  item at 3.4 VBL; the walls came next.

Goal 1 still holds in 3D: the picture is Thalion's, to the point. So the
renderer may not draw anything differently. It may only reach the same
bytes in the buffer with fewer steps.

## The idea

Almost all the time goes to **memory accesses**, not to arithmetic. On
the ST every access costs bus cycles the 68000 waits for; on the Falcon
an access takes 1.4 to 1.65 times as long on the hardware as the emulator
reckons, and Thalion's tables do not fit into the 68030's 256-byte data
cache. So our routines keep Thalion's arithmetic step for step (the same
texels, the same 16.16 steps, carry for carry) and save accesses.

The lever is the format of Thalion's 3D buffer. It is 144 × 144 points
with 4 planes, 72 bytes a row, in **MOVEP format**: 8 neighbouring
points share one longword, one byte per plane, the leftmost point in
bit 7 (panel 1 of the picture). A point of column 2 is bit 5 in all four
bytes. Thalion's wall textures have the same layout, 8 texels a longword,
so a texel is moved into place with one shift and one mask of the whole
longword.

Whoever writes one point must therefore read the longword, clear one bit
in each of the four bytes, set the new bits and write it back. Whoever
writes eight points of a row at once writes the longword once. That is
the whole idea of our walls and our floor: **gather the points of a
longword first, then write it once.**

Each of our routines replaces one of Thalion's whole and carries its name
(chapter 7, "The rules of the renderer"); Thalion's routine stays in the
program as `<name>_thalion`, the way back, and the check `D3CHECK`
compares every frame with it.

## Walls: the fast way

### Thalion's loop

Thalion draws a wall column by column. Per point of a column (panel 2):

```
move.l  (a5),d0      the texture's longword with the texel      1 read
lsr.l   d1,d0        the texel's bit to the column's bit
and.l   d4,d0        only this column, in all four bytes
and.l   d2,(a6)      clear the column's bits in the buffer      1 read, 1 write
or.l    d0,(a6)      set the texel's bits                       1 read, 1 write
adda.w  (a2)+,a5     the next texel row, from the step list     1 read
```

Six memory accesses a point, four of them on the buffer, and the same
longword of the buffer is read and written again by each of the eight
columns that share it.

### Ours: groups, blocks and pairs (`D3_WALLS.S`)

Up to the column loop ours does what Thalion's does, instruction for
instruction: near plane, projection, edge list and clipping are
Thalion's own subroutines, called at named entries. Then:

- **A group** is the columns of a wall that share one longword of the
  buffer: up to eight.
- **The block.** A wall's top and bottom edges are straight, so the rows
  that *all* columns of a group cover follow from its first and its last
  column (panel 3, green). Inside the block the first column moves its
  texels into `wall_column`, a column of 144 longwords of our own, and
  every other column ORs them in; the group then writes the block into
  the buffer once a row. When the group
  fills all eight columns, the write is a plain `move.l`; otherwise one
  `and` and one `or` a row for the whole group.
- **Above and below the block** (blue) the rows differ from column to
  column; there each column goes point by point, as Thalion's does. A
  group with fewer than 3 columns, or a block of fewer than 5 rows, is
  not worth gathering and goes point by point altogether.
- **Pairs.** Inside the block two neighbouring columns go through one
  pass: each row reads both texels, joins them in a register and writes
  `wall_column` once. Each column keeps its own texel, steps and shift.
  Four versions of the loop cover the four ways the two shifts can point,
  each once moving (the group's first pair) and once ORing. A column left
  over at the end goes alone.

Why pairs and not wider: a texel almost never repeats from one column to
the next (95 to 100 % of a column's rows fetch a new one, except right at
a wall), so there is nothing to share but the write.

Counted from the instructions, for one row of a full group of eight
columns inside the block (panel 4): Thalion's loop makes 48 memory
accesses, ours with single columns 33, ours with pairs 25. Measured on
the STE, a wall pixel cost 121 cycles with Thalion's loop and its column
set-up, and 95 with ours (cellar); a frame in Spannenberg went from 13.0
to 11.1 VBL. On the Falcon 030 the frame got about 1 VBL faster.

The loops are unrolled eight times only: the 68030 has a 256-byte
instruction cache, and one loop has to fit into it. They are 68000 code
without a machine switch; the ST and the Falcon differ only in what the
library hands them.

### Coarse walls: a different kind of pair (D10)

The switch `COARSE_WALLS=YES` in `AMBER.INF` (off by default) makes a
second kind of pair: while the view moves, the two columns of a pair take
the **same** texel, the left one's, and the right column is skipped
altogether. That halves the texel reads and is not Thalion's picture; in
the first frame that stands still the walls are sharp again. D8's pairs
share only a pass and keep their own texels, so their picture is
Thalion's.

## Floor and ceiling: eight texels in a register (D9)

Thalion's `Draw_floor` and `Draw_ceiling` step through a 256 × 256
texture along each line of the floor. Per texel Thalion's loop writes a
byte into a line of 144 bytes; then it reads the line back and turns four
bytes at a time into plane bits through a table of 64 KB. On the 68030
that table never stays in the data cache: about 23 bus accesses for 8
points.

Ours steps with the same arithmetic (u and v in 16.16, the step
`(right − left) / 144` rounded towards zero, the carries through
`add.w`/`addx.l`/`addx.w` as in Thalion's loop) and gathers the 8 points
of a longword in a register:

```
move.b  0(a0,d6.l),d1    the texel (its colour × 8)
add.l   d7,d7            the points so far one bit to the left, in all four bytes
or.l    0(a3,d1.w),d7    the colour's bits at bit 0 of each byte (table of 16 longwords)
```

Eight texture reads, eight reads of a 128-byte table that stays in the
cache, one write. Measured on the Falcon 030: floor and ceiling 2.90 →
2.55 VBL a frame standing in the cellar, 3.13 → 2.67 walking.

**Behind the walls.** Thalion's `M3_DisUpd` draws floor and ceiling
first and the walls afterwards, so the walls paint over much of the
floor that was just drawn. Ours lets the surface wait until the first
drawing call of the second pass of Thalion's `Draw_faces`. Then it runs the head of `put_dpoly`
(near plane, projection, edges) for every opaque wall of that pass, finds
the groups of 8 points that those walls will cover entirely, and draws
the surface without them: a hidden group only steps on, 8 steps at once
(the step doubled three times, one 64-bit addition). Everything left out
is painted over afterwards, so the picture stays Thalion's.

![Three 3D views; red: the groups of 8 points of floor and ceiling that walls paint over](floor-cover.png)

Near walls this took a Falcon frame from 4 to 3 VBL in the emulator.
An ST with a 68000 draws no floors (Thalion's `CPU_68020_plus` is clear
on a 68000).

## Objects and geometry (D12, D13)

- **Objects** (`D3_ZOOM.S`): the head of `draw_zoomshape` stays
  Thalion's (clipping, step tables). Behind it, three loops of ours on
  Thalion's planar block: a shrunk object straight into the buffer; an
  enlarged object scaled across in segments of columns that take the
  same source column (one fetch, one shift, one mask a segment and row);
  the mask of a see-through object made on the way down. With a pillar
  close by an STE frame went from 15.2 to 12.2 VBL.
- **Rotation and sort** (`D3_GEOM.S`): the points of the map form a
  grid, so their rotated coordinates grow evenly, and sums replace four
  `muls` a point; a stable merge sort replaces Thalion's insertion sort,
  with the same order, equal keys included.

## The renderer's forms (the ST only)

![The renderer's form of a wall, its tables and its life](3d-forms.svg)

On the ST even the gathered wall loop spends most of its time inside the
68000: shifting a texel into place costs two cycles per bit, and every
point needs its mask. The way out is to keep the walls in a second
layout that needs neither.

**The rule: who reads the data prepares them.** Our loops read Thalion's
walls, so the renderer may keep **its own form** of a wall block. The
block Thalion loaded stays as it is; Thalion's code never sees the form.
Colours are tables, not copies, so a new colour set rebuilds 9 KB of
tables and no form. Data Thalion's code reads itself (the fill colours, the
horizon) stay with the library.

### The concept in short

A form is a **second copy of one wall block, laid out for the renderer's
loop instead of for Thalion's**. Three questions give the whole idea.

**What is it a copy of?** Thalion stores a wall texel as four bits spread
over four plane bytes. To draw a texel, the plain loop picks its bits out
of the longword with a shift and a mask, then reads the buffer's longword,
clears the point's bits, sets the new ones and writes it back. On a 68000
a shift costs two cycles per bit, and this is done for every point of
every column. The form holds the same texels as plain numbers, one per
entry, **already shifted to where the loop needs them**. The shifting and
masking happen once, when the form is made, not once per point and frame.

**What does the loop do with them?** It adds two numbers into an index
and reads a table. Take two neighbouring points of a column, in columns 2
and 3 of a group of eight (the values are made up):

```
left texel   colour code 5   -> its W word holds  5 << 6 = 320
right texel  colour code 3   -> its B byte holds  3 << 2 =  12
                                                 index    332  = $14C
table entry at $14C (the pair in columns 2 and 3), for the frame's colours:
   code 5 is register 9  = 1001      code 3 is register 4 = 0100
   plane 0: left bit 1, right bit 0  -> bit 5            = $20
   plane 1: left bit 0, right bit 0                       = $00
   plane 2: left bit 0, right bit 1  -> bit 4            = $10
   plane 3: left bit 1, right bit 0  -> bit 5            = $20
   the entry is the longword $20 00 10 20, all four planes at once
```

The loop ORs such entries for the pairs of a row and writes the group's
longword once. No shift, no mask, and the colour mapping is done too,
because the table was built for the frame's colours.

**Why a table, and why is the colour in it?** The picture must be the
bytes Thalion's loop would have written, in the colours of the moment
(light level, palette of the screen area). So the colour goes into the
table and not into the form: a new colour set rebuilds the tables (9 KB)
and leaves every form alone.

**Why a second copy, never a replacement?** Thalion's code loaded the
block and keeps it, by handle, in its memory lists; goal 1 leaves that
data as it is. So the form is the renderer's own business: made while the
view stands and there is time, kept as long as its block lives, dropped
when memory is short, and the game runs without it, as the three ways
below show.

### The two layouts

A wall is 128 × 80 texels; Thalion stores it as 80 rows of 64 bytes.
The form holds each texel's colour code twice:

- **W**: a word a texel holding `code << 6`, in four quarters of 32
  columns;
- **B**: a byte a texel holding `code << 2`, in two halves of 64
  columns.

Every quarter and every half keeps 64 bytes a row, so Thalion's step
lists walk them unchanged. A form is about 30 KB.

### One table look-up for two points

For a pair of columns, the left one reads its W word and the right one
its B byte. `code_L << 6 | code_R << 2` is at once the byte offset of
the entry for exactly these two colours in a table of 16 × 16 longwords;
the pair's place in the longword (`(k − 1) × 1024`) picks one of seven
such tables, `tex_pairs`. The entry holds both points, already at their
bits, in all four plane bytes, in the frame's colours. No shift, no mask:
two reads and one table read give two finished points. Single points
read W through `tex_points` the same way.

**A wall close in front** fills whole groups whose eight columns all
have the same top and bottom. Such columns share their step list, so one
texel pointer serves all eight. `Tc_uniform` reads the four pairs of a
row at fixed distances from it, ORs four table entries and writes the
group's longword straight into the buffer: 14 memory accesses for eight
points, against Thalion's 48, and no `wall_column` at all. Where a wall is
taller than its 80 rows the step is 0, and the row is written again
without being read. In the emulated STE a frame facing the door of the
old crypt went from 12.0 to 8.0 VBL, in Spannenberg facing north from
13.1 to 9.1; the real STE agreed within a few percent.

See-through walls use the same form and skip code 0, as Thalion's loop
skips a point whose four planes are 0.

### A form's life

- **Made while the view stands.** At the end of a frame in which the
  view did not move (`d3_still`), `D3_tex_end` makes a form for the first
  wall of the map that has none: one a frame, about 135 ms on the STE.
  Entering a map costs nothing, a moving view never waits, and a wall
  without a form is drawn as before.
- **Kept with its block.** When Thalion frees a wall whose block the
  memory list keeps for a way back, the form stays; on the return the
  block comes back under the same handle, and the form is found again.
  In the emulator 14 of 16 forms of Spannenberg survived a visit to
  Lyramion; the other two belong to walls with overlays, which Thalion's
  map loader invalidates, and were made again within 80 VBL.
- **Gone with its block.** When the kept block really goes, or a handle
  is killed or invalidated, its form goes back to TOS. Forms therefore go
  by the age of their blocks.
- **Memory.** Each form is a TOS block of its own, outside Thalion's
  handle table, and is made only while TOS keeps 576 KB free. To make one,
  the oldest revisit items of the cache go first; when Thalion's memory
  runs short, the ST gives back cache, then the form made last, never
  inside a frame.

### Three ways on the ST

The game never depends on a form. Per wall block, the ST draws (1) from
the renderer's form; else (2) from the colour copy of the block, about
5 KB, whose bytes are already ST colour registers; else (3), for a whole
frame, the old way, in colour numbers that the copy to the screen maps
(no memory, or more than one colour set over the 3D rows). (1) and (2)
write the same register values into the buffer, which is why they can be
mixed within one frame.

### Why not everywhere

- **The Falcon makes no forms.** On the 68030 a wall from the forms took
  1121 to 1211 Timer C steps a frame against 1129 to 1144 with the
  gathered loop, and making the forms cost frames of 10 and 11 VBL. The
  68030 shifts a longword in a few cycles, so the forms save little
  there, and a form is six times the size of its wall. The emulator had
  shown +30 %, because it has no bus to wait for.
- **Objects stay planar on every machine.** A form would gain little
  against the mask and copy and cost 3 to 7 times the object's memory.

## How we know the picture is Thalion's

- **`D3CHECK`** (a test build): every 3D frame is drawn twice, ours and
  Thalion's way, and the two buffers are compared byte for byte. One bit
  flipped on purpose (`D3CHECK_PROBE`) shows that the check sees it.
  Coarse walls are the one exception and must be off for the check.
- **`D3_THALION`**: the whole renderer back to Thalion's routines at once,
  as the way back and to measure Thalion's side in the same build.
- **`FRAME_CLOCK`**: each part of a frame timed on the real machines.
  With it the Falcon 030 measured a cellar frame at 8.08 VBL with our
  renderer against 10.30 with Thalion's.

## In the code

| Routine | File | What it does |
|---|---|---|
| `put_dpoly`, `Wall_columns` | `HULL/D3_WALLS.S` | the walls: Thalion's head, then groups, blocks and pairs (`wc_pair`), the rest point by point |
| `wall_coarse` | `HULL/D3_WALLS.S` | coarse walls while the view moves |
| `Tc_uniform`, `Tc_setup` | `HULL/D3_WALLS.S` | walls from the renderer's form (the ST) |
| `Draw_floor`, `Draw_ceiling`, `Floor_texels`, `fl_cover` | `HULL/D3_FLOOR.S` | floor and ceiling, eight texels in a register, the groups behind walls skipped |
| `draw_zoomshape`, `Zoom_small`, `Zoom_columns`, `Zoom_copy` | `HULL/D3_ZOOM.S` | the objects |
| `Rotate_grid`, `Sort_faces` | `HULL/D3_GEOM.S` | rotation and sort |
| `D3_tex_frame`, `D3_tex_end`, `Tex_make_wall`, `D3_tex_free`, `D3_tex_give` | `HULL/D3_TEX.S` | the forms: tables, making, keeping, giving back |
| `D3_begin`, `D3_frame_end` | `HULL/D3_FRAME.S` | the frame: moving or standing, the check |

[Chapter 7](07-3d.md) is the reference for all of it, [chapter 12](12-3d-measurements.md)
has the measurements, [chapter 13](13-deviations.md) the deviations
D8 to D13 with their ways back.
