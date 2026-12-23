#!/bin/sh
# Build the intro for the ST/STE: build/st_intro/INTROST.TOS
# (docs/05c-ST.md, "ST intro").
#
#   1. intro_st_program.py  Thalion's Ambermoon_intro with K1, K2 and the
#                            ST's own K3 -> build/st_intro/intro_hunks.i
#   2. intro_clouds.py       what changes when the clouds open, as lists
#   3. vasm + vlink          intro_st/intro_st_main.s for the 68000
#
# build_st.sh calls it and delivers INTROST.TOS to ATARI/AMBFILES/ (main,
# wish of 2026-10-29, test T39); AMBER.TOS starts it on the ST.
set -e
cd "$(dirname "$0")/.."
OUT=build/st_intro
mkdir -p $OUT

python3 tools/intro_st_program.py
python3 tools/intro_clouds.py

vasmm68k_mot -m68000 -Fvobj -quiet -Iintro_st -Iamiga -I$OUT \
	$VASM_EXTRA -o $OUT/INTROST.o intro_st/intro_st_main.s
# -tos-flags 1, fastload: at Pexec TOS clears only the BSS, not all free
# memory (1.2 s a start on a 4 MB STE).  Nothing here counts on zeroed
# Malloc memory (checked 2026-12-12).
vlink -b ataritos -s -tos-flags 1 -N Intro_code .text -N Intro_data .data -N Intro_bss .bss \
	-M -o $OUT/INTROST.TOS $OUT/INTROST.o > $OUT/INTROST.map
ls -l $OUT/INTROST.TOS
