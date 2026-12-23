# tools/

Everything here runs on the PC (host), except the small Atari programs in
their own folders. The full index, with what each tool needs and writes,
is [chapter 11 of the developer docs](../docs/developer/11-tools.md); how
the build uses them is [chapter 9](../docs/developer/09-build-and-checks.md).
Python 3.9 or newer, standard library only (Pillow only where a picture is
written). Thalion's source and the game files are found through `paths.py`
(`python3 tools/paths.py` shows what it finds); nothing a tool writes from
them goes into the repository.

| Group | The main ones | Start with |
|---|---|---|
| Build | `build_all.sh`, `build_falcon.sh`, `build_st.sh`, `build_tt.sh`, `build_common.sh`, `build_engine.sh`, `paths.py` | `sh tools/build_all.sh [GAME_FILES]` |
| Release packages | `make_packages.py` (our side), `install.py` (the player's PC), `package_readme.txt` | `python3 tools/make_packages.py GAME_FILES...` |
| Build-time extracts | `am2cpu_extract.py`, `am2cpu_code.py`, `text_labels.py`, `text_places.py`, `thalion_prepare.py`, `amiga_programm.py`, `ym_extract.py` … | run by the build |
| Reading the game data | `ambtool.py` (containers, JH, LOB, graphics), `am2cpu_read.py` (contracts in `AM2_CPU`), `ambmap.py`, `ambchest.py`, `sa_auszug.py`, `ussref.py` | `python3 tools/am2cpu_read.py dis NAME` |
| Checks | `trap_pruefen.py`, `register_pruefen.py`, `vars_pruefen.py`, `platzhalter_pruefen.py` (after every build), `vollprobe.py`, `platzhalter_karte.py` | run by the build |
| Testing and measuring | `hatari/teste.sh`, `testpaket.py`, `set_save_game.py`, the `*_build.sh` of the measuring and check builds | `python3 tools/testpaket.py zeigen` |
| The ST | `st_palettes.py` + `st_palettes.txt`, `farbreduktion.py`, the ST intros' `*_st_*` | run by `build_st.sh` |
| Pages in the browser | [`save_editor/`](save_editor/README.md) (characters of a save game), [`palette_editor/`](palette_editor/README.md) (the ST palettes) | see their READMEs |
| On the Atari | `ambercfg/` (`AMBERCFG.PRG`, the settings window), `bugreport/` (`BUGREPRT.TOS`), `st_rand/` (probes) | built by the build |
| Pictures and video | `doc_pictures/` (the diagrams of the docs; `doc_tables/`: the module table and the code excerpts), `trailer/` | one script per picture: `python3 tools/doc_pictures/ch09.py OUT.svg` |
