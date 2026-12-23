#!/bin/sh
# Build the DMA sound measuring programs into build/dmamess/ (docs/05c):
#   DMAMESS.TOS   real hardware: one song, YM / DMA 6258 / DMA 12517,
#                 on a Mega STE at 8, 16 and 16 MHz with cache; result
#                 appended to DMAMESS.TXT
#   DMAZAEHL.TOS  Hatari: all 32 songs, what the player changes per tick,
#                 player and mixer time; DMAZAEHL.TXT
# Needs an ST (or Falcon) build first: build/am2cpu_code.i, for the YM phase
# build/MUSIK_YM.BIN.  Never delivered to players; nothing of it goes into
# the repository.
#   sh tools/dmamess/baue.sh [SONG]      (Thalion's number, default 14)
set -e
HIER=$(cd "$(dirname "$0")" && pwd)
WURZEL=$(cd "$HIER/../.." && pwd)
ZIEL=$WURZEL/build/dmamess
LIED=${1:-14}
mkdir -p "$ZIEL"
NAME="DMAMESS $(git -C "$WURZEL" rev-parse --short HEAD 2>/dev/null || echo '?')$(git -C "$WURZEL" diff --quiet 2>/dev/null || echo '+') $(date +%Y-%m-%d)"

bauen() {   # NAME_TOS DIR SWITCHES...
    tos=$1; dir=$2; shift 2
    mkdir -p "$dir"
    printf '\tdc.b\t"%s, song %s"\n' "$NAME" "$LIED_TEXT" > "$dir/name.i"
    vasmm68k_mot -m68000 -Fvobj -esc -align -quiet \
        -I "$dir" -I "$WURZEL/engine" "$@" \
        -o "$dir/dmamess.o" "$HIER/DMAMESS.S"
    vlink -b ataritos -s -N Program .text -N Fast_DATA .data -N Fast_BSS .bss \
        -M"$dir/karte.map" -o "$ZIEL/$tos" "$dir/dmamess.o"
    rm -f "$dir/dmamess.o"
}

LIED_TEXT=$LIED
python3 "$HIER/daten.py" --lied "$LIED" --out "$ZIEL/eins"
bauen DMAMESS.TOS "$ZIEL/eins"
LIED_TEXT="1-32"
python3 "$HIER/daten.py" --alle --out "$ZIEL/alle"
bauen DMAZAEHL.TOS "$ZIEL/alle" -DDMA_ZAEHL=1
ls -l "$ZIEL/DMAMESS.TOS" "$ZIEL/DMAZAEHL.TOS"
