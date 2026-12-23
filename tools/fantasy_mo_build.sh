#!/bin/sh
# Build the fantasy intro for the SM124 (ST high): build/mo_fantasy/FANTSYMO.TOS
# (docs/12a section 11).  The colour ST's layer (fantasy_st/) with ZIEL_MONO.
#
#   1. fantasy_auszug.py   Fantasy_intro unpacked, as for ST and Falcon
#   2. fantasy_mo_data.py  the graphics in black and white
#   3. vasm + vlink        fantasy_st/fantasy_st_main.s with the unchanged
#                          FAIRY.S, for the 68000
#   4. fairy_umbiegen.py   K1: the ten $DFFxxx operands to Amiga_register
set -e
cd "$(dirname "$0")/.."
PFADE=$(python3 tools/paths.py --sh) || exit 1; eval "$PFADE"    # URCODE: Thalion's source
SOURCE=$URCODE
if [ ! -f "$SOURCE/FAIRY.S" ]; then
	echo "Thalion's source is missing: $SOURCE/FAIRY.S (AMBER_URCODE)" >&2
	exit 1
fi
OUT=build/mo_fantasy
mkdir -p $OUT

python3 tools/fantasy_auszug.py
python3 tools/fantasy_mo_data.py

vasmm68k_mot -m68000 -Fvobj -quiet -DZIEL_MONO=1 -I"$SOURCE" -Ifantasy_st -Iamiga -I$OUT -Ibuild \
	$VASM_EXTRA -o $OUT/FANTSYMO.o fantasy_st/fantasy_st_main.s
vlink -b ataritos -s -tos-flags 1 -N Fee_code .text -N Fee_daten .data -N Fee_bss .bss \
	-M -o $OUT/FANTSYMO.TOS $OUT/FANTSYMO.o > $OUT/FANTSYMO.map
python3 tools/fairy_umbiegen.py $OUT/FANTSYMO.TOS $OUT/FANTSYMO.map
ls -l $OUT/FANTSYMO.TOS
