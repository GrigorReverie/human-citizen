#!/bin/bash
# tst.sh move "looks" : quick two-way check strip -> /tmp/s.png
rm -rf t6 /tmp/p6; mkdir -p t6
for k in $2; do (SPRPY=spr3.py OMP_NUM_THREADS=1 SPR=$1 DIRS=2,4 SPP=4 timeout 200 python3 lab.py t6 $k > t6_$k.log 2>&1; python3 sprpack2.py -- t6/$k /tmp/p6/$k $1 >/dev/null) & done; wait
grep -h "Error\|SKIRT" t6_*.log
python3 - "$1" $2 <<'P'
import sys; from PIL import Image
o=Image.new('RGBA',(2400,2200),(205,150,95,255));y=0;w=0
for k in sys.argv[2:]:
    i=Image.open(f'/tmp/p6/{k}/{sys.argv[1]}_8_c.png'); o.alpha_composite(i,(0,y)); y+=i.height+4; w=max(w,i.width)
o.crop((0,0,w,y)).save('/tmp/s.png')
P
