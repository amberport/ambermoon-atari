#!/bin/sh
# d3check_build.sh -- the check build D3CHECK (E31 phase 1, docs/05b): every
# 3D frame drawn ours and Thalion's way, the buffers compared
# (engine/src/HULL/D3_FRAME.S); counters d3c_* in the map.
#
#   sh tools/build_falcon.sh && sh tools/d3check_build.sh
#
# Writes build/D3CHK.TOS (Falcon), build/D3CHKST.TOS (ST, 68000, as the
# ST engine is built) and build/D3CHKSX.TOS (ST with TEX_ST, the
# renderer's forms, E33), each with its map build/D3CHK*.map from the same
# build, cross-checked.
# "probe" also builds build/D3PRB.TOS, the counter-check: one bit of our
# buffer flipped in frame 50, so exactly one frame must differ.
set -e
cd "$(dirname "$0")/.."

bau() {	# name, cpu, switches
	ZIEL=build/d3check/$1
	rm -rf "$ZIEL"
	mkdir -p "$ZIEL"
	VASM_CPU="$2" VASM_EXTRA="$3" \
		sh tools/build_engine.sh "$ZIEL/ENGINE.TOS" "$ZIEL" > "$ZIEL/build.txt" 2>&1 \
		|| { cat "$ZIEL/build.txt"; exit 1; }
	# Only the expected warnings (CLAUDE.md): 22, four times 58, 62; and
	# 2047, a short branch the larger test code pushes out of range (vasm
	# widens it to jmp or jsr, the code stays right; the release build
	# keeps its own check of warnings).
	ANDERE=$(grep -E '^warning|^error' "$ZIEL/build.txt" | grep -vE '^warning (22|58|62|2047)[ :]' || true)
	if [ -n "$ANDERE" ]; then echo "$ANDERE" >&2; exit 1; fi
	cp "$ZIEL/ENGINE.TOS" "build/$1.TOS"
	# The map, by the call in CLAUDE.md; the cross-check is the same program.
	# -tos-flags as in build_engine.sh, or the cross-check stops.
	vlink -b ataritos -s -tos-flags 7 -N Program .text -N Fast_DATA .data -N Fast_BSS .bss \
		-N Longword_BSS .bss -N Chip_BSS .bss -M \
		-o "$ZIEL/x.TOS" "$ZIEL/engine.o" "$ZIEL/spiel.o" > "build/$1.map"
	cmp "$ZIEL/x.TOS" "build/$1.TOS"
	echo "  build/$1.TOS, build/$1.map"
}

bau D3CHK 68030 "-DD3CHECK=1"
bau D3CHKST 68000 "-DZIEL_ST=1 -DD3CHECK=1"
bau D3CHKSX 68000 "-DZIEL_ST=1 -DD3CHECK=1 -DTEX_ST=1"
[ "$1" = probe ] && bau D3PRB 68030 "-DD3CHECK=1 -DD3CHECK_PROBE=50"
exit 0
