#!/bin/sh
# vbase_build.sh -- the program of test T179 (docs/05b): can the Falcon's
# video base tear between its high and middle byte, and where does the
# Videl reload it (T179VB.TOS, musik/VBASE.S; main's wish "torn video base").
#
#   sh tools/vbase_build.sh
#
# Writes build/t179/T179VB.TOS.
set -e
cd "$(dirname "$0")/.."

mkdir -p build/t179
vasmm68k_mot -m68030 -Fvobj -quiet -o build/t179/vbase.o musik/VBASE.S
vlink -b ataritos -s -N Vb_code .text -N Vb_data .data -N Vb_bss .bss \
	-o build/t179/T179VB.TOS build/t179/vbase.o
echo "  build/t179/T179VB.TOS"
