# 12. 3D measurements: Amiga, ST and Falcon

![VBL per frame at the same place on each machine](3d-measurements.svg)

This chapter collects what was measured in 3D on the A500, the STE, the
Falcon 030 and the CT60. It is the evidence behind the speed deviations of
[chapter 13](13-deviations.md) (D8, D9, D10, D12, D13): what a frame
costs, where the time goes on each machine, and what each deviation
gained.

All figures are **VBL per frame** (fewer is faster; 50 Hz, so 1 VBL =
20 ms) or **cycles per frame** (Hatari's profiler). On the STE at 8 MHz one
VBL is 160 k cycles.

## How it is measured

The steps for a measurement of your own: [H3](howto-3-measuring.md).

| Method | Machine | What it gives | Limit |
|---|---|---|---|
| Hatari profiler (`profile on`, `profile cycles`) | STE, Falcon build | cycles per routine, callers, inclusive cycles; the frame count from the calls of `Schirmwechsel`/`Switch_screens` | **Falcon: the bus is missing.** Hatari's 68030 is too fast on every memory access (below). On the STE it agrees with the hardware |
| bar `ZEIGERTAKT` | hardware, both | VBLs per frame, top left, read by eye | whole VBL only; 10 against 11 is narrow |
| frame clock `FRAME_CLOCK` | hardware, every engine | a text file at exit, named after the program: per window of 10 s the VBL per frame, the work per frame, the own time of each section in Timer C steps of 26 µs (767 a VBL at 50 Hz), and each frame's time in whole VBL with a histogram; also 2D and the VBL in its parts. `FC_LIGHT` stamps only frame, waiting and VBL | the stamps cost about 2 %; only the bound routines are split out, everything else is the caller's own part |
| PC sampling (a measuring build, since replaced by the frame clock) | hardware, Falcon | where MFP Timer A found the PC, about 505 times a second | a sample, not a count |
| FS-UAE debugger | A500 | VBLs per frame from a breakpoint on Thalion's `Wait_VBL` of `AM2_BLIT` with the CIA-A clock; 4000 PC samples for the shares | the Amiga has no frame clock of ours |
| benchmark loops | hardware, Falcon 030 and CT60 | cycles per pixel of test loops | test loops, not the game |

**Hatari and the real Falcon.** The same frame takes the hardware Falcon
1.94 times as long as Hatari's Falcon (cellar view A). The benchmark loops
showed the same: pure arithmetic equal, memory 1.42 to 1.65 times slower
on the hardware. Ratios measured in Hatari's Falcon are therefore wrong
where a change saves memory accesses: D8 is equal to Thalion's loop in
Hatari (317 k each) and 1 VBL faster on the hardware; D9 halves floor and
ceiling in Hatari and saves 12 to 15 % on the hardware. VBL counts of
Hatari's Falcon (VGA, 60 Hz) and the hardware (RGB, 50 Hz) cannot be
compared directly.

**Hatari and the real STE agree.** The frame clock on the STE gave the
same sections as the profile within a few k cycles (`put_dpoly` 720 k
against 729 k, `draw_zoomshape` 346 k against 350 k).

## The places

| Name | Where |
|---|---|
| **cellar A** | Grandfather's cellar, map 259, 10/9 facing west: a pillar close by (an object), walls behind |
| **cellar E** | map 259, 14/9 facing south: almost nothing in view |
| views B, C, D, F, G and the well | map 259 in Hatari: B (10/11 W) and C (10/14 W) a pillar close by, F (6/10 N) objects at middle distance, the well (10/9 S), D (14/11 N) far objects, G (16/11 N) right at a wall |
| Spannenberg | a 3D town |

The places are save games written with `tools/set_save_game.py`. The
same files load on the Falcon, the ST and the Amiga 1.07 unchanged, so all
four machines were measured at the same place. The hardware figures ran
1.07 en, the early Hatari profiles 1.20 de; within one table the build is
the same unless a row says otherwise.

## The machines side by side

VBL per frame on the hardware (A500 in FS-UAE, cycle exact), means over
about 40 s. The STE and Falcon columns are builds with D8, D12 and D13,
without D9; two runs on different days are given as two figures:

| Place | A500 | STE 8 MHz | Falcon 030, Thalion's floor | Falcon 030, floor and ceiling off | CT60 |
|---|---|---|---|---|---|
| cellar A standing | 12.7 (12 or 13) | 11.8; mostly 12 | 8.15; 9.0 | 5.2 | 1 (work 0.74) |
| cellar A turning | 11.1 | 10.6; 10.7 | 8.0; 8.6 | 5.0 | 1 |
| cellar E standing | 9.2 | 8.9 | 7.2; 8.0 | 4.85 | 1 (work 0.55) |
| 3D walking | not measured | 12.7, from 8 to 18, often 14 to 17 | 8.47 cellar, 8.52 Spannenberg (with D9); 7.32 Spannenberg with the faster sky output | – | – |
| 2D walking (Grandfather's house) | 5.1 | 5.3 (Hatari STE) | – | – | – |

What follows from it:

- **The STE is as fast as the A500 on average,** 3 to 7 % faster in 3D,
  equal in 2D.
- **Walking is where the STE falls behind.** Standing and turning, the
  frames are as even on the STE as on the A500: they drift by 1 to 2 VBL
  with the view, they do not jump. Walking, a wall close to the camera
  fills most of the view: the STE's wall loop takes 5421 Timer C steps a
  frame against 3142 standing, though it draws 1 or 2 walls instead of 3
  to 5; the wall share rises from about 39 % to 55 %. On the A500 walking
  was not measured.
- **The Falcon 030 is 30 to 40 % faster than the A500** with Thalion's
  textured floor and ceiling, which the A500 does not draw (Thalion draws
  them only with `CPU_68020_plus`). Without them the 030 needs about 5 VBL.
- **The CT60 draws every frame in 1 VBL,** floor and ceiling included.
- The Falcon's two runs differ by 0.8 VBL standing at cellar A (8.15
  against 9.0) with the same kind of build; the cause is not known.

## Why Thalion's loops cost more here

The tables below compare Thalion's routines with ours on machines Thalion
did not write them for. Where Thalion's loop takes longer, the reason is
the machine it runs on, not how Thalion wrote it:

- **The library version.** The 3D routines of `AM2_CPU` are the processor
  versions behind `Blitter_or_CPU`. Their loader asks for fast RAM for
  walls and objects, so they are written for Amigas with fast RAM. The
  A500 draws through `AM2_BLIT`, with the blitter (below, "A500"). The ST
  and the Falcon have no Amiga blitter, so both run the processor
  versions, and the ST runs them on a 68000 at 8 MHz.
- **The Falcon's memory.** On the hardware, pure arithmetic runs as fast
  as in Hatari, but memory accesses take 1.42 to 1.65 times as long
  (above, "Hatari and the real Falcon"). Thalion's floor loop takes 62
  cycles a pixel on the hardware against 15 in Hatari. A loop that goes
  to memory often loses the most on this machine.
- **The floor loop and the data cache.** Thalion writes each texel as a
  byte into a line, reads it back and converts four bytes at a time
  through a 64 KB table into the 3D buffer. The 68030's data cache holds
  256 bytes, so nearly every look-up in the table goes to memory. This
  conversion is part of Thalion's design and runs on the Amiga too.
- **Read-modify-write.** Thalion's wall loop reads and writes the 3D
  buffer twice for each point.

Our deviations keep Thalion's arithmetic and save memory accesses: D8 and
D9 gather the points of a longword of the 3D buffer in a register and
write it once. Hatari barely shows this gain, but the hardware does.

**What our layer adds.** Some parts of a frame come from our layer, not
from Thalion's code:

- `Show_MOVEP_screen`, which writes the 3D buffer onto our 8-plane screen
  with the bank planes and the gradients: 0.67 of 8.08 VBL on the Falcon
  030 at cellar A, and on the STE 104 k of 1,863 k cycles. Thalion's
  Amiga library has the same step under the same name.
- The VBL interrupt, 1.06 VBL on the Falcon, mostly from handing the
  mixed music to the DSP. On the Amiga the sound chip plays Thalion's
  samples itself.
- The mouse pointer, which is drawn into the picture
  ([chapter 6](06-graphics-and-colour.md)). On the Amiga it is a hardware
  sprite.
- In 2D, widening Thalion's five planes to eight while drawing, with the
  colour bank of each line ([chapter 6](06-graphics-and-colour.md)). In
  3D nothing is converted while Thalion's rasterisers draw. They write
  the 3D buffer in Thalion's own format, as on the Amiga.

## Where a frame's time goes

### STE

Hatari STE, 8 MHz, EmuTOS 1.4, cycle exact, 1.20 de, 1000 VBL standing.
Cycles per frame, inclusive; the rows do not add up exactly, because
interrupts run inside the other parts:

| Part | cellar A | cellar E | Whose |
|---|---|---|---|
| **the frame** | **1,863 k (11.63 VBL)** | **1,418 k (8.85 VBL)** | |
| walls, the D8 column loops | 647 k | 591 k | ours (`D3_WALLS.S`) |
| `put_dpoly` beyond D8: edges and set-up | 82 k | 78 k | `AM2_CPU` |
| objects, `draw_zoomshape` | 350 k | 47 k | `AM2_CPU` with D12 |
| of it: the enlarged object's rows after D12's step | 156 k | 3 k | `AM2_CPU` |
| of it: D12's `Zoom_columns` | 53 k | 0 | ours |
| `Get_faces`, `Rotate_points`, the rest of `Draw_faces`, `Insert_NPCs` | 262 k | 214 k | Thalion |
| sort (D13) | 40 k | 24 k | ours |
| `Show_MOVEP_screen` (the copy to the screen) | 104 k | 103 k | ours (`ST_LIB.S`) |
| `Switch_screens` (83 k of it waiting) | 136 k | 134 k | ours (`LIBRARY.S`) |
| `M3_DisUpd`'s own part: erasing floor and ceiling, camera, stars | 97 k | 97 k | Thalion and ours |
| `Display_spells` (45 k of it `Box_fuellen`) | 54 k | 56 k | Thalion, ours |
| `NPC_manager_3D` | 53 k | 51 k | Thalion |
| YM player, TOS, VBL and Timer B handlers | about 144 k | about 111 k | Big Alec, TOS, ours |

Since then D12's mask-and-copy loop and the renderer's wall forms have
replaced parts of the `AM2_CPU` rows (chapter 7; figures below).

The real STE (cellar A standing, own time per frame): `put_dpoly`
90.2 ms, `draw_zoomshape` 43.4, `Draw_faces` 14.7, `M3_DisUpd` 13.4,
`Show_MOVEP_screen` 13.0, waiting 12.3, `Get_faces` 11.9, `Display_spells`
7.0, `NPC_manager_3D` 6.7, `Rotate_points` 6.3, `Switch_screens` 4.8, sort
4.7, `Insert_NPCs` 1.9, rest 2.9. That is 233 ms, 11.7 VBL, the same split
as Hatari's.

**Per wall pixel** (Hatari STE): Thalion's loop 107 cycles, 113 to 121
with the column set-up; D8 with the set-up 95 (cellar) and 87
(Spannenberg), against Thalion's 121 and 115 there. A texel almost never
repeats: 95 to 100 % of a column's rows fetch a new one, except right at
a wall (view G: 45 % of neighbouring columns take the same texture
column).

**What stays:** Thalion's own part (`Get_faces`, `Rotate_points`,
`Draw_faces`, `NPC_manager_3D`, `Display_spells`) is about 400 k a frame,
spread over many routines. That is game logic and is not touched. All but
walls, objects and the copy to the screen came to about 0.9 M cycles,
5.6 VBL: a floor for any work on the rasterisers.

