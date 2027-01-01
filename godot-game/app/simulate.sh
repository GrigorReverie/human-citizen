#!/bin/bash
# Builds the app for the simulated iPhone, starts it once and keeps a picture and the log.
# Run from godot-game/app/build. What it can't tell: the real phone's speed, heat and graphics chip.
set -eo pipefail
out="$RUNNER_TEMP/sim"; mkdir -p "$out"
find . -maxdepth 3 -name '*.xcframework' -exec sh -c 'echo "$1: $(ls "$1" | tr "\n" " ")"' _ {} \;
# (the engine's part for simulated phones is for Intel only, whatever its folder is called: it runs through Rosetta, which
# needs an older iOS: the newest ones come for Apple's own chips alone)
lib=$(find . -path '*HaldenFlats.xcframework/*simulator/libgodot.a' | head -1)
lipo -info "$lib"
arch=arm64; lipo -archs "$lib" | grep -q arm64 || arch=x86_64
[ $arch = arm64 ] || softwareupdate --install-rosetta --agree-to-license | tail -1 || true
xcodebuild -project HaldenFlats.xcodeproj -target HaldenFlats -configuration Release -sdk iphonesimulator \
  ARCHS=$arch ONLY_ACTIVE_ARCH=NO EXCLUDED_ARCHS="" CODE_SIGNING_ALLOWED=NO SYMROOT="$RUNNER_TEMP/simb" build | tail -15
app=$(find "$RUNNER_TEMP/simb" -name '*.app' -maxdepth 3 | head -1)
xcrun simctl list runtimes
id=$(xcrun simctl list devices available -j | python3 -c "
import json,re,sys
def ver(k): return [int(n) for n in re.findall(r'\d+', k.split('iOS')[-1])]
m={k:[x for x in v if x['name'].startswith('iPhone')] for k,v in json.load(sys.stdin)['devices'].items() if 'iOS' in k}
m={k:v for k,v in m.items() if v}
k=sorted(m,key=ver)[-1 if '$arch'=='arm64' else 0]
p=[x for x in m[k] if x['name'].endswith('Pro')] or m[k]
print(p[-1]['udid']); print(k.split('.')[-1],p[-1]['name'],file=sys.stderr)")
xcrun simctl boot "$id"; xcrun simctl bootstatus "$id" -b | tail -1
xcrun simctl install "$id" "$app"
# shot NAME SECONDS ARGS: a picture every 30 s, until it is no longer the picture of the start or the time is up
shot() {
  n=$1; most=$2; shift 2
  p=$(xcrun simctl launch --terminate-running-process --stdout="$out/$n.log" --stderr="$out/$n.err.log" "$id" com.haldenflats.game --verbose "$@" | awk '{print $NF}')
  first=""; seen=0
  for t in $(seq 30 30 "$most"); do
    sleep 30
    f="$out/${n}_$t.png"; xcrun simctl io "$id" screenshot "$f" 2>/dev/null
    h=$(md5 -q "$f"); [ -n "$first" ] || first=$h
    if [ "$h" = "$first" ]; then
      # (still at the start: what is it busy with?)
      [ $((t % 90)) = 60 ] && sample "$p" 3 -mayDie > "$out/${n}_busy_$t.txt" 2>/dev/null || true
    else seen=$((seen + 1)); [ $seen -ge 3 ] && break; fi
  done
  kill -0 "$p" 2>/dev/null && echo "$n: still running after $t s, $seen pictures that differ from the first" || echo "$n: NOT running after $t s"
  ps -o rss=,time= -p "$p" || true
  xcrun simctl spawn "$id" log show --last 8m --style compact --predicate 'process == "HaldenFlats"' 2>/dev/null | grep -v "CoreFoundation\|UIKit\|RunningBoard" | tail -150 > "$out/$n.sys.log" || true
  d=$(xcrun simctl get_app_container "$id" com.haldenflats.game data)
  cp "$d"/Documents/logs/godot.log "$out/$n.godot.log" 2>/dev/null || find "$d" -name 'godot*.log' -exec cp {} "$out/$n.godot.log" \;
  tail -25 "$out/$n.godot.log" || true
}
# One short start: it shows that the app opens and the whole game loads without errors. It never gets past the loading picture:
# with no graphics chip, preparing the drawing programs takes longer than 7 minutes, even the plainest ones (pixel/app_start.gd).
# The drawing itself is checked by mac-start.yml, on Apple's real graphics.
shot start 90 -- plainground=1 timing=1
