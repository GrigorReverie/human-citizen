#!/bin/bash
# spr.sh "moves" names... : full 8-direction passes, 4 at a time
M=$1; shift
printf '%s\n' "$@" | xargs -P4 -I{} sh -c "OMP_NUM_THREADS=1 SPR=$M DIRS=0,2,4,6,8,10,12,14 SPP=16 python3 lab.py spr {} > spr_{}.log 2>&1"
