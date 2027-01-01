#!/bin/bash
# Builds the app for the simulated iPhone, starts it upright on foot, in the city and flying, and keeps a picture and the log.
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
shot() {
  n=$1; shift
  xcrun simctl launch --terminate-running-process --stdout="$out/$n.log" --stderr="$out/$n.err.log" "$id" com.haldenflats.game "$@"
  for t in 1 2 3; do sleep 45; xcrun simctl io "$id" screenshot "$out/${n}_$t.png"; done
  xcrun simctl spawn "$id" launchctl list | grep -q haldenflats && echo "$n: still running" || echo "$n: NOT running"
  grep -E "ERROR|error" "$out/$n.err.log" | sort | uniq -c | head -12 || true
}
shot start
shot foot -- save=0 at=68,10 t=15
shot fly -- save=0 fly=1 t=15
