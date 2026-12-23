# W1. One tile of the 2D map

![One tile, from the file to the screen](walk-tile.svg)

This walkthrough follows one place of a real map through every layer: from
the packed game file to the screen of the Falcon and of the ST. It names
each routine in the order in which it runs. The reasons behind the design
are in C1 (planes), C2 (colour banks), C6 (the ST's colours) and C7 (what is
drawn when); here they are only pointed at.

**The example** is place 14/2 of map 258, Spannenberg, in the game files of
1.07. The map says two numbers there: **underlay 62**, a piece of ground
or wall that fills the square, and **overlay 654**, drawn onto it with
holes. The party stands three places below, on 14/5.

## 1. Once per map: the graphics come into memory

`C2_ModInit`, the entry of the city module, calls Thalion's
`Load_2D_map_data` (`MAP/2D_MAP.S`). The map's header names the tile set, 4
in Spannenberg, and Thalion asks for two files with it:

| Call | File | Entry 4 becomes |
|---|---|---|
| `Load_subfile` with `Icon_data_file` | `Icon_data.amb` | `Icondata_handle`: 2 500 records of 8 bytes, one per icon |
| `Load_subfile` with `Icon_gfx_file` | `2Icon_gfx.amb` | `Icongfx_handle`: 190 720 bytes, the pictures |

Thalion's code only says "icon graphics, 4". Our `Load_subfile`
(`FILES_SUP.S`) does the rest:

1. `Mem_suchen`: is the entry still in memory from a visit before? Then
   its handle goes back at once and nothing below happens.
2. `Teildatei_waehlen`: the tile graphics are split over three files; for
   the maps 257 to 299 it is `2Icon_gfx.amb`.
3. `Eintrag_lesen`: the lengths in the head say that entry 4 starts behind
   entry 3 and is 111 460 bytes long. Only these bytes are read.
4. `JH_decrypt` with key 4, the entry's number, behind the pack head.
5. `Packkopf_aufloesen`: unpacked to 190 720 bytes in a block of its own.

What now lies in memory is what the Amiga would have: 1 192 pictures, 160
bytes each. A picture is 16 lines of five words, one word per plane.
Nothing has been converted, and nothing has been prepared for the screen.

An **icon record** is a long word of status bits, the number of its first
picture, how many pictures it has, and its colour on the small map:

| | bits | first picture | pictures |
|---|---|---|---|
| icon 62 | `$80004000` | 62 | 1 |
| icon 654 | `$80004004` | 636 | 4 |

So icon numbers and picture numbers are two different things: icon 654 is
animated and owns the pictures 636 to 639.

## 2. Every frame: Thalion's loop finds the picture

The main loop calls `Update_display`, that calls the module's `DisUpd`,
`C2_DisUpd`. It copies the part of the map around the party into two
buffers of 11 × 9 places, `Underlay_buffer` and `Overlay_buffer`, and calls
`Display_2D_map`.

**Where on the screen?** The window has its corner at (16, 49), and the
party stands in the middle, column 5 and row 4, counted from 0. With the
party on 14/5 the window starts at place 9/1. Our place 14/2 is therefore
column 5, row 1:

```
x = 16 + 5 × 16 = 96        y = 49 + 1 × 16 = 65
```

**Which picture?** For every place the loop calls `Display_2D_underlay`
and, if the overlay is not 0 and not flagged "in the sky",
`Display_2D_overlay`. Both ask `Get_icon_frame_address`:

- Icon 62 has one picture: `a0` = block + 61 × 160.
- Icon 654 has four. Its bits say "circle" (0, 1, 2, 3, 0, …; the other
  kind swings back and forth) and not "random", so the current frame is read
  from `Circle_anim`, in the entry for animations of four pictures. All
  icons of this kind move in step, because they read the same counter.
  In a city it goes on by one in every fourth frame drawn. `a0` = block +
  (636 + counter − 1) × 160.

Then Thalion calls the library, twice for this place:

| Name | a0 | d0, d1 | d4 | d5 |
|---|---|---|---|---|
| `Put_unmasked_icon` | picture 62 | 96, 65 | 0 | 5 |
| `Put_masked_icon` | picture 636 to 639 | 96, 65 | 0 | 5 |

