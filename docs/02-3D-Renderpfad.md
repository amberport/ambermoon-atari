# Ambermoons 3D-Ansicht: Schnittstelle zur Bibliothek und Renderpfad

**Teil A** (Stand 2026-09-28) hält fest, was die nicht freigegebene
Bibliothek für den 3D-Teil tut, gelesen in `AM2_CPU` mit
`tools/am2cpu_read.py` (Erkenntnis 194). Das sind **Verträge**. Die reinen
Speicherroutinen (Rasterer) nehmen wir seit 2026-09-28 als Thalions
übersetzten Code, beim Bau herausgezogen (A7); was am Schirm hängt, schreiben
wir für Falcon und ST selbst (`src/HULL/D3_SUP.S`).
**Teil B** ist die Aufwandsrechnung aus der Nachbauzeit; ihre Messungen
gelten weiter, ihre Annahmen über das Pufferformat nicht mehr.
**Part C** (2026-11-18, English, the user's decision E33)
is the architecture of the 3D renderer's data: who prepares which form of
Thalion's 3D graphics, when, and where speed can be gained.

Adressen in der Form `Hunk:Versatz` beziehen sich auf `AM2_CPU` der
deutschen Fassung 1.20.

# Teil A: Die Schnittstelle

## A1. Die Aufteilung

Thalions `MAP/3D_MAP.S` ist eingebunden (Stufe (c)) und rechnet alles, was
keine Hardware braucht: Sichtfeld (`Get_draw_size`), Drehung
(`Rotate_points`), Figuren (`Insert_NPCs`), Flächen (`Get_faces`),
Tiefensortierung (`Quicksort`), waagerechtes Clipping (`Draw_faces`
Durchgang 1), Projektion der Objekte (`make_3dzoom0`), Licht, Kollision,
Bewegung. Die Bibliothek **rastert** nur, in einen Zwischenpuffer von
144×144 Pixeln, und bringt ihn auf den Schirm.

Ablauf eines Bildes (`M3_DisUpd`):

```
Claim_pointer         MOVEP_ptr, zoom_screen(2), Wall_ptrs, Labdata_ptr
[Draw_floor]          nur mit CPU_68020_plus, setzt cls_top/cls_bottom
[Draw_ceiling]
Himmel und Boden      Thalion füllt die übrigen Zeilen selbst (Sky_colour,
                      Floor_colour, je 9 Langworte = 72 Byte je Zeile)
[Draw_horizon]        -> Insert_horizon
Draw_dungeon          -> put_dpoly je Wand, draw_zoomshape je Objekt
Show_MOVEP_screen     Puffer auf den Schirm, Ebenen 0-3
Clear_1plane_block    Ebene 4 im Himmelsstreifen löschen
Draw_stars            Get_pixel / Plot_pixel, nur in 3D-Städten
```

## A2. Das Pufferformat legt Thalion fest, nicht die Bibliothek

Der Puffer (`MOVEP_handle`, `MOVEP_ptr`) ist 144 Zeilen zu **72 Byte**:
**je 8 Pixel 4 Byte, ein Byte je Ebene** (Ebene 0 zuerst), also 16
Farben. Thalion nennt es MOVEP-Format, weil `movep.l` genau diese vier Byte
auf die Ebenen eines Atari-Schirms verteilt.

Thalions Code schreibt selbst in diesem Format, darum steht es fest:

- Himmel und Boden: `Sky_colour`/`Floor_colour` sind Langworte mit $00/$FF
  je Ebene (`M3_ModInit`).
- `Load_3D_map_data` schiebt den Horizont mit `movep.l` in dieses Format
  vor (16 Verschiebungen, je Zeile 144 Byte: 72 und dieselben 72 noch
  einmal, zum Umlaufen).
- `Put_unmasked_MOVEP_block`/`Put_masked_MOVEP_block` malen die Overlays
  in die Wände.

Auch die Grafik in den Spieldateien liegt so: `Wall3D` (128×80, 64 Byte je
Zeile, 5120 Byte), `Object3D` (Breite/2 Byte je Zeile), `Overlay3D`.

**Die Ebene 4 fasst der 3D-Teil nicht an.** 3D-Wände haben 16 Farben;
`Set_D3_light_level` blendet nur `Current_pal` 0–15.

## A3. Zwei Weichen, die Thalion schon eingebaut hat

| Name | Ort | Wert im Original | Wirkung |
|---|---|---|---|
| `Blitter_or_CPU` | 6:`$C0` | `$FF` (Datenhunk) | ≠ 0: jede 3D-Routine nimmt die CPU-Fassung; `Load_3D_map_data` lädt `Wall_3D_FAST_file`/`Object_3D_FAST_file` und fordert Fast-RAM an |
| `CPU_68020_plus` | 9:`$9CC0` | zur Laufzeit ermittelt | 0: **keine** texturierten Böden und Decken (`Floor_ceiling_potential` = 0), nur Farbflächen |

**Für uns:** `Blitter_or_CPU` = `$FF` (es gibt keinen Amiga-Blitter),
fest in `D3_SUP.S`. `CPU_68020_plus` setzt `D3_einrichten` beim Start nach
dem Bauschalter `D3_CPU`: 0 = immer 68000-Weg, 1 = nach dem Cookie
`_CPU` (Vorgabe seit 2026-09-29, E3), 2 = immer 020-Weg
(`VASM_EXTRA="-DD3_CPU=0"` legt den 68000-Weg fest). Der 68000-Weg ist
Thalions eigener und läuft auf ST und Falcon. `Draw_floor`/`Draw_ceiling`
braucht erst der 020-Weg (Nutzer, 2026-09-28: erst 68000-verträglich, 020
später, wenn es ruckelt; die Weiche soll sich ziehen lassen).

Jede Bibliotheksroutine unten beginnt mit `tst.b Blitter_or_CPU` und
springt in eine von zwei Fassungen. Gelesen ist jeweils die **CPU-Fassung**;
sie ist reiner Speichercode ohne einen 68020-Befehl.

## A4. Die Routinen

Variablen der Bibliothek (BSS, Hunk 9) und Thalions Variablen, die sie
liest:

| Name | Ort | Herkunft |
|---|---|---|
| `MOVEP_ptr` | 9:`$36D4` | Thalion (3D_MAP.S) |
| `zoom_screen`, `zoom_screen2` | 9:`$E6AC`, `$E6B0` | Bibliothek; Thalion setzt sie auf `Zoomscreen_handle` und `+144*144/2` |
| `cls_top`, `cls_bottom` | 9:`$E6C8`, `$E6CA` | Bibliothek |
| `dpoly_koos3d` | 9:`$E6CC` | Bibliothek, 6 Worte |
| `Floor_X`, `Floor_Z`, `Floor_source_gfx` | 9:`$E6B6`, `$E6BA`, 2:`$BC0` | Bibliothek |
| `cx1`, `cy1`, `cx2`, `cy2` | 9:`$EF2`, `$EF4`, `$EF6`, `$EF8` | Thalion |
| `seethru_flag` | 9:`$EEE` | Thalion (`Get_wall_address`, `shi`) |
| `scrx`, `scry` | 4:`$3D10`, 9:`$EF0` | Thalion |
| `zoom_ptrbuff` | 2:`$0000` | Thalion (`Init_zoom_table`) |

### put_dpoly — eine Wand (11:`$0886`, CPU 0:`$29A6E`)

- **IN:** `dpoly_koos3d` = x1, x2, y1, y2, z1, z2 (Kameraraum, Worte);
  `a0` = Wandtextur (128×80, MOVEP-Format, von `Get_wall_address`);
  `seethru_flag`; Clipping `cx1..cx2`, `cy1..cy2`; `MOVEP_ptr`;
  `zoom_ptrbuff`. Kein Register bleibt garantiert (Thalion sichert
  selbst, `Draw_faces`).
- **Nahebene:** Ist ein z < 0, wird die Kante bei z = 0 abgeschnitten, x
  linear nachgezogen (0:`$29F20`); sind beide < 0, nichts.
- **Projektion:** x' = x·256/(z+256) + `scrx`; y' = `scry` − y·256/(z+256),
  für beide Enden je oben und unten (0:`$29E72`).
- **Kanten:** Oberkante und Unterkante **linear im Bildraum** von der linken
  zur rechten Spalte, 16.16-Festkomma, Start mit ½ (Kantenliste,
  11:`$019E`/`$01B4`). Links auf `cx1`, rechts auf `cx2` geschnitten.
- **Textur waagerecht:** u läuft **affin** (linear im Bildraum) über 128
  Texel; wurde vorn abgeschnitten, beginnt u entsprechend später.
- **Textur senkrecht:** Zoomtabelle `zoom_ptrbuff[Höhe−1]` (Höhe bis 320),
  Schritte in Byte (Vielfache von 64 = eine Texturzeile); oben auf `cy1`
  geschnitten, indem die Schritte übersprungen werden, unten auf `cy2`.
- **Pixel:** Spalte für Spalte: 4 Byte der Textur holen, auf die Bitstelle
  der Zielspalte schieben, mit der Spaltenmaske in alle 4 Ebenenbytes
  einsetzen. Mit `seethru_flag` wird ein Pixel mit Farbe 0 übersprungen.

### draw_zoomshape — ein Objekt (11:`$3978`, CPU 0:`$2A036`)

- **IN:** `d0`/`d1` = Ziel links oben, `d2` = Maske (≠ 0: Farbe 0 ist
  durchsichtig; Thalion übergibt −1), `d4`/`d5` = Quellbreite/-höhe,
  `d6`/`d7` = Zielbreite/-höhe, `a0` = Grafik (MOVEP-Format, Breite/2 Byte
  je Zeile); Clipping `cx1..cy2`; `MOVEP_ptr`.
- **Clipping** an allen vier Seiten, die Quellversätze werden
  mitgerechnet.
- **Verkleinern** (Zielhöhe ≤ Quellhöhe): Spalte für Spalte von rechts
  nach links, Bresenham-Tabellen für Zeilen- und Spaltenschritte, Pixel wie
  bei `put_dpoly`.
- **Vergrößern:** erst waagerecht skaliert nach `zoom_screen` (Zeilen zu 72
  Byte), daraus eine Maske nach `zoom_screen2` (ODER der vier
  Ebenenbytes), dann Zeile für Zeile mit dem senkrechten Schritt
  hineinkopiert, Ränder mit Randmasken.

### Insert_horizon (11:`$0000`, CPU 0:`$29A42`)

- **IN:** `a0` = Quelle (vorgeschobener Horizont, Zeilenabstand 144),
  `a1` = Ziel im Puffer (Zeilenabstand 72). Alle Register bleiben.
- Kopiert **20 Zeilen** (`Horizon_height`) zu 72 Byte, ohne Maske.

### Show_MOVEP_screen (0:`$21B06`)

- **IN:** `d0`/`d1` = Schirmposition (x auf 16 Pixel), `d6` = Breite in
  16-Pixel-Stücken (9), `d7` = Zeilen (144), `a0` = Puffer. Alle Register
  bleiben.
- Je 16 Pixel: Byte 0–3 → Ebenen 0–3, linke Hälfte; Byte 4–7 → Ebenen
  0–3, rechte Hälfte. **Ebene 4 bleibt**, wie sie ist.
- **Bei uns** (`D3_SUP.S`) kommen auf dem Falcon die Bankebenen 5–7 dazu:
  die Farbbank der Bildzeile, wo der Punkt nicht 0 ist (0 bleibt 0, wie
  `Put_unmasked_block`).

### Clear_1plane_block (0:`$21592`)

- **IN:** `d0`/`d1` = Position, `d5` = Ebene, `d6` = Breite in 16-Pixel-
  Stücken, `d7` = Zeilen. Löscht diese eine Ebene im Rechteck.
- In `M3_DisUpd` direkt nach `Show_MOVEP_screen`, mit dessen `d0`/`d1`/`d6`,
  `d5` = 4 und `d7` = 72 − `Horizon_height`: Sie nimmt die Sterne des
  vorigen Bildes aus Ebene 4 (sie haben die Farben 28–31).
- **Bei uns** fallen dabei die Bankbits der Punkte, die so zu 0 werden. Auf
  dem ST (vier Ebenen) gibt es Ebene 4 nicht; die Routine tut dann nichts.

### Die übrigen

- **`Copy_screen`** (0:`$21456`): Blitterkopie des sichtbaren Schirms in den
  Arbeitsschirm, damit nach dem Umschalten beide gleich sind. **Bei uns
  endgültig leer**: Wir haben einen Arbeitspuffer, und der bleibt vollständig.
- **`Fade_colour`** (0:`$23332`): `d0` = Farbe `$0RGB`, `d1` = Zielfarbe;
  jeder Anteil rückt um eine Stufe auf das Ziel zu, Ergebnis in `d0`. `d2`/`d3`
  bleiben. Thalions Code, beim Bau herausgezogen (A7).
- **`File_allocate`** (0:`$24050`): `d0` = Größe, `d1` = Dateiart, `d2` =
  Eintrag; fordert Speicher an und schreibt Dateiart und Eintrag in den
  Blockkopf. **`Reallocate_memory`** (0:`$23DCE`): `d0` = Eintrag, `d1` =
  Dateiart → `d0` = Handle eines noch vorhandenen Blocks, sonst 0.
  **`Invalidate_memory`** (0:`$23D52`): `d0` = Handle; der Block gleicht
  seiner Datei nicht mehr (Overlays aufgemalt) und darf nicht
  wiederverwendet werden. Der Speicherverwalter des Originals ist ein
  **Zwischenspeicher** für Dateien. Bei uns lädt `Load_subfile` jedes Mal
  neu; `Reallocate_memory` darf also 0 antworten (dann baut Thalion die
  Zoomtabelle neu), `Invalidate_memory` bleibt leer.
- **`Draw_floor`** (0:`$2A774`), **`Draw_ceiling`** (0:`$2A70A`, sets its
  values and jumps into `Draw_floor`): only with `CPU_68020_plus`. Inputs:
  `Floor_X`, `Floor_Z`, `Y_angle`, `head_height`, `scry`,
  `Floor_source_gfx` (256×256 bytes, colour·8, from
  `Convert_floor_graphics`), `MPB_ptr` (`Create_MPB_table`, 64 KB); output
  the lines of the buffer and `cls_top`/`cls_bottom`. Two parts: first a
  line table (`Am2cpu_2_00BE4`, 16 bytes a line: u and v at the left and
  right edge, 16.16), lines `Am2cpu_9_0E6C0`..`Am2cpu_9_0E6C2`; then the
  texel loop, 144 points a line, the step (right − left)/144 through
  `add.w`/`addx.l`/`addx.w`. Since 2026-11-04 the texel loop is ours
  (A7, "Our loops"); since 2026-11-15 (T81) it draws later, at the first
  drawing call of pass 2, and leaves out the groups opaque walls cover.

## A5. Tabellen

| Name | Ort | Inhalt |
|---|---|---|
| `Sinus_table` | 4:`$65C4` | **1024 Worte**, sin·2¹⁴ (`slang` = 1024; Kosinus bei +256) |
| `Race_heights` | 4:`$76A8` | Worte, Größe je Rasse in cm (180, 190, 150, 120, 195, 160, 190, 175, 180 …) |

Beide holt `am2cpu_extract.py` beim Bau.

## A6. Die Dateien

Mehrteilige Dateien wählt die Bibliothek **nach `Map_nr`** (9:`$3702`;
0:`$29846`), nicht nach dem Eintrag: Karte 1–256 → Teil 1, 257–299 → 2,
300–399 → 3, ab 400 → 2. Das gilt für die neun Dateiarten in der Liste
4:`$799C`: `Map_data`, `Map_text`, `Icon_gfx`, `Wall_3D_CHIP`,
`Wall_3D_FAST`, `Object_3D_CHIP`, `Object_3D_FAST`, `Overlay_3D`,
`Lab_data`. `2Wall3D`/`3Wall3D` und `2Object3D`/`3Object3D` unterscheiden
sich in einigen Einträgen; die Wahl ist also nicht gleichgültig.
Einteilig: `Lab_background.amb`, `Floors.amb`.

`Load_batch_of_subfiles` und `Load_batch_of_unique_subfiles` (0:`$25208`,
`$25354`) geben einem Eintrag, der mehrfach in der Liste steht, dasselbe
Handle. **Bit 15 der Eintragsnummer heißt „eigene Kopie“**: das Bit wird
gelöscht, der Eintrag frisch geladen und nie geteilt. So markiert
`Load_3D_map_data` Wände, auf die Overlays kommen.

## A7. Thalions Rasterer, beim Bau herausgezogen (Entscheidung 2026-09-28)

**Entscheidung (Nutzer, 2026-09-28):** Die CPU-Fassungen der Rasterer
werden nicht nach dem Vertrag nachgeschrieben. Wir nehmen Thalions
übersetzten Code aus `AM2_CPU`, **beim Bau** herausgezogen wie die Daten
(`tools/am2cpu_code.py` → `build/am2cpu_code.i`). Der Code kommt nie ins
Repository und wird nie zur Laufzeit gelesen. Der Nutzer wollte den Weg
aufgeschrieben haben, falls er sich als falsch erweist.

### Was herausgezogen wird

| Stück | `AM2_CPU` | Byte | Einsprung |
|---|---|---|---|
| `Fade_colour` | 0:`$23332`–`$2338A` | 88 | `Fade_colour` |
| `Insert_horizon` | 0:`$29A42`–`$29A6C` | 42 | `Insert_horizon` |
| `put_dpoly` samt Nahebene, Projektion, Kanten, Spaltenmasken | 0:`$29A6E`–`$2A036` | 1480 | `put_dpoly` |
| Kantenliste füllen (Schleife und ausgerollt) | 11:`$019E`–`$0886` | 1768 | nur über Relokation |
| `draw_zoomshape` samt Schritttabellen, Randmasken | 0:`$2A036`–`$2A70A` | 1748 | `draw_zoomshape` |

Die internen Variablen (9:`$E278`–`$E938`, 1728 Byte) legt das Werkzeug als
BSS-Block **in derselben Anordnung** an. Der Code liest mehrere davon in
einem Zug (`movem.w` über die projizierten Punkte, `tst.l` über vier
Merkerbytes). Thalions Namen in diesem Bereich (`dpoly_koos3d`,
`zoom_screen(2)`, `cls_top`, `cls_bottom`, `Floor_X`, `Floor_Z`) stehen dort
an ihrer Stelle; die Platzhalter dafür sind weg.

Nicht übernommen wird die Weiche in Hunk 11 (`tst.b Blitter_or_CPU`, sonst
Blitterfassung). Unsere Namen zeigen auf die CPU-Fassungen.
`Blitter_or_CPU` = `$FF` braucht es trotzdem: Die Kantenroutine fragt den
Merker selbst noch einmal ab.

### Our routines in place of Thalion's (D8, D9, D12; E31 phase 2)

Since 2026-11-18 (E31 phase 2, user: one clear approach) each of Thalion's
`AM2_CPU` routines we touch is replaced whole and by name: our routine
carries Thalion's name, and the build emits Thalion's piece unchanged under
`<name>_thalion` (`UMBENENNEN` in `tools/am2cpu_3d.py`, read by
`tools/am2cpu_code.py`). Thalion's callers in `3D_MAP.S` (`jsr put_dpoly`,
`jsr draw_zoomshape`, `jsr Draw_floor`, `jsr Draw_ceiling`) reach ours; no
byte of Thalion's code is changed (`EINGRIFFE` is empty). Up to the part
that is ours, our routine does what Thalion's does, instruction for
instruction; it uses Thalion's pieces only at the names in `EINSPRUENGE`.
Thalion's whole routine is the way back (`D3_THALION`) and the other half of
`D3CHECK`. The way back of each loop alone and the double runs of each loop
went with E34 phase 4 (2026-11-19, docs/05b); the names of Thalion's loops
stay in `EINSPRUENGE` for the map.

