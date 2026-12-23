# C5. Music without a Paula

![Thalion's player on the Amiga, on the Falcon, and the YM way of the ST, STE and TT](music-without-paula.svg)

## The problem

Ambermoon's music is 32 songs by Matthias Steinwachs in
`Music.amb`, in the format of the Sonic Arranger tracker. Thalion's
code only chooses a song: `Set_music` in `HULL/VARIOUS.S` loads it with
`Load_subfile` and calls the player through the macro `music`. The
player itself is not in the released source. It is part of `AM2_CPU`,
4.9 KB of code with a jump table:

```
+0    prepare a song (offsets → pointers)
+12   start, d0 = part
+16   stop
+24   the tick: once per frame, from the library's VBL
```

The player plays on the **Paula**, the Amiga's sound chip. The Paula has
four sample channels, and each channel is a handful of registers in the
custom-chip area at `$DFF0A0`, `$DFF0B0`, `$DFF0C0`, `$DFF0D0`: where
the sample lies (`AUDxLC`), how long it is (`AUDxLEN`), the pitch as a
period (`AUDxPER`), the volume (`AUDxVOL`). `DMACON` switches channels
on and off. The player writes these registers directly, and the Paula
does the rest by herself: she reads the sample bytes from chip RAM by
DMA, at the pitch of each channel, and when a sample is done she starts
again from whatever `AUDxLC`/`AUDxLEN` say now. That is how a sample
with a loop works: the player writes the sample at the note, and in the
next tick the loop, which the Paula takes once the sample is through.
The processor spends nothing on the sound itself.

No Atari has a Paula. The Falcon has a DSP56001 and a 16-bit DAC with
DMA sound; the STE and the TT have 8-bit DMA sound; every ST has the
YM2149, a sound generator with three square-wave voices that plays no
samples.

## The idea

There were three ways:

- **Convert the songs** into a format an Atari player knows. That would
  be a converter's idea of Sonic Arranger, and a second copy of
  Thalion's data.
- **Write a Sonic Arranger player** for the Atari. That would be a
  rebuild of a routine Thalion did write, with every effect to be
  found again.
- **Keep Thalion's player and give it a Paula.** The player stays as
  it is; only the hardware it writes to is replaced.

The project takes the third way on the Falcon. For the machines that
cannot afford it, there is a fourth: an arrangement someone else made
for the YM.

### The player stays Thalion's

The build takes the player's code from `AM2_CPU`, as it takes the
3D rasterisers (C0, the third way). Its instructions stay the same;
only their hardware operands are bent at build time; a hardware address
outside these ranges stops the build:

```
$DFFxxx   → Paula_schatten+xxx    the Paula registers, DMACON, VHPOSR
$BFDxxx   → Cia_b_attrappe+xxx    CIA-B timer A (the Amiga's tempo timer)
$BFE001   → Cia_a_filter          the low-pass filter bit
$4        → Musik_exec_zeiger     ExecBase, only in +4, +8, +20
```

`Paula_schatten` is `$200` bytes of memory with the layout of the
custom registers, so the player's offsets (`lea $DFF0A0,a3`,
`move.w d0,8(a3)`) hold unchanged. Thalion's `Set_music` writes
`DMACON` too, through Thalion's name `Custom`; in our include file
`Custom` is the same shadow block. The other entries (+4 and +8 add and
remove an interrupt, +20 plays a sound effect) are never called by the
game; their exec calls find a dummy that answers "nothing there".

### A shadow is enough

A shadow block only works if the mixer, reading it from time to time,
sees everything a Paula would have seen. Counted in the player's code,
every write to the Paula falls into the tick, into start or into stop,
in a fixed order: at a note, `DMACON` off, `AUDxLC` and `AUDxLEN` onto the
sample; at the end of the tick, `DMACON` on. In the next tick `AUDxLC`
and `AUDxLEN` onto the loop. So the mixer reads the shadow **after every
tick**:

- `DMACON` with bit 15 set restarts the channels named in it from
  `AUDxLC`/`AUDxLEN`. The "off" before it is lost in the same tick, but
  a channel that is switched off and not struck again is silent anyway.
  The mixer clears `DMACON` after reading it.
- `AUDxLC`/`AUDxLEN` without a restart take effect when the channel's
  current block is through, as on the Paula. That is the loop.
- Period and volume count from the next 1/50 s of sound.

Two traps are caught: one place in the player writes only a word into
`AUDxLC`, leaving an address outside memory with the volume at 0, so a
block outside memory is not read and the channel plays silence until it
reloads. And the synthesizer sounds play from a 128-byte buffer in the
player's channel record that the player rewrites every tick, so the mixer
reads memory, not a copy made earlier.

### The sound keeps time

On the Amiga the tick comes from the VBL, 50 times a second in PAL. The
Falcon runs at 50 or 60 Hz, depending on the monitor. So the tick comes
from the sound instead: for every 1/50 s of sound the mixer makes (246
values at 12 292 Hz), it calls the player's `+24` once. At VGA the
music does not run faster, and a frame that takes longer than a VBL
does not slow it down; `Mischer_vbl`, called once per VBL, only mixes
ahead until the lead is filled again.

### The mixer: DSP or processor

The mixer does the Paula's work: per channel a pointer, a length and a
position in 16.16 fixed point; the step from the period
(3 546 895 / period / 12 292); the volume through a table; channels 0
and 3 to the left, 1 and 2 to the right; 16-bit stereo at 12 292 Hz.
The low-pass filter is not reproduced. It runs in two forms, chosen by
`MUSIC=` in `AMBER.INF`:

