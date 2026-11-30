# 3. Entry points and flow

![Start, main loop, VBL and the ways out of ENGINE.TOS](entry-flow.svg)

## The engine: `ENGINE.TOS`

Thalion's source never calls its own `Init_program` (its header says to
call `Restart_game` instead), and `Restart_game` and `Exit_program` are
only names that Thalion's code jumps to. Their bodies lay in `AM2_CPU`.
Ours are in `engine/src/MAIN.S`, together with the program entry
`start`.

```
start                         engine/src/MAIN.S, the program entry
  command line of the loader  'P' start page only, '0' continue, '1' new quest,
                              '-' our start menu; empty = started alone
  own stack, supervisor, etv_term -> Notausgang
  folder, settings            Ordner_suchen (AMBFILES\ found?),
                              Einstellungen_lesen (AMBER.INF)
  Start_page                  the framed start page, also AMBFILES\START.TXT;
                              5 s or a key; with 'P' the engine ends here,
                              with '0', '1', '-' only START.TXT is written
  library data                Objects.amb, button graphics,
                              Text.amb, Keymap, CPU check for 3D
  Check_game_files            the game files of the version built for? else
                              a message, a key, back to the desktop (chapter 9)
  screen, raster, mouse       Bildpuffer_anlegen, Open_screen, Raster_install,
                              Musik_install, Set_mouse_ptr, Mouse_install
  without a choice            Startmenue (HULL/STARTMENUE.S)
  └ Restart_game              also entered by Thalion's Load_game
      Set_music(0), open file closed, memory cleared
      stacks reset in a fixed order: PA, module, tree, scroll bar
      Thalion's Init_program
      └ Main_loop             Thalion's Update_display    the modules draw
                              Thalion's Handle_input      their .Mev/.Kev lists
                              our Switch_screens          HDOBs and pointer into
                                                          the back screen, swap,
                                                          wait, Thalion's ScrQ_handler
```

**The order of the stacks matters**: `Reset_PA_stack`
must come before `Reset_module_stack`.

**Thalion's game is built around a module stack** (`HULL/MODULE_C.S`).
Every screen (map, inventory, combat, dialogue …) is a module with a
descriptor in Thalion's `MODULES.S`: its routines (`ModInit`, `DisInit`,
`DisUpd`, `DisExit`), its input lists, its VBL and screen-switch queues
and its **raster list** (which palette applies from which line; chapter
6). The library asks the stack two things: which palette applies in this
line, and whose queues run in the VBL. `VblQ_handler` and `ScrQ_handler`
are never called by Thalion's source; the library did that, so ours
does.

## Every frame: the VBL

`Raster_vbl` (`RASTER.S`) hangs in the TOS VBL queue and calls
`Bibliothek_vbl` (`LIBRARY.S`):

```
VBL_counter + 1
Basis_setzen      video base of the shown screen, with screen shaking
Maus_vbl          Button_state and one mouse event, as AM2_CPU does
Zeiger_vbl        the pointer follows the mouse in the shown screen
Thalion's VblQ_handler   timers, Time_2D …
                  then Timer capped at TIMER_CAP ($1000), chapter 13, D11
Musik_vbl         sound buffer and the player's tick
```

The cap is deviation D11, against a bug of the original: Thalion's
`Make_2D_move` compares the long `Timer` as a word, and after 32768
frames of standing still on a 2D map (9 to 11 minutes) it took no step
any more, on the Amiga too. Below $1000 nothing changes; 3D clears and
clips `Timer` itself.

On the ST, `Raster_vbl` first sets the registers of the first screen area
and arms Timer B for the next border (`St_raster_vbl`, `ST_LIB.S`).

The mouse comes from the IKBD packets through the vector that `Kbdvbase`
names (`Mouse_int`); the keyboard is read in `Read_key`
(`VARIOUS_SUP.S`, chapter 5).

## Leaving

- **`Exit_program`** (`MAIN.S`): Thalion jumps there from any depth. It
  removes music, raster, mouse and screen, restores the 68030 cache
  register, leaves supervisor mode and ends with
  `Pterm(Return_value)`. Return values −5000…−5002 mean "game completed"
  and tell the loader which ending to show.
- **`Notausgang`**, the emergency exit (`MAIN.S`), hangs in `etv_term`.
  GEMDOS calls it on every `Pterm`, including the one TOS performs after
  a crash. It runs the same removal steps (each has a flag, so it does
  nothing after a regular exit), with the interrupt mask lowered so
  that `Close_screen` can wait for a VBL. Without it, our VBL, mouse
  vector and Timer B would point into freed memory after a crash.