| Thalion's routine | Ours (file) | Thalion's pieces ours uses | Thalion's loop in ours' place (named) |
|---|---|---|---|
| `put_dpoly` | `put_dpoly`, `Wall_columns` (`D3_WALLS.S`) | `put_dpoly_nearclip`, `_project`, `_edges`, `_seethru` | `put_dpoly_opaque` |
| `draw_zoomshape` | `draw_zoomshape`, `Zoom_small`, `Zoom_columns`, `Zoom_copy` (`D3_ZOOM.S`) | `draw_zoomshape_steps` | `draw_zoomshape_small`, `_hscale`, `_hdone` |
| `Draw_floor`, `Draw_ceiling` | the same, `Floor_texels` (`D3_FLOOR.S`) | none | `Floor_texels_thalion` |

Until 2026-11-18 the build wrote, at one instruction of 6 bytes in Thalion's
routine, a `jmp` to our loop (five places in `EINGRIFFE`).

**Floor and ceiling** (`D3_FLOOR.S`, docs/17 D9, test T74): the same
arithmetic, carry for carry, but the 8 points of a longword are gathered in
a register through a table of 16 longwords (aligned to a cache line at
run time), instead of a byte line of 144 points and the 64 KB table: about
9 bus accesses for 8 points instead of about 23. 68000 code, so the ST
build assembles it; it runs only where Thalion draws floors.
`FLOORCHECK` (removed with E34 phase 4) drew every floor and ceiling both
ways from the same buffer and compared all 144 lines, and before that ran
invented line tables
(u and v anywhere) through both. Hatari, 2026-11-04, "Keller Brunnen", 20
viewing angles: 218 calls and 436 invented tables, 0 differing longwords.
Counter-check: with colours 1 to 3 wrong in our table it reported 53 of 105
calls and 106 of 211 tables. Hatari, same place, 20 s standing: floor and
ceiling 1.00 → 0.48 VBL a frame, the frame 4.00 → 3.01 VBL. Hatari leaves
out most bus wait states (Thalion's floor: 15 instead of 62 cycles a
point on the Falcon), so Hatari's gain is no measure for the Falcon. T74
on the Falcon 030 (2026-11-14, same picture by eye): floor and ceiling 2.90
→ 2.55 VBL a frame standing in the cellar, 3.13 → 2.67 walking, 1.54 → 1.32
in Spannenberg; 12 to 15 %, a quarter of Hatari's gain. The numbers of all
blocks: docs/05b, "T74 passed".

