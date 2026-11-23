# 12. 3D measurements: Amiga, ST and Falcon

This chapter collects what was measured in 3D on the A500, the STE, the
Falcon 030 and the CT60. It is the evidence behind the speed deviations of
`docs/17-deviations.md` (D8, D9, D10, D12, D13): what a frame costs, where
the time goes on each machine, and what each deviation gained. State:
2026-11-15, with the measurements of E31 to E34 since then in their own
section (state 2026-11-20).

The working notes with every detail stay where they were written:
`docs/05c-ST.md` (ST, the sections "Speed inventory" to "D13" and the
open points on T115 and T117), `docs/05b-Falcon-Tempo.md` (T115, T117,
T74, T80), `docs/messungen/a500-2026-11-13.md` (A500) and
`docs/02-3D-Renderpfad.md` (part B, the early benchmarks). The raw files
are kept outside the repository, under `ambermoon_gamedata/messungen/`
(`a500-2026-11-13/`, `t115-2026-11-12/`, `t117/`, `t74/`).

All figures are **VBL per frame** (fewer is faster; 50 Hz, so 1 VBL =
20 ms) or **cycles per frame** (Hatari's profiler). On the STE at 8 MHz one
VBL is 160 k cycles.

## How we measure

| Method | Machine | What it gives | Limit |
|---|---|---|---|
| Hatari profiler (`profile on`, `profile cycles`) | STE, Falcon build | cycles per routine, callers, inclusive cycles; the frame count from the calls of `Schirmwechsel`/`Switch_screens` | **Falcon: the bus is missing.** Hatari's 68030 is too fast on every memory access (below). On the STE it agrees with the hardware |
| bar `ZEIGERTAKT` | hardware, both | VBLs per frame, top left, read by eye | whole VBL only; 10 against 11 is narrow |
| frame clock `FRAME_CLOCK` (T115, T117; since T82 also 2D and the VBL in its parts) | hardware, both | a text file at exit, named after the program (until T82 `FRAMECLK.TXT`): per window of 10 s the VBL per frame, the work per frame, the own time of each section in Timer C steps of 26 µs, and (T117) each frame's time in whole VBL with a histogram. `FC_LIGHT` stamps only frame, waiting and VBL | the stamps cost about 2 %; only the bound routines are split out, everything else is the caller's own part |
| `D3MESS` (T74, T80) | hardware, Falcon | `D3Mn.MES`: where MFP Timer A found the PC, about 505 times a second, between Caps Lock on and off; `tools/mess_auswerten.py` turns the samples into VBL per part of the frame (`D3_TEILE`) | a sample, not a count; parts are grouped by labels of the map of the same build |
| FS-UAE debugger (2026-11-13) | A500 | VBLs per frame from a breakpoint on Thalion's Wait_VBL of `AM2_BLIT` with CIA-A TOD; 4000 PC samples for the shares | the Amiga has no frame clock of ours; `AM2_BLIT` is mapped only around the wall loop |
| `bench/BENCH.TOS` (2026-09) | hardware, Falcon 030 and CT60 | cycles per pixel of test loops, before Thalion's rasterisers were taken over | test loops, not the game (`docs/02-3D-Renderpfad.md` part B) |

**Hatari and the real Falcon.** The same frame takes the hardware Falcon
1.94 times as long as Hatari's Falcon (T115, cellar scene A). The early
benchmark showed the same: pure arithmetic equal, memory 1.42 to 1.65 times
slower on the hardware (part B of docs/02). Ratios measured in Hatari's
Falcon are therefore wrong where a change saves memory accesses: D8 is
equal to Thalion's loop in Hatari (317 k each) and 1 VBL faster on the
hardware; D9 halves floor and ceiling in Hatari and saves 12 to 15 % on
the hardware. VBL counts of Hatari's Falcon (VGA, 60 Hz) and the hardware
(RGB, 50 Hz) cannot be compared directly.

**Hatari and the real STE agree.** The frame clock on the STE gave the
same sections as the profile within a few k cycles (`put_dpoly` 720 k
against 729 k, `draw_zoomshape` 346 k against 350 k).

## The places

| Name | Where | Used by |
|---|---|---|
| **T115 A** | Grandfather's cellar, map 259, 10/9 facing west: a pillar close by (an object), walls behind | T115, T117, T74 block 1, A500 |
| **T115 E** | map 259, 14/9 facing south: almost nothing in view | T115, T117, A500 |
| scenes A to G | map 259, the Hatari profiles of ST (2026-11-07): A (10,9 W) = T115 A, B (10,11 W) and C (10,14 W) a pillar close by, F (6,10 N) objects at middle distance, A (10,9 S) the well, D (14,11 N) far objects, E (14,9 S) = T115 E, G (16,11 N) right at a wall | D12, D13, the itemised frame |
| Keller, Spannenberg | the user's saves of 2026-11-02 (Keller = the same cellar, Spannenberg a 3D town) | D8, D10, the first profile |

T115 A and T115 E are save games in slots 9 and 10 of the test card,
written with `tools/set_save_game.py` from the user's cellar save. The
same files load on the Falcon, the ST and the Amiga 1.07 unchanged, so all
four machines were measured at the same place.

Not every row below comes from the same build or game version: the Hatari
profiles of 2026-11-02 to 2026-11-12 ran 1.20 de, the hardware tests from
T115 on 1.07 en. Within one table the build is the same unless a row says
otherwise.

## The machines side by side

VBL per frame on the hardware (A500 in FS-UAE, cycle exact), means over
about 40 s:

| Place | A500 | STE 8 MHz | Falcon 030, Thalion's floor | Falcon 030, floor and ceiling off | CT60 |
|---|---|---|---|---|---|
| T115 A standing | 12.7 (12 or 13) | 11.8 (T115); mostly 12 (T117) | 8.15 (T115), 9.0 (T117) | 5.2 | 1 (work 0.74) |
| T115 A turning | 11.1 | 10.6 (T115), 10.7 (T117) | 8.0 (T115), 8.6 (T117) | 5.0 | 1 |
| T115 E standing | 9.2 | 8.9 | 7.2 (T115), 8.0 (T117) | 4.85 | 1 (work 0.55) |
| 3D walking | **not measured** | 12.7, from 8 to 18, often 14 to 17 (T117) | 8.47 cellar, 8.52 Spannenberg (T74, with D9); 7.32 Spannenberg (T80) | – | – |
| 2D walking (Grandfather's house) | 5.1 | 5.3 (Hatari STE) | – | – | – |

The STE and Falcon columns of T115 and T117 are ST's builds with D8, D12
and D13, without D9. The Falcon was measured with floor and ceiling on and,
in T117, off through Thalion's options menu.

What follows from it:

- **The STE is as fast as the A500 on average,** 3 to 7 % faster in 3D,
  equal in 2D. This was the user's aim for the ST.
- **Walking is where the STE falls behind.** Standing and turning, the
  frames are as even on the STE as on the A500 (T117: they drift by 1 to 2
  VBL with the view, they do not jump). Walking, a wall close to the camera
  fills most of the view: the STE's wall loop takes 5421 steps a frame
  against 3142 standing, though it draws 1 or 2 walls instead of 3 to 5;
  the wall share rises from about 39 % to 55 %. On the A500 walking was not
  measured, so the comparison is open.
- **The Falcon 030 is 30 to 40 % faster than the A500** with Thalion's
  textured floor and ceiling, which the A500 does not draw (Thalion draws
  them only with `CPU_68020_plus`). Without them the 030 needs about 5 VBL.
- **The CT60 draws every frame in 1 VBL,** floor and ceiling included.
- The Falcon's T115 and T117 differ by 0.8 VBL standing at T115 A (8.15
  against 9.0), both without D9. Not explained; T74's old build gave 8.04
  at the same place, close to T115.

## Where a frame's time goes

### STE

Hatari STE, 8 MHz, EmuTOS 1.4, cycle exact, release build of 0.8.5 (1.20
de), 1000 VBL standing (docs/05c, "The whole 3D frame itemised",
2026-11-12). Cycles per frame, inclusive; the rows do not add up exactly,
because interrupts run inside the other parts:

| Part | T115 A | T115 E | Owner |
|---|---|---|---|
| **the frame** | **1,863 k (11.63 VBL)** | **1,418 k (8.85 VBL)** | |
| walls, the D8 column loops | 647 k | 591 k | ours (`D3_WALLS.S`) |
| `put_dpoly` beyond D8: edges and set-up | 82 k | 78 k | `AM2_CPU` |
| objects, `draw_zoomshape` | 350 k | 47 k | `AM2_CPU` with D12 |
| of it: the enlarged object's rows after D12's step (`draw_zoomshape_hdone`) | 156 k | 3 k | `AM2_CPU` |
| of it: D12's `Zoom_columns` | 53 k | 0 | ours |
| `Get_faces`, `Rotate_points`, the rest of `Draw_faces`, `Insert_NPCs` | 262 k | 214 k | Thalion |
| sort (D13) | 40 k | 24 k | ours |
| `Show_MOVEP_screen` (the copy to the screen) | 104 k | 103 k | ours (`ST_LIB.S`) |
| `Switch_screens` (83 k of it waiting) | 136 k | 134 k | ours (`LIBRARY.S`) |
| `M3_DisUpd`'s own part: erasing floor and ceiling, camera, stars | 97 k | 97 k | Thalion and ours |
| `Display_spells` (45 k of it `Box_fuellen`) | 54 k | 56 k | Thalion, ours |
| `NPC_manager_3D` | 53 k | 51 k | Thalion |
| YM player, TOS, VBL and Timer B handlers | about 144 k | about 111 k | Big Alec, TOS, ours |

The real STE (T115, scene A standing, own time per frame): `put_dpoly`
90.2 ms, `draw_zoomshape` 43.4, `Draw_faces` 14.7, `M3_DisUpd` 13.4,
`Show_MOVEP_screen` 13.0, waiting 12.3, `Get_faces` 11.9, `Display_spells`
7.0, `NPC_manager_3D` 6.7, `Rotate_points` 6.3, `Switch_screens` 4.8, sort
4.7, `Insert_NPCs` 1.9, rest 2.9. That is 233 ms, 11.7 VBL, the same split
as Hatari's.

**Per wall pixel** (Hatari STE, measured): Thalion's loop 107 cycles,
113 to 121 with the column set-up; D8 with the set-up 95 (Keller) and 87
(Spannenberg), against Thalion's 121 and 115 there. A texel almost never
repeats: 95 to 100 % of a column's rows fetch a new one (a trace of every
column, 2026-11-02), except right at a wall (scene G: 45 % of neighbouring
columns take the same texture column).