`d5` = 5 says "the source has five planes", `d4` is the colour offset for
graphics with fewer (C1). This is the border: everything above is
Thalion's code, everything below is ours.

## 3. The Falcon: widened once, then copied

`Put_unmasked_icon` (`LIBRARY.S`) hands a tile to the same body as every
unmasked block, as one block wide and 16 lines high, without clipping, as
the original does. It computes the address on the back screen and calls the
machine part, `Pub_zeilen` (`FALCON_LIB.S`). One block, 16 lines, five
planes: this is a tile, and tiles have a fast way.

**The colour bank.** `Farbbank_spanne` answers for line 65: the map's
raster list has a palette from line 0 and another from line 37. The second
place of a list is bank 0, and it holds to the bottom. So the
whole tile has one bank. (If a border ran through it, the tile would be
drawn line by line instead.)

**The cache.** `Kachel_holen` computes a slot from the address and the
bank and looks at what lies there. The entry holds if address, colour and
number of planes agree **and** all 160 bytes of the source are the same as
when it was made:

<!-- excerpt engine/src/HULL/FALCON_LIB.S kh_vgl 3 -->
```
kh_vgl: cmpm.l  (a1)+,(a2)+
        dbne    d0,kh_vgl
        beq.b   kh_da
```

The comparison is needed because an address says nothing about the
content: on the next map another tile set may lie there.

On a miss the entry is made. Per line: the mask is the OR of the five
plane words; planes 0 to 4 are copied; planes 5 to 7 carry the bank, that
is the mask where the bank has a 1 and 0 where it has a 0. In bank 0 they
stay empty:

<!-- excerpt engine/src/HULL/FALCON_LIB.S kh_pl 15 -->
```
kh_pl:  cmp.w   d5,d1
        bcc.b   kh_hoch
        move.w  (a0)+,(a2)+
        bra.b   kh_weiter
kh_hoch:
        btst    d1,d4
        beq.b   kh_null
        move.w  d2,(a2)+
        bra.b   kh_weiter
kh_null:
        clr.w   (a2)+
kh_weiter:
        addq.w  #1,d1
        cmp.w   #PLANES,d1
        blo.b   kh_pl
```

**The copy.** What remains for every later frame is 16 lines of 16 bytes:

<!-- excerpt engine/src/HULL/FALCON_LIB.S pub_kachel 7 -->
```
pub_kachel:
        move.l  (a3)+,(a1)+
        move.l  (a3)+,(a1)+
        move.l  (a3)+,(a1)+
        move.l  (a3)+,(a1)
        lea     SCRROW-12(a1),a1
        dbf     d7,pub_kachel
```

**The overlay** takes the same way through `Masked_icon`: the same cache,
the same kind of entry. Only the last step differs, because the ground must
show through the holes. Half of the 256 points of picture 636 are colour 0;
there the mask is 0 and the screen keeps what the underlay just wrote:

```
screen = (screen and not mask) or picture
```

**The afterwork.** At the end of every block routine
`Bloecke_nacharbeiten` asks whether the block touches lines with a colour
gradient (`R_range`, chapter 6). The map's list has one in the lines 1 to 35,
behind the portraits. Lines 65 to 80 are below it, so nothing happens.

The TT draws the same way; its screen has the Falcon's eight planes.

## 4. The ST: two tiles become one

`Put_unmasked_icon` first jumps to the machine part, `Unmasked_icon`. The
Falcon's version jumps straight back; the ST's (`ST_BLOCKS.S`) takes over
exactly the case of the map: up to five planes, fully on the screen, one
colour table over all 16 lines.

**The colour table** replaces the bank. For every line the library knows
which table is in force, the one that says for each of Thalion's 32 colours
which of the 16 registers comes closest (C6). If the first and the last
line of the tile agree, one table does for the tile.

**The cache** is `St_kachel`, with the same number of entries and another
rule for "still valid". A full comparison costs too much at 8 MHz.
Instead the library counts everything that can bring graphics into memory:
allocating, loading, unpacking, saving a background
(`Data_change_count`). An entry holds only under the count it was made
with. Walking over a map changes nothing in that count; entering another
map does. The key also holds the table and its build number, because the
same picture in other colours is another entry.

On a miss the 16 lines go through the table: five bits in, four bits out.
The mask is kept with them.

