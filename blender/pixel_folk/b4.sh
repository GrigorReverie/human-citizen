#!/bin/bash
# b4.sh : after b3.sh, the water carrier again where the back is rounded, with the tanks nearer
while pgrep -f "[.]/b3.sh" >/dev/null; do sleep 3; done
rm -f spr/a4/{rest,faint,pant_idle,pickup}_*.exr
SPRPY=spr3.py OMP_NUM_THREADS=4 DIRS=0,2,4,6,8,10,12,14 SPP=8 TANKIN=.05 BASEB=man_r10.blend CREWSPR=/mnt/project-files/human-citizen/pixel-pivot/old-moves/src/crewspr10.py SPR=rest+faint+pant_idle+pickup python3 lab.py spr a4 > spr_a4_tank.log 2>&1
rm -f spr/a4/in_talk