**What stays:** Thalion's own part (`Get_faces`, `Rotate_points`,
`Draw_faces`, `NPC_manager_3D`, `Display_spells`) is about 400 k a frame,
spread over many routines. That is game logic and is not touched. In the
profile of 2026-11-02 everything but walls, objects and the copy to the
screen was about 0.9 M cycles, 5.6 VBL: a floor for any work on the
rasterisers.

### Falcon 030

The real Falcon 030, T115 and T117 (ST's build, Thalion's floor loop), own
time per frame at T115 A standing:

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

The column "on" takes the frame and `M3_DisUpd` from T117, the other
sections from T115 (the same kind of build; T117 lists them only for "off").
So **floor and ceiling cost 68 ms, 3.4 VBL of work** in a cellar frame:
the Falcon's largest item, larger than the walls. At T115 E it is 64 ms.

The same frame by `D3MESS` (T74, 1.07 en, D8 and D9 on the right of each
arrow; VBL per frame, old → new):

| Block | Frame | Floor, ceiling | Walls | Objects | Show buffer | Music | Other |
|---|---|---|---|---|---|---|---|
| 1 cellar standing | 8.04 → 8.00 | 2.90 → 2.55 | 1.02 → 1.08 | 0.58 → 0.61 | 0.58 → 0.59 | 0.73 → 0.73 | 1.94 → 2.00 |
| 2 cellar turning, walking | 8.96 → 8.47 | 3.13 → 2.67 | 1.48 → 1.60 | 0.48 → 0.42 | 0.59 → 0.59 | 0.75 → 0.72 | 2.07 → 2.06 |
| 3 cellar facing a wall | 8.28 → 8.03 | 3.00 → 2.59 | 2.34 → 2.33 | 0.00 → 0.05 | 0.58 → 0.58 | 0.70 → 0.64 | 1.30 → 1.40 |
| 4 Spannenberg walking | 8.69 → 8.52 | 1.54 → 1.32 | 1.57 → 1.52 | 0.29 → 0.28 | 1.75 → 1.74 | 0.72 → 0.71 | 2.36 → 2.50 |