**Hidden groups** (`D3_FLOOR.S`, part of D9, E16 step 3, test T81).
Thalion's `M3_DisUpd` draws floor and ceiling before `Draw_dungeon`, so the
walls are not known yet and then paint over part of the floor. Ours skips
the groups of 8 points a wall covers whole, a fifth to a third of them in the
views of the Hatari run; the walls paint over more, a group only partly
covered is still drawn. Ours waits: `Floor_texels` keeps the surface in
a slot (lines, texture, a copy of the line table) and draws it at the first
drawing call of `Draw_faces`' pass 2: our `put_dpoly` and `draw_zoomshape`
call `Floor_wall`/`Floor_zoom` while a surface waits (until E31 phase 2 two
hooks in Thalion's routines). There
`fl_cover` runs `put_dpoly`'s head (`put_dpoly_nearclip`, `_project`,
`_edges`) for the wall being drawn and every opaque wall pass 2 still has
on its list, walking `wall_list0` and `wall_cliptab` as pass 2 does. Opaque
is what `Get_wall_address` says: colour word ≤ 256 unsigned. `Floor_wall`
and `Floor_zoom` find pass 2's d7/a1/a4 on the stack (from `fl_caller`, the
stack pointer at the entry of our routine) and check the return addresses
(`Draw_faces`..`rotate_y`, `make_3dzoom2`..`check_vface`); anything else
draws the surfaces whole. Per column only walls reaching from above `scry`
to below it count, so their union is one interval; with D10's coarse walls
(the right column of a pair takes the left one's rows) each column is
intersected with the one before in the same wall. A line keyed by its row
skips each group whose 8 columns are all covered and steps on by 8 points
at once: the step of `add.w`/`addx.l`/`addx.w` doubled three times, one
64-bit addition (model of the instructions with the X flag, 206,561 lines,
0 differ). A ceiling with `Horizon_flag` is drawn at once (the horizon
writes over it); a second surface of one kind in a frame draws the waiting
one whole first; a frame whose pass 2 draws nothing gets its surfaces in
`Show_MOVEP_screen` (`Floor_flush`, `D3_SUP.S`).
`FLOORSKIPCHECK` (removed with E34 phase 4) drew every surface whole, kept
it, drew it again with the skips, wrote a changing poison longword into
each skipped group, and counted: open groups that differ from the whole draw (`fsk_diff`), poison
left after the frame (`fsk_bad`: a skipped group no wall painted), a full
list (`fsk_lost`). Hatari, 2026-11-15, T115 A, T115 E, Spannenberg standing:
755 frames, 475,810 groups skipped (263 to 459 a surface of up to 1,296),
all three counters 0; the normal build's shots equal those of the build
before byte for byte. T81 (user, 2026-11-15): the same picture; by the bar
1 VBL less a frame near walls, 4 → 3 VBL (Hatari).
ST: no floor there (Thalion draws none without a 68020); each wall and
object costs the hook's flag test and the moved instruction, and the slots
about 5.2 KB of BSS.

### Warum (Abwägung)

- **Dafür:** Es ist Thalions Code statt eines Nachbaus (Leitziel 1). Die
  Pixel, Rundungen und Eigenheiten sind dieselben, etwa `and.w #-7` statt
  `-8` bei der Zeilenbreite verkleinerter Objekte. Er ist erprobt, und die
  Arbeit ist ein Bruchteil von drei neuen Rasterern.
- **Dagegen:** Das Tempo auf dem ST ist offen: Auf dem Amiga lief die
  CPU-Fassung auf 020-Maschinen, ein A500 nahm den Blitter. Maschinencode
  ist schwer zu pflegen. Die Bibliothek wurde nie freigegeben: Das ist eine
  Rechtsfrage wie bei den Daten, und darum kommt nichts ins Repository.
- **Grauzone zu „keine Abschriften“ (CLAUDE.md):** Die Regel zielt auf
  Stücke Thalions, die in *unsere* Dateien kopiert werden. Hier liegt im
  Repository nur das Werkzeug mit den Fundstellen; der Code entsteht beim
  Bau aus der Originaldatei, wie `am2cpu_daten.i`.

### Was das Werkzeug prüft (jede Prüfung bricht den Bau ab)

1. Jede Relokation hat einen Namen (`NAMEN` in `am2cpu_read.py`), eine
   Marke in einem Stück oder liegt im BSS-Block.
2. Kein Sprung und kein PC-relativer Zugriff verlässt sein Stück.
3. Es gibt keine absolute Adresse ohne Relokation (Amiga-Hardware wie
   `$DFF000`).
4. 68000: objdump liest jeden Befehl als 68000 und als 68030 gleich, und kein
   Index ist skaliert. Die 68000-Gegenprobe des Baus sieht in `dc.w` nichts.
5. Jedes Stück endet mit `rts`/`rte`/`jmp`/`bra`, und jede Tabelle ist
   angegeben (sonst steht `.short` im Code).

Gegenprobe 2026-09-28: Jede Prüfung schlug an einem absichtlich falschen
Stück an (Show_MOVEP_screen, Draw_ceiling, Tabelle als Code, zerteiltes
Fade_colour, Blitterfassung von Insert_horizon).

### Woran wir merken, dass es falsch war

- **Es ruckelt auf dem ST** und lässt sich nicht beheben, ohne den Code
  anzufassen. Die Rasterer sind dann der Engpass (messen, bevor man das
  annimmt: `Show_MOVEP_screen` und Thalions Szenenrechnung kosten auch).
- Ein Fehler lässt sich im Maschinencode nicht finden oder nicht beheben.
- Die Rechtslage verbietet es, auch nur beim Bau zu übernehmen.

### Der Rückweg

1. In `engine/engine.s` die Zeile `INCLUDE "am2cpu_code.i"` streichen und in
   `tools/build_common.sh` den Aufruf von `am2cpu_code.py`.
2. Der Linker nennt dann die fehlenden Namen: `put_dpoly`,
   `draw_zoomshape`, `Insert_horizon`, `Fade_colour` und die Variablen des
   BSS-Blocks.
3. Die Routinen nach den Verträgen in A4 selbst schreiben. Die Variablen
   Thalions (`dpoly_koos3d`, `zoom_screen(2)`, `cls_*`, `Floor_X/Z`) neu
   anlegen, eigene Merker frei wählen.
4. Zum Vergleich taugt der Auszug weiter: `build/am2cpu_code.i` zeigt jeden
   Befehl mit objdump-Lesart, `am2cpu_read.py dis` die Umgebung. Ein
   Zwischenweg: nur ein Stück ersetzen und aus `STUECKE` nehmen, etwa ein
   schnelleres `put_dpoly` für den ST hinter derselben Schnittstelle.

`D3_SUP.S` (Schirm, Weichen) hängt nicht daran und bleibt.

# Part C: The renderer's data (E33, adopted 2026-11-18)

> **State:** adopted by the user on 2026-11-18 (docs/05b, E33: "los").
> Stages 1 to 3 are committed and passed on the hardware (T85, T86,
> 2026-11-19); stage 4 decided that the Falcon makes no forms (E34 1).
> WALLTAB (docs/05b, E32, a prototype since removed) and the shrunk-object
> loop of 2026-11-18 are the measurements it rests on.

## C1. Why a rule is needed

Since E31 the 3D renderer is one, for both machines, and ours: Thalion's
`3D_MAP.S` decides what is drawn, our `put_dpoly`, `draw_zoomshape`,
`Draw_floor`/`Draw_ceiling` and the geometry (D8, D9, D10, D12, D13) draw it
into Thalion's buffer (A2), and `Show_MOVEP_screen` puts the buffer on the
screen. What the loops read is not settled by one rule:

- On the Falcon they read Thalion's blocks as loaded (walls with their
  overlays, objects).
