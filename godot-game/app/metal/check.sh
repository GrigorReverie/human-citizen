#!/bin/bash
# check.sh GODOT OUT: on a Mac with Apple's own graphics, in a copy that make.py has readied: does Metal take every drawing
# program of the game, and do a few places come out as they do with OpenGL (one after the other, they would slow each other)
G=$1; out=$2; mkdir -p "$out"
system_profiler SPDisplaysDataType | grep -iE "chipset|metal" | head -4
cp ../app/metal/programs.gd ../app/metal/metal_shot.gd ../app/metal/cards.gd tests/
how() { if [ "$1" = gl ]; then echo "--rendering-driver opengl3 --rendering-method gl_compatibility"; else echo "--rendering-method mobile --rendering-driver metal"; fi; }
guard() { p=$1; for i in $(seq $2); do kill -0 $p 2>/dev/null || return; sleep 1; done; kill -9 $p 2>/dev/null && echo "stopped after $2 s"; }
"$G" $(how mt) --resolution 320x240 --path . -s res://tests/programs.gd > "$out/programs.log" 2>&1 & guard $! 420
grep -hE "PROGRAMS|^ERROR|SCRIPT ERROR" "$out/programs.log" | sort | uniq -c | sort -rn | head -12
for s in ${PLACES:-pad50 halden26 grass50 wood14 street26}; do for w in gl mt; do
  mkdir -p "$out/$w"
  "$G" $(how $w) --disable-vsync --fixed-fps 30 --resolution 590x1278 --path . -s res://tests/metal_shot.gd -- app=1 only=$s out="$out/$w" > "$out/${w}_$s.log" 2>&1 & guard $! 200
  mv "$out/$w/$s.png" "$out/${w}_$s.png" 2>/dev/null
  echo "$w $(grep -h "SPEED" "$out/${w}_$s.log" || echo "$s no result")"
  grep -hE "^ERROR|SCRIPT ERROR" "$out/${w}_$s.log" | sort | uniq -c | sort -rn | head -6
done; done
if [ -n "$LAVA" ]; then for w in gl mt; do
  "$G" $(how $w) --disable-vsync --fixed-fps 30 --resolution 590x1278 --path . -s res://tests/lava_test.gd -- app=1 shots="$out/${w}_lava" > "$out/${w}_lava.log" 2>&1 & guard $! 400
  echo "$w lava"; grep -hE "FAIL|^ERROR|SCRIPT ERROR" "$out/${w}_lava.log" | sort | uniq -c | sort -rn | head -6
done; fi
# CARDS=place ...: is every shadow card's picture on the graphics chip what its file says (all pictures drawn, and as above)
for s in $CARDS; do for k in 0 1; do mkdir -p "$out/c$k"
  "$G" $(how mt) --disable-vsync --fixed-fps 30 --resolution 590x1278 --path . -s res://tests/cards.gd -- app=1 only=$s drawall=$k timing=1 out="$out/c$k" > "$out/cards${k}_$s.log" 2>&1 & guard $! 300
  mv "$out/c$k/$s.png" "$out/cards${k}_$s.png" 2>/dev/null; rmdir "$out/c$k"
  echo "drawall=$k waits $(grep -c "waiting for fence" "$out/cards${k}_$s.log")"; grep -h "CARD" "$out/cards${k}_$s.log" | head -20
done; done
rmdir "$out/gl" "$out/mt" 2>/dev/null; true
