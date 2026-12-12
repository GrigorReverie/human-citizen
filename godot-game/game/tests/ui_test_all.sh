#!/bin/bash
# usage: uitest.sh  -> runs every state at three sizes
cd /home/user/human-citizen/godot-game/game
G=/home/user/tools/godot
run(){ res=$1; dpr=$2; shift 2; xvfb-run -a -s "-screen 0 2400x2400x24" $G --rendering-driver opengl3 --resolution $res --path . -s res://tests/ui_test.gd -- dpr=$dpr "$@" 2>&1 | grep -E "^UI |SCRIPT ERROR" ; }
for size in "780x1520 2" "1688x780 2" "1280x720 1" "640x1136 2"; do
  set -- $size
  r=$1; d=$2
  run $r $d state=foot squad=rook,kaia,odile &
  run $r $d state=talk-hold start=hold squad=rook,kaia &
  run $r $d state=chair start=deck &
  run $r $d state=seat start=seat &
  wait
  run $r $d state=fly-low start=air alt=20 x=10 z=5 hdg=40 squad=rook,kaia,odile,mira,sefu &
  run $r $d state=stand-air start=air alt=60 hdg=200 stand=1 squad=rook,kaia &
  run $r $d state=card start=hold card=odile squad=rook,kaia &
  run $r $d state=talk-fly start=air alt=60 hdg=200 squad=rook &
  wait
  run $r $d state=ship-panel start=air alt=20 x=10 z=5 hdg=40 panel=1 squad=rook,kaia,odile &
  run $r $d state=ship-seat start=seat panel=1 squad=rook &
  wait
done
