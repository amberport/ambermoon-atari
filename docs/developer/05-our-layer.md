# 5. Our layer, file by file

![Our files by area, the shared part and the machine parts](our-layer.svg)

All of it is in `engine/`, except `vorspann.i` (chapter 4). Unless a line
says otherwise, a file is part of every build (Falcon, ST, TT, and the SM124's, which
takes the ST's files; chapter 2). The routines each file
offers to Thalion's code are listed in appendix B.

**Where the build finds Thalion's files.** `engine.s` and `spiel.s` include
Thalion's files by name and find them through `-I`, in this order:
`build/thalion_fixed/` (the copies of the few files with corrected lines,
D16, written by `tools/thalion_fixes.py`; empty with `THALION_FIXES=NO`),
then `AMBER_URCODE` (Thalion's source as released), then
`tools/originalcode/` (`vorspann.i`, ours). `build_engine.sh` and
`einheiten_verbinden.py` use the same order. Thalion's own files are never
written.

## The frame

| File | What it does |
|---|---|
| `engine/engine.s` | the library unit: includes Thalion's `HULL/` files, our files and the generated `build/*.i` in a fixed order; the two screens and a few absolute variables |
| `engine/spiel.s` | the game unit: includes Thalion's game files; `ACTIONS.S` inside `opt t-` (appendix A) |
| `src/MAIN.S` | `start`, `Restart_game`, `Main_loop`, `Exit_program`, `Notausgang` (chapter 3); reads the loader's line (`P`: start page only, `Start_page_only`; `0`/`1`/`-`: `Start_page_quiet`). Not Thalion's `MAIN.S`, which is in the game unit |
| `src/START_PAGE.S` | `Start_page`, the framed start page of every engine and `AMBFILES\START.TXT` (what it shows: chapter 3), from `start` after `Einstellungen_lesen`. Its texts come from `MACHINE_NAME`, `MACHINE_PLAIN_ST` and `MACHINE_YM_ONLY` (`vorspann.i`) and `build/build_name.i`, the build line first; with `Start_page_quiet` it only writes `START.TXT`; at most 38 characters a line, for the ST's 40 columns; GEMDOS and BIOS only |
| `src/FALCON_OFF.S` | our constants, the `a5` variable block, the `Gemdos`/`Bios`/`Xbios` macros, a cross-check against Thalion's symbols at its end |
| `shared/SETTINGS.S` | the reader of `AMBER.INF`, one module for the game, the intros and the loader: no `SECTION` of its own, pure 68000, GEMDOS only. `Settings_read` reads the first 2048 bytes of the file (`SET_MAX`) into a buffer of the module, not onto the stack, since it may run on TOS's small supervisor stack; it fills `Settings_music`, `Settings_plain_st` and `Settings_coarse_walls`. `Settings_text` writes the settings' line of the start page. A new setting is one entry in `set_table` and one result byte. `engine.s` includes it after `MAIN.S`; `Einstellungen_lesen` reads the file once, before `Open_screen` and `Musik_install` |

## Drawing, screens, mouse

| File | What it does |
|---|---|
| `HULL/LIBRARY.S` | the core, with Thalion's names and contracts and the part all machines share. The block routines (`Put_unmasked_block`, `Put_masked_block`/`2`/`8`, `Put_masked_icon`, `Put_masked_silhouette`, `Get_block`), `Draw_box` and lines, the double buffer (`Update_screen`, `Switch_screens`, `Copy_screen`, `Duplicate_block`), the mouse pointer drawn into the picture (its 16 positions preshifted on first use, `Zeiger_position`/`zp_schnell`; a move redrawn in one pass, the new spot composed in the free set by `Fleck_mischen`), the colour-bank routines (`Farbbank`, `Farbbank_spanne`), `Bibliothek_vbl` (which also caps Thalion's `Timer` at `TIMER_CAP`, chapter 13, D11, chapter 3), Thalion's 50 Hz clock at 60 Hz (`Tick50_due`, `Tick50`, chapter 3), the combat pace in `Schirmwechsel` (`Combat_pace`, chapter 13, D15), mouse interrupt and `Maus_vbl`; `Frame_stamp`, a word bumped wherever the library changes `VBL_counter`, `Off_screen` or `Letzte_RL`, so the ST's caches compare one word instead of three. The machine parts are in `FALCON_LIB.S` and `ST_LIB.S` |
| `HULL/FALCON_LIB.S` | Falcon and TT builds: what knows colour banks and eight planes. `Pub_zeilen` (Thalion's format into eight planes, bank per span, the whole-tile path), `Box_fuellen`, `Quelle_aufweiten`, `Zeilenfarbe` (the colour of a pixel in a given line), `Get_block_orig` (saving in Thalion's format), `Masked_icon` (`Put_masked_icon`), the tile cache `Kachel_holen` (456 KB), the R_range afterwork `Bloecke_nacharbeiten`, `Zeichen_nacharbeiten`, `Pointer_convert`, the palettes into the colour banks (`Platz_setzen`, `Bank0_setzen`, `Bank_setzen`, `Palette_anfang`), the colours of `Drugged_FX` (`Drogen_setzen`, `Drogen_farben`), and the empty hooks `Unmasked_icon`, `Pm2_schnell`, `Zeiger_bild`. Each is called from its routine in a shared file; `ST_LIB.S` has the same names (table below). In the TT build (`ZIEL_TT`) `Bank_setzen` hands its 32 Amiga words to `Colours_write` (`TT.S`) instead of `VsetRGB`, and the colours of `Drugged_FX` go to `Colours_vbl`; everything else is the same |
| `HULL/RASTER.S` | the raster list, our copper: it translates Thalion's raster list once (`Raster_liste_setzen`), so the VBL only writes registers (which bank applies in which line is `Farbbank`/`Farbbank_spanne` in `LIBRARY.S`), the gradient slots for `R_range` (`Bereich_tabelle`, `Zeilenersatz`, `Bereich_nacharbeiten`, `Bereich_rueck`), `Amiga_nach_videl`, the VBL hook `Raster_vbl`. Also holds an unused Timer B variant for the Falcon (`RASTER_ZEIT`, see `FALCON_OFF.S`) |
| `HULL/FADE_SUP.S` | below Thalion's `HULL/FADE.S`: `Set_fade` (set or fade the palettes of a line range), `Wait_4_fade`, `My_vsync` (preserves all registers, as Thalion's `Delay` needs; one VBL, two after a VBL without a tick of the 50 Hz clock), the table place → bank `Platzbank`, `Vid_stufe` (Amiga 4-bit to Videl 6-bit); the palette itself goes to the machine part (`Platz_setzen`) |
| `HULL/FALCON.S` | the Falcon hardware: supervisor mode, `Open_screen` (the time base inherited from the desktop, the rest of the Videl mode set: `MD_PAL` on RGB, 320×240 on VGA with `Vga_200_lines`; chapter 6; own screen memory, old palette saved), `Close_screen` |
| `HULL/TT.S` | TT build only, in place of `FALCON.S`, with its names: supervisor mode, `Open_screen` (the desktop's mode and 256 colours saved, two pictures of 480 lines in ST-RAM, TT low), `Close_screen`; the line-doubled picture (`Tt_new_front` at a swap, `Tt_spot` for the pointer, `Tt_vbl` while the library draws into the shown screen); the palette shadow (`Colours_write`, `Colours_vbl`, `Tt_pal_out`). Chapter 6, "The TT" |
| `HULL/AREAS.S` | the three area stacks Thalion uses: print area (`PA`), mouse area (`MA`), mouse pointer (`Mptr`); `Push_*`, `Pop_*`, `Change_Mptr`; the library's own pointers as in `AM2_CPU`: the disk while a file is read or written, the memory chip while the memory list makes room (`Disk_pointer`, `Memory_pointer`, `Busy_pointer_end`; Thalion's records `Disk_Mptr`, `Memory_Mptr`, names ours) |
| `HULL/EFFECTS_SUP.S` | below Thalion's `HULL/EFFECTS.S`: `Get_pixel`, the scratch buffer, the clip-area stack (`Push_CA`, `Pop_CA`) |
| `HULL/CONTROLS_SUP.S` | the button graphics for Thalion's `HULL/CONTROLS.S`, loaded from the game file `Button_graphics` |