### Falcon 030

The real Falcon 030 (builds with Thalion's floor loop), own time per
frame at cellar A standing:

| Part | floor and ceiling on | off |
|---|---|---|
| **the frame** | **9.0 VBL** | **5.2 VBL** |
| `M3_DisUpd`'s own part, in it `Draw_floor`/`Draw_ceiling` | 72 ms | 3.6 ms |
| `put_dpoly` (walls, with D8) | 33 ms | 34 ms |
| `Show_MOVEP_screen` | 15.5 ms | 16 ms |
| `draw_zoomshape` | 15.2 ms | 15 ms |
| `Draw_faces` | 8.4 ms | 8 ms |
| `Get_faces` | | 6 ms |
| waiting for the switch | | 7 ms |

So **floor and ceiling cost 68 ms, 3.4 VBL of work** in a cellar frame:
the Falcon's largest item, larger than the walls. At cellar E it is 64 ms.

The same frame by PC sampling (1.07 en; Thalion's floor loop → D9; VBL
per frame):

| Block | Frame | Floor, ceiling | Walls | Objects | Show buffer | Music | Other |
|---|---|---|---|---|---|---|---|
| cellar standing | 8.04 → 8.00 | 2.90 → 2.55 | 1.02 → 1.08 | 0.58 → 0.61 | 0.58 → 0.59 | 0.73 → 0.73 | 1.94 → 2.00 |
| cellar turning, walking | 8.96 → 8.47 | 3.13 → 2.67 | 1.48 → 1.60 | 0.48 → 0.42 | 0.59 → 0.59 | 0.75 → 0.72 | 2.07 → 2.06 |
| cellar facing a wall | 8.28 → 8.03 | 3.00 → 2.59 | 2.34 → 2.33 | 0.00 → 0.05 | 0.58 → 0.58 | 0.70 → 0.64 | 1.30 → 1.40 |
| Spannenberg walking | 8.69 → 8.52 | 1.54 → 1.32 | 1.57 → 1.52 | 0.29 → 0.28 | 1.75 → 1.74 | 0.72 → 0.71 | 2.36 → 2.50 |

Walking blocks are not the same path twice, so their rows compare only
roughly. In Spannenberg the show buffer cost 1.75 VBL because of the sky
gradient; our faster `Show_MOVEP_screen` (not a deviation) brings it to
0.99, and the town frame from 8.52 to 7.32 VBL.

**Where the 8.08 VBL of a frame go with our renderer** (cellar A standing, frame
clock): floor and ceiling 2.32, walls 1.65, the VBL interrupt 1.06,
geometry (`M3_DisUpd`, `Rotate_points`, `Get_faces`, sort, `Draw_faces`)
0.84, `Show_MOVEP_screen` 0.67, objects 0.50, waiting 0.46,
`Display_spells` 0.25, NPCs 0.15, the rest 0.18. The VBL interrupt takes
94 to 108 of 767 Timer C steps standing in 3D (12 to 14 % of the
machine), of which the hand-over of the music to the DSP is 72 to 86;
2D standing 77 to 95. So the VBL's share is mostly the music, about 10 %
of the machine.

### CT60

With floor and ceiling every frame takes 1 VBL, standing and turning; the
work is 0.74 VBL at cellar A and 0.55 at cellar E, `M3_DisUpd` 9 ms.
The 68060 has no `movep`; the benchmark loops measured `movep` there
eight times slower than on the 030, which is why the Falcon's
`Show_MOVEP_screen` builds the plane words in registers (on the 030 no
difference at VBL resolution).

### A500

Shares of 4000 PC samples (FS-UAE, `AM2_BLIT` 1.07):

| | cellar A standing | cellar A turning | cellar E standing | 2D walking |
|---|---|---|---|---|
| program code in slow RAM | 71 % | 76 % | 67 % | 74 % |
| the wall loop in chip RAM (one blit per pixel row of a column) | 20 % | 15 % | 24 % | 0 % |
| Kickstart (interrupts, graphics.library) | 5 % | 5 % | 5 % | 8 % |
| Wait_VBL | 4 % | 3 % | 4 % | 9 % |
| waiting for the blitter | 1 % | 1 % | 1 % | 9 % |

The A500 is busy almost all the time and has no frame limit. Thalion's
Amiga library draws a wall column with one blit per screen row: the
blitter reads, shifts, masks and merges all four planes, the CPU does
three instructions a pixel and does not wait. That is about 25 to 30 CPU
clocks a wall pixel against about 64 for the STE's D8 pair loop: an
estimate from instruction timings, not a measurement. The STE makes up for
it standing (8 MHz against 7, our other steps) and loses it walking, when
the walls grow.

The scheme does not carry over: on the STE CPU and blitter share the bus,
so the CPU stops while the blitter runs (about 60 clocks a pixel with
register writes, no gain); on the Falcon the 68030 loop is faster than the
blitter.

## What each deviation gained

Why the deviations sit where they do: on the STE the wall loop is the
largest single item (647 k of 1,863 k cycles, 39 % of the frame); with a
near object the objects come second (350 k to 765 k). On the Falcon 030
floor and ceiling are the largest (3.4 of 9 VBL), then the walls. The
spread rest is Thalion's game logic and stays.

| | What | Machine, method | Before → after |
|---|---|---|---|
| **D8** | opaque walls, columns gathered per longword | Hatari STE, standing, cellar / Spannenberg | 12.0 → 10.9, 13.0 → 11.1 VBL; walls 590 k → 463 k, 1,057 k → 795 k; per pixel 121 → 95, 115 → 87 cycles |
| | | Hatari Falcon build | 317 k = 317 k (Hatari has no bus) |
| | | hardware, bar | about 1 VBL less on both machines |
| | | hardware Falcon, bar, at a long wall | 11 → 10; far objects 8 = 8; turning 8–11 → 8–10 |
| | D8 pairs, two columns per pass | Hatari, view A, wall code | ST 682 k → 649 k (−5 %), Falcon build 324 k → 279 k (−14 %) |
| | | hardware, bar, in front of a wall | Falcon 10 → 9, STE about 1 VBL less |
| | D8 from the renderer's forms, a wall close in front (`Tc_uniform`, ST) | Hatari STE, standing | old crypt facing the door 12.04 → 8.02, Spannenberg facing north 13.08 → 9.11; oblique views up to 1.4 VBL less or the same. The real STE in Spannenberg facing west: 8.12 to 8.17 against Hatari's 8.02 |
| **D9** | floor and ceiling, eight texels gathered in a register (Falcon) | Hatari Falcon build | floor and ceiling 1.00 → 0.48 |
| | | hardware 030, PC sampling | floor and ceiling 2.90 → 2.55 standing, 3.13 → 2.67 walking, 12 to 15 %; the texel loop 2.54 → 1.98; standing the frame stays 8, the gain ends in the wait |
| | D9, groups behind opaque walls skipped | Hatari Falcon build, bar, near walls | 4 → 3 VBL a frame; groups skipped per frame: 918 (cellar A), 766 (cellar E), 263 (Spannenberg), of 1,112, 967, 736 covered |
| **D10** | coarse walls while the view moves (off by default) | Hatari STE, forced every frame, standing, cellar / Spannenberg | 10.75 → 9.71, 10.99 → 9.09 VBL (D8 → D8 + D10) |
| **D12** | the loops of enlarged and shrunk objects | Hatari STE, views A / B / C (pillar close by) | 15.15 → 12.20, 14.08 → 11.11, 14.29 → 11.11 VBL; the step 499 k → 54 k |
| | | Hatari STE, the well / view F | 10.99 → 10.10, 11.76 → 11.11 |
| | mask and copy, shrunk objects | Hatari STE, view A, 500 VBL | frames in 500 VBL 38 → 53; shrunk objects 113 k → 55 k, mask and copy 134 k → 100 k cycles a frame |
| **D13** | rotation by sums, stable merge sort | Hatari STE, views A / B | 12.20 → 11.90, 11.11 → 10.87 VBL; sort 75 k → 37 k, rotation 30 k → 9 k; view D 9.62 = 9.62 |
| all | our renderer against Thalion's (`D3_THALION`) | hardware Falcon 030, frame clock, cellar A | standing ours 8.08, Thalion's 10.30 (work 7.62 against 10.10); turning 8.03 against 9.43. Floor and ceiling 2.32 against 3.11 VBL, objects 0.50 against 1.49, walls 1.65 against 1.92 |

Each of these gives Thalion's picture but D10 (coarse on purpose);
`D3CHECK` compares whole frames against Thalion's (chapters 7 and 9).
The Mega STE at 8 and 16 MHz gave the same ratios as Hatari to two
places. D11 (the capped `Timer`) is a bug fix on the 2D map, not a speed
step.

**Wall forms on the Falcon gain nothing** (hardware): the wall columns
take 1121 to 1211 Timer C steps a frame from the forms against 1129 to
1144 with D8, and making them costs frames of 10 and 11 VBL instead of 8
at the start. Hatari had shown +30 %: the emulator's bus again. So the
Falcon makes no forms.

**Tried and dropped, by measurement:**

- *Shrunk objects gathered like D8, as a first step:* Hatari ST 265 k →
  253 k, Hatari Falcon 33 k → 38 k, the real Falcon 8 = 8 VBL. Taken
  back; the later `Zoom_small` replaced it.
- *Equal neighbouring wall columns drawn once:* such columns exist only
  right at a wall (45 %), in all other views 0 %. Not built.
- *Byte texels with a table per screen bit:* needs a new data format;
  rejected.
- *The STE's blitter for the walls:* estimated at about the gain of D8,
  with a risk for Timer B and not one code base for both machines.
- *What is left on the ST in 3D* (Hatari, reckoned, nothing built): in the
  worst oblique views the walls are about 40 % of the frame, nearly all in
  the pair loop (66 cycles a row moving, 78 ORing), with no overdraw (140
  columns a frame of 144). Every variant reckoned costs as much or more;
  the loops are near the 68000's floor.

## Open and limits

- **A500 walking is not measured.** Whether the A500 stays steadier while
  walking, as it looks on the hardware, is assumed, not shown.
- **Why the 030 gains only a quarter of Hatari's figure with D9** is open;
  the samples lie evenly over the loop, with no single hot instruction.
- **D10, D12 and D13 have no hardware figures of their own on the
  Falcon** (the frame clock measures the renderer as a whole), D10 none
  on the STE either; only Hatari, and Hatari's Falcon does not show the
  bus.
- **The bar counts whole VBL** and shows the frame, not where its time
  goes; a decision between two builds that differ by less than 1 VBL needs
  the frame clock.
- In Hatari the turning rows are a tendency only: the clicks fall on fixed
  VBLs, so a faster build sees other frames.
