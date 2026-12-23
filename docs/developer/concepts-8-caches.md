# C8. The caches: what is kept, and how we know it still holds

![Every cache of the three machines, by what it serves and by how it knows that it still holds](caches.svg)

## The problem

Thalion's data stay in memory as the Amiga has them (C1), and the library
converts them while it draws. Thalion's code draws the same things again and
again: about 200 tiles in every frame of the 2D map (C7), the same walls while
you walk along a corridor, the same monsters while you think about your next
order. Converting anew each time is the largest cost the port adds to the
original, and it is paid for nothing.

So the library keeps results. That is easy. The difficult question is the
other one: **when is a kept result wrong?** Thalion's code knows nothing of our
caches. It loads another tile set to the address where the old one lay, paints a
window onto a wall that is already in memory, stores a background in the same
buffer a hundred times, and tells nobody. A cache that misses one of these shows
yesterday's picture.

## The idea: four ways to know

Every cache has a **key**, by which a result is found: usually the address of the
source and what else decides the picture (bank or register table, size, offset).
The address alone proves nothing. What proves it is one of these four:

| | How | Good for | Its price |
|---|---|---|---|
| **1. compare** | keep a copy of the source, compare it on every use | anything, whoever wrote it | time: as long as reading the source; memory for the copy |
| **2. count** | a counter goes up whenever something *may* have brought new data; the result notes the number it was made under | what is used very often and changes rarely | a count too many throws good results away; a change without a count goes unseen |
| **3. be told** | the memory manager calls when a block goes or is changed | results that belong to one block of Thalion's | a change that nobody reports goes unseen |
| **4. the file** | the key is the file entry the block was read from, not its address | what outlives the block | holds only as long as the block is still like its file |

**Compare is the rule, the others are exceptions with a reason.** Where a cache
does without it, the reason is given below.

A second kind of change is our own: the ST builds a register table anew when a
palette changes. Each table has a **build number** (`ST_GEN`), and it is part of
every key on the ST that depends on colours. On the Falcon the bank takes its
place: a palette fades in the hardware registers, and the picture in the cache
stays right (C2).

## All of them

"Fixed" is memory in the program itself. "TOS" is asked for while playing.

### Falcon and TT

| Cache | Holds | Found by | Still right? | Size |
|---|---|---|---|---|
| tile cache, `Kachel_holen` | a tile on eight planes and its mask | address, colour with its bank, planes | compares all of the source | fixed, 1 024 places, 456 KB |
| shape cache of the combat, `Zk_take` | a monster at one size, five planes and mask | address, sizes, cuts, mirroring | compares all of the source | fixed, 256 KB, a ring |
| kept file blocks, `Mem_halten` | an unpacked file entry in Thalion's format | the file entry | the file, and being told | TOS |
| pointer, `Zeiger_position` | the mouse pointer, shifted to each of the 16 positions in a block | position | being told: `Set_mouse_ptr` | fixed, 10 KB |

That is all. Larger blocks (the combat background, windows) are converted each
time: on the Falcon five planes are copied as they are and three are filled with
the bank, so there is little to save.

### ST

| Cache | Holds | Found by | Still right? | Size |
|---|---|---|---|---|
| tile cache, `St_kachel` | a tile on four planes and its mask | address, register table with build number, planes | **count**: `Data_change_count` | fixed, 1 024 places, 192 KB |
| tile pairs, `st_paar` | underlay and overlay of one place, mixed | the stamps of the two tiles | every tile made gets a new stamp | fixed, 256 places, 34 KB |
| memo list, `St_block` | 16 points of one line | the five source words themselves, and the table | the key *is* the source | fixed, 1 024 places, 32 KB |
| central cache, `St_block_cache`, `St_cache_take` | large blocks; monsters: the lines as numbers, and the whole shape | address, size, tables of its lines | compares all of the source, once per frame | fixed, 256 KB, and up to 8 × 64 KB from TOS |
| colour copies, `St_abschrift_zeiger` | walls and objects of the current 3D map in registers | Thalion's handle | **being told** | TOS |
| parks, `sab_parken` | the colour copies of up to six maps left | the file entry, or checksums, and the colours | **the file** | TOS |
| wall forms, `Tex_wall_form` | a wall as numbers, laid out for the renderer | Thalion's handle | **being told** | TOS, 30 KB each, at most 64 |
| kept file blocks, pointer | as on the Falcon; the pointer once for each screen area | | | TOS; fixed, 14 KB |
| palettes, `St_bauen` | register tables | the palette | compares the palette | fixed, 8 tables |