Walking blocks are not the same path twice, so their rows compare only
roughly. In Spannenberg the show buffer cost 1.75 VBL because of the sky
gradient; T80 (our `Show_MOVEP_screen`, not a deviation) brought it to 0.99,
and the town frame from 8.52 to 7.32 VBL.

### CT60

With floor and ceiling every frame takes 1 VBL, standing and turning; the
work is 0.74 VBL at T115 A and 0.55 at T115 E, `M3_DisUpd` 9 ms (T117).
The 68060 has no `movep`; the early benchmark measured `movep` there eight
times slower than on the 030, which is why the Falcon's
`Show_MOVEP_screen` builds the plane words in registers (T76; on the 030
no difference at VBL resolution).

### A500

Shares of 4000 PC samples (FS-UAE, `AM2_BLIT` 1.07):

| | T115 A standing | T115 A turning | T115 E standing | 2D walking |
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
largest single item (647 k of 1,863 k cycles, 39 % of the hardware frame),
with a near object the objects come second (350 k to 765 k); on the Falcon
030 floor and ceiling are the largest (3.4 of 9 VBL), then the walls. The
spread rest is Thalion's game logic and stays.

| | What | Machine, method | Before → after | Picture |
|---|---|---|---|---|
| **D8** | opaque walls, columns gathered per longword | Hatari STE, standing, Keller / Spannenberg | 12.0 → 10.9, 13.0 → 11.1 VBL; walls 590 k → 463 k, 1,057 k → 795 k; per pixel 121 → 95, 115 → 87 cycles | same (`WALLCHECK`, 0 of 3,476 game walls, 0 of 16,568 invented) |
| | | Hatari Falcon build | 317 k = 317 k (Hatari has no bus) | same (0 of 8,173) |
| | | hardware, bar (T102) | about 1 VBL less on both machines | same by eye |
| | | hardware Falcon, bar (T108), at a long wall | 11 → 10; far objects 8 = 8; turning 8–11 → 8–10 | same |
| | D8 pairs, two columns per pass (2026-11-08) | Hatari, scene A, wall code | ST 682 k → 649 k (−5 %), Falcon build 324 k → 279 k (−14 %) | same (0 of 6,974 and 15,836) |
| | | hardware, bar (T113), in front of a wall | Falcon 10 → 9, STE about 1 VBL less | same |
| **D9** | floor and ceiling, eight texels gathered in a register (Falcon) | Hatari Falcon build | floor and ceiling 1.00 → 0.48 | same (`FLOORCHECK`) |
| | | hardware 030, `D3MESS` (T74) | floor and ceiling 2.90 → 2.55 standing, 3.13 → 2.67 walking, 12 to 15 %; the texel loop 2.54 → 1.98; standing the frame stays 8, the gain ends in the wait | same by eye |
| | D9, groups behind opaque walls skipped (T81, 2026-11-15) | Hatari Falcon build, bar, near walls | 4 → 3 VBL a frame; groups skipped per frame: 918 (T115 A), 766 (T115 E), 263 (Spannenberg); the picture count said 1,112, 967, 736 could be | same (`FLOORSKIPCHECK`, 0 of 475,810 skipped groups) |
| **D10** | coarse walls while the view moves (off by default) | Hatari STE, forced every frame, standing, Keller / Spannenberg | 10.75 → 9.71, 10.99 → 9.09 VBL (D8 → D8 + D10) | coarser while moving; standing frames are D8's (`WALLCHECK_COARSE`, 0 of 14,927) |
| | | hardware (T102 d) | judged by eye, no bar figures recorded | accepted, off by default |
| **D12** | horizontal scaling of enlarged objects | Hatari STE, scene A / B / C (pillar close by) | 15.15 → 12.20, 14.08 → 11.11, 14.29 → 11.11 VBL; the step 499 k → 54 k | same (`ZOOMCHECK`, 0 of 2,341 and 872) |
| | | Hatari STE, the well / scene F | 10.99 → 10.10, 11.76 → 11.11 | |
| | | Falcon | not measured | same in Hatari (0 of 4,167) |
| **D13** | rotation by sums, stable merge sort | Hatari STE, scene A / B | 12.20 → 11.90, 11.11 → 10.87 VBL; sort 75 k → 37 k, rotation 30 k → 9 k; scene D 9.62 = 9.62 | same (`GEOMCHECK`, 0 differences) |
| | | Falcon | not measured | same in Hatari |