- On the ST, `Claim_pointer` hands out, during a 3D frame, ST's colour copy
  of a block instead (E12, way B, `ST_LIB.S`): the same planes with every
  point's colour turned into its ST register through the set's `ST_TAB`
  (16 entries). The copy is made when the block is first claimed in a
  frame, made again when the set changes, parked across maps.
- A faster wall loop (WALLTAB) needs a form of its own (colour codes, 30 KB
  a texture). Attached to E12's copy, the memory list would carry a form
  only the renderer understands; attached to Thalion's block, it would miss
  E12's recolouring.

So three things sit in a mechanism of the memory list: which data the
renderer reads, when they are made, and how they are coloured.

## C2. The rule

**Who reads the data prepares them.**

1. **Data our renderer reads** (walls with their overlays, objects; floor
   and ceiling textures where Thalion draws them): the renderer makes and
   keeps its own form of each of Thalion's blocks **where a form pays**.
   Thalion's block stays as loaded. Measured for stage 3 (2026-11-18): it
   pays for walls; for objects and the horizon it does not, they stay
   planar (C7).
2. **Data Thalion's code reads** (the fill colours `Sky_colour` and
   `Floor_colour`, which `3D_MAP.S` reads itself): only the value Thalion is
   given can change, so these stay with the library (E12 on the ST). The
   preshifted horizon is read by `Insert_horizon`, a 42-byte piece of
   `AM2_CPU` that only copies; it stays Thalion's, and E12 keeps the
   horizon's colour copy.
