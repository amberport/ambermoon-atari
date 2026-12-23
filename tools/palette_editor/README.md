# The palette editor

The ST shows 16 colours per screen area, Thalion's game 32. The build
reduces every palette of the game to 16 registers (`tools/st_palettes.py`)
and writes the result to `ATARI/AMBFILES/STPAL.DAT`, which the ST loads once
at start (deviation D1, [chapter 6](../../docs/developer/06-graphics-and-colour.md)).
Where the computed result looks wrong, a hand correction in
`tools/st_palettes.txt` overrides it. The palette editor is the page to
find and write those corrections.

## Starting it

```
python3 tools/palette_editor/palette_sheet.py                # every palette
python3 tools/palette_editor/palette_sheet.py "pal 12" main  # only these
```

It reads the game files through `tools/paths.py` and writes
`build/palette_editor/index.html` with one `<slug>_view.js` per palette
beside it; `build_st.sh` writes the same page in every ST build. Open
`index.html` in a browser; it works offline. The page holds Thalion's
graphics and colours, so it stays in `build/`, never in the repository or
on a published page.

## What it shows

Per palette (`pal 1` and on for the maps, `combat NN` for the fights, `main` for the
inventory and portraits): Thalion's 32 colours, the 16 registers on the STE
and on the plain ST, and pictures with those registers: the 2D and 3D
layouts with Thalion's control buttons, the whole world of a 2D palette,
every 3D texture and a sky-and-floor mock-up of a 3D palette, the
inventory and every portrait for `main`. A combat palette shows its
fights: for each background, the monster groups that can fight in front
of it (found through the maps' monster characters and encounter events
and the squares the party can stand on; at most 16, those on the most
squares), each as the fight starts, set up the way Thalion's combat does
it (`Monster_positions`, `Calculate_3D_coordinates` and the projection
of `Process_COMOB`: the back row smaller and higher, the front row cut
at the bottom of the combat area, far monsters drawn first, each in its
first frame and recoloured as in combat). Below them every frame of the
battle effects lies over the background. The bare background stays for
comparison.

The fights and the effects count in the place of the bare background,
in both parts of the weighting: the counted points of the `weighted`
methods (`combat_counts`, which `st_palettes.py` reads) and the pictures'
statistics of the contrast search. Each background weighs as one
picture, the mean of its fights; the effects weigh 0.8 of it, as the
other extra views do.

## What you can change

Every click recomputes the palette at once in the page:

| Control | Line it writes in `st_palettes.txt` |
|---|---|
| **method**: `unweighted` (as `St_bauen` at run time, the default), `weighted N` (by how often each colour is seen, each at least N %), either with `oklab` (the distance measured in OKLab); or `weighted oklab contrast` / `weighted oklab contrast accent`, a search that sets the register values of the STE and the ST in OKLab, keeps the colours that meet often in the pictures apart, and moves free colours between registers (`accent`: rare saturated colours weigh more, a vivid own group keeps its RGB mean) | `<palette> method <m>` |
| **UI registers**: how many registers Thalion's UI ramp 26–31 may take, 5 to 1; the rest goes to the map colours. A combat palette has no choice: it takes tactic's ramp, the same groups in registers 1..m with tactic's STE and ST values, and no map colour joins them (the combat picture lies above the tactic field, so a window across the border keeps its colours). A change on tactic changes the combat palettes at once; register values on the ramp are set on tactic | `<palette> ramp <n>` |
| **own register**: colours 1–25 marked by click get a register no other colour joins (e.g. the bridge's brown, which the methods put with the meadow's green); on a 3D map's palette only colours 1–15 | `<palette> own <c> <c> …` |
| **ignore**: colours 1–25 marked by click (shown struck through) count neither in the grouping nor in any register value, STE or ST; at the end each goes into the register whose STE value is nearest in OKLab (on a 3D map's palette one of its own side, never the sky's). For a colour the pictures never show that would only pull a register off, e.g. pal 5's pink inks 24 and 25 beside UI colour 29. A colour cannot be own and ignored at once | `<palette> ignore <c> <c> …` |
| **register value**: a click on a register's STE or ST value sets it by hand. The value belongs to the colours the register holds at that moment: when another method, ramp or own line puts them under another number, the value goes with them (and the line names the new number); when it splits them or adds other colours to them, the value is left out until they are grouped as then, and the page says so; a `colour` line goes along the same way with the colours it joined. A line left out is not saved, and the page shows what the saved lines build (below) | `<palette> ste <r> <RGB>`, `<palette> st <r> <RGB>` |
| **UI ramp neutral on the ST**: the plain ST's UI registers as grey of the same lightness | `st` lines |

