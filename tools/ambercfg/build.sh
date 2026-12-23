#!/bin/sh
# build.sh -- AMBERCFG.PRG, the settings dialog, into build/ (68000 only,
# vasm and vlink as for the loader).  shared/SETTINGS.S with SETTINGS_HELP,
# the template tools/amber.inf built in, and the Ambermoon logo out of
# Thalion's intro in the game files of this build (logo.py writes
# build/ambercfg_logo.bin; without it the dialog shows its title instead).
#   sh tools/ambercfg/build.sh [OUT]      default build/AMBERCFG.PRG
set -e
cd "$(dirname "$0")/../.."
OUT=${1:-build/AMBERCFG.PRG}
mkdir -p build "$(dirname "$OUT")"
LOGO=
if python3 tools/ambercfg/logo.py build/ambercfg_logo.bin; then
	LOGO=-DLOGO
fi
vasmm68k_mot -m68000 -Fvobj -quiet -DSETTINGS_HELP $LOGO -Ishared -Itools -Ibuild \
	-o build/ambercfg.o tools/ambercfg/AMBERCFG.S
vlink -b ataritos -s -o "$OUT" build/ambercfg.o
