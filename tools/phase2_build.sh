#!/bin/sh
# phase2_build.sh -- the test builds of T83 (E31 phase 2, docs/05b): the 3D
# renderer in its new structure against the state before it, each with the
# bar (ZEIGERTAKT), Falcon and ST; not for delivery.
#
#   sh tools/build_falcon.sh && sh tools/phase2_build.sh [REF]
#
#   build/T83F.TOS    Falcon, this worktree     build/T83FALT.TOS  Falcon, REF
#   build/T83S.TOS    ST, this worktree         build/T83SALT.TOS  ST, REF
#
# REF (default HEAD) is taken by git archive into build/phase2/ref: its
# engine, tools, shared and musik, and its own am2cpu_code.i; the other
# generated includes come from this worktree's build/ (the same game files).
set -e
cd "$(dirname "$0")/.."
REF=${1:-HEAD}
PFADE=$(python3 tools/paths.py --sh) || exit 1
eval "$PFADE"
export AMBER_DATEN="$DATEN" AMBER_URCODE="$URCODE" AMBER_OBJDUMP="$OBJDUMP"

bau() {	# name, cpu, switches, tree
	ZIEL=$(pwd)/build/phase2/$1
	rm -rf "$ZIEL"
	mkdir -p "$ZIEL"
	( cd "$4" && VASM_CPU="$2" VASM_EXTRA="$3" \
		sh tools/build_engine.sh "$ZIEL/ENGINE.TOS" "$ZIEL" > "$ZIEL/build.txt" 2>&1 ) \
		|| { cat "$ZIEL/build.txt"; exit 1; }
	# Only the expected warnings (CLAUDE.md): 22, four times 58, 62.
	ANDERE=$(grep -E '^warning|^error' "$ZIEL/build.txt" | grep -vE '^warning (22|58|62)' || true)
	if [ -n "$ANDERE" ]; then echo "$ANDERE" >&2; exit 1; fi
	cp "$ZIEL/ENGINE.TOS" "build/$1.TOS"
	echo "  build/$1.TOS"
}

# The reference tree
ALT=$(pwd)/build/phase2/ref
rm -rf "$ALT"
mkdir -p "$ALT/build"
git archive "$REF" engine tools shared musik | tar -x -C "$ALT"
cp build/*.i "$ALT/build/"
( cd "$ALT" && python3 tools/am2cpu_code.py --out build/am2cpu_code.i > /dev/null )

bau T83F 68030 "-DZEIGERTAKT=1" .
bau T83S 68000 "-DZIEL_ST=1 -DZEIGERTAKT=1" .
bau T83FALT 68030 "-DZEIGERTAKT=1" "$ALT"
bau T83SALT 68000 "-DZIEL_ST=1 -DZEIGERTAKT=1" "$ALT"
echo "  reference: $(git rev-parse --short "$REF")"
exit 0
