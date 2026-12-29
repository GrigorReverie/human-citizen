#!/bin/bash
# all.sh : every move of everyone, standing and walking first; skips frames on disk
ALL="a4 b1 c2 c3 c4 b4 c1 a2 a3 a1 d1 d2"
for M in idle+walk+kneel run+wade+swim+tread+mud+cold_walk+cold_idle+dust_walk+wind_idle+rain_walk; do
printf '%s\n' $ALL | xargs -P4 -I{} sh -c "SPRPY=spr3.py OMP_NUM_THREADS=1 SPR=$M DIRS=0,2,4,6,8,10,12,14 SPP=8 python3 lab.py spr {} > spr_{}_${M%%+*}.log 2>&1; touch spr/{}/done_${M%%+*}"
done
