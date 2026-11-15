#!/bin/sh
# floor_build.sh -- the three programs of test T74 (docs/05b): our texel loop
# of floor and ceiling (engine/src/HULL/D3_FLOOR.S, docs/17 D9) against
# Thalion's.
#
#   T74CHK.TOS  FLOORCHECK: every floor and ceiling drawn both ways and
#               compared, plus invented line tables; counters fchk_* in the map
#   T74OLD.TOS  ZEIGERTAKT and D3MESS (Caps Lock, as T73), FLOOR_THALION:
#               Thalion's loop; blocks into D3M1.MES, D3M2.MES ...
#   T74NEW.TOS  the same with our loop; blocks into D3M5.MES, D3M6.MES ...
#
#   sh tools/build_falcon.sh && sh tools/floor_build.sh
#   python3 tools/mess_auswerten.py D3M1.MES build/T74OLD.map
#   python3 tools/mess_auswerten.py D3M5.MES build/T74NEW.map
#
# Writes build/T74*.TOS and build/T74*.map (each map from the same build,
# cross-checked).
set -e
cd "$(dirname "$0")/.."

bau() {	# name, switches
	ZIEL=build/t74/$1
	rm -rf "$ZIEL"
	mkdir -p "$ZIEL"
	VASM_EXTRA="$2" \
		sh tools/build_engine.sh "$ZIEL/ENGINE.TOS" "$ZIEL" > "$ZIEL/build.txt" 2>&1 \
		|| { cat "$ZIEL/build.txt"; exit 1; }
	# Only the expected warnings (CLAUDE.md): 22, four times 58, 62.
	ANDERE=$(grep -E '^warning|^error' "$ZIEL/build.txt" | grep -vE '^warning (22|58|62)' || true)
	if [ -n "$ANDERE" ]; then echo "$ANDERE" >&2; exit 1; fi
	cp "$ZIEL/ENGINE.TOS" "build/$1.TOS"
	# The map, by the call in CLAUDE.md; the cross-check is the same program.
	vlink -b ataritos -s -tos-flags 6 -N Program .text -N Fast_DATA .data -N Fast_BSS .bss \
		-N Longword_BSS .bss -N Chip_BSS .bss -M \
		-o "$ZIEL/x.TOS" "$ZIEL/engine.o" "$ZIEL/spiel.o" > "build/$1.map"
	cmp "$ZIEL/x.TOS" "build/$1.TOS"
	echo "  build/$1.TOS, build/$1.map"
}

bau T74CHK "-DFLOORCHECK=1"
bau T74NEW "-DZEIGERTAKT=1 -DD3MESS=1 -DD3MESS_FIRST=5"
bau T74OLD "-DZEIGERTAKT=1 -DD3MESS=1 -DFLOOR_THALION=1"
