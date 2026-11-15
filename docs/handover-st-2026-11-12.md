# Wish to ST: itemise the rest of a 3D frame, and a profile on the real machines

From the cloud session on branch `claude/ambermoon-version-analysis-u7lbe7`,
2026-11-12. The user asked for this wish. Part 1 is a measurement the user
wants. Part 2 lists four ways to measure on the hardware. This file changes
no code.

**Decided by the user (2026-11-12: "ok, a und b zusammen, eigene datei, ST
session schreibt"):** (a) and (b) of part 2 are built together, in a file of
its own, written by ST. (c) and (d) are not decided. Where the new file
needs a call from a file of main or Falcon Tempo (the exit path that writes
the result, the build switch, `mm_uhr` if it is used instead of a copy),
that stays a wish to the owner.

## Why

The user asked whether 3D on the ST has levers left. Summing the figures of
`docs/05c-ST.md` for scene A (cellar 259, 10/9 west, 11.9 VBL, about 1.9 M
cycles a frame, Hatari STE) leaves a part no routine is named for:

| Part | Cycles a frame | Source in 05c |
|---|---|---|
| wall code (pairs) | 649 k | "(A) pairs of wall columns" |
| objects (`draw_zoomshape`) | about 250 k | "(A) step 1", after D12 |
| copy to the screen (`St_abschrift_zeigen`) | 92 k | "Not worth it" |
| `make_3dzoom0`, `Get_faces`, `Rotate_points`, `Convert_map_byte`, `rotate_y1` | 173 k | "Wall loop and 2c" |
| sort and rotation (D13) | 46 k | "D13" |
| Get/Free in our library | 36 k | "Wall loop and 2c" |
| YM player, TOS | 122 k | "Wall loop and 2c" |
| waiting for the switch | about 100 k | profile of 2026-11-02, another build |
| **sum** | **about 1.47 M** | |
| **not itemised** | **about 430 k, 2.7 VBL** | |

The sum is mine and mixes profiles of different builds, so the rest may be
smaller. Scene E (almost nothing in view) still takes 9.09 VBL, which fits a
large fixed part.

## 1. Wish: a Hatari profile that names the rest

Same setup as "Wall loop and 2c, measured 2026-11-07", release build, scenes
A and E:

- every routine above about 5 k cycles a frame, with its call count;
- grouped by owner: Thalion's source, `AM2_CPU`, our layer, TOS, YM;
- named explicitly: `put_dpoly`'s edges (the wall figures leave them out),
  the fill of sky and floor, `Insert_horizon`, what `M3_DisUpd` does outside
  `Draw_dungeon`, `as_warten`.

Result into `docs/05c-ST.md`. It decides one thing: a rest that sits in one
or two routines of `AM2_CPU` or of our layer is a new lever with the same
picture; a rest spread over Thalion's source means 3D on the ST is exhausted
apart from b1 and D10.

## 2. Measuring on the real ST and Falcon ((a) and (b) decided)

Hatari's 68030 does not show the bus (after 271 it showed 3 VBL where the
Falcon shows 5; T108 and T113 showed gains Hatari did not). Today the
hardware only has the bar of `ZEIGERTAKT`, in whole VBL. Four ways to see
more, cheapest first. All cycle figures below are estimates.

**(a) Work per frame in clock steps instead of whole VBL.** `mm_uhr`
(`MUSIK_SUP.S`, the `MUSIKMESS` build) already reads `_hz_200` with Timer C's
counter: 26 µs a step, 208 cycles at 8 MHz. Stamp the screen switch and the
entry and exit of `as_warten`; work per frame is the time between two
switches minus the time waited, averaged over a window. That gives the A/B
switches (`WALLS_THALION`, `ZOOM_THALION`, `GEOM_THALION`, `MUSIC=OFF`)
about 0.01 VBL on the hardware instead of 1.

**(b) A section clock.** The same clock stamped at the places that are ours
or bound by us: the frame's start (`Claim_pointer` on `MOVEP_handle`), entry
and exit of `put_dpoly` and `draw_zoomshape`, `Show_MOVEP_screen`, the
switch. Thalion's parts are the gaps: from the frame's start to the first
`put_dpoly` is geometry, sky, floor and horizon; between two rasteriser
calls is `Draw_faces`. Sums per window, written at exit as text like
`Musik_mess_schreiben` does. About 100 stamps a frame at 100-150 cycles each
is under 1 % of a frame.

**(c) A sampling profiler.** A build switch hooks into the Timer C vector
(`$114`, chained): each tick reads the interrupted PC from the exception
frame (`2(sp)`, the same on 68000 and 68030), subtracts the load address
and counts in a table of buckets (64 bytes of text each). A PC outside the
text counts by region (TOS ROM, the YM block, other). Written at exit as a
file; a tool maps buckets to names with the symbol map of the same build.
This is Hatari's routine list with the real bus in it.

- Cost: about 200 cycles a sample at 200 Hz, about 0.5 % on the ST.
- Two minutes standing are 24,000 samples; a routine with 2 % of a frame
  gets about 480.
- It gives time, not calls. Calls come from Hatari for the same scene, so
  the real cost per call is hardware time by Hatari's count.
- Not seen: code at interrupt level 6 and above. The YM's Timer A and D
  handlers run there, so their time is spread over what they interrupted;
  measure with `MUSIC=OFF`, or take the YM's cost from (b).
- Assumed, to be checked: 200 Hz does not lock to the VBL (the MFP has its
  own crystal, so the phase drifts). Check: the share of `as_warten` must
  match what (a) measures. If it locks, a free timer with an odd rate does
  it (Timer A, only with `MUSIC=OFF`).

**(d) A bus model from Hatari, as a supplement.** Hatari's count per
instruction times the memory accesses of that instruction (from the
disassembly) gives data accesses per routine and frame, the measure the user
set on 2026-11-07 for (A). It is a model; (b) or (c) calibrate it.

Not proposed: border colours per section (a frame spans about 12 pictures,
unreadable) and a logic analyser on a port pin.

**Order:** (a) and (b) together (decided, see the top), since the clock
exists and they answer part 1 on both machines; (c) only if the rest turns
out large and inside Thalion's source, where the gaps of (b) are too coarse.

**Owners:** `mm_uhr` and `MUSIKMESS` are Falcon Tempo's, the exit path and
the build are main's, `D3_WALLS.S` is ST's. The measuring code goes into a
file of its own, ST's, behind a build switch, so a build without the switch
stays unchanged. It has to work in both engines (68000 and 68030).