- **The start page** (`START_PAGE.S`): before the library
  data are loaded, `ENGINE.TOS` and `ENGINEST.TOS` show one framed page.
  It leads with the build line as `BUILD.TXT` has it, so a bug report can
  copy it, then "Machine: Falcon" or "Machine: ST(E)" (`MACHINE_NAME` in
  `vorspann.i`), the game files it was built for, "Program at $…" with
  ST-RAM or TT-RAM, the music and the coarse walls as `AMBER.INF` chose
  them, on the ST "Plain ST", and a line for a missing `AMBER.INF` or a
  key in it the reader does not know. The ST build plays only YM
  (`MACHINE_YM_ONLY`), so there every `MUSIC=` except `OFF` shows as YM.
  The same lines go fresh into `AMBFILES\START.TXT` at every start, so a
  bug report can carry them; a card that cannot be written does not stop
  the game. The page stays 5 s, a key goes on at once; keys still waiting
  and the key that skips are taken, so none reaches the game.
- **Who shows the page.** `AMBER.TOS` starts the engine first with the
  line `P`: the engine shows the page and ends (`Start_page_only`), so the
  page comes before the fantasy intro. Every later start from the loader
  carries a line of one character (`0`, `1`, `-`); then `MAIN.S` sets
  `Start_page_quiet`, and the engine writes `START.TXT`, with the address
  of this load, and shows nothing. Started alone (an empty line), the
  engine shows the page as before.
- **After a crash:** the PC of the crash comes from the debugger or a
  savestate. PC minus the address in "Program at $…" (start page or
  `START.TXT`) is the offset in the symbol map (chapter 9).

## The program chain

`lader/lader.s` becomes `AMBER.TOS`, plain 68000 code. Like Thalion's
Amiga loader `Ambermoon` it starts the programs in turn. It looks for
each in `AMBFILES\` first, then next to itself; a missing program is
skipped quietly, any other load error is reported.

**One loader for both machines.** At the start it reads
the cookie `_MCH`: high word 3 is a Falcon, which starts `FANTASY.TOS`,
`INTRO.TOS`, `ENGINE.TOS`, `EXTRO.TOS`. Anything else, or no cookie jar
at all (an old ST TOS), is an ST, which starts `FANTSYST.TOS`,
`INTROST.TOS`, `ENGINEST.TOS`, `EXTROST.TOS`. A program that is
missing is skipped.

The order: the engine with `P` (its start page alone), the fantasy
intro, the intro with its start menu, the engine with the choice, and
the extro if the game was completed.

The programs talk through
the command line (length byte 1, one ASCII character, terminating zero) and
their return value:

| Program | Command line | Returns |
|---|---|---|
| `FANTASY.TOS` | – | – |
| `INTRO.TOS` | `'1'` = a save game exists (from `SAVES`) | menu choice 0 continue, 1 new quest, 3 quit |
| `ENGINE.TOS` | `'P'` start page only; `'0'` continue, `'1'` new quest, `'-'` start menu of the library (no intro, a load error or an unknown choice); empty = started alone, start page and start menu | `Return_value`; −5000…−5002 = game completed |
| `EXTRO.TOS` | `'0'`–`'2'` = which ending | – |

Each program also runs alone.

**`AMBERCFG.PRG`** lies beside `AMBER.TOS`: a GEM program that shows the
settings of `AMBFILES\AMBER.INF` for the machine it runs on, writes the
file if anything changed, and starts `AMBER.TOS` from its own folder
through `Pexec` (chapter 11). It is not part of the chain: the loader
never starts it, and it hands nothing over but the file.

## The other entry points

| Program | Entry | Our part |
|---|---|---|
| `FANTASY.TOS` | `start` in `fantasy/FEE_SUP.S`, included before Thalion's `FAIRY.S` | the hardware below Thalion's source |
| `INTRO.TOS`, `EXTRO.TOS` | `start` in `intro/INTRO_SUP.S`, `extro/EXTRO_SUP.S` | hand-over to Thalion's hunks on the Amiga layer (`amiga/`, chapter 10) |
| `FANTSYST.TOS`, `INTROST.TOS`, `EXTROST.TOS` | `start` in `fantasy_st/FANTASY_ST.S`, `intro_st/INTRO_ST.S`, `extro_st/EXTRO_ST.S` | the ST's own layers (chapter 10, "The ST") |
| `AMBER.TOS` | `lader/lader.s` | all of it |
| `AMBERCFG.PRG` | `tools/ambercfg/AMBERCFG.S` | all of it; keys, values and explanations from `shared/SETTINGS.S` (`set_table`, `set_help`) |
