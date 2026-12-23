# The save game editor

A page in the browser that changes the party's characters in a save game
of the Atari port (or of the Amiga game): values, items, spells. It writes
the save game back in the form it came in, so the game loads it as its
own.

## Making the page

```
python3 tools/save_editor/save_editor.py                     # the game files of build.cfg
python3 tools/save_editor/save_editor.py GAME_FILES ...      # one or more versions
```

`GAME_FILES` is what the build takes: an `Amberfiles` folder, a zip, disk
images. The tool writes one file,
`build/save_editor/ambermoon_save_editor.html`, with everything in it: the
page, its code, and per game version the item table and the names in that
version's language; portraits and item icons once. It works offline in any
browser. The page holds Thalion's graphics and texts, so it stays out of
the repository.

## Using it

1. Open the page.
2. **Open save folder…** and choose `ATARI/AMBFILES` (all eleven slots, by
   the names the game gave them) or one `SAVE.nn` folder. **Open
   PARTYCHR.AMB…** takes the character file alone.
3. Choose a character: portrait, values, inventory. Change what you want:
   attributes, skills, life and spell points, gold and food, items (into
   the backpack, out of it, quantities), the spells known.
4. **Save** writes `PARTYCHR.AMB` back. **Undo all** returns to the file
   as loaded.
5. Start the game and load that slot.

**Saving.** In Chrome and Edge the page writes into the folder and first
copies the file to `PARTYCHR.BAK`, once per loaded save game. Firefox
cannot write into a folder: it downloads `PARTYCHR.AMB`, and you copy it
into the `SAVE.nn` folder yourself. Before it allows saving, the page
checks that loading and writing back without a change gives the same
bytes.

## What it changes, and what not

Only `PARTYCHR.AMB` (Amiga: `Party_char.amb`), plain as in Thalion's
`Save.00`–`Save.10` or JH-encrypted as the game writes it, with the same
key. `PARTYDAT.SAV` is read only for who is in the party, `SAVES` for the
slot names. Where a change has consequences, the page does what Thalion's
code does:

| Change | What follows, as in Thalion's code |
|---|---|
| gold, food, item quantity | the carried weight (gold 5, food 250, the item's weight) |
| an item into the backpack | the item's packet as when it is given in a dialogue: charges, enchantment, its bits |
| a worn item to the backpack | Thalion's `Remove_item`: hands, fingers, magic bonuses and skill penalties taken back, then into the backpack |

Race, class, level and portrait are only numbers: the page sets them and
derives nothing, as the game reads them and derives nothing either.

## Which game version

A save game does not say which version wrote it, and Thalion changed 20
items between 1.0x and 1.2x (weapon bonuses, hands, a weight); the names
follow the language. Opened through `AMBFILES`, the page takes the version
from the game files there (`BUILD.TXT`, else `Text.amb`, else `AM2_CPU`
for Thalion's 1.0x disks) and then checks the save game against it: with
the right item table the carried weight, hands and fingers add up from
the inventory. If another version fits and the one in use does not, it
takes that one and says so; if none fits, it warns. **Game version** on
the page chooses by hand.

## Checking the code

```
node tools/save_editor/check.mjs build/save_editor/ambermoon_save_editor.html PATH...
```

runs the page's code on real save games: each `PARTYCHR.AMB` read and
written back without a change gives the same bytes, taking off everything
worn leaves the weight as it was, and it says which versions' items the
save game fits. A folder `PATH` (an `AMBFILES` or `Amberfiles`) says which
version the page reads there. Exit 1 on any difference.