Chapter 6, "Caches on the ST", describes each of them with examples and names the
variables. On the SM124 they are the same; the results are patterns instead
of registers, and a tile takes 224 bytes instead of 192
([C9](concepts-9-mono.md)).

## Why the ST does not compare its tiles

The Falcon's tile cache compares 160 bytes for every tile, 200 times a frame.
That costs about as much as copying the tile, and is still much cheaper than
converting it. For an ST it is too much: there, a tile from the cache is only 128
bytes to copy, and the comparison would double its price.

So the ST counts. `Data_change_count` goes up when memory is given out, when a
file is read or unpacked, and when `Get_block` stores a background: on every
occasion that brings graphics into memory through the library. While you walk
over a map none of them happens, so the tiles hold; after a load all are made
anew when they are next needed. What this rests on: Thalion's code does not
repaint a tile in place without calling the library.

The central cache goes a middle way. It compares, but not twice in one frame:
a counter (`cc_epoch`) goes up with every frame, every fade and every
`Data_change_count`. A source that has been found equal under the present number
is not compared again. This is the way to an entry of the monsters' zoom; first
the key,

<!-- excerpt engine/src/HULL/ST_CACHE.S sct_key 9 -->
```
sct_key:
        cmp.w   CE_PLANES(a4),d3
        bne.b   sct_next
        cmp.l   CE_D7(a4),d2
        bne.b   sct_next
        cmp.w   CE_WIDTH(a4),d0
        bne.b   sct_next
        cmp.w   CE_BLOCKS(a4),d1
        bne.b   sct_next
```

then, if the epoch has changed, the source in full:

<!-- excerpt engine/src/HULL/ST_CACHE.S sct_cmpl 4 -->
```
sct_cmpl:
        cmpm.l  (a5)+,(a3)+
        dbne    d4,sct_cmpl
        bne     sct_anders
```

`sct_anders` is not an error: same key, other content. The entry stays where it
is and is filled anew.

## When Thalion changes a block

Colour copies, wall forms and kept file blocks are not compared, because they are
as large as the walls themselves. They live by being told, and the memory manager
(`MEMORY.S`) does the telling:

| Thalion calls | What happens to our results |
|---|---|
| `Free_memory` | the block is kept if it is still like its file. Colour copies go into a park; the wall form stays as long as the block |
| `Invalidate_memory` | "this block is no longer like its file": copies and form go at once, and the block will not be kept |
| `Save_subfile` | what is kept of this entry is out of date and goes |
| the same file entry again | `Reallocate_memory` finds the block, in use or kept, and nothing is loaded |

The last line is why `Invalidate_memory` matters even while a block is in use. A
wall with a window painted onto it has the same file entry as the plain
wall. If the painted block stayed findable under that entry, the next plain wall
would get the window too. `Load_unique_subfile`, which Thalion calls for blocks it
is going to paint on, therefore marks its block at once (chapter 14).

**The rule for your own code:** whoever writes into a loaded block calls
`Invalidate_memory`, before anybody else can ask for the same entry.

## When a result is made

Not every cache fills itself on first use:

- **On first use:** tiles, large blocks, pointer. The first frame of a map is
  slow, the second one is not.
- **On second use:** monster shapes ([W3](walk-3-monster.md)). A monster walking up
  has a new size in every frame; keeping each would push out what is needed.
- **When it comes into view:** the colour copies of a 3D map. Entering a town
  colours only the walls in the first picture.
- **When there is time:** the wall forms, one per frame and only while the
  player stands still. Until then the wall is drawn from its colour copy.

## Who gives way

