#!/bin/sh
# d3mess_build.sh -- the program of test T73 (docs/05b): how fast the DSP host
# port is (T73HOST.TOS, musik/HOSTMESS.S).  Where a 3D frame's time goes is
# measured with the frame clock (tools/frameclock_build.sh); D3MESS
# (engine/src/HULL/D3_MESS.S) is built with VASM_EXTRA="-DZEIGERTAKT=1
# -DD3MESS=1".
#
#   sh tools/d3mess_build.sh
#
# Writes build/T73HOST.TOS.
set -e
cd "$(dirname "$0")/.."

a56 -o build/hostmess.lod musik/HOSTMESS.A56 > build/hostmess.lst
if ! grep -q '^errors=0' build/hostmess.lst || ! grep -q '^warnings=0' build/hostmess.lst; then
	echo "STOP: a56 reports errors or warnings (build/hostmess.lst)" >&2
	exit 1
fi
python3 tools/dsp_lod.py build/hostmess.lod build/hostmess.dsp
vasmm68k_mot -m68030 -Fvobj -quiet -Ibuild -o build/hostmess.o musik/HOSTMESS.S
vlink -b ataritos -s -N Host_code .text -N Host_data .data -N Host_bss .bss \
	-o build/T73HOST.TOS build/hostmess.o
echo "  build/T73HOST.TOS"
