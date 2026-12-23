#!/bin/sh
# Build the intro for the SM124 (ST high): build/mo_intro/INTROMO.TOS
# (docs/12a 11.4).  The colour ST's layer (intro_st/) with ZIEL_MONO.
#
#   1. intro_st_program.py mono  Thalion's Ambermoon_intro with K1, K2 and K3
#   2. intro_mo_data.py          its pictures in black and white (the hunks
#                                2-4 changed in place), the tables
#   3. vasm + vlink              intro_st/intro_st_main.s for the 68000
set -e
cd "$(dirname "$0")/.."
OUT=build/mo_intro
mkdir -p $OUT

python3 tools/intro_st_program.py mono
python3 tools/intro_mo_data.py

vasmm68k_mot -m68000 -Fvobj -quiet -DZIEL_MONO=1 -Iintro_st -Iamiga -I$OUT \
	$VASM_EXTRA -o $OUT/INTROMO.o intro_st/intro_st_main.s
vlink -b ataritos -s -tos-flags 1 -N Intro_code .text -N Intro_data .data -N Intro_bss .bss \
	-M -o $OUT/INTROMO.TOS $OUT/INTROMO.o > $OUT/INTROMO.map
ls -l $OUT/INTROMO.TOS