### The shared part and the machine parts

`LIBRARY.S` holds Thalion's names, their contracts and the part all
machines share; "shared" code works through the constants `PLANES`,
`TROW`, `SCRROW`. Where a machine differs, `LIBRARY.S` calls a routine
with a neutral name that both machine parts define: `FALCON_LIB.S`
(colour banks, eight planes; the Falcon and the TT) and `ST_LIB.S` (the
colour table, four planes). `engine.s` includes one of them: `FALCON_LIB.S` right behind
`LIBRARY.S`, so the two reach each other with `bsr`; `ST_LIB.S` further
down. What only one machine has gets an empty twin on the other.

In the shared files `ZIEL_ST` and `ZIEL_TT` are asked in two places
only: the switch block of `vorspann.i` (`Schirm_ebenen`, `SCHIRM_RAND`,
`MACHINE_NAME`, `MACHINE_YM_ONLY`, `COLOUR0_REG`, the memory hooks, the
TT's display hooks, chapter 4) and the include places of `engine.s`.
`RASTER.S`, `D3_SUP.S` and `COMBAT_SUP.S` branch with `IFD ZIEL_ST`
themselves, `MUSIK_SUP.S` with `IFNE MU_YM_ONLY` (`MACHINE_YM_ONLY`: the ST and mono);
`FALCON_LIB.S` asks `ZIEL_TT` at its palette writes, and `RASTER.S` stops
a TT build with `RASTERPRUEF`, which writes the Videl's palette.

| Called from `LIBRARY.S` (or another shared file) | Falcon (`FALCON_LIB.S`) | ST (`ST_LIB.S`) |
|---|---|---|
| `Pub_zeilen`: the lines of `Put_unmasked_block` for a source in Thalion's format; clipping, side clamp, addresses and `pub_schlicht` (source in screen format) stay shared | eight planes, bank per span, the whole-tile path through `Kachel_holen` (456 KB) | through the colour table; the ST's own tile cache `St_kachel` |
| `Unmasked_icon`, a fast path at the start of `Put_unmasked_icon` | empty: back to `pui_allgemein` | the ST's fast path |
| `Pm2_schnell`, a fast path in `Put_masked_block2` | empty (C set: go on) | one block on a block border through the tile cache; anything else of 1–5 planes, any width and X, straight from the central cache (`Pm2_direct`) |
| `Quelle_aufweiten`, the source of a masked graphic into a buffer (`Put_masked_block`/`2`) | the colour per line, bank across a border | through the colour table |
| `Masked_icon`: all of `Put_masked_icon` | tile path and line path | the ST's version |
| `Get_block_orig`: `Get_block` into Thalion's format (into screen format stays shared) | the lower `d5` planes | the way back through the table |
| `Box_fuellen`: the fill of `Draw_box`, `Draw_hline`, `Draw_vline`, `Plot_pixel` (corners, clamping, address stay shared) | bank per span | through the colour table |
| `Zeilenfarbe`: one colour of Thalion's in a given line, for `Put_char`, `Put_masked_silhouette` and the rest | bank of the line | register from the table |
| `Bloecke_nacharbeiten`, `Zeichen_nacharbeiten`; `Bereich_nacharbeiten`, `Bereich_rueck`, `Bereiche_sammeln`, `Bereiche_schritt` (in `RASTER.S`) | the R_range gradient slots | empty; `Bereiche_sammeln` gives `d0` = 0 |
| `Platz_rueck` (in `RASTER.S`), for `Get_pixel` | slot back to Thalion's colour | the ST's way back |
| `Drogen_setzen`, `Drogen_farben`, from `Bibliothek_vbl` | the colours of Thalion's `Drugged_FX`, written in the top border | `Drogen_setzen` empty; `Drogen_farben` gives each register its representative's offset, set at the next VBL |
| `Zeiger_bild`, in `Zeiger_in_puffer` (also in the VBL); `POINTER_PER_LINE` in `vorspann.i` says which way | empty: the image changes only with `Set_mouse_ptr` and is preshifted per position | per line the pointer image of its range, made in advance by `St_zeiger_bilder`; `Zeiger_vbild`, the same already shifted |
| `Pointer_convert`, in `Set_mouse_ptr` (`AREAS.S`) | the pointer to eight planes | the ST's conversion |
| `Platz_setzen`, `Bank0_setzen`, `Palette_anfang`, from `Set_fade` | one palette into its bank (`Bank_setzen`: Amiga colour words to Videl values) | the palette into `Bank_ist`, the registers computed from there |

Also shared, with a small machine switch:

- `Farbbank`, `Farbbank_spanne`, `Rasterbank`, `Rasterbank_spanne`,
  `Zeichenliste` stay in `LIBRARY.S`: every build calls them (pointer,
  `Zeigertakt_balken`, `D3_SUP.S`, `COMBAT_SUP.S`). On the ST the bank
  reaches no plane, because `PLANES` < `Data_depth`.
- `Base_on_swap` asks the machine through `BASE_WRITE_OK` whether a new
  high byte of the video base may be written now (chapter 4):
  `Falcon_base_write_ok` in `FALCON_LIB.S`, `St_base_write_ok` in
  `ST_LIB.S`.
- `Basis_setzen` writes the low video base byte only with `Feinbasis`, a
  byte in `LIBRARY.S`: set for the Falcon, set or cleared by `ST.S` in
  `Open_screen` (cleared on a plain ST).
- `MEMORY.S` calls the machine through six macros from `vorspann.i`
  (chapter 4): `MEM_ADDRESS` in `Claim_pointer` (the ST hands out its
  colour copy of a 3D block; on the Falcon a plain `move.l
  MEM_ADR(a0),d0`, so `Claim_pointer` pays nothing), `MEM_FREE_HOOK` and
  `MEM_KILL_HOOK` when blocks go (the ST's copies; the renderer's forms,
  `D3_tex_free`, `D3_tex_kill`), `MEM_FULL_HOOK` when memory runs short
  after the kept blocks went (the ST: `St_speicher_abgeben`; the Falcon:
  `D3_tex_give`), and `MEM_OLD_HOOK`/`MEM_OLD_GO_HOOK`, the machine's
  oldest revisit item for the one clock of the cache rule (the ST: its
  oldest park,
  `St_alt_alter`, `St_alt_weg`; the Falcon has none).
- `Data_change_count` (`MEMORY.S`) counts on every machine in
  `Allocate_memory`, `Eintrag_lesen`, `Datei_lesen` and `Decompress`; only
  the ST's tile cache reads it.
- `Vid_stufe` stays in `FADE_SUP.S`, because `RASTER.S` assembles
  `Amiga_nach_videl` in every build.
- `ST_LIB.S` uses some `LIBRARY.S` data: `bl_links`, `bl_rechts`,
  `bl_anzahl` (clipping) and `pmo_puffer`/`PMO_MAX`.

Each move of a routine into a machine part was proven by comparing its
instructions before and after.

## Memory, files, save games

| File | What it does |
|---|---|
| `HULL/MEMORY.S` | the memory manager with Thalion's handles: `Allocate_*`, `Claim_pointer`, `Free_pointer`, `Free_memory`, `Kill_memory`, claim counters as in the original (they drive Thalion's `Out_of_memory`). The Amiga's split with the Atari's names: `Allocate_CHIP` asks `Mxalloc` mode 0 (ST-RAM, what the chips read), `Allocate_FAST`, `Allocate_memory`, our loads and `File_allocate` mode 3 (TT-RAM first, else ST-RAM). Two zero bytes behind every block (`MEM_NULL`), also after `Shrink_memory`: some map texts of 1.01 de and 1.07 en lack their end zero, and the last text of a block ran on into the next block; `MEM_LEN` stays the length asked for. **Loaded file blocks are shared and kept, as in `AM2_CPU`**: an entry of the table is empty, in use or kept (freed, its memory still holding the file entry `MEM_KEY`, container << 16 + entry, `Mem_schluessel`); `Reallocate_memory` gives an entry in use the same handle again and brings a kept one back without loading, so equal monsters share one graphic, as `COMBAT.S` expects. **One rule for all caches** (the ST's caches in one table: chapter 6, "Caches on the ST"): the largest free block of ST-RAM stays at least `MEM_RESERVE` (ST 576 KB, Falcon and TT 256 KB, measured by `Mem_frei`); below it the oldest revisit item goes, a kept block or the machine's own, by one clock `mem_uhr` (`Mem_alt_weg`). One routine makes that room for everyone, `Mem_make_room`: `d0.l` = the bytes the caller wants beyond the reserve (0: the reserve only), `d1.w` = the mode of its request; with bytes it also makes sure the largest block of that mode holds the reserve plus them; Z set if nothing was left to give back; all registers kept. `Mem_halten` and the ST's caches call it. **The claim path is short**, because `Claim_pointer` and `Free_pointer` run 50–100 times a 3D frame each: the table `mem_zeiger` holds the entry of every handle byte, handle 0 and the bytes above `MEM_MAX` lead to `mem_leer`, an entry that is always empty, so one test answers for all; `Claim_pointer`, `Free_pointer` and `Block_adresse` do these lines inline, `Mem_eintrag` keeps its contract (`a0` = 0 and Z set for no entry). Writing a file drops what is kept of it (`Mem_geschrieben`). TOS 1.00–1.04 have no `Mxalloc`: `Mxalloc_or_Malloc` falls back to `Malloc`. A block is not cleared: with fastload in the program header TOS leaves free memory as the last program left it. Diagnostic switch `MEMZAEHLER` (chapter 9) |
| `HULL/FILES_SUP.S` | Leitziel 2: `Load_subfile`, `Load_file`, `Load_batch_of_subfiles` (each asks `Reallocate_memory` first, and shows the disk pointer only when it reads), `Save_subfile`; the name table (Thalion's file number → 8.3 name in `AMBFILES\`), container headers, `JH_decrypt` (calls Thalion's `Crypt_block`), `Decompress` (LOB; `LOB_decompress` calls `Lob_core` from `AM2_CPU`) |
| `HULL/SPIELSTAND.S` | `Get_saved_game`, `Put_saved_game`, `Save_file`, `Save_encrypted_file`, contracts read in `AM2_CPU` |
| `HULL/INVENTOR_SUP.S` | `Object_data`, Thalion's item table, loaded from `Objects.amb` at start |
| `HULL/WORDS_SUP.S` | below Thalion's `HULL/WORDS.S`: `Put_text_line`; `Lade_texte` loads `Text.amb` and writes the address of each library text into the places of Thalion's code that hold it (`Parse_text_amb`, `Write_text_places`; chapter 8) |

## Input

| File | What it does |
|---|---|
| `HULL/VARIOUS_SUP.S` | below Thalion's `HULL/VARIOUS.S`: `Read_key` builds Thalion's Amiga key code from the Atari scan code (rawkey from the key's position, qualifiers from `Kbshift`, the character from Thalion's `Keymap` file as `MapRawKey` would), `Read_Mev` (mouse event queue), `Copy_memory` and a few tables |

## 3D and combat

One 3D renderer for every machine (the TT takes the Falcon's path); chapter 7
has the rules and how the files work together. Each file is 68000 code
without a machine switch, except where a line says so.

| File | What it does |
|---|---|
| `HULL/D3_SUP.S` | below Thalion's `MAP/3D_MAP.S`: `Show_MOVEP_screen` (3D buffer to screen, with gradients; on the ST to ST's output in `ST_LIB.S`), `Clear_1plane_block`, `D3_einrichten` (CPU check, `CPU_68020_plus`, caches on the 68030, then `D3_bind`), `Cache030_zurueck`, `Code_changed` (the caches after code written at run time, 68030 to 68060). Includes `D3_FRAME.S` |
| `HULL/D3_FRAME.S` | the frame as a whole: the macro `D3_ENTRY` every routine of ours begins with, the frame start `D3_begin` (`d3_moving`, `d3_still`) and end `D3_frame_end` (from `Show_MOVEP_screen`), `D3_thalion` (the way back, `D3_THALION`), the table `d3_binds` and `D3_bind` (the `jmp` over the first six bytes of `rotate_y` and `Quicksort`), and `D3CHECK` (every frame drawn ours and Thalion's way and compared) |
| `HULL/D3_WALLS.S` | `put_dpoly` in place of Thalion's (D8): `Wall_columns`, the columns of a wall that share a longword of the 3D buffer gathered in `wall_column` and written once per row, two neighbouring columns through one pass (`wc_pair`); see-through walls go on in Thalion's loop. D10, coarse walls while the view moves (`Coarse_walls`, `COARSE_WALLS=` in `AMBER.INF`, `wall_coarse`). On the ST, walls from the renderer's forms (`Tc_setup`, `Tc_uniform`, `Wall_codes_seethru`). Includes `D3_ZOOM.S`, `D3_GEOM.S`, `D3_TEX.S` and `FRAME_CLOCK.S` at its end |
| `HULL/D3_ZOOM.S` | `draw_zoomshape` in place of Thalion's (D12): Thalion's head, then `Zoom_small` (shrunk objects), `Zoom_columns` (an enlarged object across into `zoom_screen`), `Zoom_copy` (mask and copy down) |
| `HULL/D3_GEOM.S` | `Rotate_grid` and `Sort_faces` in place of Thalion's `rotate_y` and `Quicksort` (D13), bound through `d3_binds` |
| `HULL/D3_FLOOR.S` | `Draw_floor` and `Draw_ceiling` in place of Thalion's (D9): Thalion's head up to the line table, then `Floor_texels`, the 8 points of a longword gathered in a register. The surface waits for pass 2 of `Draw_faces` and skips the groups opaque walls cover (`Floor_defer`, `Floor_wall`, `Floor_zoom`, `fl_cover`; `Floor_flush` at the frame end). On the ST Thalion draws no floors (the slots cost about 5.2 KB of BSS) |
| `HULL/D3_TEX.S` | the renderer's own forms of Thalion's walls, the ST only: the store `tex_form` per handle, the frame start `D3_tex_frame` (called by ST's `St_abschrift_bild`; the Falcon calls it never), one form made at the end of a standing frame (`D3_tex_end`), kept while its block is kept for a way back, freed when the block goes (`D3_tex_free`, `D3_tex_kill`), given back under pressure (`D3_tex_give`), memory from TOS beyond the reserve (`Tex_new_block`, pushing out revisit items by the cache rule). |
| `HULL/FRAME_CLOCK.S` | measuring build `FRAME_CLOCK`, every engine: a clock for the frame in sections, 3D, 2D and the VBL in its parts, written at the exit to a file named after the program; `FC_LIGHT` stamps only frame, waiting and VBL (chapter 9) |
| `HULL/COMBAT_SUP.S`, `HULL/COMBAT_ST.S` | the combat zoom: the blitter part of Thalion's `Draw_zoom_shape` and `Draw_zoom_silhouette` as CPU code; Thalion's preamble comes from `AM2_CPU`. `COMBAT_SUP.S` holds the part for every machine (including the shape cache's replay, `zk_replay`); **`COMBAT_ST.S` is the ST's part** (the ST's point loops `zst_punkt` and `zs_punkt`, the converted rows, the shape cache's ST pieces), included once by `COMBAT_SUP.S` in the ST build only. On the ST `zr_row` converts each source row once into one byte a point and ORs per point only the planes of its register, instead of five plane tests per point in `zst_punkt`; the silhouette takes the same path, and only a strongly shrunk object or silhouette keeps the point loops (`zst_punkt`, `zs_punkt`). The converted rows are kept in ST's central cache (`St_cache_take`) and found again while key and source are the same. On every machine a zoomed monster is kept whole, from its second appearance on: the shape cut against the screen only, not against the clip area Thalion pushed, per group of 16 points its mask and planes, under a key of everything it depends on; every call, whether an idle animation or a spell whose clip area moves, draws its own window out of it (`zk_replay`). The ST's pictures hold its four register planes and live in its central cache; on the Falcon and the TT they hold Thalion's five planes per group, planes 5 to 7 come from each row's colour bank when the picture is drawn (`zk_bank`), and their pool is `Zk_take` in this file (256 KB in BSS, 128 rooms used as a ring). A shape seen for the first time is still drawn by the point loops. The silhouette is kept as its shape only and coloured row by row when drawn, so one picture serves every colour Thalion fades it through. Not kept: a shape mirrored in X and cut on the right. Build switches `COMBAT_ZOOM_OLD`, `COMBAT_ZOOM_CHECK`, `COMBAT_SHAPES_OFF`, `COMBAT_SHAPES_CHECK` (chapter 9) |

## Music

| File | What it does |
|---|---|
| `HULL/MUSIK_SUP.S` | the hardware below Thalion's Sonic Arranger player (from `AM2_CPU`): shadow Paula and CIA registers, the choice `MUSIC=` from `AMBER.INF` (`Musik_inf_lesen`; `Einstellungen_lesen` in `MAIN.S` reads the file through `shared/SETTINGS.S`), the parameter block for the mixer, `Musik_install`/`Musik_remove`/`Musik_vbl`. In the ST build (`MACHINE_YM_ONLY`) both mixers are left out and the three entries lead to the YM player. The TT has no DSP: its default is `CPU`, and `DSP` in the file means `CPU` |
| `musik/MISCHER.S` | the mixer, a module shared with intro and extro: the Paula emulated on the CPU (on the Falcon through the sound system's DMA, on the TT straight through the STE/TT DMA registers, `mx_tt_dma`) or the host side of the DSP mixer; `Mischer_remove` leaves the sound as it found it |
| `musik/MUSIK_DSP.A56` | the Paula mixer on the DSP56001, assembled with `a56` (`tools/musik_dsp.sh`), loaded with `Dsp_ExecBoot` |
| `HULL/MUSIK_YM.S` | `Music_routine`: the switch in front of the player; with `YM` it plays Big Alec's arrangement (`MUSIK_YM.BIN`, `MUSIK_YM.INF`) instead |

## ST only (`-DZIEL_ST=1`)

| File | What it does |
|---|---|
| `HULL/ST.S` | the ST/STE hardware with the same names as `FALCON.S`: low resolution, cookies `_MCH` and `_VDO`, STE fine video base |
| `HULL/ST_LIB.S` and `HULL/ST_*.S` | **`ST_LIB.S` is the header: the plan in its comment, the records and the constants; the code is in 12 topic files it includes in a fixed order** (sections switch inside them, and `ST_VARS.S` holds most variables between `ST_COPIES.S` and `ST_FADE.S`): `ST_LINES.S` (a set per screen line: the places of the raster list, the line table, the pointer images per place), `ST_SETS.S` (palettes to sets: the raster list in force, `STPAL.DAT`, `St_bauen`, the registers per area), `ST_DRAW.S` (`Zeilenfarbe`, `Box_fuellen`, the block rows, `St_movep_schirm`, `Pub_zeilen`), `ST_MASKED.S` (`Put_masked_block2`: `Pm2_schnell`, `st_maskiert_16`), `ST_BLOCKS.S` (a palette that comes after drawing, the tile cache `St_kachel`, `Quelle_aufweiten`, `Get_block_orig`, the icons), `ST_CACHE.S` (the central block cache and its pieces from TOS), `ST_COPIES.S` (the 3D blocks' colour copies and their parks), `ST_BLITTER.S` (`St_blit_box`, the measuring build `ST_BLIT`), `ST_POINTER.S` (the mouse pointer), `ST_TIMING.S` (Timer B and the sky steps, the 68060 row, the processor, TOS's MFP handlers, the swap check, the video base), `ST_FADE.S` (the entries only the Falcon has, empty here; the sky steps in `Set_fade`; `Drugged_FX` on the colours), `ST_VARS.S` (the variables). The rest of this row says `ST_LIB.S` for all of them. 32 colours on 16 registers: per palette a table colour → register (k-means, Thalion's grey UI ramp protected; `STPAL.DAT`), drawing through the table, Timer B at the area borders, the way back for `Get_block`. With a blitter (`St_blitter`: STE, Mega ST, Mega STE, not with `PLAIN_ST`) `Box_fuellen` fills through `St_blit_box`: one run per row set (`st_zsatz`), four blits a run, one per plane, without HOG, so Timer B and the VBL come through; copies stay on the CPU, because on the ST the blitter takes the CPU's bus slots (way back `NO_BLITFILL`). Without a blitter (plain ST, `PLAIN_ST`, `NO_BLITFILL`) `Box_fuellen` fills through `St_cpu_box`: the full blocks by `movem.l`, three blocks a store, the edges masked, about a third faster than the plain loop, which stays for boxes with rows off the screen (way back `NO_MOVEMFILL`). `Put_masked_block2` of Thalion's data of any width and X is drawn by `Pm2_direct` straight from the central cache, each target block set once from the right part of the source block before and the left part of this one, unless the block is too big for the cache (way back `NO_PM2DIRECT`). The sky of 3D cities in `Sky_steps` Timer B steps (default 8; `St_himmel_int`); TOS's MFP handlers let Timer B in (`St_tos_vor_an`/`St_tos_vor_aus`, switch `TOS_IPL6` keeps TOS's vectors); the colours of `Drugged_FX` (`Drogen_farben`). 2D: the tile cache `St_kachel`, the hit taken inline, underlay and overlay of Thalion's map loop as one tile (`st_paar`; way back `NO_TILEPAIRS`). The 3D buffer on four planes (`St_movep_schirm`); recoloured copies of the 3D blocks (`St_abschrift_*`), kept across maps in parks keyed by `MEM_KEY`; the central cache (a fixed base, grows from TOS by use, gives back under pressure: `St_speicher_abgeben`, `St_cache_take`); the oldest park for the cache rule (`St_alt_alter`, `St_alt_weg`). The pointer image per line (`St_zeiger_bilder`, `Zeiger_vbild`). On a 68010 and up (cookie `_CPU`, `St_cpu_lesen`): the Timer C wrapper builds its frame with a format word, and the sky steps' handler clears the instruction cache after moving its own operand (`St_icache_leeren`) |
| `HULL/MONO.S`, `HULL/MONO_LIB.S` | the SM124 (`ENGINEMO.TOS`): in place of `ST.S` and `ST_LIB.S`, which they include. `MONO_LIB.S` adds `MONO_SETS.S` (Thalion's colours to values and 2×2 patterns, by brightness), `MONO_DRAW.S` (masks, fills and rows in the mono screen's layout), `MONO_FLOOR.S` (floor, ceiling and sky of the 3D view as a gradient) and `MONO_LEAVES.S` (the layout part of sixteen routines of `LIBRARY.S`). The method: [C9](concepts-9-mono.md) |

## Small and diagnostic

| File | What it does |
|---|---|
| `HULL/STARTMENUE.S` | the start menu (continue, new quest, intro, quit) when `ENGINE.TOS` runs without the loader, or the loader has no intro to start: Thalion's four English texts, the same for every language (D4) |
| `HULL/DIAGNOSE_SUP.S` | the library's diagnostic screen (`Init_diagnostic_screen`, `DI_Print`, `DI_CR` …) and `Diagnostics_list1`, as in `AM2_CPU` |
| `HULL/AM2_CPU_STUBS.S` | placeholders for names not built yet; none at present |
