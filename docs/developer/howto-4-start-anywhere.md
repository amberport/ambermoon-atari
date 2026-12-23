# H4. How to start at a given place

**When:** what you want to see is hours into the game, or two builds have to be
compared at the same spot. The tool copies a save game and changes three
things in the copy: map, place and direction. All else, the party, the
quests and the doors, stays as in the save game it came from.

All commands run from the repository root, **after** the build: a build writes
all save games anew. Copy your own ones away first.

## 1. Move a save game

```
python3 tools/set_save_game.py --target ATARI/AMBFILES --slot 1 --map 259 \
  --x 10 --y 9 --direction 3 --name "CELLAR A" --saves ATARI/AMBFILES/SAVES
```

| | |
|---|---|
| `--target` | the folder in which `SAVE.01` is written, over what is there |
| `--slot` | 1 to 10. 0 is the new game and stays |
| `--map`, `--x`, `--y` | the place; both count from 1 |
| `--direction` | 0 north, 1 east, 2 south, 3 west |
| `--name`, `--saves` | the name in the list of save games, and the file with that list. The slot also becomes the last one, so "continue" loads it |
| `--source` | the save game to copy. Without it, the new game, with one character |

The answer shows both places:

```
ATARI/AMBFILES/SAVE.01: map 258 (2,15) -> map 259 (3D, 19x19) (10,9) facing W; …
```

Then start the game and choose "continue".

## 2. Which place?

Some that are useful:

| Map | | Place | Good for |
|---:|---|---|---|
| 258 | Grandfather's house | 2/15 | 2D; here a new game begins |
| 259 | Grandfather's cellar | 10/9, west | 3D with floor and ceiling; "cellar A" of [chapter 12](12-3d-measurements.md) |
| 259 | | 14/9, south | almost nothing in view; "cellar E" |
| 260 | old cave, first level | 28/8, north | the way from one 3D map to the next |
| 263 | Spannenberg | 14/29, east | a 3D town with sky |

**Any other place:** walk there once, save, and let the tool read where you are. It
says so in the first half of its answer:

```
python3 tools/set_save_game.py --source ATARI/AMBFILES/SAVE.03 \
  --target build/where --slot 1 --map 258 --x 2 --y 15
```

`map 263 (14,29) -> …` is the place in `SAVE.03`. The copy in `build/where` is of
no use.

## 3. A party that fits

The new game's one character does not survive a fight. Two ways:

- **`--source` with a save game of your own**, from about that part of the game.
  Best one played with the same version of the game files: some items differ.
- **The save game editor** (`tools/save_editor/`,
  [its README](../../tools/save_editor/README.md)): attributes, life, spells and
  items of the characters, in the browser.

## What goes wrong

- **"Warning: wall or object … stands on (1,1)".** The save game is written all
  the same, and you stand inside the wall. Take another place. The warning
  comes for 3D maps only: in 2D nobody tells you that you stand in a table.
- **"is outside map 259 (19x19)", "there is no map 999".** Nothing was written.
- **The place is right and the story is not.** It is a jump: no event on the way
  has happened. A door that a quest opens is shut, someone you should have met
  is not there, and an event at the new place can start at once. For a fault in
  the story itself, use a save game that was really played.
- **"Warning: Travel_mode is not 0".** The source was on a horse, a ship or the
  eagle, and so is the copy. Save on foot.
- **The game begins with the character editor.** `--saves` was left out, or it
  names another file than the one in `AMBFILES`: the last save game is then still
  0, the new game.
- **It is dark.** The time of day comes from the source as well.
