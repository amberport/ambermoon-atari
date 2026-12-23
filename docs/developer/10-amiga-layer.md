# 10. The Amiga layer: fantasy intro, intro, extro

![Thalion's binaries on an Amiga made of memory](amiga-layer.svg)

The game reaches the hardware only through Thalion's library (chapter 2),
so rebuilding the library is enough. The three programs around the game
are different. They are Amiga programs that write to the custom chips
directly, and two of them exist only as binaries. For them we do not
rebuild a library. **We emulate the part of the Amiga they touch**, and
let Thalion's code run on top of it.

This chapter describes that layer.

## The programs

| | Fantasy intro | Intro | Extro |
|---|---|---|---|
| Thalion's file | `Fantasy_intro` (Imploder) | `Ambermoon_intro` | `Ambermoon_extro` (Imploder) |
| Source | **`FAIRY.S`**, part of the program | none | none |
| Ours | `FANTASY.TOS` | `INTRO.TOS` | `EXTRO.TOS` |
| Unit | `fantasy/fantasy.s` | `intro/intro.s` | `extro/extro.s` |
| Layer below | `fantasy/FEE_SUP.S`, `STARS_FALCON.S` (own) | `amiga/AMIGA_RAHMEN.S` | `amiga/AMIGA_RAHMEN.S` |
| Hands back | nothing | menu choice 0/1/3 | 0 |
| Music | none (Thalion's has none) | `INTROMUS.DAT` | `EXTROMUS.DAT` |
| On the ST | `FANTSYST.TOS`, `fantasy_st/` | `INTROST.TOS`, `intro_st/` | `EXTROST.TOS`, `extro_st/` |
| On the TT | `FANTSYTT.TOS`, the same sources | `INTROTT.TOS`, the same sources | `EXTROTT.TOS`, the same sources |
| On the SM124 | `FANTSYMO.TOS`, the ST's folder with `-DZIEL_MONO=1` | `INTROMO.TOS`, the same way | `EXTROMO.TOS`, the same way |

The loader `AMBER.TOS` (`lader/lader.s`, plain 68000) starts them in
Thalion's order and passes a single character on the command line; chapter 3
has the table. Each program also runs alone.

Intro and extro share the Amiga layer in `amiga/`: `AMIGA_RAHMEN.S`,
`AMIGA_ZIEL.S`, `AMIGA_BLIT.S` (the Amiga blitter in software),
`AMIGA_MUSIK.S`, `AMIGA_MESSEN.S` (measurement builds) and
`amiga_vorspann.i`. Per program only `start`, the hand-over record
`Uebergabe` and the K3 routines (below) remain: `intro/INTRO_SUP.S` with
`INTRO_ZOOM.S` and `INTRO_CLOUDS.S`, `extro/EXTRO_SUP.S`. The fantasy
intro has its own layer and takes from `amiga/` only the emergency exit
`AMIGA_NOTAUS.S`. The ST builds its three programs in their own folders
(below, "The ST"); the TT builds the Falcon's, with `-DZIEL_TT=1`
(below, "The TT").

## The exception to goal 1

These three programs only play; there is no interaction except the
intro's start menu. For them we allow our own
routines in place of Thalion's at bottlenecks, graphics in Atari format
and precomputation. **Sequence, texts, colours and timing stay
Thalion's**, and so does the start menu. The game has no such exception.

In practice that means three kinds of code in these programs:

| Kind | What | Example |
|---|---|---|
| Thalion's, unchanged | the binary or the source, assembled or taken over at build time | `FAIRY.S`; hunks 0–6 of `Ambermoon_intro` |
| Thalion's, rebound | the same bytes, with hardware operands bent onto our memory (K1) or a blitter start turned into a trap (K2) | `move.w #imm,$58(a6)` → `trap #8` |
| Ours, in Thalion's place | a jump out of Thalion's code into ours (K3), a hook Thalion's code calls, or a routine rewritten after Thalion's | the intro's zoom (`INTRO_ZOOM.S`) and clouds (`INTRO_CLOUDS.S`); `Fee_ablauf`, `Magic_falcon` |

## How Thalion's code gets into the build

### With source: `FAIRY.S`

`fantasy/fantasy.s` includes `fee_vorspann.i`, `build/fantasy_werte.i`,
our `FEE_SUP.S` and `STARS_FALCON.S`, Thalion's unchanged `FAIRY.S`,
`build/fantasy_daten.i` and the graphics in Falcon format from
`build/falcon_fantasy/` (`tools/fantasy_bauen.sh`). It stops the build
if the graphics have another row count, line length, bank row or fairy
frame size than `FAIRY.S` and our layer expect.

1. `tools/fantasy_auszug.py` unpacks `Fantasy_intro`, assembles `FAIRY.S`
   and compares it with the binary (equal apart from 21 short-form
   instructions and 4 branch widths; in another version of
   the game through the map below). From the relocations it
   learns where the 27 names `FAIRY.S` uses but does not define lie
   (graphics in hunk 2, variables in hunk 3) and writes them out with
   the constants. Hunk 2 goes in as `incbin`. Thalion's fade, screen swap
   and tables from hunk 1 come along as code.
2. After linking, `tools/fairy_umbiegen.py` finds exactly the ten
   `$DFFxxx` operands in `FAIRY.S` and bends them onto `Amiga_register`
   (K1). Any other count stops the build.
3. Thalion's main sequence (hunk 1 `$110`–`$2B0`) is not part of
   `FAIRY.S` and hangs on copper, CIA and DMA. `Fee_ablauf` (`FEE_SUP.S`)
   is a rewrite of it, in Thalion's order and with Thalion's values; the
   hunk offsets stand in its comments.
4. `tools/fantasy_st_data.py --falcon`, the ST's tool with a Falcon
   switch, writes background, fairy and logo in Falcon format (8 planes,
   the Amiga colours, nothing reduced) and the stars as compiled code
   per image and shift (the same method on both machines). Nothing of the fantasy intro is converted at run time.

### Without source: `tools/amiga_programm.py`

`python3 tools/amiga_programm.py intro|extro` reads the file from
`Amberfiles/` (`read_program`: an imploded extro is unpacked first by
`tools/imploder_exe.py`), splits it into hunks and writes:

- `build/<name>_hunks.i`: the code hunk and the data hunks with
  relocations as `dc.w`, every relocation as `dc.l <Label>N+offset`; the
  BSS hunks as `ds.b`. The labels are `Intro_h0` … `Intro_h6`,
  `Extro_h1` … `Extro_h6` (the extro starts at hunk 1, as the Imploder
  numbers them). Then one `equ` for each place name our sources use
  (below).
- `build/<name>_hN.bin`: data hunks without relocations, for `incbin`.
- `K2_tabelle`: the blitter starts (below).

The table `PROGRAMME` in the tool holds, per program, the hunk layout,
the number of relocations and every rebound place, all as in German 1.20.
Hunks and disassemblies never enter the repository.

### Other versions of the game: `tools/amiga_places.py`

Versions 1.01, 1.07 and 1.21 have the same programs with insertions and
deletions. All places in our tables and sources stay those of **1.20**;
`amiga_places.py` moves them to the file the build reads.

**The names.** Our sources write a place of Thalion's program as
`<label><hunk>_<hex>`, with the 1.20 offset: `Intro_h5_12148` for Thalion's
variable at hunk 5 `$12148`, `Extro_h1_EBC`.
The hunks file gets one `equ` per name it finds in `intro/`, `extro/`,
`intro_st/`, `extro_st/` and `amiga/`, with the offset of the version it
reads. A bare hunk label (`jsr Intro_h0`) stays: those are hunk bounds. A
new place is written the same way; if it has no counterpart in another
version, that version's build stops and names it. `amiga_names_convert.py`
converts the old form `Intro_h5+$12148`; with `--check` it is a source
check, because the old form would keep the 1.20 offset in every other
version without an error.

**The map.** `tools/amiga_places_maps.py` holds, per program file by its
SHA-1, the ranges of each hunk and where they lie in that file, numbers
only; `tools/amiga_places_generate.py` makes it. It serves the K1, K2 and K3
tables of `amiga_programm.py`, the ST's hooks in `intro_st_program.py` and
`extro_st_program.py`, the picture lists of `extro_st_data.py` and the
tables of `fantasy_auszug.py`. A file the map does not know must have the
hunk sizes of 1.20 and is then checked as before; anything else stops the
build.

**What is proved on the file.** The counts of relocations, `$DFFxxx`,
`$BFE001` and the ExecBase sites come from the map. The six bytes of a K3
site must be 1.20's, except branch displacements and relocated longwords
whose targets the map moves alike.

**Two known code differences:**

- **English extro, 1.20 `$596`:** behind `bsr $EBC`, Thalion checks the
  joystick fire button (`btst #7,$BFE001` and `beq.s`, 10 bytes). Our CIA-A
  only ever clears bit 6, so the branch is never taken. The K3 hook skips
  these bytes, which are checked byte for byte (`INSERTIONS` in
  `amiga_places.py`).
- **Fantasy intro 1.01:** the two `nop` before the `rte` of `level3`, which
  `FAIRY.S` and 1.20 have, are missing in 1.01. We build `FAIRY.S` as it is;
  only the comparison skips them, and only for a mapped version
  (`fantasy_auszug.py`).

French 1.21's extro is not imploded: six plain hunks, the code of Thalion's
1.01 extro with French texts. `read_program` reads both forms. Czech and
Polish 1.22 bring an intro and an extro of their own (other code, more
hunks); they are no case for the map. `amiga_programm.py --thalions
intro|extro` compares the hunks, in number and kind, with Thalion's
program and exits with 3 and the reason if they differ; the builds then
make no intro or extro for that language (chapter 9).

The three kinds of rebinding:

| | What is replaced | By | Count (intro / extro) |
|---|---|---|---|
| **K1** | operands `$DFF000`–`$DFF1FF`, `$BFE001`, and the four `movea.l $4,An` that read ExecBase | `Amiga_register`+offset, `Amiga_cia_a`, `Exec_zeiger` | 39+7+4 / 24+4+4 |
| **K2** | the first word of each instruction that writes BLTSIZE | `trap #8` | 18 / 2 |
| **K3** | one 6-byte instruction at a bottleneck | `jmp <our routine>` | 29 / 3 |

Thalion mostly addresses the chips through `lea $DFF000,a6`. With the
base of that `lea` bent, every `xx(a6)` access lands in our block too, so
K1 needs only the operands, not the 224 `a6` accesses.

K3 checks the six original bytes and refuses to cover a K1, K2 or
relocation site. Our routine performs the covered instruction itself
before it returns into Thalion's path. The K3 sites, with their 1.20
offsets:

| Program | Place | Routine | Why |
|---|---|---|---|
| intro | `$1C98` | `Zoom_eigen` (`INTRO_ZOOM.S`) | Thalion zooms with one blit per target column; ours writes each target word once |
| intro | `$24BE` | `Intro_umschalten` | a new copper list takes effect from the next frame (switch timing, below) |
| intro | `$137E` | `Zoom_loeschen` | also clears plane 4 of the hidden screen (white frame before the zoom) |
| intro | `$2824` | `Thalion_vbl_ende` | our display after Thalion's VBL work, before its `rte` |
| intro | `$1E0`, `$4F4`, `$AD4`, `$D00` | `Logo_begin`, `Raum_anfang`, `Meteor_anfang`, `Clouds_begin` | the table of screens in the target format per scene |
| intro | `$3C0`, `$F4E`, `$FB2` | `Logo_end`, `Menu_hold`, `Menu_begin` | Thalion changes the screens' format: the picture is held (`Display_hold`), at `$FB2` the converted menu begins (`Display_release`) |
| intro | `$294E`, `$1A42`, `$776`, `$B40`, `$169C`, `$12C0` | `Raum_loeschen`, `Sterne_setzen`, `Stadt_raum`, `Stadt_meteor`, `Anim_eor`, `Kopie_vorn_hinten` | Thalion's CPU writing every frame: ours writes the target |
| intro | `$21E`, `$2646`, `$310`, `$DA2`, `$1270` | `Logo_clear`, `Logo_stars`, `Presents_row`, `Clouds_fill`, `Clouds_column` | the same in the logo phase and the cloud scene: clearing, the stars in Thalion's VBL, the PRESENTS wipe, the fill, two columns of the menu picture |
| intro | `$E3A` | `Clouds_draw` (`INTRO_CLOUDS.S`) | Thalion's four cloud blits a frame took most of a frame in software; ours puts preshifted clouds straight into the target |
| intro | `$14E6` | `Logo_stages` | Thalion computes the logo's zoom stages in the hidden screen as 4 planes; ours hands it a scratch screen (`Logo_scratch`), so the hidden screen stays a 5-plane target |
| intro | `$7BA`, `$994`/`$A36`, `$6EE`, `$D74` | `Stadt_text`, `Twinlake_vorher/nachher`, `Bild_holen`, `Clouds_background` | Thalion's CPU once per scene, between fetch and bring; a reader after fetching |
| extro | `$2EC` | `Extro_nach_kopie` | after Thalion's CPU copy into both screens: bring them into the target format |
| extro | `$1E8`, `$596` | `Extro_umschalten_1/2` | switch timing, as in the intro |

## The Amiga as a block of memory

The programs see an Amiga made of memory:

| Amiga | Ours | Fed by |
|---|---|---|
| custom chips `$DFF000` | `Amiga_register`, a shadow block; offsets `AR_*` in `amiga_vorspann.i` | Thalion's writes land here; we read them in the VBL |
| CIA-A port A (`$BFE001`) | `Amiga_cia_a`, bit 6 = left button | `Amiga_maus` |
| ExecBase (`$4`) | `Exec_zeiger` → `Exec_basis`, `Gfx_basis` | `Bibliothek_anlegen` |
| VBR | 0 (`AttnFlags` = 0: no 68010+, Thalion takes VBR 0) | – |
| level-3 vector `$6C` | Thalion's VBL, where Thalion puts it | our VBL at `$70` jumps there |
| `trap #0` (`$80`) | Thalion's main program in supervisor mode | Thalion sets it |
| `trap #8` (`$A0`) | `K2_trap` | `Amiga_einrichten` |

**The operating system.** Thalion's frame calls exactly five library
functions: `OpenLibrary`, `CloseLibrary`, `Supervisor`, `LoadView`,
`WaitTOF`. `Bibliothek_anlegen` builds a jump table below each base, as
on the Amiga. Every other entry points to `Bib_fehlt`, which notes the
offset; `Fehlende_melden` reports it after the end. No `dos.library`:
the programs read no files (music aside, which we load ourselves).

**The mouse.** `Amiga_maus` hangs in the IKBD mouse vector and turns
each packet into what Thalion reads: the left button in `Amiga_cia_a`
bit 6, the right in `POTGOR` bit 10 (0 = pressed), the movement added
to the counters in `JOY0DAT`.

## One frame

```
VBL ($70) -> Amiga_vbl                      amiga/AMIGA_RAHMEN.S
  _frclock + 1, Vbl_zaehler + 1             TOS waits on _frclock, even after bombs
  Farben_schreiben                          last VBL's colours, only the changed ones
  Anzeige_vbl                               unless THALION_VBL: then at the end of Thalion's VBL
    Zeiger_weg                              background under the last pointer back
    Liste_lesen                             copper list + BPLCON0/BPL1MOD/DIW -> Zustand
    Anzeige_nachfuehren                     a target screen: point the Videl at it; else
                                            changed: convert all, switch; else roll up to 32
                                            lines behind the beam (Roll_strahl)
    Zeiger_zeichnen                         sprites 0/1 as the mouse pointer
    Farben_rechnen                          32 colours -> bank 0, copper colours -> bank 1,
                                            into Farben_neu
  Mischer_vbl                               music: fill the sound buffer (musik/MISCHER.S);
                                            with THALION_VBL also at the end of Thalion's VBL
  jump to ($6C)                             Thalion's level-3 VBL, ends in rte
```

The display comes before the mixer so that it starts right after the
picture; behind the mixer it mostly started inside the picture (measured
on the Falcon). The
mixer keeps three pieces of sound ahead and does not mind the later call.

`Amiga_vbl` replaces the TOS VBL entirely, so it counts `_frclock`
itself: TOS waits on it after bombs, and without it the emergency exit
hangs.

The intro defines `THALION_VBL`: while Thalion's handler is installed,
`Amiga_vbl` only jumps there, and `Thalion_vbl_ende` (K3 at the common
end of that handler) calls `Anzeige_vbl` after Thalion's work. Stars,
colours and pointer then appear in the frame Thalion wrote them for.

The fantasy intro has its own VBL (`Fee_vbl`, `FEE_SUP.S`): picture
base, colours, the fairy (`Fairy_put`), then Thalion's `level3` from
`FAIRY.S`.

## The picture

### From copper list to Falcon screen

On the Amiga, Thalion's copper list names the plane pointers and,
optionally, a wait for a raster line followed by colour changes;
`BPLCON0`, `BPL1MOD` and `DIWSTRT`/`DIWSTOP` name planes, line length and
window. `Liste_lesen` reads exactly that into `Zustand` (`Z_EBENEN`,
`Z_ABSTAND`, `Z_VSTART`/`Z_VSTOP`, `Z_TEILUNG`, `Z_ZEIGER`, and in
`Z_LISTE` the planes the list has pointers for) and the colour changes
into `Teil_farben` (at most 8).

Thalion sometimes writes a list for a new plane count first and
`BPLCON0`/`BPL1MOD` only after the next VBL (the intro's menu, `$FA0` and
`$FAE`); on the Amiga the registers are in place before the list is
shown. So `Anzeige_nachfuehren` lets such a list wait (`Z_LISTE` differs
from `Z_EBENEN` and from the last list's count) and keeps the shown
picture, at most `LISTE_WARTEN` times.

Thalion's screens are Amiga format: up to five planes, line-interleaved.
The Falcon shows 8 planes, word-interleaved (chapter 6). Where a screen
is not in the target format (next section), two Falcon screens
(`Falcon_vorn` shown, `Falcon_hinten` hidden) take the converted picture.
Today that is only the intro's start menu (and a fallback the
measurement build counts, expected 0):

- **Changed state** (another screen, window or plane count):
  `Ganz_umsetzen` converts the whole picture into the hidden Falcon
  screen, then the two swap (`Basis_setzen`).
- **Same state:** `Bereich_umsetzen` follows up `ROLLZEILEN` (32) lines
  per VBL on the shown screen, for code that draws into the shown screen
  (the start menu, the intro's stars). `Roll_strahl` first reads the
  Videl's video counter and lets through only lines the beam has already
  passed in this frame, or a band at least `ROLL_VORLAUF` (64) lines
  ahead of it; otherwise the band waits for the next VBL. Writing where
  the Videl reads gives garbage lines in the picture (measured on the
  Falcon: 27 % of the rolls).
- `Lage_rechnen` places the Amiga window: picture line *r* stands on
  raster line `VSTART`+*r* on the Amiga, on Falcon line
  `VSTART`−`$2C`+*r*−`Anzeige_erste` here. Lines outside the window are
  black.
- The conversion runs on the Falcon blitter, one blit per plane, in HOG
  mode, in pieces (`Ebene_blit`, `Blit_starten`; "The blitter", below).

**Lines.** On RGB the layer always sets PAL (Thalion counts VBLs for
50 Hz) and stretches the Videl from 200 to 256 lines (`Videl_256`) where
the timing allows; on VGA it is 240 lines at 60 Hz. The intro is aligned
at the top (`Anzeige_erste` 0); the extro (`ANZEIGE_MITTIG`) cuts its 256
lines evenly at top and bottom.

### Screens in the target format (`AMIGA_ZIEL.S`)

Converting every frame is the main cost. A program can therefore name
Thalion screens that the Videl shows directly: `Schirm_tabelle` with the
macro `SCHIRM` (address, lines, planes). The extro names its two screens
for the whole run (`Extro_h6_2E90`, 256 lines, 5 planes). The intro
changes the table per scene with `Schirme_wechseln` (a0 = table or 0):

| Scene | Thalion's screens | Table from |
|---|---|---|
| logo phase, `$190`–`$3C0` | 320 × 200 × 5 | `$1E0` (`Logo_begin`, `Screens_logo`) |
| space, Twinlake, city, `$4F4`–`$D00` | 320 × 236 × 4 | `$4F4` (`Raum_anfang`) |
| meteors | the same, 200 lines | `$AD4` (`Meteor_anfang`) |
| LYRAMION and the clouds, `$D00`–`$F4E` | 320 × 256 × 4 | `$D00` (`Clouds_begin`, `Screens_clouds`) |
| start menu, from `$F4E` | 320 × 256 × 5 | none: converted |

The menu stays converted: in a target Thalion's menu would write into
the picture shown, and the pointer would have to go before every blit of
the highlight, so it hangs and jumps. Converted, Thalion writes only its
own screens. Under `AMIGA_MESSEN` the measurement counts
what the VBL still converts (`Anz_umgesetzt`, `Anz_gerollt`); outside the
menu it is 0.

- `Schirme_anlegen` creates a **target screen** in Falcon format for
  each, with `ZIEL_RAND_ZEILEN` black lines above and below it, and clears it whole.
  The target screen is authoritative. Thalion's Amiga screen stays as a
  **staging buffer**, each line with a "valid" flag.
- `Schirme_wechseln` fetches the old table's screens whole into their
  buffers first, then sets up the new table; the next VBL judges the
  display anew.
- **The picture is held** where Thalion changes the format of its
  screens with the CPU before the next table comes: logo → space
  (`$3C0`–`$4F4`, 5 → 4 planes), any scene → clouds (`$D00`), clouds →
  menu (`$F4E`–`$FB2`, 4 → 5 planes), and at the meteor scene (`$AD4`),
  whose table comes before Thalion writes the 200-line window.
  `Display_hold` (`AMIGA_RAHMEN.S`) copies the picture shown into the
  hidden Falcon screen, shows it from there and removes the table;
  until a copper list can be shown directly again, nothing is converted.
  At `$FB2` `Display_release` lets the VBL convert the menu.
- `Anzeige_direkt`: if the copper list shows such a screen, the Videl
  points straight at the target screen; only the bank plane is redrawn
  when the split moves. The window must lie in the screen; above it the
  black margin shows, and below it either the display ends or the screen
  does (the lines below `SCH_ZEILEN` stay black).
- **Blits** are redirected in `Amiga_blit` → `Bl_umlenken`. If only D
  lies in the screen (or C = D) and there is a direct path
  (`Bl_ziel_waehlen`), the blit writes the target screen and the staging
  lines become invalid: `Bl_ziel_d8` (`$D8`, the extro's scroll text),
  `Bl_ziel_ca` (`$CA` with C = D), `Bl_ziel_f0` (copy, the logo stages),
  `Bl_ziel_allg` (any other minterm with C = D or without C, the menu
  picture's text). A channel touches a screen by its whole range, not by
  its start; when a blit's first word only gives D = C
  (`Bl_erstes_wort`), the path starts with the second. Otherwise the
  touched lines are fetched into the staging buffer, Thalion's blit runs
  there unchanged, and the D lines are brought back to the target.
- **CPU writes** cannot be redirected. At the places we know (K3), the
  layer brings the lines over afterwards (`Alle_bringen`), or fetches
  them before and brings them after (`Schirm_vorher`, `Schirm_nachher`).
  Where Thalion writes every frame, the intro has its own routine that
  writes the target and marks the buffer lines invalid
  (`Zeilen_ungueltig`; clearing: `Ziel_loeschen`). Every writer marks
  the lines invalid **before** it writes the target, not after. The list
  is in `intro/INTRO_SUP.S`.
- **The clouds** before the menu (`INTRO_CLOUDS.S`, K3 at `$E3A`):
  Thalion draws four clouds a frame with `$CA` blits (`$4E2A`), cheap on
  the Amiga, most of a frame through our software blitter.
  `Clouds_prepare` shifts both clouds once at the start into all 16
  positions, in the target's format (per 16-pixel group the inverted
  mask and planes 0–3, the cloud already masked; 2 × 192 KB).
  `Clouds_draw` then writes them with the CPU straight into the target:
  a group the mask covers whole is written, a free one skipped, only the
  rest reads the target. Pixel for pixel Thalion's result, clipped at
  both edges; planes 4–7 stay. The two columns of the menu picture that
  Thalion's loop draws per frame go in with the Falcon blitter
  (`Clouds_column`, `INTRO_SUP.S`).
- **The logo's stars.** Thalion's VBL clears plane 4 of the shown screen
  and sets 150 stars. `Logo_stars` (K3 at `$2646`) walks Thalion's tracks
  the same way and sets them into plane 4 of the shown target, clearing
  only the words it set there last time.
- **Not into the picture still shown** (`Ziel_frei`). A new base
  (`Basis_setzen`) takes over at the next VBL; until then the Videl shows
  `Basis_vorher` (`Basis_wartet`, cleared in `Amiga_vbl`). Thalion's cloud
  loop waits only until 2 VBL have passed since the frame began, so a
  frame that takes longer goes on into the screen still shown: frame
  *n*+2 over *n* before *n*+1 came, a white flicker. Before a
  direct write into a target, `Ziel_frei` waits for that VBL if the
  Videl still shows it: in `Bl_umlenken` (D's screen), `Clouds_column`
  and `Clouds_draw`. Not in the switch itself: Thalion waits for the next
  VBL right after a new copper list in seven places (`$288A`), and a wait
  there would halve those scenes' frame rate. Inside the VBL or with it
  held off, `Ziel_frei` returns at once.
- The format is three values in `amiga_vorspann.i`: `ZIEL_EBENEN`,
  `ZIEL_ZEILE`, `ZIEL_WORT` (Falcon 8, 320, 16). The ST would be 4, 160,
  8; the code computes only with these.

### When a new picture takes effect

Measured on the Falcon: the Videl latches the picture
base before our VBL runs. A base written in the VBL therefore takes
effect one frame later than on the Amiga, where Thalion sets the copper
list during the frame. Thalion would then draw into the screen that is
still shown. The fix: write the base as soon as Thalion switches, not in
the VBL.

| Program | Where | How |
|---|---|---|
| fantasy intro | `Anzeige_setzen` (in `Fee_ablauf`, after Thalion's and our screen swap) | drops the fairy's save-under on the old screen, draws the fairy into the new one, then writes the base |
| intro | K3 `Intro_umschalten` → `Anzeige_umschalten` | converts a changed picture at once, writes the base |
| extro | K3 `Extro_umschalten_1/2` → `Anzeige_sofort` | sets the base of a target screen at once |

## Colours

The Amiga programs have 32 colours per screen area, and the copper can
change some in the middle of the frame. On the Falcon this becomes
**two colour banks, chosen by plane 5** of each pixel, the same idea as
the game's banks (chapter 6) on a smaller scale:

```
Falcon plane 5 = 0  ->  registers  0-31   bank 0: the 32 colours Thalion wrote to $DFF180
Falcon plane 5 = 1  ->  registers 32-63   bank 1: the same, with the copper's changes
planes 6, 7 = 0
```

- `Farben_rechnen` fills bank 0 from `Amiga_register+AR_COLOR00` and copies
  it to bank 1, then overwrites the registers from `Teil_farben` there,
  all in `Farben_neu`. `Farben_schreiben`, the first thing in the next
  `Amiga_vbl`, writes into the Videl only what differs from `Farben_alt`:
  writing the palette while the picture runs makes garbage stripes. So
  the colours follow Thalion one frame later, as a new
  picture base does.
- The bank plane is set from `Z_TEILUNG`, the raster line the copper
  list waits for (`Bank_setzen`). Without a wait there is only bank 0.
- The fantasy intro is the fixed case: its copper list reloads six
  colours at raster line `$AE`, picture line 134 (`WECHSELZEILE`;
  bank 1 takes them from `Palette_unten`). Plane 5 of its Falcon screens comes with
  the background from the build (0 above line 134, 1 from there), planes
  6 and 7 are 0, and nothing writes them.
- Colour words: `Amiga_nach_videl` spreads 4 bits per channel to the
  Videl's 6 through `Vier_nach_acht` and writes the hardware layout
  `$RRGG00BB` directly (chapter 6, "Amiga colours on the Videl").
- Sprite colours 16–31 come from the same registers. Because the copper
  change also reaches sprites, the fairy and the pointer take the bank
  of their line too.

## The blitter

**K2.** Writing BLTSIZE into the shadow block starts nothing. So the
build puts `trap #8` there, and `K2_trap` looks up the trap's return
address in `K2_tabelle`. It takes the value the original instruction
would have written (`#imm`, `Dn` through `$58(a6)` or `(a5)`), stores it,
runs the blit with `Amiga_blit` and continues behind the original
instruction. When Thalion then polls `DMACONR`, the blitter is always
free. None of the replaced instructions sets flags the next one reads.

`FAIRY.S` has no BLTSIZE to catch; there the macro `waitblit` is the
hook (`fee_vorspann.i` → `Blitter_warten`). It does Thalion's two blit
kinds itself, in Falcon format: the `$CA` star and the `$E2` logo column.
Since `Magic_falcon` and `Dust_falcon` replace the routines that blit,
only the check build `FEECHECK` still reaches it.

**`Amiga_blit`** (`AMIGA_BLIT.S`) emulates the Amiga blitter on the CPU:
first/last word masks, shifts with the previous word carried over line
ends, fixed values without `USEx`, ascending and descending mode, every
minterm; afterwards the channel pointers stand behind the blit, as on the
Amiga (the intro relies on it). Line and fill mode are counted in
`Bl_fremd`, not executed; none of the programs uses them.

`Amiga_blit_genau` is the exact reference. In front of it, `Amiga_blit`
looks for a pattern with a tight loop; line and fill mode, blits without
D and descending blits always take the exact way:

| Path | Pattern | Used by |
|---|---|---|
| `Bl_schnell_f0` | `$F0` ascending, only A and D, A unshifted: copy | all |
| `Bl_schnell_00` | `$00` ascending, only D: clear | the intro |
| `Bl_ziel_d8`, `_ca`, `_f0`, `_allg` | blits into a target screen (above) | extro text; intro logo stages, menu text |

**What runs.** The path is chosen by the registers, not by the
program. Counted in Hatari (`INTRO.TOS` alone from the desktop to the
menu, no click): of 3025 blits 3008 went into a
target (`Bl_ziel_ca` 2584, `Bl_ziel_f0` 412, `Bl_ziel_allg` 12), 15 to
`Amiga_blit_genau`, 2 to `Bl_schnell_00`. Which call site gives which of
these blits was not measured; the last column of the table comes from
reading the code. The four cloud blits do not count here: `Clouds_draw`
replaces them (K3 at `$E3A`, above). With the target screens and our own
routines no other fast path is reached in Amiga memory; the exact way is
the fallback for every blit.

`BLIT_PRUEF` runs every fast blit through the exact path as well and
counts differences (`Bl_abweichung`); with it the fast paths are
checked, not trusted.

The **Falcon blitter** (the STE blitter) is used only by our layer: for
converting screens, for fetching and bringing target lines and for the
intro's `Clouds_column`, in HOG mode. The VBL uses it too; it waits until
the blitter is free and restores its registers afterwards.

**HOG blits in pieces**. While the blitter holds the bus in HOG
mode the CPU takes no interrupt, the keyboard ACIA's neither. The IKBD
sends a byte every 1.3 ms, and a blit over a whole plane takes longer;
after one lost byte TOS reads the mouse packets shifted, the pointer
jumps, and a menu entry was chosen without a click. `Blit_starten`
(`AMIGA_RAHMEN.S`) therefore runs a blit in pieces of about
`BLIT_STUECK` words, whole lines each; the blitter carries its
addresses on, and between two pieces the CPU takes what is pending.
"HOG mode" holds per piece.

## Sprites

The Amiga shows the mouse pointer and the fairy as hardware sprites. We
draw them into the picture:

- **Pointer** (intro menu): `Zeiger_zeichnen` reads, like sprite DMA,
  the pointers `SPR0PT`/`SPR1PT` and each sprite's control words, checks
  `SPREN` in the last `DMACON` write, and draws sprite 0 (and 1 when
  attached: colours 16–31) into the picture shown (`Basis_jetzt`),
  planes 0–4; plane 5 keeps the bank. In a scene with a table that is
  the target screen shown, so before anyone writes or reads a target the
  pointer goes (`Zeiger_weg`: in `Bl_umlenken` with the VBL held off, in
  `Schirme_wechseln`, in `Display_hold`); the next VBL draws it again.
- **Fairy** (`Fairy_put`, `FEE_SUP.S`; at 50 Hz, as the Amiga's
  sprites): in every VBL on the shown screen. It puts back what it
  covered last time (planes 0–4, `Fee_rettung`), saves the new place and
  draws the fairy there: frame and place from the sprite pointers and
  control words `level3` wrote, the frame from 16 preshifts made at the
  start during the fade-in (`Fairy_shift_*`, 1.1 MB from `Mxalloc`;
  without it no fairy). Planes 0–3 take the sprite value, plane 4 the
  mask (colours 16–31); plane 5 stays the line's bank, as the copper
  changes the sprite colours too. One frame late: drawn is what `level3`
  set in the previous VBL, so Thalion's `rte` stays untouched.

## Music (`AMIGA_MUSIK.S`)

On the Amiga the loader hands each program a pointer to the music player
in `Uebergabe+0`. Thalion calls it at `+0` (init), `+12` (start, `d0` =
part), `+16` (stop) and from its VBL at `+24` (the beat).

1. `Musik_laden` (before `Super`) reads `INTROMUS.DAT` / `EXTROMUS.DAT`
   from `AMBFILES\`, else next to the program. These are Thalion's
   `Intro_music` / `Extro_music`, renamed to 8.3 by the build; they are
   read at run time (goal 2).
2. Length and the 27 hardware operands must match
   `build/<name>_musik.i`, written by `tools/musik_k1.py` from the game
   data. Only then the operands are bent (Paula onto `Musik_schatten`,
   the CIAs onto a dummy) and `Uebergabe+0` points to `Musik_tabelle`;
   otherwise it stays `Musik_stumm`, a table of `rts`.
3. `Musik_mischen` starts the game's mixer (`musik/MISCHER.S`,
   chapter 8) with a parameter block: the shadow block, the beat
   (`+24` of the player) and Thalion's "music on" word (intro
   `Intro_h5_12148`, extro `Extro_h5_38`). The mixer calls the beat
   once per 1/50 s of sound, so `+24` in our table is empty.
4. `MUSIC=` in `AMBER.INF` (`shared/SETTINGS.S`, `AMBFILES\` first):
   `OFF` silent, `CPU` the processor mixes, everything else the DSP. The
   TT has no DSP: there `DSP` means `CPU`.

## Leaving, also after a crash (`AMIGA_NOTAUS.S`)

All three programs replace vectors (VBL, mouse, traps) and the video
mode. If they end any other way than through their own removal
(`Amiga_abraeumen`, `Fee_abraeumen`), those would point into freed
memory.

- `Notausgang_einhaengen`, right after `Super`, hangs into `etv_term`
  (`$408`), which TOS calls in every `Pterm`, and in front of the crash
  vectors 2–8. EmuTOS shows a text after a crash and waits for a key
  before `Pterm`; until then our VBL and mode would keep running.
- The handler masks interrupts, gives the VBL its old vector, drops to
  level 3 and runs the program's removal (`NOTAUS_ABRAEUMEN`). Each step
  has a flag (`Ab_modus`, `Ab_maus`, `Ab_vbl`, `Ab_absturz`), so a second
  call after a regular end does nothing. No GEMDOS inside: `Pterm` is
  still in GEMDOS.
- After a crash it jumps on into the TOS handler with registers and frame
  unchanged; TOS 4.04 draws the bombs on the desktop.

## Diagnostic builds

`TESTBUILDS=1 sh tools/build_falcon.sh` (or `build_all.sh`) also builds the
test programs below and delivers them into `ATARI/AMBFILES/`; a normal
build leaves them out.

| Switch | Effect | Builds |
|---|---|---|
| `AMIGA_MESSEN` | Timer A samples the PC about 1000 times a second; per 64 bytes of program, blits vs. display vs. rest, per second | `INTROMES`, `INTROPRF`, `EXTROPRF`, the `*DIAG` builds |
| `STRAHL` | where the Videl reads when we write into a screen or enter the VBL (`amiga_strahl.i`, `Tk_vbl`) | `INTRDIAG`, `EXTRDIAG` |
| `MESS_ENDE=n` | end after *n* seconds, for hardware runs | the `*DIAG` builds |
| `BLIT_PRUEF` | fast blits against the exact path | `INTROPRF`, `EXTROPRF` |
| `ZOOM_PRUEF` | our zoom against Thalion's | with `AMIGA_MESSEN` |
| `FEE_MESSEN` | fantasy intro: count the frames done just in time (after the 2nd VBL) or late (after the 3rd); Thalion's loop takes 3 VBL a frame | `FEEMESS`, writes `FEEMESS.TXT` |
| `CHECK_STARS`, `CHECK_DEFER` | fantasy intro: Thalion's `make_funkel2` and `make_magic` and ours every frame from the same state; counts the frames whose state or lower band differ | `FEECHECK`, writes `FEECHECK.TXT` |
| `ABSTURZTEST` | an `illegal` after 250 VBL, to test the emergency exit | `FEEABST`, `INTRABST`, `EXTRABST` (built separately) |

`FREQ.TOS` (`lader/freq.s`), also a test build, measures the machine's
frame rate: Thalion's timing is in VBLs.

## The ST

The ST builds the three programs itself, each in its own folder and from
its own tools, on the Falcon's model and independent of `fantasy/`,
`intro/`, `extro/` and `amiga/`; only the emergency exit
`amiga/AMIGA_NOTAUS.S` is shared, unchanged. The Falcon programs check
for a Falcon (`Falcon_pruefen`, cookie `_MCH`) and stop otherwise; the
loader starts the ST's names on an ST (chapter 3). The SM124's three
programs come from the same folders with `-DZIEL_MONO=1`: 640×400, 2×2 dots
for each of Thalion's points, 200 lines, the pictures prepared in black and
white at build time (`tools/fantasy_mo_build.sh`, `intro_mo_build.sh`,
`extro_mo_build.sh`; the methods: [C9](concepts-9-mono.md)).

| | Fantasy intro | Intro | Extro |
|---|---|---|---|
| Ours | `FANTSYST.TOS` | `INTROST.TOS` | `EXTROST.TOS` |
| Folder | `fantasy_st/` | `intro_st/` | `extro_st/` |
| Built by | `tools/fantasy_st_build.sh`, `fantasy_st_data.py` | `tools/intro_st_build.sh`, `intro_st_program.py` | `tools/extro_st_build.sh`, `extro_st_program.py`, `extro_st_data.py` |
| Thalion's code | `FAIRY.S` unchanged | all seven hunks, K1 and K2 as on the Falcon, its own K3 | all six hunks, K1 and K2 as on the Falcon, its own K3 |

Per program both machines do the same things the same way, so that a reader of one understands the other. The
fantasy intro has the same cut on both (graphics in the machine's
format at build time, hooks at `plot_jmptab` and the blit wait, own
`make_magic`/`make_funkel2`); in the intro the scenes are target
screens, with the same K3 places and names where they exist (the
Falcon converts its start menu, the ST keeps it as a target). Inner loops and what the hardware forces may differ: on the ST
16 colours instead of 32, Timer B where the Falcon has colour banks, the
CPU where the Falcon has a blitter. No music in intro and extro on the ST: no YM
version of those songs is known.

What the ST changes and what looks different from the Amiga is listed in
[chapter 13](13-deviations.md), D3 and D14.

### The lower border (`LOWER_BORDER`)

Thalion's pictures are 256 rows high, the ST shows 200 lines with its
border shut. With `LOWER_BORDER=OPEN` in `AMBFILES\AMBER.INF` (the
default, also without the line) both ST intros open the lower border:
Timer B (`Tb_border`, the same code in both) switches to 60 Hz at the
last line and back, so the Shifter keeps on drawing. The intro fills ST
lines 0–247 from Amiga row 0 (raster line $2C), the fantasy intro lines
0–233 from Amiga row 22; a monitor shows about 230 of them.

With `LOWER_BORDER=CLOSED` (LCD screens such as the STacy's) the border
stays shut and both show 200 lines:

- the fantasy intro keeps its picture in place, Amiga rows 22–221;
- the intro shows a 200-line window per scene, starting at a multiple of
  8 lines: rows 0–199 for the logo, the meteor and, from Gemstone on, the
  cities and the space between them; 40–239 for the space scene up to the
  first city, which glides there from 0 so the stars stand still; 32–231
  for Twinlake; 24–223 for the clouds and the menu.

From a 68020 on both intros keep the border shut whatever the file says
(cookie `_CPU` 20 or more): the switch to 60 Hz is timed in 68000 cycles
and misses its line on a faster processor. The Falcon programs, the
game and the extro ignore the key; `AMBERCFG.PRG` shows it on the ST.

![Which of the 256 rows the ST intro shows](lower-border-intro.png)

![Which of the 256 rows the ST fantasy intro shows](lower-border-fairy.png)

Each scene as the Falcon shows it at RGB, all 256 rows; dashed, the
lines the ST fills with the opened border; solid, the 200 lines with
`CLOSED`. The numbers are Amiga rows. How the window is set, moved and
taken at a cut, and the way back: [chapter 13](13-deviations.md), D14.

## The TT

The TT runs the Falcon's three programs, built from the same sources
with `-DZIEL_TT=1` by `tools/tt_intros.sh` (`fantasy_bauen.sh tt`,
`amiga_bauen.sh intro INTROTT`, `amiga_bauen.sh extro EXTROTT`); the
Falcon builds stay byte for byte the same. The TT part is
`amiga/AMIGA_TT.S` (with `amiga_tt.i`, `amiga_tt_bss.i`) and, for the
fairy, `FEE_SUP.S`.

- **Screen.** TT low is 320 × 480 with 256 colours in eight interleaved
  planes, the Falcon's format, so everything keeps drawing into the
  Falcon's screens and target screens. TT low cannot double lines: the
  programs show 240 lines as on the Falcon at VGA, and `Tt_vbl`, called
  from the program's VBL with the source the Falcon would show, copies
  them line-doubled into one of two TT pictures in ST-RAM. A new source
  (`Basis_setzen`, `Anzeige_setzen`) is copied whole into the hidden
  picture and shown from the next frame. Writes into the shown source
  are marked (`Tt_merken`: `Zeilen_ungueltig`, `Blit_starten`, the
  pointer, the fairy's `Fee_tt_merken`), and the VBL copies the marked
  lines in two VBLs, since `Zeilen_ungueltig` marks before the write.
  A writer in the VBL whose words are spread over every line, the logo's
  150 stars (`Logo_stars`), puts each word into the shown TT picture
  itself (`Tt_wort`, both its lines) instead of marking lines, which would
  copy the whole picture every VBL. Every VBL `TT_ROLL` (16) more lines are copied round the picture, for
  a writer that does not mark. `Basis_wartet` is never set on the TT.
- **Colours.** 256 words at `$FFFF8400` in plain `$0RGB`, like the
  Amiga: Thalion's colours go in unchanged. Desktop mode and colours are
  saved with `EgetShift`/`EgetPalette` and given back.
- **No blitter.** The layer's few blitter jobs (plane conversion, bank
  plane, clearing, the intro's cloud columns) set the same registers in
  a block in the BSS (`BL_BASIS` = `Tt_blitter`), and a CPU
  `Blit_starten` carries them out (HOP 2 with OP 3, OP 0 or OP 15;
  anything else is counted in `Tt_blit_fremd`).
- **Sound.** `Musik_mischen` starts the same mixer as on the Falcon, here
  with the processor on the STE/TT DMA sound (chapter 8). Every value but
  `OFF` plays Thalion's music through it, as on the Falcon (the intros
  have no YM version); `OFF` is silent; `_SND` bit 1 is required.
- **Machine and time.** `Falcon_pruefen` takes `_MCH` 2 in the TT build
  and refuses TT high (a monochrome monitor). TT low runs at about
  60 Hz; Thalion counts VBLs, so the programs run as on the Falcon at
  VGA.
- **Memory.** The programs load into ST-RAM; the two TT pictures are
  2 × 150 KB of BSS.

## Files

| File | What it does |
|---|---|
| `lader/lader.s` | `AMBER.TOS`: the program chain |
| `lader/freq.s` | `FREQ.TOS`: frame rate |
| `fantasy/fantasy.s`, `fee_vorspann.i` | fantasy intro unit; `waitblit` → `Blitter_warten`, register offsets |
| `fantasy/FEE_SUP.S` | the layer under `FAIRY.S`: start, `Fee_ablauf`, `Fee_vbl`, display, the fairy (`Fairy_put`), the plot hook, `Blitter_warten`, mouse |
| `fantasy/STARS_FALCON.S` | `Magic_falcon`, `Dust_falcon` for Thalion's `make_magic`, `make_funkel2`; the check `CHECK_STARS` |
| `intro/intro.s`, `extro/extro.s` | units: vorspann, `*_SUP.S`, then `build/<name>_hunks.i` |
| `intro/INTRO_SUP.S`, `extro/EXTRO_SUP.S` | `start`, `Uebergabe`, `Schirm_tabelle`, the K3 routines |
| `intro/INTRO_ZOOM.S` | our zoom (K3 `$1C98`) |
| `intro/INTRO_CLOUDS.S` | our clouds (K3 `$E3A`): `Clouds_prepare`, `Clouds_draw` |
| `amiga/AMIGA_RAHMEN.S` | intro and extro: OS emulation, vectors, VBL, display, colours, pointer, mouse, `K2_trap` |
| `amiga/AMIGA_ZIEL.S` | screens in the target format, `Bl_umlenken`, `Ziel_frei` |
| `amiga/AMIGA_BLIT.S` | `Amiga_blit`: the Amiga blitter on the CPU |
| `amiga/AMIGA_MUSIK.S` | loading and binding Thalion's music player |
| `amiga/AMIGA_NOTAUS.S` | emergency exit |
| `amiga/AMIGA_TT.S`, `amiga_tt.i`, `amiga_tt_bss.i` | the TT: line-doubled copies of the shown screen, the palette at `$FFFF8400`, the blitter jobs on the CPU |
| `amiga/AMIGA_MESSEN.S`, `amiga_strahl.i` | measurement builds |
| `amiga/amiga_vorspann.i` | constants: TOS, Videl, blitter, `AR_*`, screen format, `SCHIRM` |
| `tools/amiga_programm.py` | hunks, K1, K2, K3 for intro and extro |
| `tools/fantasy_auszug.py`, `fairy_umbiegen.py` | the fantasy intro's extraction and K1 |
| `tools/fantasy_st_data.py --falcon` | the fantasy intro's graphics in Falcon format (the ST's tool) |
| `tools/imploder_exe.py` | Imploder unpacker |
| `tools/musik_k1.py` | the music files' hardware operands |
| `tools/fantasy_bauen.sh`, `amiga_bauen.sh` | single builds into `build/`; `fantasy_bauen.sh` with `TESTBUILDS=1` also builds `FEEMESS.TOS` and `FEECHECK.TOS` |
| `tools/tt_intros.sh` | the TT's three programs, `build/FANTSYTT.TOS`, `INTROTT.TOS`, `EXTROTT.TOS`; called by `build_tt.sh` |
| `tools/amiga_places.py`, `amiga_places_maps.py`, `amiga_places_generate.py`, `amiga_names_convert.py` | the 1.20 places in other versions: moving them, the map, making the map, the names |
