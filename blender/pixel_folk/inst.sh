#!/bin/bash
# installs whatever is finished and not yet installed
for d in spr/*/; do k=$(basename $d)
 [ -e $d/done_idle ] && [ ! -e $d/in_idle ] && python3 install_folk.py $k idle+walk+kneel >/dev/null && touch $d/in_idle && echo "$k base"
 [ -e $d/done_run ] && [ ! -e $d/in_run ] && python3 install_folk.py $k run+wade+swim+tread+mud+cold_walk+cold_idle+dust_walk+wind_idle+rain_walk >/dev/null && touch $d/in_run && echo "$k moves"
done
for d in spr/*/; do k=$(basename $d)
 [ -e $d/done_talk ] && [ ! -e $d/in_talk ] && python3 install_folk.py $k talk+wave+carry+carry_idle+work+drink+rest+point+pickup+limp+slope_up+slope_down+faint+down+getup+pant_idle+heat_idle >/dev/null && touch $d/in_talk && echo "$k older"
done; true
