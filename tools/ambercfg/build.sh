#!/bin/sh
# build.sh -- AMBERCFG.PRG, the settings dialog, into build/ (68000 only,
# vasm and vlink as for the loader).  shared/SETTINGS.S with SETTINGS_HELP,
# the template tools/amber.inf built in.
#   sh tools/ambercfg/build.sh [OUT]      default build/AMBERCFG.PRG
set -e
cd "$(dirname "$0")/../.."
OUT=${1:-build/AMBERCFG.PRG}
mkdir -p build "$(dirname "$OUT")"
vasmm68k_mot -m68000 -Fvobj -quiet -DSETTINGS_HELP -Ishared -Itools \
	-o build/ambercfg.o tools/ambercfg/AMBERCFG.S
vlink -b ataritos -s -o "$OUT" build/ambercfg.o
