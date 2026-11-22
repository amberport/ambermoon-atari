#!/bin/sh
# shapes_build.sh -- the ST builds of the combat shape cache (COMBAT_SUP.S,
# "ST: zoomed shapes kept whole"; ST's wish (2) of 2026-11-17, E31 time).
#
#   sh tools/shapes_build.sh
#
#   build/ZKST.TOS     ST with the shape cache (the delivery way)
#   build/ZKSTOFF.TOS  ST without it (COMBAT_SHAPES_OFF), to compare
#   build/ZKSTCHK.TOS  ST with COMBAT_SHAPES_CHECK (zkc_hits, zkc_diff)
#   build/ZKSTZT.TOS   ST with the shape cache and the bar (ZEIGERTAKT), T84
#   build/ZKOFFZT.TOS  ST without it, with the bar, T84
#
# Each with its map build/<name>.map from the same build, cross-checked.
set -e
cd "$(dirname "$0")/.."

bau() {	# name, switches
	ZIEL=build/shapes/$1
	rm -rf "$ZIEL"
	mkdir -p "$ZIEL"
	VASM_CPU=68000 VASM_EXTRA="-DZIEL_ST=1 $2" \
		sh tools/build_engine.sh "$ZIEL/ENGINE.TOS" "$ZIEL" > "$ZIEL/build.txt" 2>&1 \
		|| { cat "$ZIEL/build.txt"; exit 1; }
	# Only the expected warnings (CLAUDE.md): 22, four times 58, 62.
	ANDERE=$(grep -E '^warning|^error' "$ZIEL/build.txt" | grep -vE '^warning (22|58|62)' || true)
	if [ -n "$ANDERE" ]; then echo "$ANDERE" >&2; exit 1; fi
	cp "$ZIEL/ENGINE.TOS" "build/$1.TOS"
	vlink -b ataritos -s -tos-flags 0 -N Program .text -N Fast_DATA .data -N Fast_BSS .bss \
		-N Longword_BSS .bss -N Chip_BSS .bss -M \
		-o "$ZIEL/x.TOS" "$ZIEL/engine.o" "$ZIEL/spiel.o" > "build/$1.map"
	cmp "$ZIEL/x.TOS" "build/$1.TOS"
	echo "  build/$1.TOS, build/$1.map"
}

bau ZKST ""
bau ZKSTOFF "-DCOMBAT_SHAPES_OFF=1"
bau ZKSTCHK "-DCOMBAT_SHAPES_CHECK=1"
bau ZKSTZT "-DZEIGERTAKT=1"
bau ZKOFFZT "-DCOMBAT_SHAPES_OFF=1 -DZEIGERTAKT=1"
