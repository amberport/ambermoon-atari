#!/bin/sh
# The mono build: ENGINEMO.TOS for the SM124 in ST high (ST, STE, Mega STE),
# into ATARI/ next to the Falcon, ST and TT programs (layout and program
# names: tools/build_common.sh).
#
#   sh tools/build_mono.sh
#   sh tools/build_mono.sh ambermoone.zip    these game files
#
# The third target beside the ST and Falcon/TT (user, 2026-12-17, E48,
# docs/12a section 10): the ST's sources with -DZIEL_ST=1 -DZIEL_MONO=1,
# the screen drawn natively in 2x2 patterns.  MONO.S and MONO_LIB.S (ST's)
# take the place of ST.S and ST_LIB.S (engine/engine.s); the rest is the
# ST's code.  68000.  When the machine runs in ST high (Getrez = 2),
# AMBER.TOS starts FANTSYMO.TOS, INTROMO.TOS, ENGINEMO.TOS and at the end
# EXTROMO.TOS.
set -e
GAME_FILES_ARG=$1; CALLED_FROM=$PWD
cd "$(dirname "$0")/.."
. tools/build_common.sh

prepare mono
heading "Mono"

step "Engine"
# ST's part (phase M2) is not there yet: say so, do not fail on a missing
# include.
if [ ! -f engine/src/HULL/MONO.S ]; then
	echo "STOP: engine/src/HULL/MONO.S is missing (ST's, docs/12a section 10, phase M2)" >&2
	exit 1
fi
mkdir -p build/mono
PROTOKOLL=build/mono/bau.txt
if ! VASM_CPU=68000 VASM_EXTRA="$VASM_EXTRA -DZIEL_ST=1 -DZIEL_MONO=1" \
	sh tools/build_engine.sh build/mono/ENGINEMO.TOS build/mono \
	> "$PROTOKOLL" 2>&1; then
	cat "$PROTOKOLL"
	echo "STOP: the mono build does not assemble" >&2
	exit 1
fi
cat "$PROTOKOLL"
engine_warnings "$PROTOKOLL"
note "ENGINEMO.TOS $(( $(wc -c < build/mono/ENGINEMO.TOS) / 1024 )) KB, 68000, -DZIEL_ST=1 -DZIEL_MONO=1"

# The palettes of the ST (D1) until the mono patterns have a file of their
# own (docs/12a section 10.5, phase M3).
step "Palettes"
python3 tools/st_palettes.py build -o build/mono/STPAL.DAT
note "STPAL.DAT"

step "Game files and delivery"
clean_output mono
deliver_data
deliver build/mono/ENGINEMO.TOS "$DATA"
deliver build/mono/STPAL.DAT "$DATA"
note "$DELIVERED_DATA"

step "Fantasy intro"
# ST's mono fantasy intro (docs/12a section 11.3): the colour ST's layer
# (fantasy_st/) with ZIEL_MONO, Thalion's FAIRY.S unchanged.  Its build
# script comes with ST's branch; without it there is no FANTSYMO.TOS.
if [ ! -f tools/fantasy_mo_build.sh ]; then
	rm -f build/mo_fantasy/FANTSYMO.TOS
	note "no FANTSYMO.TOS: tools/fantasy_mo_build.sh (ST's) is not here yet"
else
	sh tools/fantasy_mo_build.sh > build/mono/fantasy.txt 2>&1 || {
		cat build/mono/fantasy.txt
		echo "STOP: the mono fantasy intro does not build" >&2
		exit 1
	}
	deliver build/mo_fantasy/FANTSYMO.TOS "$DATA"
	note "FANTSYMO.TOS"
fi

step "Intro"
# ST's mono intro (docs/12a section 11.4): the colour ST's layer (intro_st/)
# with ZIEL_MONO, Thalion's pictures in black and white dots.  Its build
# script comes with ST's branch; without it there is no INTROMO.TOS.
if [ ! -f tools/intro_mo_build.sh ]; then
	rm -f build/mo_intro/INTROMO.TOS
	note "no INTROMO.TOS: tools/intro_mo_build.sh (ST's) is not here yet"
elif thalions_program intro; then
	sh tools/intro_mo_build.sh > build/mono/intro.txt 2>&1 || {
		cat build/mono/intro.txt
		echo "STOP: the mono intro does not build" >&2
		exit 1
	}
	deliver build/mo_intro/INTROMO.TOS "$DATA"
	note "INTROMO.TOS"
else
	rm -f build/mo_intro/INTROMO.TOS
	note "no INTROMO.TOS: $THALIONS_WHY"
fi

step "Extro"
# ST's mono extro (docs/12a section 11): the colour ST's extro layer
# (extro_st/) with ZIEL_MONO, the pictures hatched in black and white.  Its
# build script comes with ST's branch; without it there is no EXTROMO.TOS.
if [ ! -f tools/extro_mo_build.sh ]; then
	rm -f build/mo_extro/EXTROMO.TOS
	note "no EXTROMO.TOS: tools/extro_mo_build.sh (ST's) is not here yet"
elif thalions_program extro; then
	sh tools/extro_mo_build.sh > build/mono/extro.txt 2>&1 || {
		cat build/mono/extro.txt
		echo "STOP: the mono extro does not build" >&2
		exit 1
	}
	deliver build/mo_extro/EXTROMO.TOS "$DATA"
	note "EXTROMO.TOS"
else
	rm -f build/mo_extro/EXTROMO.TOS
	note "no EXTROMO.TOS: $THALIONS_WHY"
fi

step "Loader and tools"
build_loader
note "AMBER.TOS, AMBERCFG.PRG, AMBFILES/BUGREPRT.TOS"

# Under build_all.sh the Falcon build has run them already.
[ -n "$_AMBER_PREPARED" ] || source_checks

finish_output mono
step_done
say "  $(wc -l < build/delivered_mono.txt) files delivered to $OUT/"
summary
