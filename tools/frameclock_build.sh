#!/bin/sh
# frameclock_build.sh -- the measuring builds with the frame clock
# FRAME_CLOCK (engine/src/HULL/FRAME_CLOCK.S): the items of the 3D frame one
# by one.  At exit each writes a file of its own name beside it, T82F.TOS
# writes T82F.TXT (user, 2026-11-19: the test number in the name, so that
# no file overwrites another's and each says which program wrote it).
#
#   sh tools/build_falcon.sh && sh tools/frameclock_build.sh
#
#   T82 (E31 phase 1), ours against Thalion's (D3_THALION, D3_FRAME.S):
#   build/T82F.TOS     Falcon, ours          build/T82FTH.TOS   Falcon, Thalion's
#   build/T82S.TOS     ST, ours              build/T82STH.TOS   ST, Thalion's
#   T85 (E33 stages 2 and 3 on the STE):
#   build/T85S.TOS     ST, the renderer's wall forms (TEX_ST) and our objects
#   The light builds (FC_LIGHT: only frame, waiting and VBL stamped, so the
#   frame times are those of play), beside T82F and T85S:
#   build/T82FL.TOS    Falcon            build/T85SL.TOS    ST, as T85S
#   T89 (E34 4 step 4, the forms as a working cache of E44 on the STE, a
#   normal game with map changes; its last line counts made, gone,
#   makings stopped ..., revisit items pushed out):
#   build/T89SL.TOS    ST, as T85SL
#   build/T89FL.TOS    Falcon, as T82FL, with the VBL in its parts
#                      (sections 28-31, 2026-11-20)
#
# Names as arguments build only those (sh tools/frameclock_build.sh T89FL),
# so a build waiting for its hardware test is not built anew.
#
# Each with its map build/<name>.map from the same build, cross-checked.
# The file name goes into fc_name.i in the build's own folder, which is put
# on the include path (FC_NAMED).
set -e
cd "$(dirname "$0")/.."
NUR="$*"

bau() {	# name, cpu, switches
	if [ -n "$NUR" ]; then
		case " $NUR " in *" $1 "*) ;; *) return 0 ;; esac
	fi
	ZIEL=$(pwd)/build/frameclock/$1
	rm -rf "$ZIEL"
	mkdir -p "$ZIEL"
	printf "\tdc.b\t'%s.TXT',0\n" "$1" > "$ZIEL/fc_name.i"
	VASM_CPU="$2" VASM_EXTRA="$3 -DFRAME_CLOCK=1 -DFC_NAMED=1 -I$ZIEL" \
		sh tools/build_engine.sh "$ZIEL/ENGINE.TOS" "$ZIEL" > "$ZIEL/build.txt" 2>&1 \
		|| { cat "$ZIEL/build.txt"; exit 1; }
	# Only the expected warnings (CLAUDE.md): 22, four times 58, 62; and
	# 2047, a short branch the clock's code pushes out of range (vasm
	# widens it to jmp or jsr, the code stays right; the release build
	# keeps its own check of warnings).
	ANDERE=$(grep -E '^warning|^error' "$ZIEL/build.txt" | grep -vE '^warning (22|58|62|2047)[ :]' || true)
	if [ -n "$ANDERE" ]; then echo "$ANDERE" >&2; exit 1; fi
	cp "$ZIEL/ENGINE.TOS" "build/$1.TOS"
	# -tos-flags as in build_engine.sh, or the cross-check stops.
	vlink -b ataritos -s -tos-flags 7 -N Program .text -N Fast_DATA .data -N Fast_BSS .bss \
		-N Longword_BSS .bss -N Chip_BSS .bss -M \
		-o "$ZIEL/x.TOS" "$ZIEL/engine.o" "$ZIEL/spiel.o" > "build/$1.map"
	cmp "$ZIEL/x.TOS" "build/$1.TOS"
	# The program must carry its own file name.
	grep -q "$1.TXT" "build/$1.TOS" || { echo "STOP: $1.TXT not in build/$1.TOS" >&2; exit 1; }
	echo "  build/$1.TOS, build/$1.map, writes $1.TXT"
}

bau T82F 68030 ""
bau T82FTH 68030 "-DD3_THALION=1"
bau T82S 68000 "-DZIEL_ST=1"
bau T82STH 68000 "-DZIEL_ST=1 -DD3_THALION=1"
bau T85S 68000 "-DZIEL_ST=1 -DTEX_ST=1"
bau T82FL 68030 "-DFC_LIGHT=1"
bau T85SL 68000 "-DZIEL_ST=1 -DTEX_ST=1 -DFC_LIGHT=1"
bau T89SL 68000 "-DZIEL_ST=1 -DTEX_ST=1 -DFC_LIGHT=1"
bau T89FL 68030 "-DFC_LIGHT=1"
