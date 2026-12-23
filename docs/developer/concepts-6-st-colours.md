# C6. Thirty-two colours on sixteen registers

![One palette reduced to 16 registers, one set per screen area with Timer B between them, and where the sets come from](st-colours.svg)

## The problem

Thalion's graphics have five planes: every pixel holds a colour number
0–31, and a palette of 32 Amiga colour words says what each number
looks like. The palettes are full. Each of the 49 palettes in
`Palettes.amb` has 26 to 32 different values, and colour 0 is the only
one they all share. The graphics use them: tile sets, portraits and most
combat backgrounds draw with 22 to 32 of the numbers. On top of that,
one screen shows several palettes, one above the other (C2): the
interface palette `Main_pal` over the map's `Current_pal`, with
gradients in between.

The ST has 16 colour registers, four planes and no banks. Its colour
words have three bits per channel, the STE's four. The Falcon's answer
from C2, a bank of 32 registers per palette, needs 256 registers. The ST
has no room for it.

## The idea: reduce the palette, not the picture

The picture data hold no colours, only numbers. Which colour a number
gets is the palette's business. So the ST changes only the palette. For
every palette the library forms:

```
16 replacement colours    -> the ST's 16 colour registers
a table[32]               colour number 0..31 -> register 0..15
```

Where the Falcon adds the bank to Thalion's number, the ST looks the
number up in the table and writes the register into four planes
(`Zeilenfarbe` in `ST_DRAW.S`). Thalion's code notices nothing:
`Screen_depth` stays 5, and the files stay as they are (C1, C3).

The other ways were worse. Converting the graphics in advance to 16
colours goes against reading the original files at run time, and a
picture converted once fits only one palette, while Thalion draws the
same tiles under day, night and fades. One 16-colour palette for the
whole screen would have to carry two palettes of 32 at once.

The picture in C1 ("The same 16 pixels in all three layouts") follows one row of
16 pixels through this table, next to the Amiga's and the Falcon's words.

### How 16 registers are formed

`St_bauen` groups the colours of one palette:

- **Register 0 belongs to colour 0 alone.** Colour 0 is transparent, and
  the masks are formed from the planes of the screen format, so only
  register 0 may mean "nothing here". Another black colour gets a
  register of its own.
- **Thalion's interface ramp, colours 26–31,** is grouped by itself and
  takes at most five registers. Window frames and buttons keep their
  steps of grey, whatever the map beside them holds. In a palette a 3D
  city uses, the sky colour also gets a register of its own (below).
- **The map colours 1–25** share the rest, grouped by k-means: every
  colour to the nearest group, every group to the mean of its colours,
  eight rounds. The start values are taken farthest first: each new one
  is the colour farthest from all chosen so far. So a colour far from all
  others, such as the red of a fire or a crystal, keeps a register of its
  own; the method counts colours, not how many pixels show them.
- Each register takes the mean of its group, rounded to four bits per
  channel on the STE, three on the plain ST.

When Thalion's code reads the screen back (`Get_block` with five planes),
register *r* becomes a **representative**: a colour of its group whose
table entry is *r* again. A saved background, put back, gives the same
registers.

## In time after all: Timer B

C2 put the Falcon's palettes **in space**, side by side in banks. With 16
registers that is impossible, so the ST goes **in time**, as the Amiga's
copper does. Every place of the raster list gets its own set of 16
values. Timer B of the MFP counts screen lines and fires at each border;
`St_raster_int` writes the next area's 16 values into the registers.
That is one interrupt per border and frame: on the map one, in combat
two, in the inventory none, because a border between two equal sets
drops out.

Timer B fires up to two lines early, and the handler waits out the rest, so
the registers change in the border before the first line of the new
area. TOS's own MFP handlers (Timer C, keyboard) are hooked so that they
let Timer B in (`St_tos_vor_an`); a border is never a line late.