- **On the DSP** (`MUSIC=DSP`, the default). `MUSIK_DSP.A56` runs on the
  DSP56001 and sends its values over the SSI and the sound matrix to the
  DAC. The processor still calls the tick and follows each channel
  through its blocks; what crosses the host port is little: when a new
  song starts, its whole sample area is loaded into the DSP's X memory
  once (up to 47 872 bytes; the largest song has 42 640), and from then
  on each 1/50 s of sound needs only a few values per channel: step,
  position, volume, and where in the DSP it reads. Changed synthesizer
  buffers go along. If the DSP is taken by another program, the
  processor mixes; if it stops answering, the music stops and the game
  goes on.
- **On the processor** (`MUSIC=CPU`): the 68030 mixes into a ring in
  ST-RAM that the DMA sound plays. This is the TT's only way: it has no
  DSP and no sound system's XBIOS functions, but the STE's DMA sound, and
  the mixer writes its registers directly, in 8-bit stereo at 12 517 Hz
  instead of 16-bit at 12 292 Hz (chapter 8).

Measured on the hardware, the processor's mixing costs about a fifth of
each VBL, the DSP way about a tenth. Thalion's tick itself costs about
2 % either way.

The mixer is a module of its own, `musik/MISCHER.S`, shared by the game,
the intro and the extro: the caller hands it a parameter block with its
shadow block, its tick routine and Thalion's "music on" flag. The
intro and extro carry their own build of the player, so they leave out
the fields that let the DSP keep the samples; then the processor sends
each channel's bytes to the DSP, which costs host-port time and nothing
else.

`Mischer_remove` puts the sound registers back as they were at start:
after the game the desktop clicks again.

### The YM: someone else's arrangement

A plain ST has no sample sound at all, and on an 8 MHz 68000 the
mixer would take time the game needs. Here the project takes a
different route: Big Alec's arrangement of the Ambermoon songs for the
YM2149, first released on the disk "Ambermoon Music Demo" and kept in
the SNDH archive. It is not in the repository and not in the release packages.
The build reads the SNDH file (`AMBER_YMSNDH`), takes the player and
its 18 pieces out of it into `MUSIK_YM.BIN`, and checks the result by
SHA-256. The player is position-independent and drives the YM from MFP
timers A and D; the SNDH version used timer B, which is the ST's raster
interrupt, so the build binds those places back to timer D, each byte
checked.

`Music_routine`, the name Thalion's macro `music` jumps through, is our
switch in front of Thalion's player (`Sa_spieler`). Without YM it passes
every call on. With YM, the start looks Thalion's song number up in
`MUSIK_YM.INF` and starts that YM piece; 14 of Thalion's 32 songs have
one, the others stay silent. The YM player's tick runs once per 1/50 s, counted on the system's
200 Hz timer, so here too the VBL rate does not set the tempo.
Without the SNDH file the build goes on, and the YM stays silent.

### Which machine plays what

| | Game | Intro, extro |
|---|---|---|
| Falcon | `MUSIC=`: `DSP` (default), `CPU`, `YM`, `OFF` | the mixer, `DSP` or `CPU`; `OFF` silent |
| ST, STE, also with the SM124 | the YM; `MUSIC=OFF` silent | no music: no YM version of those songs is known |
| TT | `MUSIC=`: `CPU` (default; `DSP` in the file means `CPU`), `YM`, `OFF` | the mixer on the processor; `OFF` silent |

The ST engine is built without the mixer (`MACHINE_YM_ONLY` in
`vorspann.i`); it needs the Falcon's sound or the STE's DMA sound at
12 517 Hz, which a plain ST lacks, and would add over 40 KB. The TT build
keeps the mixer, without the DSP part (`MACHINE_YM_ONLY` is 0 there). The
fantasy intro has no music on any machine. With `VARIANT=ST` a Falcon or TT runs the ST's
programs, and with them the YM.

## In the code

| Routine | What it does |
|---|---|
| `Sa_spieler` | Thalion's player from `AM2_CPU` (`tools/am2cpu_code.py` takes it and bends its operands) |
| `Music_routine`, `mw_start` | `HULL/MUSIK_YM.S`: the switch in front of the player; YM start by `MUSIK_YM.INF` |
| `Paula_schatten`, `Cia_b_attrappe`, `Cia_a_filter` | `HULL/MUSIK_SUP.S`: the shadow blocks; `Custom` is `Paula_schatten` |
| `Musik_install`, `Musik_vbl`, `Musik_remove` | `HULL/MUSIK_SUP.S`: the choice from `MUSIC=`, then the mixer or the YM |
| `mu_ring_holen` | `HULL/MUSIK_SUP.S`: the processor's DMA ring in ST-RAM, cleared |
| `Mischer_install`, `Mischer_vbl`, `Mischer_remove` | `musik/MISCHER.S`: the mixer with its parameter block |
| `mk_holen` | follows a channel through its blocks and loops |
| `md_proben`, `md_planen`, `md_synth` | the DSP way: samples into the DSP at a new song, per 1/50 s where each channel reads, changed synthesizer buffers |
| `MUSIK_DSP.A56` | the mixer on the DSP56001 (`musik/musik_dsp.dsp`, the assembled image) |
| `ym_install`, `ym_vbl`, `ym_inf_lesen` | `HULL/MUSIK_YM.S`: Big Alec's player, `MUSIK_YM.INF` |
| `Musik_mischen` | `amiga/AMIGA_MUSIK.S`: the intro's and extro's player on the same mixer |

`tools/ym_extract.py` makes `MUSIK_YM.BIN`; `tools/musik_dsp.sh` makes
the DSP image. Reference: [chapter 8](08-files-music-amiga.md), music;
[chapter 10](10-amiga-layer.md), music in the intros. For players:
`docs/testers/install-and-music.md`.
