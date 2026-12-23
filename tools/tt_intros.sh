#!/bin/sh
# The TT's intro programs from the Falcon's sources with -DZIEL_TT=1
# (amiga/AMIGA_TT.S): build/FANTSYTT.TOS, build/INTROTT.TOS,
# build/EXTROTT.TOS.  TT low with 256 colours, the pictures line-doubled,
# no blitter, the 8-bit DMA sound (docs/11).
#
#   sh tools/tt_intros.sh [FANTSYTT] [intro] [extro]
#
# Without arguments all three; with arguments only those named.  Called
# from tools/build_tt.sh, which names those it can build (not the intro or
# extro of Czech and Polish 1.22, thalions_program) and delivers them; or
# alone.
set -e
cd "$(dirname "$0")/.."
[ $# -gt 0 ] || set -- FANTSYTT intro extro
for p in "$@"; do
	case $p in
		FANTSYTT) sh tools/fantasy_bauen.sh tt ;;
		intro) sh tools/amiga_bauen.sh intro INTROTT "-DZIEL_TT=1" ;;
		extro) sh tools/amiga_bauen.sh extro EXTROTT "-DZIEL_TT=1" ;;
		*) echo "tt_intros.sh: unknown $p" >&2; exit 1 ;;
	esac
done
