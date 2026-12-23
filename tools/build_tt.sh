#!/bin/sh
# The TT build: ENGINETT.TOS for the Atari TT, into ATARI/ next to the
# Falcon and ST programs (layout and program names: tools/build_common.sh).
#
#   sh tools/build_tt.sh
#   sh tools/build_tt.sh ambermoone.zip    these game files
#
# The goal (user, 2026-12-02): the TT with 256 colours; since 2026-12-17
# Thalion's music on its DMA sound (docs/13 4g).  The same sources as the Falcon build with -DZIEL_TT=1: the Falcon's
# drawing library (FALCON_LIB.S, eight planes, colour banks) and the TT's
# screen and palette (HULL/TT.S) instead of FALCON.S; the switch block in
# vorspann.i ("The TT").  68030, TT-RAM flags as on the Falcon.  The
# loader starts the TT's row (FANTSYTT, INTROTT, ENGINETT, EXTROTT); with
# VARIANT=ST in AMBER.INF the ST's row from tools/build_st.sh
# (lader/lader.s).
set -e
GAME_FILES_ARG=$1; CALLED_FROM=$PWD
cd "$(dirname "$0")/.."
. tools/build_common.sh

prepare tt
heading "TT"

step "Engine"
mkdir -p build/tt
PROTOKOLL=build/tt/bau.txt
if ! VASM_EXTRA="$VASM_EXTRA -DZIEL_TT=1" \
	sh tools/build_engine.sh build/tt/ENGINETT.TOS build/tt \
	> "$PROTOKOLL" 2>&1; then
	cat "$PROTOKOLL"
	echo "STOP: the TT build does not assemble" >&2
	exit 1
fi
cat "$PROTOKOLL"
engine_warnings "$PROTOKOLL"
note "ENGINETT.TOS $(( $(wc -c < build/tt/ENGINETT.TOS) / 1024 )) KB, 68030, -DZIEL_TT=1"

step "Game files and delivery"
clean_output tt
deliver_data
deliver build/tt/ENGINETT.TOS "$DATA"
note "$DELIVERED_DATA"

step "Intros"
# Fantasy intro, intro and extro from the Falcon's sources with -DZIEL_TT=1
# (tools/tt_intros.sh, amiga/AMIGA_TT.S): TT low, 256 colours; intro and
# extro with Thalion's music on the DMA sound (docs/13 4g), the fantasy
# intro has none on any machine.
# Not Thalion's intro or extro (Czech, Polish 1.22): none (thalions_program).
TT_PROGRAMS=FANTSYTT
TT_SKIP=""
for p in intro extro; do
	if thalions_program $p; then
		TT_PROGRAMS="$TT_PROGRAMS ${p}"
	else
		TT_SKIP="$TT_SKIP; no $(echo $p | tr a-z A-Z)TT.TOS: $THALIONS_WHY"
	fi
done
rm -f build/INTROTT.TOS build/EXTROTT.TOS
sh tools/tt_intros.sh $TT_PROGRAMS
TT_DONE=""
for p in FANTSYTT INTROTT EXTROTT; do
	[ -f build/$p.TOS ] || continue
	deliver build/$p.TOS "$DATA"
	TT_DONE="$TT_DONE${TT_DONE:+, }$p.TOS"
done
note "$TT_DONE$TT_SKIP"

step "Loader and tools"
build_loader
note "AMBER.TOS, AMBERCFG.PRG, AMBFILES/BUGREPRT.TOS"

# Under build_all.sh the Falcon build has run them already.
[ -n "$_AMBER_PREPARED" ] || source_checks

finish_output tt
step_done
say "  $(wc -l < build/delivered_tt.txt) files delivered to $OUT/"
summary
