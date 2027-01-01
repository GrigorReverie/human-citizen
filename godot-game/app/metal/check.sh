#!/bin/bash
# check.sh GODOT OUT: the trial's places in both ways, one after the other (they would slow each other), twice each
G=$1; out=$2; mkdir -p "$out"
system_profiler SPDisplaysDataType | grep -iE "chipset|metal" | head -4
run() {   # way place round
  if [ "$1" = gl ]; then how=(--rendering-driver opengl3 --rendering-method gl_compatibility); else how=(--rendering-method mobile --rendering-driver metal); fi
  mkdir -p "$out/$1"
  "$G" "${how[@]}" --disable-vsync --fixed-fps 30 --resolution 393x852 --path . -s res://tests/metal_shot.gd -- app=1 only=$2 out="$out/$1" > "$out/$1_$2_$3.log" 2>&1 &
  p=$!; for i in $(seq 150); do kill -0 $p 2>/dev/null || break; sleep 1; done; kill -9 $p 2>/dev/null && echo "$1 $2: stopped after 150 s"
  mv "$out/$1/$2.png" "$out/$1_$2.png" 2>/dev/null
  echo "$1 $(grep -h "SPEED" "$out/$1_$2_$3.log" || echo "$2 no result")"
  grep -hE "^ERROR|SCRIPT ERROR|Metal|OpenGL API" "$out/$1_$2_$3.log" | sort | uniq -c | sort -rn | head -6
}
for n in 1 2; do for s in ${PLACES:-pad50 halden26 field50}; do run gl $s $n; run mt $s $n; done; done
rmdir "$out/gl" "$out/mt" 2>/dev/null; true
