#!/bin/bash
# run.sh outdir az names... : 4 at a time, one thread each
O=$1; A=$2; shift 2; mkdir -p $O
printf '%s\n' "$@" | xargs -P4 -I{} sh -c "OMP_NUM_THREADS=1 timeout 900 python3 lab.py $O {} $A > $O/{}.log 2>&1"
grep -h "DONE\|Error\|line [0-9]*, in" $O/*.log