3. **Colours are tables, not copies.** On the ST the set (`ST_TAB`) stays
   ST's; the renderer folds it into the tables its loops write through.
   A new set rebuilds a table, not the forms.

## C3. The pieces

| Piece | What | Owner |
|---|---|---|
| Thalion's blocks | walls (overlays painted in at load), objects, horizon; never changed | Thalion, loaded by the library |
| Memory list and its hooks | `MEM_FREE_HOOK`, `MEM_KILL_HOOK`, `MEM_FULL_HOOK`, `MEM_ADDRESS` (`vorspann.i`, `MEMORY.S`) | main |
| The renderer's forms | one store, keyed by Thalion's block (handle and its generation); the form per kind of graphic and per machine | Falcon Tempo (new `D3_TEX.S`) |
| The renderer's tables | colour folded into the loops' tables (WALLTAB's pair table, the objects' tables) | Falcon Tempo |
| The loops | walls, objects, floor; each with its way back and its check (A7 table) | Falcon Tempo |
| Colour sets | `ST_TAB` per set of 3D rows; palettes | ST |
| Thalion-read data on the ST, and objects | horizon copy, sky and floor colour, the objects' colour copies (E12's hook) | ST |
| Output | `Show_MOVEP_screen`: Falcon colour banks; the ST's output | Falcon Tempo / ST |

