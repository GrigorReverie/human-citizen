#!/bin/bash
# mobiGlas round 1 layout check on the shipped scene (halden), iPhone 14 Pro upright and sideways (852 x 393 points,
# dpr 2 to keep it quick; the layout is in points so dpr 3 lays out the same), with the phone's safe areas.
cd "$(dirname "$0")/.."
G=${GODOT:-godot}
run(){ res=$1; dpr=$2; shift 2; xvfb-run -a -s "-screen 0 2400x2400x24" $G --rendering-driver opengl3 --resolution $res --path . -s res://tests/ui_test.gd -- scene=halden dpr=$dpr "$@" 2>&1 | grep -E "^UI |SCRIPT ERROR" ; }
for size in "786x1704 2 59,0,34,0" "1704x786 2 0,59,21,59" "640x1136 2 20,0,0,0"; do
  set -- $size
  r=$1; d=$2; sa=$3
  run $r $d safe=$sa state=mg-foot squad=rook,kaia vit=low bubble=1 radio=1 &
  run $r $d safe=$sa state=mg-foot5 squad=rook,kaia,odile,mira,sefu vit=low radio=1 &
  run $r $d safe=$sa state=mg-hold start=hold squad=rook,kaia bubble=1 &
  run $r $d safe=$sa state=mg-seat start=seat squad=rook radio=1 vit=low &
  wait
  run $r $d safe=$sa state=mg-fly start=air alt=20 x=10 z=5 hdg=40 squad=rook,kaia radio=1 vit=low &
  run $r $d safe=$sa state=mg-card start=hold card=odile squad=rook,kaia vit=low &
  run $r $d safe=$sa state=dev-home mg=home vit=low squad=rook &
  run $r $d safe=$sa state=dev-body mg=body vit=low &
  wait
  run $r $d safe=$sa state=dev-tac mg=tac squad=rook,kaia &
  run $r $d safe=$sa state=dev-comms mg=comms radio=1 &
  run $r $d safe=$sa state=dev-map mg=map &
  wait
done
