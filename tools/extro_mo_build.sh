#!/bin/sh
# Build the extro for the SM124 (ST high): build/mo_extro/EXTROMO.TOS
# (docs/12a section 11).  The colour ST's layer (extro_st/) with ZIEL_MONO.
#
#   1. extro_st_program.py mono  Thalion's Ambermoon_extro with K1, K2 and K3
#   2. extro_mo_data.py          the pictures hatched in black and white
#   3. vasm + vlink              extro_st/extro_st_main.s for the 68000
set -e
cd "$(dirname "$0")/.."
OUT=build/mo_extro
mkdir -p $OUT

python3 tools/extro_st_program.py mono
python3 tools/extro_mo_data.py

vasmm68k_mot -m68000 -Fvobj -quiet -DZIEL_MONO=1 -Iextro_st -Iamiga -I$OUT \
	$VASM_EXTRA -o $OUT/EXTROMO.o extro_st/extro_st_main.s
vlink -b ataritos -s -tos-flags 1 -N Extro_code .text -N Extro_data .data -N Extro_bss .bss \
	-M -o $OUT/EXTROMO.TOS $OUT/EXTROMO.o > $OUT/EXTROMO.map
ls -l $OUT/EXTROMO.TOS
