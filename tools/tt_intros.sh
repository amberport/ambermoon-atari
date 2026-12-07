#!/bin/sh
# The TT's intro programs from the Falcon's sources with -DZIEL_TT=1
# (amiga/AMIGA_TT.S): build/FANTSYTT.TOS, build/INTROTT.TOS,
# build/EXTROTT.TOS.  TT low with 256 colours, the pictures line-doubled,
# no blitter, no sound yet (docs/11).
#
#   sh tools/tt_intros.sh
#
# Called from tools/build_tt.sh, which delivers the three; or alone.
set -e
cd "$(dirname "$0")/.."
sh tools/fantasy_bauen.sh tt
sh tools/amiga_bauen.sh intro INTROTT "-DZIEL_TT=1"
sh tools/amiga_bauen.sh extro EXTROTT "-DZIEL_TT=1"