With `VARIANT=ST` a Falcon or TT runs the ST's programs in ST low. The
Falcon at VGA shows each line twice, but Timer B counts each pair once,
as at RGB; this is measured. The TT's monitors double every line too;
that its Timer B counts each line twice is assumed, not measured
(`St_zfaktor` in `ST.S`).

### Gradients and the sky

A gradient gives one colour a value of its own in every line (C2). With
one interrupt per border the ST keeps gradients flat. The one exception is the sky of 3D cities: its 72 lines are
cut into `Sky_steps` steps (default 8). Each step is a Timer B record
that rewrites only the sky's register with the mean of its part of
`Current_sky`, and lines hidden by Thalion's horizon picture count for
nothing. For this the sky colour keeps a register of its own in every
palette a 3D city uses; walls drawn in the sky lines would otherwise
change colour with it.

### Fades and light levels

A fade changes the colours, not the groups. The table stays; only the
registers are formed anew from the faded colours (`st_regs_bauen`), so
the tiles already drawn stay right and a fade still ends in black.

In 3D Thalion dims the light level in place: colours 0–15 of
`Current_pal` change, and Thalion resets the raster list. For the
contents that is a new palette. Grouping it anew would cost time, and
until the picture is redrawn the registers would not match the pixels.
`st_blende` therefore takes a new `Current_pal` on the same map with
colours 16–31 unchanged as a fade of the old one. `Drugged_FX` shifts
the registers too (`Drogen_farben`).

