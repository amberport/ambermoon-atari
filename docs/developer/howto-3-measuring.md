# H3. How to measure speed

A recipe: how to find out whether a change made the game faster, and by how
much. What has been measured already is in [chapter 12](12-3d-measurements.md).

**The one thing to know first: a frame lasts a whole number of VBLs.** (A VBL is
one picture of the monitor, 20 ms at 50 Hz.) The game shows a finished frame at
the next VBL and waits until then. If a frame needs 11.4 VBL, the player sees
12. A change that saves 0.3 VBL is real, but nobody sees it until several of
them together reach the next whole number. So two figures count:

- **the frame time**, what the player gets;
- **the work**, the frame time without the waiting: what your change does.

## 1. Which tool?

| The question | The tool |
|---|---|
| roughly how fast is it here, on this machine? | the bar, `ZEIGERTAKT` |
| did my change bring anything? Which part of the frame costs what? | the frame clock, `FRAME_CLOCK` |
| which routine, which loop? | Hatari's profiler. On the ST and STE it agrees with the hardware; **on the Falcon it does not**, since Hatari does not show how long memory takes there. Which switches such a run needs: [chapter 9](09-build-and-checks.md), "Emulator and hardware" |
| the fantasy intro, intro or extro | versions of their own ([chapter 11](11-tools.md), `mess_auswerten.py`) |

**The bar** needs no more than a build with `VASM_EXTRA="-DZEIGERTAKT=1"`. At
the top left there are two bars: the upper one shows the last frame, the lower
one the longest within a second. One block is one VBL.

The rest of this page is about the frame clock.

## 2. Two builds that differ in one thing

Best is one state of the source and a switch, not two states. For the 3D view,
our routines against Thalion's:

```
VASM_EXTRA="-DFRAME_CLOCK=1 -DFC_LIGHT=1" sh tools/build_st.sh
VASM_EXTRA="-DFRAME_CLOCK=1 -DFC_LIGHT=1 -DD3_THALION=1" sh tools/build_st.sh
```

The same with `build_falcon.sh`, `build_tt.sh` and `build_mono.sh`. The second
build overwrites the first: copy `ATARI/` away in between.

| | Use it for |
|---|---|
| with `FC_LIGHT` | comparing two builds. Only the frame, the waiting and the VBL are timed, so the game runs as fast as when it is played |
| without it | finding out where the time goes. Every section is timed, and the clock itself costs about 2 %. On the ST the 2D map is slower as well, because the tile pairs are off |

## 3. The same place

A frame costs what is in view. One step to the side, and you measure something
else. So start both builds from the same save game, put there after the build
([H4](howto-4-start-anywhere.md)):

```
python3 tools/set_save_game.py --target ATARI/AMBFILES --slot 1 --map 259 \
  --x 10 --y 9 --direction 3 --name "CELLAR A" --saves ATARI/AMBFILES/SAVES
```

This is "cellar A" of chapter 12, so you can compare your figures with those
there.

## 4. The run

1. Load the save game and touch nothing for 40 seconds.
2. If it matters, turn on the spot for another 40 seconds, and then walk.
3. **Leave the game the normal way.** The figures are written at the exit, to
   `AMBFILES\FRAMECLK.TXT`. After a crash or a reset there is no file.
4. Copy the file away and give it the name of the build. The next run
   overwrites it.
5. The same with the other build. Then the first one once more: if its two runs
   differ by as much as the two builds, you have measured nothing.

## 5. Read the file

Each window of 500 VBL (10 seconds at 50 Hz) is one line, with two more below
it. An ST build in a crypt, standing still:

```
   nr  map    x    y  dir   trn   mov  vbls frames     steps vbl*100 work*100  net*100
    5  283   16   35    1     0     0   505     42    387442    1202     1146     1135
      frame VBL: min  12 max  13  hist 12:41 13:1
```

| Column | Here | |
|---|---|---|
| `map`, `x`, `y`, `dir` | 283, 16/35, east | where the party stood; 0 is north, 1 east, 2 south, 3 west |
| `trn`, `mov` | 0, 0 | in how many frames it had turned or moved. Both 0: it stood still |
| `vbl*100` | 12.02 VBL | the mean frame time |
| `work*100` | 11.46 VBL | without the waiting |
| `net*100` | 11.35 VBL | also without what the clock itself costs. **Compare this one** |
| `hist` | 41 frames of 12, one of 13 | how even it is. The same mean can be 12, 12, 12 or 8, 16, 12, and the second one stutters |

So this place runs at 12 VBL and has about half a VBL to spare. Saving 0.2 VBL
would change `net` and leave the player at 12; for 11 it takes a little over a
third of a VBL.

Behind these columns, each section has its own time per frame, in steps of 26
µs. The head of the file names the sections and says how many steps a VBL has:
767 at 50 Hz, fewer at 60 Hz.

## 6. Say what you have measured

A figure without its conditions is worth nothing a month later. With it belong:
the machine and its processor, 50 or 60 Hz, the game version, the commit, the
switches, the place, standing or moving.

## What goes wrong

- **The first window of a place is too slow.** Loading and unpacking are in it.
  Leave it out.
- **50 Hz against 60 Hz.** A VBL is shorter at 60 Hz, so the same work needs
  more of them. Compare only runs on the same monitor setting.
- **A gain in Hatari's Falcon.** It counts instructions well and memory badly. D8
  was no faster there and saved a whole VBL on the real machine.
- **A Falcon with an accelerator, or a TT with TT-RAM,** says nothing about the
  plain machine. Where memory is fast, other things are slow.
- **Another thing changed as well.** Music on or off, `COARSE_WALLS` in
  `AMBER.INF`, a monster that walked into view.
- **The section is empty.** With `D3_THALION` Thalion's routines run as one
  piece, so the sections of our routines stay at 0. Compare the whole frame.
