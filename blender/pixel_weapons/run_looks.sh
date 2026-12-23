#!/bin/bash
# renders then packs every look, one after the other (4 processes each); skips the looks that are done
cd /tmp/gun; H=/home/user/human-citizen/blender/pixel_weapons; K=kestrel_a; N=kestrel
G=g:g_draw+g_ready+g_fire+g_reload+g_walk+g_rwalk+g_run+g_crouch+g_kneel+g_kreload
GC=g:g_draw+g_ready+g_fire+g_reload+g_walk+g_run+g_crouch+g_kneel
one() { # look work tag
  [ -f /tmp/spr/done_$1_$3 ] && return
  local O=/tmp/spr/w_$1_$3; mkdir -p $O
  for p in 0 1 2 3; do /tmp/bv/bin/python -I $H/weaponspr.py $1 $K $O $2 $p 4 > $O/log_$p.txt 2>&1 & done; wait $(jobs -p | tail -4)
  if [ $(cat $O/log_*.txt | grep -c "SPR DONE") = 4 ]; then (/tmp/bv/bin/python -I $H/weapon_pack.py $O $1 $N && touch /tmp/spr/done_$1_$3 && rm -rf $O) & else echo FAILED $1; fi
  echo "$1 $3 $(date +%H:%M:%S)"
}
M=idle+walk+run+kneelin+kneel+crouch
one captain $G,h:$M+limp a
for c in rook kaia sefu odile mira; do one crew_$c $GC,h:idle+walk+run+crouch+kneel a; done
for s in armour suit hazmat; do one $s $G,b:$M+limp,h:$M+limp a; done
one captain h:jump+press+snow+mud+ice+sand+wade+cold_walk+cold_idle+wind_walk+wind_idle+rain_walk+dust_walk+hail_walk+heat_idle+flinch+tired_walk+pant_idle+arm_walk+arm_idle+dizzy_walk+dizzy_idle+headache_idle+bleed_walk+bleed_idle+nausea_idle b
for c in ines tomas; do one crew_$c $GC,h:idle+walk+run+crouch+kneel a; done
for s in suit_top armour_top hazmat_top; do one $s $G,b:$M+limp,h:$M+limp a; done
one hazmat_helm $G,b:$M+limp,h:$M+limp a
for s in suit_helm armour_helm; do one $s $G,h:$M+limp a; done
wait; echo ALL LOOKS DONE