**The rings.** Shape cache and central cache put each new entry behind the last,
and at the end begin again at the front. What lies there goes. On the ST an entry
that has been used since the last round is spared: the cache then takes another 64
KB from TOS. A round in which nothing would have needed the last piece gives it
back. So a picture that is drawn once per map, like the 46 KB of the layout, passes
through without making the cache grow.

**Memory from TOS** is Thalion's first. Thalion's code has no way to go on when a
request fails, so all caches leave `MEM_RESERVE` free: 576 KB on the ST, 256 KB on
Falcon and TT, in one piece of ST-RAM. Things go in this order:

1. what is only good for a **return**: kept file blocks and parks, the oldest
   first, by one clock for both (`Mem_make_room`);
2. if a request of Thalion's still fails: the last piece of the central cache,
   then the wall forms one by one, last the colour copies of the present map
   (`St_speicher_abgeben`).

Everything can go at any time. The only consequence is that it is slower
afterwards.

## What does not pay

- **Wall forms on the Falcon.** Tried and measured: the 68030 gains nothing and
  pays for their making.
- **A larger tile cache on the ST.** With 512 places the standing 2D map misses 340
  times in 300 VBL, with 1 024 never; 2 048 draw as many frames as 1 024.
- **A memo list for the 3D picture.** It is different in every frame, so the
  list would hardly ever hit and only cost.
- **A checksum instead of comparing.** It is not much faster, because it has to
  read as well, and it can be wrong.

## Watching them

| Switch or counter | Shows |
|---|---|
| `zk_firsts`, `zk_stores`, `zk_hits` | the shape cache, in every build (debugger) |
| `-DCOMBAT_SHAPES_CHECK=1` | every hit is drawn both ways and compared |
| `-DBLOCKCHECK=1` | ST: every hit of the central cache is converted as well: `bchk_hits`, `bchk_diffs` |
| `-DPOOLCHECK=1` | ST: counts where a skipped comparison would have found a difference (`pchk_*`) |
| `-DCCMESS=1` | ST, for the debugger: hits, misses and fills of the central cache by caller, blocks pushed out, pieces taken and given back (`ccm_*`) |
| `-DMEMZAEHLER=1` | the memory manager: shared, kept, taken back, given up (`Mem_zaehler`) |
| `-DNO_BLOCKCACHE=1`, `-DNO_TILEPAIRS=1`, `-DCOMBAT_SHAPES_OFF=1` | without the cache: if a picture error disappears, you know where to look |

A picture that is wrong only after a load, or only after coming back to a map, is
almost always a cache. Ask first: who wrote into the block, and who was told?
The search step by step: [H2](howto-2-faults.md), "A wrong or old picture".

## In the code

| Routine | File | What it does |
|---|---|---|
| `Kachel_holen` | `FALCON_LIB.S` | tile cache of Falcon and TT ([W1](walk-1-tile.md)) |
| `St_kachel`, `st_paar`, `St_block` | `ST_BLOCKS.S`, `ST_BLITTER.S`, `ST_DRAW.S` | tiles, pairs, memo list |
| `St_block_cache`, `St_cache_take`, `cc_epoche`, `cc_wachsen`, `cc_runde` | `ST_CACHE.S` | central cache: two entrances, the epoch, growing, shrinking |
| `Zoom_shape_try`, `Zk_take` | `COMBAT_SUP.S` | shape cache on every machine; the pool of Falcon and TT |
| `St_abschrift_bild`, `St_abschrift_zeiger`, `sab_parken`, `sab_park_nehmen` | `ST_COPIES.S` | colour copies and parks |
| `D3_tex_end`, `Tex_wall_form`, `D3_tex_free` | `D3_TEX.S` | wall forms |
| `Mem_halten`, `Mem_zurueck`, `Mem_make_room`, `Mem_alt_weg`, `Invalidate_memory` | `MEMORY.S` | kept blocks, the order of giving way, the hooks |
| `MEM_FREE_HOOK`, `MEM_KEEP_HOOK`, `MEM_FULL_HOOK`, `MEM_RESERVE` | `tools/originalcode/vorspann.i` | what each machine does when a block goes |

Easy to get wrong: a new result that depends on one more thing (a light
level, a flag, a clip edge) needs that thing in its key. Without it the cache
works, until the first time it changes.
