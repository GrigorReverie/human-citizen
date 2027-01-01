#!/usr/bin/env python3
"""Readies a copy of the game for Apple's Metal (Godot's Mobile renderer), just before the iPhone app is built from it. The
game's own files are written for OpenGL, the only thing a browser has, and stay that way; whoever adds a drawing program
writes it as always. The copy can still be drawn with OpenGL too (pixel/app_graphics.gd, the way back).
    python3 make.py GAME_DIR          (changes the files there: never run it on the game itself and commit)

What differs between the two, and what is done about it:
- OpenGL puts a drawing program's colours on the screen as they are; the Mobile renderer takes them for linear light and
  brightens them. A colour table in the picture's last step undoes that (pixel/metal_look.gd), so mixing happens in the same
  space as before and no program needs a change. Colours marked source_color would be converted twice: the mark goes.
- It keeps half the brightness in its picture, so what multiplies the picture (blend_mul) has to be doubled.
- Depth runs 1 (near) .. 0 (far) instead of -1 .. 1: a pass over the whole picture lies at 0.5 instead of 0.
- Plain materials' colours go through MetalLook.col().
In the game itself, behind a check: the height pictures (height_field.gd, ship_shadow.gd, *_height.gdshader), DEPTH_K in
piece_body. And one thing to keep to there: a local variable in a shared .gdshaderinc may not have the name of a setting
(uniform) of a program that takes it in (k, at): Godot mixes them up there."""
import glob, os, re, sys

os.chdir(sys.argv[1])
if os.path.exists("pixel/build.txt") and "metal_ready=true" in open("project.godot", encoding="utf-8").read():
    sys.exit("make.py: this copy is ready already")
GL = "CURRENT_RENDERER == RENDERER_COMPATIBILITY"


def both(s, name, gl, metal):
    return re.sub(r"(shader_type spatial;[^\n]*\n)", lambda m: m[1] + "#if %s\n#define %s %s\n#else\n#define %s %s\n#endif\n" % (GL, name, gl, name, metal), s, count=1)


n = {"programs": 0, "blend_mul": 0, "whole picture": 0, "plain colours": 0}
for p in glob.glob("**/*.gdshader", recursive=True) + glob.glob("**/*.gdshaderinc", recursive=True):
    s = o = open(p, encoding="utf-8").read()
    if "shader_type canvas_item" in s:
        continue
    s = re.sub(r":\s*source_color\s*,", ":", s)
    s = re.sub(r":\s*source_color\s*(?=[=;])", "", s)
    s = re.sub(r",\s*source_color\b", "", s)
    s, w = re.subn(r"(POSITION = vec4\(VERTEX\.xy, )0\.0(, 1\.0\);)", r"\1FULL_Z\2", s)
    if w:
        n["whole picture"] += 1
        s = both(s, "FULL_Z", "0.0", "0.5")
    if re.search(r"render_mode[^;]*\bblend_mul\b", s):
        n["blend_mul"] += 1
        f = s.index("void fragment()")
        e = re.compile(r"^}", re.M).search(s, f).start()
        s = s[:f] + re.sub(r"\breturn;", "{ ALBEDO *= MUL_K; return; }", s[f:e]) + "\tALBEDO *= MUL_K;\n" + s[e:]
        s = both(s, "MUL_K", "1.0", "2.0")
    if s != o:
        n["programs"] += 1
        open(p, "w", encoding="utf-8").write(s)

for p in glob.glob("**/*.gd", recursive=True):
    if p.startswith(("tests/", "tools/")) or p == "pixel/metal_look.gd":
        continue
    s = open(p, encoding="utf-8").read()
    s, c = re.subn(r"(\b(?:albedo_color|emission) = )(?!=)([^;#\n]+?)(\s*(?:#.*)?)$", r"\1MetalLook.col(\2)\3", s, flags=re.M)
    if c:
        n["plain colours"] += c
        open(p, "w", encoding="utf-8").write(s)

p = "project.godot"
s = open(p, encoding="utf-8").read()
for a, b in [("[application]\n", "[application]\n\nconfig/project_settings_override=\"user://graphics.cfg\"\nconfig/metal_ready=true\n"),
             ("renderer/rendering_method.mobile=\"gl_compatibility\"", "renderer/rendering_method.mobile=\"mobile\"")]:
    if s.count(a) != 1:
        sys.exit("make.py: project.godot no longer has: " + a)
    s = s.replace(a, b)
open(p, "w", encoding="utf-8").write(s)
print("ready for Metal:", ", ".join("%s %d" % (k, n[k]) for k in n))
if min(n.values()) == 0:
    sys.exit("make.py: nothing found to change for one of these: has the game been written another way?")