The full format is in the head of `tools/st_palettes.txt`.

On the palettes of 3D maps (marked "3D" in the comparison, and the info
line says so) colours 1–15, which Thalion dims by the light level, never
share a register with 16–31: the UI ramp keeps its registers, 16–25 share
one around colour 17 or join a ramp register, 1–15 are grouped among
themselves. An own register there with a colour of 16–25, or a `colour`
line that mixes the two, is refused, as the build refuses it.

## Compare with T133

The button **Compare with T133** above the palettes switches to a table of
every palette: the hand-tuned file of the hardware test T133
(`reference_t133.txt`, frozen; computed as it was built then: without the
3D split, the plain ST taking the upper three bits of each STE value)
against the current settings of the page. Per palette, for STE and ST:

- **apart**: how far the current settings are from T133;
- **to Thalion**: how far each version is from Thalion's colours;
- **contrast lost**: the share of the contrast between colours that touch
  in the pictures that each version loses.

All in OKLab (lightness ×100, the colour axes ×145, as the contrast methods
and the ST values measure), weighted by how often the page's pictures show
each colour (by the counted points where it has none). The table is sorted
by **apart**; orange means the current settings are further from Thalion
or lose more contrast than T133, green less. A click on a row shows the
palette's colours and registers in both versions and its pictures as
Thalion, T133 and now, STE or ST; the palette's name opens it in the
editor. So a palette set by method, own and ramp lines alone can be
checked against the tested hand values.

## Getting a correction into the game

The slim bar at the bottom of the page keeps the buttons in one row so the
pictures stay visible: **Lines** opens and closes the box with the lines the
page would write, **For all palettes** holds the buttons that act on every
palette (**As in the file**, **All to default**, the calibration and
contrast ones). The text at the top is folded away under "How it works".

1. **Copy lines** copies the lines of one palette; **Download
   st_palettes.txt** gives the whole file with every change on the page.
   **As in the file** and **All to default** undo.
2. Put the lines into `tools/st_palettes.txt`. The file belongs to the ST
   side of the project; the editor only writes its format.
3. Build (`sh tools/build_st.sh`): `STPAL.DAT` takes the corrections.

**Calibration preset** loads `preset_contrast.txt`: the two contrast
methods for the 48 palettes that have pictures, with their own groups and
ramp lines, and no values by hand. **Contrast for all pictured** and
**Contrast Accent for all pictured** set one method for every palette with
pictures and keep the rest. `python3 tools/st_palettes.py build --file
tools/palette_editor/preset_contrast.txt -o build/STPAL.DAT` builds from the
preset without touching `tools/st_palettes.txt`.

**Open st_palettes.txt** on the page reads a newer file, hand corrections
included, without a new build.

## Why the page and the build agree

The page computes the grouping in the browser (`st_group.js`, inlined into
the page) and the two contrast methods with `contrast.js`, which is
`tools/st_contrast.py` line by line. The contrast search reads the pictures'
statistics and the OKLab points of the STE and ST grids from
`calibration.js`, which `palette_sheet.py` writes beside the page: the
statistics come from the indexed pictures the page shows (so build and page
read the same numbers), the OKLab points from `st_contrast.py` (`pow` and
`cbrt` of two languages differ in the last digit, and a tie between two
candidate colours would go the other way). Before writing the page,
`palette_sheet.py` runs `st_group.js` and `contrast.js` through `node` for
every palette and every method, with the file's lines and with made-up
ones (the contrast methods: made-up lines on three palettes) and with the
reference file as it was built then, and stops on the first table that
differs from `st_palettes.py`; so what the page shows
is what the build puts into `STPAL.DAT`.

Loading a file changes nothing: when the file's lines, on their
numbers, still hold the colours and values they name, the page shows
their build as it is and saves the file as it was. Only a line that no
longer holds (after a change of method, ramp or weighting) makes the page
follow its colours.

What the page shows is always the result of the lines it saves. A hand
value or `colour` line follows its colours on the page, but the file holds
it under a register number, and the build uses that number in every start
of the contrast search. So the page first places the lines by their
colours, drops those the grouping splits, and then shows the result of the
remaining lines under their numbers, exactly as the build reads them
(`CAL.shown` in `contrast.js`). The check runs this round trip too: for
every palette, hand lines that follow their colours under the file's
method and the default, the lines the page would save, and
`st_palettes.py`'s build of those lines against what the page shows.
Without `node` it says so and
goes on. Whoever changes the grouping in `st_palettes.py` changes
`st_group.js` the same way (its head says how), and the search in
`st_contrast.py` and `contrast.js` the same way, step by step.
