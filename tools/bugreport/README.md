# BUGREPRT.TOS: a bug report on an ST, STE, Mega STE or accelerated ST

A tester starts `BUGREPRT.TOS` from the desktop right after a crash (bombs).
It writes `BUGREPRT.TXT` beside itself and shows a short version on screen.
If the desktop hangs, a warm reset (reset button) keeps TOS's crash record
at `$380`, so the program can still read it afterwards. Standalone: no
Thalion source, no game files.

Written in the cloud session of 2026-11-26; Docs' tool since 2026-11-29
(new tools belong to Docs, one folder each), described in
`docs/developer/11-tools.md`, group 7. It replaces the older crash reader
`tools/st_bomben/` (`BOMBEN.TOS`). The release package carries it in
`ATARI\AMBFILES\`, out of sight until it is needed.

## Files

| File | What |
|---|---|
| `bugreprt.s` | the program (68000 code, runs on 68000 to 68030); the header comment describes every step |
| `baue.sh` | builds `BUGREPRT.TOS` and `CRASH.TOS` into `build/bugreport/` (vasm and vlink from PATH) |
| `crash.s` | test helper: a bus error in user mode, so that there is a crash record |
| `run.py` | Hatari test: `CRASH.TOS`, then `BUGREPRT.TOS` from `AUTO/`, keys through `--cmd-fifo`, results in `build/bugreport/runs/NAME/` |
| `examples/` | `BUGREPRT.TXT` from four Hatari runs (table below) |

The reports below come from the first version. Since 2026-11-29 the
program reads the 64 bytes around the PC only for a new record, and
refuses a range that wraps: before, an old record with a PC below 32 made
it read at `$FFFFFFE0`, a bus error of its own on a 68030 (the STacy's
reports 06-09 of 2026-11-28). Without a new record the report now says
"no new record, no dump"; `st030nc.txt` still shows the old line "PC
outside RAM, no dump".

## What the report holds

1. Read only: the crash record at `$380` (d0–d7, a0–a7, exception number,
   USP, 16 stack words), the frame decoded for a 68000 or, with
   `_longframe` set, for a 68010 and up (format $A/$B: SSW and fault
   address of a 68030 bus error), 64 bytes around the PC. The record's
   magic is cleared afterwards, so a record shows only once. Then TOS
   header, system variables, the cookie jar, MFP registers, vectors,
   GEMDOS version, free memory, resolution, blitter, and
   `AMBFILES\START.TXT` (or `START.TXT`), which the game writes at every
   start (version, build, game files, load address).
2. `BUGREPRT.TXT` is written at once, so this part is saved whatever follows.
3. Probes with interrupts off and our own catchers for bus error, address
   error, illegal instruction, privilege violation, line A and line F: VBR
   and CACR (from `_CPU` 10/20), TC, TT0, TT1 of the 68030 MMU (`_CPU` 30
   only), three STE/Mega STE registers a plain ST answers with a bus error.
4. `BUGREPRT.TXT` is written again with the probes. A key ends it.

The load address in `START.TXT` turns the PC of the record into an offset in
the symbol map of the same build (step by step:
`docs/developer/howto-2-faults.md`, "A crash").

## Tested

- **Hardware:** the five reports from the STacy with PAK 68/3 (68030 at
  40 MHz with TOS 3.06, and 68000 at 8 MHz with TOS 1.04), in
  `docs/bugreports/stacy-2026-11-21/`. They showed a spurious interrupt
  (vector 24) right after the ST's Timer C wrapper lowered the interrupt
  mask, on the 68030 at 40 MHz only; since then the game points vector 24
  at an `rte` while it runs (`St_spur_an` in `ST_LIB.S`).
- **Hatari** (EmuTOS 1.4, 4 MB), `examples/`:

| Example | Machine | Call | Crash record |
|---|---|---|---|
| `st000.txt` | ST, 68000 at 8 MHz | `run.py st000 st 0 8 etos192uk.img` | bus error, 68000 frame |
| `ste000.txt` | STE, 68000 at 8 MHz | `run.py ste000 ste 0 8 etos256uk.img` | bus error, 68000 frame |
| `st030.txt` | ST with 68030 at 32 MHz | `run.py st030 st 3 32 etos256uk.img` | bus error, format $B with SSW and fault address |
| `st030nc.txt` | as st030, `--compat`, no crash | `CRASH=0 run.py st030nc st 3 32 etos256uk.img --compat` | none: "no new record: values below are old" |

After the fix (EmuTOS 1.4, `etos512uk.img`, STE with a 68030 at 32 MHz):
`CRASH=0 run.py fix030nc ste 3 32 etos512uk.img` runs to the end without
a bus error of its own; `run.py fix030 ste 3 32 etos512uk.img` dumps
around the PC as before. Not reproduced in Hatari: the old record with PC
0 (EmuTOS leaves other values at `$380`). On an STE (hardware), after
the fix: the report after `CRASH.TOS`, a second start and a start after a
clean end of the game, the last two without a dump and without bombs.

Not tested: a Mega STE on hardware; TOS 1.00/1.02 in Hatari; a 68020 card.
Hatari runs by a session only after asking the user (CLAUDE.md).

## Open

- The program's screen texts and `BUGREPRT.TXT` are English; the name
  "BUGREPRT 1.0" is in the source.
- Runs on the Falcon (user, 2026-11-30); the tester docs still name it
  for the ST only.