The column "Picture" names the check of its time: each loop had a double
run of its own (`WALLCHECK`, `ZOOMCHECK`, `GEOMCHECK`, `FLOORCHECK`,
`FLOORSKIPCHECK`). Since 2026-11-19 one check compares whole frames
against Thalion's, `D3CHECK` (chapters 7 and 9).

D11 (the capped `Timer`) is a bug fix on the 2D map, not a speed step.

**Tried and dropped, by measurement:**

- *Shrunk objects gathered like D8* ((A) step 1, 2026-11-07): Hatari ST
  265 k → 253 k, Hatari Falcon 33 k → 38 k, the real Falcon (T108) 8 = 8
  VBL. Taken back.
- *Equal neighbouring wall columns drawn once* (step 1a): the count
  (step 0) found them only right at a wall (45 %), in all other scenes 0 %.
  Open, not built.
- *Byte texels with a table per screen bit* (step 1b): needs a new data
  format; rejected.
- *The STE's blitter for the walls:* estimated at about the gain of D8,
  with a risk for Timer B and not one code base for both machines.

## Since 2026-11-15: one renderer, forms, the VBL (E31 to E34)

From here on the renderer is measured as a whole, ours against Thalion's,
with the frame clock (`D3_THALION` gives Thalion's side in the same
build). The details are in `docs/05b-Falcon-Tempo.md`, under E31, E33 and
E34.

