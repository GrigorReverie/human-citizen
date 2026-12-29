#!/bin/bash
# b3.sh : after all.sh, the bench thread's older moves (man_r10) for everyone; b1's standing and walking again in the new vest colour
while pgrep -f "[.]/all.sh" >/dev/null; do sleep 3; done
rm -f spr/b1/idle_*.exr spr/b1/walk_*.exr spr/b1/kneel_*.exr spr/b1/in_idle
export SPRPY=spr3.py OMP_NUM_THREADS=1 DIRS=0,2,4,6,8,10,12,14 SPP=8
SPR=idle+walk+kneel python3 lab.py spr b1 > spr_b1_idle.log 2>&1 &
printf '%s\n' a4 c2 c3 c4 b4 c1 a2 a3 a1 d1 d2 b1 | xargs -P4 -I{} sh -c "BASEB=man_r10.blend CREWSPR=/mnt/project-files/human-citizen/pixel-pivot/old-moves/src/crewspr10.py SPR=talk+wave+carry+carry_idle+work+drink+rest+point+pickup+limp+slope_up+slope_down+faint+down+getup+pant_idle+heat_idle python3 lab.py spr {} > spr_{}_talk.log 2>&1; touch spr/{}/done_talk"
wait
