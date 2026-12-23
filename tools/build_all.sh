#!/bin/sh
# The one build: the Falcon (tools/build_falcon.sh), the ST
# (tools/build_st.sh), the TT (tools/build_tt.sh) and the SM124's mono
# program (tools/build_mono.sh) into the shared folder ATARI/
# (tools/build_common.sh).  The mono build joins in as soon as ST's
# engine/src/HULL/MONO.S is there (E48, phase M2).
#
#   sh tools/build_all.sh
#   sh tools/build_all.sh ambermoone.zip                   these game files
#   VASM_EXTRA="-DZEIGERTAKT=1" sh tools/build_all.sh      diagnostic switch
#   TESTBUILDS=1 sh tools/build_all.sh                     with the test builds
#
# Sources are checked and the extracts from the original files written once,
# for both.
set -e
GAME_FILES_ARG=$1; CALLED_FROM=$PWD
cd "$(dirname "$0")/.."
. tools/build_common.sh

prepare all
_AMBER_PREPARED=1
export _AMBER_PREPARED
step_done
sh tools/build_falcon.sh
sh tools/build_st.sh
sh tools/build_tt.sh
[ ! -f engine/src/HULL/MONO.S ] || sh tools/build_mono.sh
summary