**The pair.** Thalion draws the underlay, and right after it the overlay
onto the same place. So the underlay would be written only to be mixed over
at once. The library avoids that:

1. `Unmasked_icon` sees by its return address that it was called from
   Thalion's map loop. It reads, as Thalion's loop will do next, the
   overlay number of this place and its status bits. An overlay follows, so
   nothing is written; only the place and the tile are remembered.
2. `Masked_icon` comes next with the overlay, for the same place in the
   same frame. `st_paar` looks for the pair of these two tiles. If it is not
   there, it is mixed once, in memory:

<!-- excerpt engine/src/HULL/ST_BLITTER.S spa_zeile 13 -->
```
spa_zeile:
        IFD     ZIEL_MONO
        move.l  (a2)+,d6
        ELSE
        move.w  (a2)+,d6
        move.w  d6,d0
        swap    d6
        move.w  d0,d6
        ENDC
        move.l  (a1)+,d0
        and.l   d6,d0
        or.l    (a3)+,d0
        move.l  d0,(a0)+
```

3. The finished pair is copied, 16 lines of 8 bytes. Four pictures of the
   animation make four pairs, and after one round all are there.

If anything is different from what was expected (another caller, another
frame, an entry just rebuilt), the underlay that was held back is written
first and the overlay is mixed onto the screen, as on the Falcon. The
picture is the same either way.

## 5. At the swap: the player sees it

Everything so far went into the back screen. When `Display_2D_map` has
drawn all 99 places, the persons, the party and what is in the sky, and the
rest of the module's display is up to date, the main loop calls
`Switch_screens`. Its core, `Schirmwechsel` (`LIBRARY.S`):

1. draws the mouse pointer, and an item being dragged, into the back screen;
2. exchanges `Off_screen` and `Schirm_vorn` and writes the new address
   into the video hardware (`Anzeige_setzen`);
3. waits for the next VBL, so that nothing is drawn into the screen still
   being shown;
4. takes pointer and item out of the new back screen again.

The colours were set long before, when the map was faded in: the map's
palette lies in the Falcon's bank 0; on the ST the 16 registers of the
lower area are set by an interrupt in line 37 of every picture.

In the next frame everything from section 2 on happens again, for all 99
places, even if nobody has moved. That is why the caches are there.

## What it costs

On an STE at 8 MHz, with the caches filled, the underlays and ground
overlays of a whole window take about 415 000 cycles, 2.6 VBL. The table in
C7 shows what else a frame needs.

| Work | How often | Falcon | ST |
|---|---|---|---|
| read, decrypt, unpack | once per map | the same on both | |
| widen or recolour a picture | once per picture and colour, while its slot is not taken by another | 5 → 8 planes | 5 → 4 planes |
| check the entry | every frame | 160 bytes compared | six fields compared |
| write to the screen | every frame | 256 bytes, plus 256 read and written for the overlay | 128 bytes for both |

## Try it

- **The way back:** a build with `-DNO_TILEPAIRS` draws both tiles on the
  ST one after the other; the picture must be the same.
- **See the layers:** the pictures in C7 show the map window after each
  step of `Display_2D_map`.

## In the code

| Step | Routine | File |
|---|---|---|
| load | `Load_2D_map_data` → `Load_subfile` | Thalion's `MAP/2D_MAP.S` → `engine/src/HULL/FILES_SUP.S` |
| loop | `C2_DisUpd`, `Display_2D_map`, `Get_icon_frame_address` | Thalion's `MAP/2D_CITY.S`, `MAP/2D_MAP.S` |
| entry | `Put_unmasked_icon`, `Put_masked_icon` | `engine/src/HULL/LIBRARY.S` |
| Falcon, TT | `Pub_zeilen`, `Masked_icon`, `Kachel_holen` | `engine/src/HULL/FALCON_LIB.S` |
| ST | `Unmasked_icon`, `Masked_icon`, `St_kachel`; `st_paar` | `engine/src/HULL/ST_BLOCKS.S`; `ST_BLITTER.S` |
| colour | `Farbbank_spanne`; `St_zeilen_pruefen` on the ST | `LIBRARY.S`; `ST_LINES.S` |
| swap | `Switch_screens`, `Schirmwechsel`, `Anzeige_setzen` | `LIBRARY.S` |