- **Ours against Thalion's on the Falcon 030** (T82, hardware,
  2026-11-19, VBL a frame, the work in brackets): standing at T115 A ours
  8.08 (7.62), Thalion's 10.30 (10.10); turning there 8.03 against 9.43.
  So D8, D9, D12 and D13 together save about 2 VBL a frame standing there.
  The ST part of T82 (Mega STE, 8 and 16 MHz) agreed with Hatari's ratios
  to two places.
- **Wall forms on the Falcon gain nothing** (T86, hardware, 2026-11-19):
  the wall columns (section 18) took 1121 to 1211 Timer C steps a frame
  from the forms against 1129 to 1144 with D8, and making them cost frames
  of 10 and 11 VBL instead of 8 at the start. Hatari had shown +30 %: the
  emulator's bus again. So the Falcon makes no forms (E34 1).
- **ST walls from the forms, a wall close in front** (E34 step 5,
  `Tc_uniform`; Hatari STE, VBL a frame standing, before / after): crypt
  facing the door 12.04 / 8.02, Spannenberg facing north 13.08 / 9.11;
  oblique views gain up to 1.4 VBL or stay. On the STE (T89, 2026-11-20)
  Spannenberg facing west standing 8.12 to 8.17 against Hatari's 8.02:
  the hardware meets Hatari to about 0.1. Walking there 8 to 15, mostly 9
  to 12. Measured with `TEX_ST`, which the delivered ST build does not set
  yet (chapter 7).
- **What is left on the ST in 3D** (E34 step 6, Hatari, measured, nothing
  built): in the worst oblique views the walls are about 40 % of the
  frame, nearly all in the pair loop (66 cycles a row moving, 78 ORing),
  with no overdraw (140 columns a frame of 144). Every variant reckoned
  costs as much or more; the loops are near the 68000's floor.
- **The Falcon's VBL** (T89FL, hardware, 2026-11-20, `MUSIC=DSP`, Timer C
  steps a VBL of 767): 3D standing 94 to 108 (12 to 14 % of the machine),
  of which the music's hand-over to the DSP 72 to 86, the pointer 4, the
  rest of the VBL 12, Thalion's VblQ 4, the raster 2; 2D standing 77 to 95.
  So the VBL's share is the music, about 10 % of the machine, 1.5 times
  Hatari's figure.

## Open and limits

- **A500 walking is not measured.** Whether the A500 stays steadier while
  walking, as the user feels, is assumed, not shown.
- **Why the 030 gains only a quarter of Hatari's figure with D9** is open;
  the samples lie evenly over the loop, with no single hot instruction.
- **D10, D12 and D13 have no hardware figures of their own on the
  Falcon** (T82 measures the renderer as a whole), D10 none on the STE
  either; only Hatari, and Hatari's Falcon does not show the
  bus.
- **T115 against T117 on the Falcon** at T115 A: 8.15 against 9.0 VBL with
  the same kind of build. Not explained.
- **The bar counts whole VBL** and shows the frame, not where its time
  goes; a decision between two builds that differ by less than 1 VBL needs
  the frame clock or `D3MESS`.
- In Hatari the turning rows are a tendency only: the clicks fall on fixed
  VBLs, so a faster build sees other frames.
- T81 (floor and ceiling skip the groups opaque walls cover, E16 step 3,
  chapter 7) passed on 2026-11-15 with a Hatari reading of the bar, 4 → 3
  VBL near walls; estimated 0.4 to 0.6 VBL a frame on the Falcon, not yet
  measured on the hardware (with T74 Hatari showed twice the Falcon's
  gain).
