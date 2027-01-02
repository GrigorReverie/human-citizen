#!/bin/bash
# check.sh OUT: the note pages and the share sheet part in a tiny app of their own on a simulated iPhone, pictures in OUT.
# GODOT = the engine. (share/check.txt starts it: .github/workflows/notes-check.yml)
set -eo pipefail
here=$(cd "$(dirname "$0")" && pwd); g="$here/../../game"; out=$1; mkdir -p "$out"
p=$(mktemp -d)/mini; mkdir -p "$p/pixel/ui/fonts" "$p/build"
cp "$g"/pixel/play/app_notes.gd "$g"/pixel/play/notes_pdf.gd "$g"/pixel/ui/v3_style.gd "$g"/pixel/app_build.gd "$here"/check.gd "$g"/app_icon*.png "$p/"
cp "$g"/pixel/ui/fonts/Saira.ttf "$p/pixel/ui/fonts/"
cat > "$p/feedback.gd" <<'G'
class_name FeedbackHook
extends Node
var main = null
var _back := 0.0
func report_facts() -> Dictionary:
	return {"place": "Simulated iPhone (0, 0)", "doing": "on foot", "device": OS.get_model_name()}
G
printf '[gd_scene load_steps=2 format=3]\n[ext_resource type="Script" path="res://check.gd" id="1"]\n[node name="N" type="Node"]\nscript = ExtResource("1")\n' > "$p/main.tscn"
cat > "$p/project.godot" <<'G'
config_version=5
[application]
config/name="Notes check"
run/main_scene="res://main.tscn"
config/features=PackedStringArray("4.7")
[debug]
file_logging/enable_file_logging=true
file_logging/enable_file_logging.mobile=true
[display]
window/size/viewport_width=393
window/size/viewport_height=852
window/stretch/mode="canvas_items"
window/stretch/aspect="expand"
window/handheld/orientation=6
[input_devices]
pointing/emulate_mouse_from_touch=true
[rendering]
renderer/rendering_method="gl_compatibility"
renderer/rendering_method.mobile="gl_compatibility"
textures/vram_compression/import_etc2_astc=true
G
python3 - "$g/export_presets.cfg" "$p/export_presets.cfg" <<'P'
import re, sys
s = open(sys.argv[1]).read()
n = re.search(r'\[preset\.(\d+)\]\s+name="iPhone"', s).group(1)
a = s.index('[preset.%s]' % n); b = s.find('[preset.%d]' % (int(n) + 1))
t = s[a:b if b > 0 else None].replace('preset.' + n, 'preset.0')
t = re.sub(r'export_filter=.*', 'export_filter="all_resources"', t)
t = re.sub(r'export_files=.*\n', '', t); t = re.sub(r'(in|ex)clude_filter=".*"', r'\1clude_filter=""', t)
t = re.sub(r'custom_features=.*', 'custom_features=""', t)
open(sys.argv[2], 'w').write(t)
P
bash "$here/build.sh" "$p"
cd "$p"
"$GODOT" --headless --path . --import > "$out/import.log" 2>&1 || true
"$GODOT" --headless --path . --export-release "iPhone" build/HaldenFlats.ipa 2>&1 | tail -20
cd build; ls; grep -n "notes_share" HaldenFlats/dummy.cpp HaldenFlats.xcodeproj/project.pbxproj | head
xcodebuild -project HaldenFlats.xcodeproj -target HaldenFlats -configuration Release -sdk iphonesimulator \
  ARCHS=x86_64 ONLY_ACTIVE_ARCH=NO EXCLUDED_ARCHS="" CODE_SIGNING_ALLOWED=NO SYMROOT="$PWD/simb" build | tail -8
app=$(find simb -name '*.app' -maxdepth 3 | head -1)
id=$(xcrun simctl list devices available -j | python3 -c "
import json,re,sys
m={k:[x for x in v if x['name'].startswith('iPhone')] for k,v in json.load(sys.stdin)['devices'].items() if 'iOS' in k}
k=sorted((k for k in m if m[k]),key=lambda k:[int(n) for n in re.findall(r'\d+',k.split('iOS')[-1])])[0]
p=[x for x in m[k] if x['name'].endswith('Pro')] or m[k]
print(p[-1]['udid']); print(k.split('.')[-1],p[-1]['name'],file=sys.stderr)")
xcrun simctl boot "$id"; xcrun simctl bootstatus "$id" -b | tail -1
xcrun simctl install "$id" "$app"
xcrun simctl launch --stdout="$out/app.log" --stderr="$out/app.err.log" "$id" com.haldenflats.game --verbose
for t in $(seq 6 6 96); do sleep 6; xcrun simctl io "$id" screenshot "$out/notes_$(printf %02d $t).png" 2>/dev/null || true; done
d=$(xcrun simctl get_app_container "$id" com.haldenflats.game data)
find "$d/Documents" -type f | sed "s|$d||" | head -30
cp "$d"/Documents/logs/godot.log "$out/godot.log" || true
cp "$d"/Documents/outbox/*.pdf "$out/notes.pdf" || true
xcrun simctl spawn "$id" log show --last 4m --style compact --predicate 'process == "HaldenFlats"' 2>/dev/null | grep "notes:" > "$out/sys.log" || true
grep -E "window|keyboard|kept|sending|ERROR" "$out/godot.log" | head -60
