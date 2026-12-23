#!/bin/sh
# combat_check_build.sh -- the two ST check builds of the combat zoom
# (COMBAT_SUP.S, COMBAT_ST.S); not for delivery, does not touch ATARI/.
#
#   ZOOMCHK.TOS   COMBAT_ZOOM_CHECK: every row of the zoom drawn both ways
#                 (the converted rows and zst_punkt) and compared; the
#                 screen keeps zst_punkt's result; counters zck_rows and
#                 zck_diff
#   SHAPECHK.TOS  COMBAT_SHAPES_CHECK: every hit of the shape cache drawn
#                 both ways and compared; counters zkc_hits and zkc_diff
#
#   sh tools/combat_check_build.sh
#
# Writes build/<name>.TOS and build/<name>.map (the map from the same
# build, cross-checked).  Run them where the zoom works hard, e.g. the
# imps' fight (save "IMPS SCHWERT"); a difference counter above 0 is a
# finding.
set -e
cd "$(dirname "$0")/.."

bau() {	# name, switches
	ZIEL=build/combat_check/$1
	rm -rf "${ZIEL:?}"
	mkdir -p "$ZIEL"
	VASM_CPU=68000 VASM_EXTRA="-DZIEL_ST=1 $2" \
		sh tools/build_engine.sh "$ZIEL/ENGINE.TOS" "$ZIEL" > "$ZIEL/build.txt" 2>&1 \
		|| { cat "$ZIEL/build.txt"; exit 1; }
	# Only the expected warnings (CLAUDE.md): 22, four times 58, 62.
	ANDERE=$(grep -E '^warning|^error' "$ZIEL/build.txt" | grep -vE '^warning (22|58|62)' || true)
	if [ -n "$ANDERE" ]; then echo "$ANDERE" >&2; exit 1; fi
	cp "$ZIEL/ENGINE.TOS" "build/$1.TOS"
	vlink -b ataritos -s -tos-flags 7 -N Program .text -N Fast_DATA .data -N Fast_BSS .bss \
		-N Longword_BSS .bss -N Chip_BSS .bss -M \
		-o "$ZIEL/x.TOS" "$ZIEL/engine.o" "$ZIEL/spiel.o" > "build/$1.map"
	cmp "$ZIEL/x.TOS" "build/$1.TOS"
	echo "  build/$1.TOS, build/$1.map"
}

bau ZOOMCHK "-DCOMBAT_ZOOM_CHECK=1"
bau SHAPECHK "-DCOMBAT_SHAPES_CHECK=1"
