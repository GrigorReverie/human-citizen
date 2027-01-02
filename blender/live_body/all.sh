#!/bin/bash
# every piece of clothing, a few at a time:  all.sh outdir [piece ...]
H=$(dirname "$(readlink -f "$0")"); O=$1; shift; P=${*:-skin hair boots gloves shirt bomber duster parka suit cargo winter harness poncho scarf goggles furhood rainhood helmet rucksack lifepack}
mkdir -p $O; printf '%s\n' $P | OMP_NUM_THREADS=1 xargs -P ${JOBS:-4} -I{} sh -c "timeout 400 ${PY:-python3} $H/export_piece.py $O {} > $O/{}.log 2>&1 || echo FAILED {}"; grep -h '^OUT' $O/*.log
