#!/bin/sh
# t76_build.sh -- the two programs of test T76 (docs/05b): the 3D picture
# without movep (PLANE_WORDS in D3_SUP.S) and the mixer's DMA ring in its own
# ST-RAM block (MUSIK_SUP.S), so the engine may load into TT-RAM (CT60).
#
#   T76.TOS    ZEIGERTAKT, header flags 0: program in ST-RAM, as now
#   T76TT.TOS  the same, header flags 6: TOS loads text, data and BSS into
#              TT-RAM where there is TT-RAM (bit 1) and Malloc may give TT-RAM
#              (bit 2); on a Falcon without TT-RAM it is T76.TOS
#
# Both with FLOOR_THALION (Thalion's floor loop: T74 is a test of its own)
# and GEOM_THALION (D13 binds no code at run time: the cache push after it,
# Code_changed, needs ST's calls: T42).  The flags are set here, by the
# test; main's build_engine.sh sets them for the real build (T42).
#
#   sh tools/build_falcon.sh && sh tools/t76_build.sh
#
# Writes build/T76*.TOS and build/T76*.map (each map from the same build,
# cross-checked).
set -e
cd "$(dirname "$0")/.."

bau() {	# name, flags, switches
	ZIEL=build/t76/$1
	rm -rf "$ZIEL"
	mkdir -p "$ZIEL"
	VASM_EXTRA="$3" \
		sh tools/build_engine.sh "$ZIEL/ENGINE.TOS" "$ZIEL" > "$ZIEL/build.txt" 2>&1 \
		|| { cat "$ZIEL/build.txt"; exit 1; }
	# Only the expected warnings (CLAUDE.md): 22, four times 58, 62.
	ANDERE=$(grep -E '^warning|^error' "$ZIEL/build.txt" | grep -vE '^warning (22|58|62)' || true)
	if [ -n "$ANDERE" ]; then echo "$ANDERE" >&2; exit 1; fi
	# The map, by the call in CLAUDE.md; the cross-check is the same program.
	vlink -b ataritos -s -N Program .text -N Fast_DATA .data -N Fast_BSS .bss \
		-N Longword_BSS .bss -N Chip_BSS .bss -M \
		-o "$ZIEL/x.TOS" "$ZIEL/engine.o" "$ZIEL/spiel.o" > "build/$1.map"
	cmp "$ZIEL/x.TOS" "$ZIEL/ENGINE.TOS"
	python3 - "$ZIEL/ENGINE.TOS" "build/$1.TOS" "$2" <<'PY'
import struct, sys
src, dst, flags = sys.argv[1], sys.argv[2], int(sys.argv[3], 0)
data = bytearray(open(src, "rb").read())
assert data[:2] == b"\x60\x1a", "not a TOS program"
data[22:26] = struct.pack(">I", flags)	# ph_prgflags
open(dst, "wb").write(data)
PY
	echo "  build/$1.TOS (flags $2), build/$1.map"
}

SCHALTER="-DZEIGERTAKT=1 -DFLOOR_THALION=1 -DGEOM_THALION=1"
bau T76 0 "$SCHALTER"
bau T76TT 6 "$SCHALTER"
