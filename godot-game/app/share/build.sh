#!/bin/bash
# build.sh GAME: compiles the share sheet part for the phone and the simulated phone, puts it into GAME/ios/plugins and
# turns it on in the export. Run on a Mac, before the export.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd); game=$1
t=$(mktemp -d)
one() {  # one SDK TARGETS...
  sdk=$1; shift; mkdir -p "$t/$sdk"; o=()
  for a in "$@"; do
    xcrun --sdk "$sdk" clang++ -c -fobjc-arc -Os -std=c++17 -target "$a" "$here/notes_share.mm" -o "$t/$sdk/$a.o"
    xcrun libtool -static -o "$t/$sdk/$a.a" "$t/$sdk/$a.o"; o+=("$t/$sdk/$a.a")
  done
  xcrun lipo -create "${o[@]}" -output "$t/$sdk/libnotes_share.a"
}
one iphoneos arm64-apple-ios15.0
one iphonesimulator arm64-apple-ios15.0-simulator x86_64-apple-ios15.0-simulator
mkdir -p "$game/ios/plugins"; rm -rf "$game/ios/plugins/notes_share.xcframework"
xcodebuild -create-xcframework -library "$t/iphoneos/libnotes_share.a" -library "$t/iphonesimulator/libnotes_share.a" \
  -output "$game/ios/plugins/notes_share.xcframework"
cp "$here/notes_share.gdip" "$game/ios/plugins/"
python3 - "$game/export_presets.cfg" <<'P'
import sys
f = sys.argv[1]; s = open(f).read()
k = 'application/additional_plist_content='
assert s.count(k) == 1
open(f, 'w').write(s.replace(k, 'plugins/NotesShare=true\n' + k))
P
