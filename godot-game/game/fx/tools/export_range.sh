#!/bin/bash
# Builds the web pack of the special effects range (web/fx.pck, opened by web/fx.html).
# The range is its own scene, so the game's main scene and web/index.pck are left alone:
# the project is copied, the copy's main scene is switched to the range, and only the pack is exported.
#   GODOT=/path/to/Godot_v4.7.2 ./export_range.sh
set -e
here="$(cd "$(dirname "$0")" && pwd)"
game="$(cd "$here/../.." && pwd)"
tmp="$(mktemp -d)"
cp -r "$game/." "$tmp/"
sed -i 's#^run/main_scene=.*#run/main_scene="res://fx/lab/fx_lab.tscn"#' "$tmp/project.godot"
# the range needs neither the places (Halden), the ship's interior picture nor the tests: keeps the pack small
sed -i '0,/^exclude_filter=.*/s##exclude_filter="tests/*, fx/tests/*, places/*, ships/brask/interior/*"#' "$tmp/export_presets.cfg"
"${GODOT:-godot}" --headless --path "$tmp" --export-pack "Web" "$game/../web/fx.pck"
rm -rf "$tmp"
ls -la "$game/../web/fx.pck"
