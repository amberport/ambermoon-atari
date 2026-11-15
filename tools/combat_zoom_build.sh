#!/bin/sh
# combat_zoom_build.sh -- the three ST programs of test T79 (docs/05b): the
# monster zoom of combat on the ST (COMBAT_SUP.S), each source row converted
# once to one byte a point (zr_row), against the old path zst_punkt.
#
#   T79ST.TOS   ZEIGERTAKT, the new path
#   T79ST0.TOS  ZEIGERTAKT, COMBAT_ZOOM_OLD: only the old path
#   T79CHK.TOS  COMBAT_ZOOM_CHECK: every row drawn both ways and compared;
#               the screen keeps the old path's result; counters zck_rows
#               and zck_diff in build/T79CHK.map
#
#   sh tools/combat_zoom_build.sh
#
# Writes build/T79*.TOS and build/T79*.map (each map from the same build,
# cross-checked).  Does not touch ATARI/.
set -e
cd "$(dirname "$0")/.."

bau() {	# name, switches
	ZIEL=build/t79/$1
	rm -rf "$ZIEL"
	mkdir -p "$ZIEL"
	VASM_CPU=68000 VASM_EXTRA="$2 -DZIEL_ST=1" \
		sh tools/build_engine.sh "$ZIEL/ENGINEST.TOS" "$ZIEL" > "$ZIEL/build.txt" 2>&1 \
		|| { cat "$ZIEL/build.txt"; exit 1; }
	# Only the expected warnings (CLAUDE.md): 22, four times 58, 62.
	ANDERE=$(grep -E '^warning|^error' "$ZIEL/build.txt" | grep -vE '^warning (22|58|62)' || true)
	if [ -n "$ANDERE" ]; then echo "$ANDERE" >&2; exit 1; fi
	cp "$ZIEL/ENGINEST.TOS" "build/$1.TOS"
	# The map, by the call in CLAUDE.md (ST: -tos-flags 0); the cross-check
	# is the same program.
	vlink -b ataritos -s -tos-flags 0 -N Program .text -N Fast_DATA .data \
		-N Fast_BSS .bss -N Longword_BSS .bss -N Chip_BSS .bss -M \
		-o "$ZIEL/x.TOS" "$ZIEL/engine.o" "$ZIEL/spiel.o" > "build/$1.map"
	cmp "$ZIEL/x.TOS" "build/$1.TOS"
	echo "  build/$1.TOS, build/$1.map"
}

bau T79ST "-DZEIGERTAKT=1"
bau T79ST0 "-DZEIGERTAKT=1 -DCOMBAT_ZOOM_OLD=1"
bau T79CHK "-DCOMBAT_ZOOM_CHECK=1"
