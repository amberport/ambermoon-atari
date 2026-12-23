# C9. Thirty-two colours in black and white

![A colour's brightness picks a level and the level a pattern of 2×2 dots; how sixteen points lie in 160 bytes a line; where colour numbers become patterns; floor and ceiling as a gradient](mono-patterns.svg)

## The problem

The SM124, Atari's monochrome monitor, shows 640×400 dots in "ST high".
A dot is black or white. There is one plane, there are no colour registers
that could help, and the monitor shows 71 pictures a second instead of 50.

Thalion's graphics hold colour numbers 0–31 in five planes, and what a
number looks like is the palette's business (C6). The colour ST changes the
palette and leaves the numbers alone: number → register, and the hardware
turns the register into a colour. On the SM124 that last step is missing.
Whatever tells a tree from the grass has to be in the dots.

## The idea: a point is a pattern

640×400 is exactly twice 320×200, so every point of the game has 2×2 dots.
Four dots are four bits, the same four bits in which the colour ST holds a
register number. So the mono build keeps the ST's whole model and changes
what the four bits mean:

| | The four bits of a point | Who turns them into light |
|---|---|---|
| colour ST | a register, 0–15 | the hardware, from the palette |
| SM124 | the pattern: top left, top right, bottom left, bottom right | nobody, they are the dots |

`ENGINEMO.TOS` is therefore the ST's program with another table and another
order of the bits. The raster list, one set per screen line, the
caches, `STPAL.DAT` and the 3D renderer stay as they are.
`Screen_depth` stays 5, and Thalion's code notices nothing.

The other way would be to let the colour ST's library draw as usual and
convert the finished screen. That needs a second screen and a comparison to
find what has changed. In a trial of that way on an 8 MHz 68000 the comparison
alone took a third of the time or more, mostly to find that nothing had. A library that
draws the patterns itself knows what it draws.

## From a colour to a pattern

`Mono_set` (`MONO_SETS.S`) runs once whenever the ST's layer makes a set for
a new palette. It works from the Amiga colours, not from the ST's 16
registers.

1. **Brightness.** 3R + 6G + B of the Amiga word, 0 to 150.
2. **Stretch.** Many palettes are dark, and five levels are few. The
   brightness is scaled so that the brightest of colours 1–25 reaches 150,
   by at most 2 (`mono_strecken`). The 2D maps hardly change (1.06 to 1.08),
   the palettes of 3D maps take 1.12 to 1.38, the darkest event pictures and
   combat backgrounds the full 2.
3. **Level.** Below 30 black, below 55 one dot of four, below 90 two, below
   115 three, from there white (`mono_level`).
4. **Pattern.** Two dots can lie as a chequer, as rows or as columns, and
   that is where a rest of the hue survives: a grey (R, G and B less than 6
   apart) takes the chequer, a colour with red the largest takes rows, any
   other columns. The colours of one level take its patterns in turn, in the
   order of their brightness, so that neighbours differ even where their
   level is the same.

An example: a middle grey `$888` has 24 + 48 + 8 = 80. Not stretched, that is
two dots, and without a hue a chequer: pattern 9 (top left and bottom
right), or 6 for the next grey of that level.

### Four exceptions

- **The interface ramp, colours 26–31,** takes fixed patterns: black, one
  dot, two chequers, three dots, white. Thalion tints the ramp a little
  for each map. In colour that is a tint; here it could move a
  colour over a bound, and the window frames would change from screen to
  screen. The rule holds where all six are within 16 of `Main_pal`'s
  brightness. Some palettes of full pictures use 26–31 for something else
  and keep the computed patterns.
- **The sky of a 3D city** keeps a pattern no other colour of the palette
  takes, and it is not stretched. Thalion plots a star only where reading
  the point back gives the sky's colour.
- **The mouse pointer** has patterns of its own, the same under every
  palette: a black outline, a bright body.
- **By hand.** A line `<palette> pattern <colour> <pattern>` in
  `tools/mono_patterns.txt` replaces the computed pattern of one colour. The
  build writes the lines behind the entries of `STPAL.DAT`; they hold for
  the palette at full light. The file is there for corrections and holds no
  active line now.

## Values: why black is not transparent

Colour 0 means "nothing here", and the library finds it by looking for
four zero bits. But a dark brown is black on the SM124 too, and
its pattern is also 0000. If the pattern were all the library kept, every
dark outline would become a hole.

So there is a step between colour and pattern, a **value** 0–15, in the
place the register has on the colour ST:

```
ST_TAB[32]      colour number 0..31 -> value 0..15     (value 0: colour 0 only)
ST_MUSTER[16]   value -> pattern of 2x2 dots
ST_TAB2[32]     colour number -> the pattern's bits, spread for the drawing loop
```

Each different pattern gets one value, black one of its own. Where a
result is only dots, the mask has to come from elsewhere: the tile cache
keeps it beside the tile, `Mono_pm2_direct` forms it from Thalion's
planes, the combat zoom from the colour number.

If a palette wants all 16 patterns, the 15 values do not
suffice; the last pattern then shares the value of one with the nearest
number of dots (`mono_naechster`), never the sky's.

**Reading the screen back** goes the other way. `Get_block` and `Get_pixel`
find a pattern, and `ST_REP` holds a colour for each one. Saved and put back, a
background shows the same dots. What it cannot give back is a black that
is not colour 0. On the screen nobody sees that. It would be seen where
Thalion draws off the screen, reads the result back and uses it as a masked
picture: the item that hangs on the mouse pointer would lose its black
outline. On such an auxiliary screen the lines take a set whose patterns
are the values themselves (`mono_hilfs_satz`); every value comes back, and
that nonsense picture is never shown.

## The same 160 bytes

A line of the game has 160 bytes on the colour ST: 20 groups of 16 points,
four words each. The mono screen needs two rows of 80 bytes for it, again 160.
So `Bytes_per_line`, the auxiliary screens and all sizes Thalion's code
computes stay right. Only the order within the line differs (`ST_LIB.S`,
"The screen layout"):

| | Colour ST | SM124 |
|---|---|---|
| group g of a line | 8 bytes at line + 8g | a long at line + 4g and one at line + 80 + 4g |
| point i of the group | bit 15−i of four words | bits 31−2i and 30−2i of both longs |

The two longs of a group are 80 bytes apart instead of 4 (`ST_HALB`), and the
next group follows after 4 bytes instead of 8 (`ST_SCHRITT`). With these
two constants many loops of the ST serve both screens. Filling 16 points with
one pattern shows the order best:

<!-- excerpt engine/src/HULL/MONO_DRAW.S Mono_fuellung 17 -->
```
Mono_fuellung:
        moveq   #0,d4
        btst    #0,d1
        beq.b   mfu_1
        move.l  #$AAAAAAAA,d4
mfu_1:  btst    #1,d1
        beq.b   mfu_2
        or.l    #$55555555,d4
mfu_2:  moveq   #0,d5
        btst    #2,d1
        beq.b   mfu_3
        move.l  #$AAAAAAAA,d5
mfu_3:  btst    #3,d1
        beq.b   mfu_4
        or.l    #$55555555,d5
mfu_4:  rts
Mono_zeile_amiga:
```

`$AAAAAAAA` are all left dots of a row, `$55555555` all right ones; `d4`
goes to the upper row, `d5` to the lower. A mask of 16 points gets both
dots of a point from a table of 256 words (`mono_maske`).

## Where the conversion happens

As on the colour ST, the rule is: convert once, keep the result, copy it.
What is kept is already in the order of the screen, or one step from it.

| What is drawn | Converted | By | Kept as |
|---|---|---|---|
| a palette | when its set is made | `Mono_set` | the tables of the set |
| tiles of the 2D map | on the first use | `St_kachel` → `St_block` | tile cache, layout of the screen, mask beside it |
| large blocks, items, portraits | on the first use | `St_block_cache` → `St_block` | central cache, layout of the screen; what does not fit goes through `Mono_zeile_amiga`, a line at a time |
| boxes, window fills | per run of lines with one set | `Box_fuellen`, `St_cpu_box` | not kept |
| text | once a call | `Zeilenfarbe`, then `Mono_line_flush` | not kept: the letter's bits as a mask, one fill |
| silhouettes (automap, inventory) | once a line | `Zeilenfarbe`, then `Mono_silhouette` | not kept |
| the mouse pointer | when the pointer or the screen areas change | `St_zeiger_bilder` | one image per screen area |
| 3D walls and objects | when first seen | `sab_block_faerben`; the wall forms by `Tex_wall_form` | colour copies and wall forms, the pattern as four planes |
| 3D floor, ceiling, sky | when light, palette or map change | `mfl_bauen` | a longword per row |
| the 3D view | every frame | `St_abschrift_zeigen` | – |
| monsters and spells | point by point while shrinking | the loops of `COMBAT_ST.S` | shape cache, the pattern as four planes |

Two of them convert in two steps, and for the same reason: the code before
the last step is shared with the colour ST. The 3D renderer writes four
bytes per eight points, one for each plane, and the combat zoom collects
four words per 16 points. Neither cares what the bits mean, so on the
SM124 they carry the pattern: plane 0 all top left dots, plane 1 top
right, 2 bottom left, 3 bottom right. Only the output puts them
in order. Two bytes, eight left dots and eight right ones, become the 16
dots of a row by one look into a table of 65,536 words (`mono_paar`).
That costs 128 KB and makes four looks for a group of 16 points.

The library's own routines that know the order of the screen exist twice.
`LIBRARY.S` clips, computes the address and then says `LAYOUT_LEAF
Mono_line_flush`: on the SM124 that is a jump to the mono form in
`MONO_LEAVES.S`, on every other machine it is nothing at all. There are
sixteen such leaves.

### Black walls that cover

The 3D renderer takes four zero bits as see-through, and in its buffer there
is no value beside the pattern. A black joint in a column would show the wall
behind it. So black gets a code there: only the **top right** dot
(`MONO_COVER`). The output's table for the upper row (`mono_paar_o`) shows
a right dot only beside a left one, so this code comes out black. Colours whose
own pattern has the right dot alone in the upper row take the same shape
turned over (`sab_mono_karte`).

## Floor, ceiling and sky

Thalion fills the 3D view with one colour above the horizon and one below.
A texture for them needs a 68020 ([C4](concepts-4-3d-fast-paths.md)). In
colour that is a plain brown floor. In five levels it is mostly black, and in
a town by day sky and floor can come out with the same columns.

A large even area is where a finer method pays. `MONO_FLOOR.S`
fills the rows once more, each with a light of its own. The method is
**ordered dithering**: a matrix of 8×8 thresholds lies over the
screen, and a dot is white where the threshold is below the light of its
row. That gives 65 levels instead of 5.

- **Floor:** its colour, 0.4 of it at the horizon and 1.2 at the viewer's
  feet; **ceiling:** 0.3 at the horizon, 1.5 at the top. Both have a least
  light, and it falls with the brightest of colours 1–15, the ones Thalion
  dims: in the dark the floor goes black too.
- **Sky:** Thalion has a colour for each of its rows (`Current_sky`), which
  the Amiga's copper shows. Here each row takes its brightness from it.

It is cheap because eight points are 16 dots wide, twice the matrix: a row is
one longword, repeated 18 times. The 144 longwords are only computed when
palette, sky or horizon change.

It needs no change in Thalion's code and none in the renderer. After its
fill, Thalion's code asks for the pointer to the horizon picture or the map
data, before the first wall. The library answers such calls
(`Claim_pointer`), and `Mono_fl_claim` fills the rows on the way. This holds
for frames drawn from the colour copies; when memory is too short for them,
the areas stay flat. A star still finds the sky: `Get_pixel` compares the
point with what its row was filled with (`mono_fl_farbe`).

The walls keep their 2×2 patterns. They carry the drawing, and an 8×8
matrix would lay the same grey over the joints of a wall that a fixed
pattern per colour keeps apart.

## What is missing, and what it costs

- **Fades are cuts.** `Set_fade` changes palettes, not points. It takes its
  time as on the colour ST, but there is nothing to see: the old picture
  stands until the new one is drawn. The colours of `Drugged_FX` do not show
  either.
- **A light level reached inside a 3D map** changes the floor, the ceiling
  and the sky at once, the walls and objects not. The ST's layer takes the
  dimmed palette as a fade of the old one and keeps its set
  (`st_blende`), which is right where the registers follow. The patterns stay
  those of the light at which the set was made.
- **No blitter.** The ST's blitter fill has no mono form; boxes are filled
  by the processor (`St_cpu_box`).
- **The clock.** 71 pictures a second would make everything run too fast.
  `Tick50_due` in `LIBRARY.S` measures the rate at start and lets
  Thalion's VBL work run only 50 times a second.
- **Speed.** Measured in Hatari on an STE with 8 MHz, standing: the
  2D map 10.1 frames a second, the colour ST 9.9; the 3D view of Spannenberg 5.0
  against 5.5. The difference in 3D is the output: a copy in colour, table
  looks here.
- **Memory.** The two pair tables take 256 KB; a tile takes 224 bytes
  instead of 192, because its masks have two bits a point.

## Fantasy intro, intro and extro

The three programs only play, so their pictures can be prepared in the
build. There is time for a better method then, and pictures without
interaction may look different from the game:

- **Still pictures** are hatched by material (`tools/mono_hatch.py`): blue,
  such as water and sky, takes level lines, green upright ones, everything
  else a chequer. The brightness is sharpened a little first, so that edges
  survive the five levels.
- **What moves** has a black rim that keeps it readable over any hatching.
  Text, dust and sparks are solid white; the fairy is shaded by error
  diffusion.
- **What grows** (sun, planets, the logos of the intro) is converted while it
  is drawn, with a 4×4 matrix fixed to the screen. So the pattern stands still
  while the picture grows.
- **Fades exist here.** A mask leaves out cells of 2×2 dots, in 16 steps. The
  game has none.

They show 200 of Thalion's lines, as the colour ST's do with
`LOWER_BORDER=CLOSED`. More in [chapter 10](10-amiga-layer.md).

## In the code

| Routine | File | What it does |
|---|---|---|
| `Mono_set`, `mono_patterns`, `mono_level`, `mono_strecken` | `engine/src/HULL/MONO_SETS.S` | a palette's 32 colours into values and patterns; called at the end of `St_bauen` and `St_from_file` |
| `mono_hand` | `MONO_SETS.S` | the hand patterns behind the entries of `STPAL.DAT` |
| `mono_hilfs_satz` | `MONO_SETS.S` | the set for auxiliary screens that are read back |
| `Mono_init` | `MONO_DRAW.S` | the tables, once at start: `mono_doppel`, `mono_halb`, `mono_paar`, `mono_paar_o` |
| `mono_maske`, `Mono_fuellung`, `Mono_zeile_amiga`, `Mono_pm2_direct` | `MONO_DRAW.S` | masks, fills, a line of Thalion's data, masked blocks at any X |
| `mono_entflechten` | `MONO_DRAW.S` | the way back: a line of the screen as four planes, for `Get_block` |
| `Mono_line_flush`, `Mono_silhouette`, `Mono_zeiger_zeichnen` … | `MONO_LEAVES.S` | the sixteen leaves of `LAYOUT_LEAF` (`vorspann.i`) |
| `Mono_fl_claim`, `mfl_bauen`, `mono_fl_farbe` | `MONO_FLOOR.S` | floor, ceiling and sky |
| `sab_mono_karte`, `St_abschrift_zeigen` | `ST_COPIES.S` | the patterns in the 3D buffer, and its output |
| `mono_zoom_group`, `zkr_mono` | `COMBAT_ST.S` | the combat zoom's output, from the loops and from the shape cache |
| `mono_patterns.py`, `mono_patterns.txt` | `tools/` | the hand patterns in the build |
| `mono_hatch.py`, `fantasy_mo_data.py`, `intro_mo_data.py`, `extro_mo_data.py` | `tools/` | the pictures of the three programs |

Easy to get wrong: a mask made from the dots takes black for transparent;
a group's second long is 80 bytes away, not 4, so an address computed with
`TROW` instead of `SCREEN_GROUP` lands in the wrong place; and a value is
not a pattern, `ST_TAB` alone gives the value.

The shorter descriptions: [chapter 2](02-architecture.md), "The SM124", and
[chapter 5](05-our-layer.md). What of it departs from the project's goals:
[chapter 13](13-deviations.md), D1 and D3.
