#!/bin/sh
# Build BUGREPRT.TOS and the test helper CRASH.TOS into build/bugreport/.
# Standalone, without Thalion's source.  vasm and vlink from PATH.
set -e
cd "$(dirname "$0")"
ZIEL=../../build/bugreport
mkdir -p $ZIEL
vasmm68k_mot -m68000 -Fvobj -quiet -o $ZIEL/bugreprt.o bugreprt.s
vlink -b ataritos -s -o $ZIEL/BUGREPRT.TOS $ZIEL/bugreprt.o
vasmm68k_mot -m68000 -Fvobj -quiet -o $ZIEL/crash.o crash.s
vlink -b ataritos -s -o $ZIEL/CRASH.TOS $ZIEL/crash.o
rm -f $ZIEL/bugreprt.o $ZIEL/crash.o
ls -l $ZIEL/BUGREPRT.TOS $ZIEL/CRASH.TOS