## C4. When forms are made and when they go

- **Made: while the view stands** (user, 2026-11-18). Each frame start
  checks Thalion's lists of the map's graphics (`Wall_handles`,
  `Object_handles`; 24 walls at most in the game, 14 in the middle). At
  the end of a frame whose view stood, and never the first frame of a map,
  the renderer goes through the handles: the first one without a form
  gets one; that frame makes no other. A wall without a form is drawn as
  before (way 2 below), so entering a map costs nothing and a moving view
  never waits. The price: on the ST a standing frame takes about 135 ms
  (about 7 VBL) longer while it makes a form, and a map's walls are all
  fast after one standing frame each (Spannenberg: 16, about 5 s of
  standing). On the Falcon a form costs about 15 ms. *First rule, given
  up before it was used:* all forms at once in the map's first frame;
  measured on the STE at 1.8 s (13 walls) to 2.2 s (16) more for entering
  a map.
- **Gone:** when the memory list frees, kills or invalidates the block
  (its hooks call the renderer: main's OK, the lines travel on
  falcon-tempo), the form goes back to TOS at once. The overlays are
  painted before the first frame, so a form never sees a half-painted
  wall. *Parking, given up after T87 (E34 step 3, 2026-11-19):* from
  stage 2 the forms of a map left were parked and found again by the
  content of Thalion's block, so that a way back (town -> house -> town)
  would make none anew. On the STE only 7 forms fitted beside ST's parks
  and the reserve; in 5 minutes with map changes 4 of 25 forms asked for
  were found again, and 14 were made over a park before the way back
  reached it. Without parking the 5 KB copy of the source goes too, so a
  form is 30 KB and 8 fit where 7 did.
- **Memory:** the forms' memory comes from TOS, outside the handle table.
  A form is made only while TOS keeps the reserve the machine names free:
  on the ST `TEX_RESERVE` (`ST_LIB.S`, the larger of `SAB_RESERVE` and
  `CC_RESERVE`, 576 KB); the Falcon makes no forms (stage 4). When
  Thalion's memory runs short, `D3_tex_give` gives back one form per call,
  the last made; on the ST `St_speicher_abgeben` calls it, in the order it
  chooses between ST's parks and our forms.
