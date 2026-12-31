#!/bin/bash
# Builds the app for the simulated iPhone, starts it upright on foot, in the city and flying, and keeps a picture and the log.
# Run from godot-game/app/build. What it can't tell: the real phone's speed, heat and graphics chip.
set -eo pipefail
out="$RUNNER_TEMP/sim"; mkdir -p "$out"
find . -maxdepth 3 -name '*.xcframework' -exec sh -c 'echo "$1: $(ls "$1" | tr "\n" " ")"' _ {} \;
sl=$(find . -path '*libgodot*' -o -path '*HaldenFlats.xcframework*' | grep -o 'ios-[a-z0-9_]*-simulator' | head -1)
arch=arm64; case "$sl" in *arm64*) ;; *) arch=x86_64;; esac
xcodebuild -project HaldenFlats.xcodeproj -target HaldenFlats -configuration Release -sdk iphonesimulator \
  ARCHS=$arch ONLY_ACTIVE_ARCH=NO EXCLUDED_ARCHS="" CODE_SIGNING_ALLOWED=NO SYMROOT="$RUNNER_TEMP/simb" build | tail -15
app=$(find "$RUNNER_TEMP/simb" -name '*.app' -maxdepth 3 | head -1)
id=$(xcrun simctl list devices available -j | python3 -c "
import json,sys
d=[x for v in json.load(sys.stdin)['devices'].values() for x in v if x['name'].startswith('iPhone')]
p=[x for x in d if x['name'].endswith('Pro')] or d
print(p[-1]['udid']); print(p[-1]['name'],file=sys.stderr)")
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