The dimming is also why a 3D map's palette is grouped apart: Thalion
dims colours 0–15 and leaves 16–31, but a register shows one value for
all its colours. A map colour that shared a register with the interface
ramp kept the ramp's bright value at night. So on these palettes no
register holds a colour of 1–15 together with one of 16–31: the ramp
26–31 keeps its registers, 16–25 share one around colour 17 (the input
prompt's ink) or join a ramp register, and 1–15 are grouped among
themselves in the registers left.

## Computed in the build: `STPAL.DAT`

`St_bauen` costs about a second on an 8 MHz ST for every new palette: at
every map change, every combat, every event picture. And a computed
result cannot be corrected by hand. So the build does the same
computation for every palette the game puts into a raster list and
writes `STPAL.DAT`: per palette the key (the palette as Thalion has
it), the table and the register values, for the STE and for the plain
ST. The engine loads the file once and looks a palette up there first
(`St_load_palettes`, `St_from_file`). Thalion's colours still come from
`Palettes.amb` at run time; the file is only where the groups were
decided. This is deviation D1 from goal 2 ([chapter 13](13-deviations.md)).

What the build can do and the run time cannot:

- **Weighting.** A palette can be grouped by how many pixels of each
  colour the game shows with it, every colour counting at least N %.
  The worlds need it: Lyramion's sea stays blue instead of grey. A
  combat palette counts its fights, not the bare background: every
  monster group that can fight there, set up as Thalion's combat draws
  it, and the battle effects over the background. So a spell's orange
  keeps a register even where the background has none of it.
- **Contrast search.** Two further methods set the register values of the
  STE and the plain ST by a search in OKLab: the colours the game shows
  most and the neighbours that meet often in its pictures keep their
  difference, and colours that are free to move change register where
  that costs least (`tools/st_contrast.py`).
- **Corrections.** `tools/st_palettes.txt` can give a colour a register
  of its own, cut the registers of the interface ramp, ignore colours
  the pictures never show (they weigh nothing and join the nearest
  register at the end), or set a register's value by hand, separately
  for STE and ST.
- **Combat palettes share tactic's ramp.** The combat picture lies above
  the tactic field, and Timer B switches palettes at the border. A
  window across it (load dialog, options) keeps its colours only if both
  palettes hold the interface ramp alike, so every combat palette takes
  tactic's groups of colours 26–31 in its first registers, with tactic's
  STE and ST values, and no map colour joins them.
- **The palette editor** ([chapter 11](11-tools.md)) shows every palette
  under every method beside pictures from the game, recomputes on every
  click and writes those lines; what it shows is the result of the lines
  it writes. The ST build checks that the editor and the tool compute the
  same.

A 3D map entered in the dark is found through its bright form
(`Backup_pal`, `sff_hell_suchen`) and dimmed from there (`srp_hand`), so
it gets the same groups as at full light. A palette not in the file (a
fade in between, a combat flash, another game version) is still
computed by `St_bauen`. Without `STPAL.DAT` the game runs as before,
only with the pauses.

### Three bits are not four

The STE stores the lowest bit of each channel as bit 3 of its nibble
(`st_ste_wort`); the plain ST reads only the upper three. `STPAL.DAT`
therefore holds a value of its own for the plain ST: the one of its 512
colours nearest in OKLab to the colours the register shows. Per channel
that is the cut STE value; as a whole colour, about one in six of
Thalion's colours has a nearer one. Palettes dimmed or faded at run time
take the cut. Where the channels of a colour differ by one Amiga step,
the plain ST makes that step nothing or two, and no ST colour lies
nearer. Thalion's interface ramp is a warm grey, red and green equal and
blue one step lower, and on the plain ST it turns olive.
The palette editor's button "UI ramp neutral on the ST" writes `st`
lines with grey of the same lightness. The program tells STE from ST by
the cookie `_MCH`.

## The price: drawing through a table

In the screen's own format a copy moves 16 pixels per word. Through the table, every
pixel is taken apart (five bits read, one look-up, four bits written),
which on a 68000 costs several times as much. The ST layer therefore
converts once and keeps the result: a tile cache for the 2D map, a memo
list for rows of window frames, a central cache for large blocks and
zoom steps, colour copies of the 3D graphics. Each holds only for the
set it was built with. The caches are in [chapter 6](06-graphics-and-colour.md),
"Caches on the ST".

## In the code

| Routine | File | What it does |
|---|---|---|
| `St_bauen` | `engine/src/HULL/ST_SETS.S` | one palette into 15 groups plus colour 0: the table, the representatives, the register values |
| `Zeilenfarbe` | `ST_DRAW.S` | the ST's answer where the Falcon adds the bank: colour number → register of the line's set |
| `St_load_palettes`, `St_from_file`, `sff_hell_suchen` | `ST_SETS.S` (`sff_hell_suchen`: `ST_BLITTER.S`) | `STPAL.DAT` read once; a palette looked up, a dimmed 3D palette through its bright form |
| `st_regs_bauen`, `srp_hand` | `ST_SETS.S` | the register values of every area from the current colours; the list for Timer B; values from the file scaled by the fade |
| `St_raster_vbl`, `St_raster_int`, `St_himmel_int` | `ST_TIMING.S` | Timer B: started each frame, the 16 registers at a border, the sky's steps |
| `st_blende` | `ST_LINES.S` | a new 3D light level taken as a fade, not a new palette |
| `St_tos_vor_an` | `ST_TIMING.S` | TOS's MFP handlers let Timer B in |
| `st_ste_wort` | `ST_SETS.S` | `$0RGB` into the STE's colour word |
| `Drogen_farben` | `ST_FADE.S` | `Drugged_FX` on the registers |
| `St_zfaktor` | `engine/src/HULL/ST.S` | Timer B lines per picture line: 1, on the TT 2 |
| `st_palettes.py`, `st_palettes.txt` | `tools/` | `STPAL.DAT` in the build; the corrections per palette |
| `palette_sheet.py`, `st_group.js` | `tools/palette_editor/` | the palette editor |

Easy to get wrong: register 0 must stay colour 0's alone, or
transparent pixels take a colour; a set holds for one place of the
raster list, so the caches hold only for the set they were built with;
how Timer B counts doubled lines only the hardware shows. Reference, with the grouping lines of `st_palettes.txt` in
detail: [chapter 6](06-graphics-and-colour.md), "The ST: 32 colours on
16 registers".