- **Three ways on the ST, so the game never depends on the forms** (ST's
  answer, the user's wish): (1) the renderer's form; (2) else E12's copy
  (today's speed, about 5 KB a wall); (3) else the old way, the frame in
  colour numbers and `St_movep_schirm` maps it. Forms and E12's copies both
  write ST registers into Thalion's buffer, so (1) or (2) is chosen per
  block (`D3_tex_owns`); only (3) holds for a whole frame, as E12 decides
  today (no memory, or the 144 rows have more than one set).

## C5. Per machine

- **ST (68000, 16 colours through the set):** walls in a form of colour
  codes; the loops write registers through tables that carry the set. The
  buffer holds registers as with E12 today, so ST's output stays. Objects
  are drawn planar from E12's colour copy. E12 then colours the data of C2
  point 2, the objects, and the walls the renderer has no form of (C4,
  way 2).
- **Falcon (68030, colour banks):** the loops read Thalion's blocks (D8,
  D12); no colour table is needed. A form of its own comes only where a
  measurement on the hardware shows a gain. The wall forms showed none
  (T86, 2026-11-19: walls 1121-1211 Timer C steps a frame against D8's
  1129-1144, and the making costs), so the Falcon's library calls no
  `D3_tex_frame` (E34 1).

## C6. Where speed can be gained later

The rule leaves these free, each to be decided by measurement, each with a
way back and `D3CHECK`:

- the form of each kind of graphic (codes as words or bytes, rotated copies,
  run lists of opaque points);
- the loops for each form (pairs, segments, rows gathered in registers);
- the tables (folded colours, light levels);
- the memory a form may take, against the time it saves;
- the Falcon's own forms, once measured on the hardware.

## C7. Stages

1. **The store** (`D3_TEX.S`): keys, the frame-start check, the hooks
   (wish to main), the memory from TOS. No form yet; the build stays
   byte-identical in its output. *Built 2026-11-18 (docs/05b, E33); the
   hooks' lines travel on falcon-tempo with main's OK.*
2. **ST walls:** WALLTAB's code form; the pair table carries the set; the
   points above and below the block and the see-through walls read codes
   too. E12 stops colouring walls (wish to ST). `D3CHECK` against
   Thalion's way, then the STE bar. *Built 2026-11-18: 0 differences in
   Hatari on both machines (docs/05b, E33); the ST's part waits for ST's
   call in `St_abschrift_bild`.*
3. **Objects, both machines, planar** (changed 2026-11-18 by measurement,
   the user's OK): the planned code form for objects and a horizon of the
   renderer's own were dropped. STE, scene A (objects close): of the object
   items, Thalion's mask and vertical copy (134k cycles a frame) do not
   depend on the source's form, and a code form would bring the shrunk
   objects from about 55k to an estimated 20-25k at 3-7 times the object's
   memory; the horizon is only copied. Instead our planar loops replace
   Thalion's behind the head of `draw_zoomshape` (D12): `Zoom_small`
   (shrunk), `Zoom_columns` (enlarged, across), `Zoom_copy` (enlarged:
   mask and copy down, the mask made on the way, all-set and empty groups
   of eight fast). E12 keeps colouring objects and the horizon on the ST.
   The code form for shrunk objects is kept in mind (docs/05b "For later").
4. **Falcon:** measure on the hardware whether a form helps there.
   *Measured 2026-11-19 (T86): no gain; the Falcon makes no forms, the
   switch `WALLTAB` and `TEX_BEGIN` went (E34 1).*

## C8. What changes against today

- On the ST the colour copies of walls (E12) give way to the renderer's
  forms; E12 keeps the copies of objects and the horizon, the fill colours,
  the sets and the output. That moves part of E12 from ST to Falcon Tempo.
- The memory list gets calls into the renderer from its hooks (main).
- Memory: a code form of a wall is 30 KB (the codes; until E34 step 3
  also a 5 KB copy of Thalion's block, by which a park was found again)
  against E12's 5 KB copy; how small it can be made is a point of C6.

# Teil B: Aufwandsrechnung aus der Nachbauzeit

> **Stand 2026-09-28:** Die Messungen gelten weiter. Überholt ist die
> Annahme, der Zeichner arbeite chunky und erst `Show_MOVEP_screen` wandle
> nach planar: Thalions Puffer ist bereits planar je 8 Pixel (A2), die
> Wandtexturen ebenso. Ein eigener Chunky-Zwischenpuffer wäre nur hinter
> der Schnittstelle möglich und müsste Thalions Einträge in den Puffer
> (Himmel, Horizont) mitnehmen.

Ausgewertet aus `ambermoon-main-asm/src/MAP/3D_MAP.S` (3440 Zeilen) und den
Konstanten in `GAME_OFF.S`. Ziel: abschätzen, was ein Bild auf einem
Standard-Falcon kostet, **bevor** Code entsteht.

Ausgewertet aus `ambermoon-main-asm/src/MAP/3D_MAP.S` (3440 Zeilen) und den
Konstanten in `GAME_OFF.S`. Ziel: abschätzen, was ein Bild auf einem
Standard-Falcon kostet, **bevor** Code entsteht.

### 1. Es ist kein Raycaster

Das ist die wichtigste Korrektur an meiner bisherigen Planung. Ambermoon
projiziert texturierte Wandpolygone und sortiert sie nach Tiefe — ein
Maleralgorithmus, kein spaltenweises Strahlverfahren.

Der Ablauf in `Draw_dungeon`:

```
Get_draw_size     Sichttrapez aus vier gedrehten Punkten
Rotate_points     Punktgitter um die Y-Achse drehen
Insert_NPCs       Figuren als Objekte einreihen
Get_faces         sichtbare Flächen sammeln
Quicksort         nach Tiefe sortieren
Draw_faces        Durchgang 1: Clipping prüfen
                  Durchgang 2: put_dpoly je Wand, make_3dzoom2 je Objekt
```

Danach wandelt `Show_MOVEP_screen` den Chunky-Puffer nach Bitplanes. Der
Amiga hat also bereits chunky gerendert und anschließend konvertiert —
genau die Architektur, die für den Falcon vorgesehen ist. Der Weg ist auf
schwächerer Hardware schon einmal gegangen worden.

### 2. Die Konstanten

| Größe | Wert | Quelle |
|---|---|---|
| Sichtfenster | 144 × 144 | `cx2`/`cy2` = 143 in `Draw_dungeon` |
| Wandtextur | 128 × 80, 4 Planes | `Wall_width`, `Wall_size` = 5120 |
| Sichtbare Wände, höchstens | 50 | `Max_visible_walls` |
| Sichtbare Objekte, höchstens | 150 | `Max_visible_objects` |
| Einheiten je Kachel | 512 | `patt_size`, Zweierpotenz |
| Wandhöhe | 170 | `patt_size/3` |
| Winkelschritte | 1024 | `slang` |
| Projektionsfaktor | 256 | `proj_faktor`, `proj_log` = 8 |
| Zoomstufen | 320 | `Max_zoom` |

`Wall_size` = 5120 Byte stimmt exakt mit den gemessenen Wall3D-Einträgen
überein — eine unabhängige Bestätigung der Texturmaße.

### 3. Keine Division im heißen Pfad

Der Grund, warum das auf 7 MHz lief:

- **Projektion** über `proj_log` = 8, also Schieben statt Teilen.
- **Kachelgröße** 512 = 2⁹, `psize_log` = 9 — Koordinatenrechnung per Schieben.
- **Winkel** über eine Sinustabelle mit 1024 Einträgen.
- **Skalierung** über vorberechnete Zoomtabellen.

`Init_zoom_table` legt für jede Zielhöhe von 1 bis 320 eine Bresenham-Tabelle
an, die die Schrittweiten in der Quelltextur enthält. Der Schrittwert `16*4`
= 64 Byte entspricht genau einer Zeile der 128 Pixel breiten Textur bei
4 Planes.

**Speicherbedarf:** Summe 1…320 Einträge à 2 Byte = **100,3 KB**, dazu
1280 Byte Zeigertabelle. Im 4-MB-Budget des Falcon ist das nichts. Diese
Tabellen sollte man unverändert übernehmen — sie sind der Grund für die
Geschwindigkeit.

### 4. Aufwand je Bild — gemessen

Gemessen mit `bench/BENCH.TOS` auf einem Falcon030 mit TOS 4.04, Befehls- und
Datencache eingeschaltet.

| Messung | Zyklen je Einheit |
|---|---|
| Leerlaufschleife | 8,08 je Durchlauf |
| Rasterkern ohne Zoomtabelle | 28,29 je Pixel |
| Rasterkern mit Zoomtabelle | 35,62 je Pixel |
| Chunky nach Planar | 10,69 je Pixel |
| Blockkopie `movem.l` | 5,96 je Byte |
| Kachelblit maskiert | 8,05 je Pixel |

**Die Taktannahme ist bestätigt.** Die Leerlaufschleife braucht 8,08 Zyklen
für `subq.l` plus `bne` — genau der Lehrbuchwert des 68030. Damit stehen alle
anderen Zahlen auf sicherem Grund.

#### Hochrechnung auf ein Bild

| Posten | Zyklen |
|---|---|
| Rasterung, einfach überdeckt | 738 667 |
| Chunky nach Planar | 221 600 |
| Geometrie und Sortierung | ~50 000 |
| **bei doppelter Überdeckung** | **1 748 933** |

Das sind **9,1 Bilder je Sekunde**. Bei anderthalbfacher Überdeckung 11,6,
bei dreifacher 6,4.

#### Was der Emulator verschwiegen hat

Derselbe Test in Hatari, zum Vergleich:

| Messung | Hatari | Falcon | Verhältnis |
|---|---|---|---|
| Leerlauf | 222 | 202 | 0,91 |
| Rasterkern | 173 | 277 | 1,60 |
| Chunky nach Planar | 195 | 277 | 1,42 |
| Blockkopie | 169 | 244 | 1,44 |
| Kachelblit | 190 | 313 | 1,65 |

Bei reiner Rechenarbeit ist Hatari sogar etwas langsamer als die echte
Maschine. Sobald Speicher im Spiel ist, ist es vierzig bis fünfundsechzig
Prozent zu optimistisch — der 16-Bit-Bus des Falcon wird nicht abgebildet.

**Für die Planung heißt das: Emulatorzahlen zu Renderleistung sind wertlos.**
Für Korrektheit bleibt Hatari unverzichtbar; drei echte Fehler im Messprogramm
hat erst er zutage gefördert.

#### Wieviel Luft ist im Rasterkern?

Die Blockkopie zeigt den Boden: 5,96 Zyklen je Byte. Das reine Vollschreiben
des Sichtfensters kostet also 123 586 Zyklen.

Der Rasterkern liegt mit 35,62 Zyklen je Pixel **sechsmal über diesem Boden**.
Er ist damit klar rechen- und nicht bandbreitengebunden — und das ist die gute
Nachricht, denn Rechenarbeit lässt sich wegoptimieren, Bandbreite nicht.

Die Messschleife ist bewusst naiv: byteweise lesen, byteweise schreiben,
Tabellenzugriff, Maskierung, `dbf` — sechs Befehle je Pixel, nichts entrollt,
nichts langwortweise. Ein ernsthafter Zeichner sammelt mehrere Pixel und
schreibt sie als Langwort, entrollt die Schleife und hält die
Adressrechnung aus dem inneren Pfad heraus. Zwölf bis achtzehn Zyklen je
Pixel sind damit realistisch.

Bei fünfzehn Zyklen und doppelter Überdeckung: 622 000 für die Rasterung,
plus eine ebenfalls optimierte Wandlung bei etwa 124 000, plus Geometrie —
zusammen rund 800 000 Zyklen, also **20 Bilder je Sekunde**.

### 5. Was daraus folgt

**Die Architektur übernehmen, nicht neu erfinden.** Zoomtabellen,
Maleralgorithmus, Chunky-Zwischenpuffer und Schiebeprojektion sind auf
schwächerer Hardware erprobt. Ein von Grund auf neuer Raycaster wäre ein
Rückschritt.

**Der Chunky-Puffer ist klein.** 20 736 Byte — er passt in jede
Speicherkonfiguration und kann bei einem CT60 ins schnelle RAM.

**Die Wandlung ist der Posten, den es zu optimieren lohnt**, nicht die
Geometrie. Sie ist gut messbar und unabhängig vom Rest testbar.

**Die offene Frage ist beantwortet.** Ein Pixel kostet im naiven Fall 35,6
Zyklen, der Speicherboden liegt bei 6. Zwischen diesen beiden Zahlen liegt
die Arbeit.

**Bewertung:** Machbar, aber kein Selbstläufer. Mit unoptimiertem Code landet
man bei 9 Bildern je Sekunde, mit sorgfältig geschriebenem Zeichner bei
15 bis 20. Das Original bot auf dem Amiga nicht mehr. Ein K.o.-Kriterium ist
nirgends aufgetaucht — aber der Zeichner ist die eine Stelle, an der
Sorgfalt über das Ergebnis entscheidet, und nicht der Ort für den ersten
Entwurf, der gerade funktioniert.

**Der 2D-Teil ist unkritisch.** 8,05 Zyklen je Pixel für maskiertes
Kachelblitten heißt: ein volles Bild von 320x200 kostet 515 000 Zyklen, also
31 Bilder je Sekunde — und dabei zeichnet man ohnehin nur die veränderten
Bereiche.

### 6. Der Zeichner, gemessen — zweite Runde

`bench/BENCH2.TOS` stellt vier Fassungen desselben Zeichners gegeneinander,
gemessen auf einem Standard-Falcon030 und auf einem CT60.

#### Standard-Falcon030, 16 MHz

| Fassung | Zyklen je Pixel | gegenüber R1 |
|---|---|---|
| R1 Ziel zeilenweise, Textur normal | 37,81 | — |
| R2 Ziel spaltenweise, Textur normal | 37,04 | 1,02× |
| R3 Ziel spaltenweise, Textur transponiert | 32,79 | 1,15× |
| R4 wie R3, entrollt, langwortweise | **27,39** | **1,38×** |

**Die Zielanordnung ist fast wirkungslos** — 37,81 gegen 37,04. Das
widerspricht der Erwartung und hat einen handfesten Grund: Der Datencache des
68030 arbeitet als Write-Through ohne Write-Allocate. Jeder geschriebene Pixel
geht am Cache vorbei auf den Bus, ganz gleich wie günstig er liegt. Lokalität
hilft beim Lesen, beim Schreiben nicht.

**Die Texturanordnung wirkt** (1,15×), und das Entrollen mit langwortweisem
Schreiben wirkt (weitere 1,20×). Zusammen 1,38.

#### Was der Emulator falsch vorhergesagt hat

In Hatari war derselbe Vergleich 1,68×, und die Zielanordnung schien 1,11× zu
bringen. Beides zu optimistisch, weil weder Write-Through-Verhalten noch der
16-Bit-Bus abgebildet werden. Die Rangfolge stimmte, die Abstände nicht.

#### Bildrechnung Standard-Falcon

Mit R4 und dem Merge-Aufwand für die Wandlung:

| Überdeckung | Zyklen | Bilder/s |
|---|---|---|
| 1,5-fach | 1 204 684 | 13,3 |
| 2-fach | 1 488 664 | **10,7** |
| 3-fach | 2 056 623 | 7,8 |

Gegenüber der naiven Fassung aus BENCH1 (9,1) also ein Gewinn von etwa
achtzehn Prozent. Weniger als erhofft, aber in der richtigen Richtung.

#### CT60

| Messung | Faktor gegenüber 030 |
|---|---|
| R4 Zeichner | 15,0× |
| C0 naiver Wandler | 12,2× |
| C1 Merge | 3,1× |
| **C2 movep** | **0,1×** |

Auf einem CT60 ist die 3D-Ansicht kein Thema mehr — der Zeichner läuft
fünfzehnmal schneller, aus zehn Bildern je Sekunde werden über hundert.

**Und ein Fund, der eine Falle markiert:** `movep` ist auf dem 68060 nicht
mehr in Hardware vorhanden und wird per Ausnahme nachgebildet. Die Messung
läuft dort *achtmal langsamer als auf dem 030*, trotz vierfachem Takt — in
Zyklen gerechnet etwa fünfunddreißigmal teurer. Thalions Weg über
`Show_MOVEP_screen` wäre auf beschleunigten Maschinen also ein
Totalausfall gewesen. Gut, das gemessen zu haben, statt es zu übernehmen.

#### Wo der Zeichner jetzt steht

27,39 Zyklen je Pixel gegen einen Speicherboden von 5,96 je Byte — der
Abstand ist von Faktor 6 auf 4,6 geschrumpft. Weiter zu kommen heißt, gegen
das Write-Through-Verhalten zu arbeiten: weniger, dafür breitere
Schreibzugriffe. Langwortweise wird bereits geschrieben; der nächste Schritt
wären `movem.l`-Blöcke über mehrere Spalten hinweg, was die Schleifenstruktur
umkrempelt.

Ob sich das lohnt, ist eine Abwägung: Auf dem Standard-Falcon stünden
vielleicht 13 statt 10,7 Bilder je Sekunde, auf dem CT60 ist es ohnehin egal.
