#!/usr/bin/env python3
"""Turns a copy of the game into the graphics trial (01-01): the same game, drawn either with today's OpenGL or with Godot's
Mobile renderer, which is Metal on an iPhone. Nothing of this is in the game itself: the game's files are changed only in the
copy that the trial is built from.   python3 make.py GAME_DIR

What differs between the two, and what is done about it:
- OpenGL puts a drawing program's colours on the screen as they are; the Mobile renderer takes them for linear light and
  brightens them. A colour table in the picture's last step undoes that (metal_look.gd), so mixing happens in the same space as
  today and no program needs a change. Colours marked source_color would be converted twice: the mark goes.
- The height pictures hold numbers, not colours: drawn into 16-bit floats, where nothing is converted.
- Depth runs 1 (near) .. 0 (far) instead of -1 .. 1.
- Godot takes a local variable for a setting of the same name there (k, at): those locals get names of their own."""
import glob, os, re, shutil, sys

here = os.path.dirname(os.path.abspath(__file__))
os.chdir(sys.argv[1])


def edit(p, *pairs):
    s = open(p, encoding="utf-8").read()
    for a, b in pairs:
        if a not in s:
            sys.exit("make.py: %s no longer has: %s" % (p, a))
        s = s.replace(a, b)
    open(p, "w", encoding="utf-8").write(s)


GL = "CURRENT_RENDERER == RENDERER_COMPATIBILITY"
for p in glob.glob("**/*.gdshader", recursive=True) + glob.glob("**/*.gdshaderinc", recursive=True):
    s = o = open(p, encoding="utf-8").read()
    if "shader_type canvas_item" not in s:
        s = re.sub(r":\s*source_color\s*,", ":", s)
        s = re.sub(r":\s*source_color\s*(?=[=;])", "", s)
        # a pass over the whole picture lay in the middle of the depth range
        s = re.sub(r"(POSITION = vec4\(VERTEX\.xy, )0\.0(, 1\.0\);)", r"\1(%s ? 0.0 : 0.5)\2" % "OUTPUT_IS_GL", s)
        # the Mobile renderer keeps half the brightness in its picture, so what multiplies the picture would halve it again
        if "blend_mul" in s:
            f = s.index("void fragment()")
            e = re.compile(r"^}", re.M).search(s, f).start()
            s = s[:f] + re.sub(r"\breturn;", "{ ALBEDO *= MUL_K; return; }", s[f:e]) + "\tALBEDO *= MUL_K;\n" + s[e:]
            s = re.sub(r"(shader_type spatial;[^\n]*\n)", r"\1#if %s\n#define MUL_K 1.0\n#else\n#define MUL_K 2.0\n#endif\n" % GL, s, count=1)
        if "OUTPUT_IS_GL" in s:
            s = re.sub(r"(shader_type spatial;[^\n]*\n)", r"\1#if %s\n#define OUTPUT_IS_GL true\n#else\n#define OUTPUT_IS_GL false\n#endif\n" % GL, s, count=1)
    if s != o:
        open(p, "w", encoding="utf-8").write(s)

# the height pictures keep OpenGL's small loss in the low numbers: the shadows are tuned to it, and the two pictures stay alike
for p in ["pixel/ground_height.gdshader", "pixel/ship_height.gdshader", "shaders/height_pass.gdshader"]:
    edit(p, ("\tALBEDO = out_srgb > 0.5 ? to_lin(c) : c;\n", """\tALBEDO = c;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	c = c * (c * (c * 0.305306011 + 0.682171111) + 0.012522878);
	ALBEDO = floor(max(1.055 * pow(c, vec3(0.416666667)) - 0.055, vec3(0.0)) * 255.0 + 0.5) / 255.0;
#endif
"""))
edit("pixel/piece_body.gdshaderinc", ("#define DEPTH_K 0.5", "#if %s\n#define DEPTH_K 0.5\n#else\n#define DEPTH_K 1.0\n#endif" % GL))
s = open("shaders/light_common.gdshaderinc", encoding="utf-8").read()
a = s.index("for (int k = 0; k < 8; k++) {")
b = s.index("occ = smoothstep(0.0, 1.0, got", a)
s = s[:a] + re.sub(r"\bk\b", "ray_i", s[a:b]) + s[b:]
open("shaders/light_common.gdshaderinc", "w", encoding="utf-8").write(s)
p = "pixel/planet/sights.gdshaderinc"
s = open(p, encoding="utf-8").read()
open(p, "w", encoding="utf-8").write(re.sub(r"(?<![\w.])at\b(?=[\s,;)+])", "sg_cell_at", re.sub(r"//.*", "", s)))

for p in glob.glob("pixel/**/*.gd", recursive=True) + ["scripts/body.gd"]:
    s = o = open(p, encoding="utf-8").read()
    s = re.sub(r"(\balbedo_color = )(.+)$", r"\1MetalLook.col(\2)", s, flags=re.M)
    if s != o:
        open(p, "w", encoding="utf-8").write(s)

shutil.copy(os.path.join(here, "metal_look.gd"), "pixel/metal_look.gd")
edit("pixel/valley_main.gd", ("\t_env.tonemap_mode = Environment.TONE_MAPPER_LINEAR\n", "\t_env.tonemap_mode = Environment.TONE_MAPPER_LINEAR\n\tMetalLook.fit(_env)\n"))
edit("scripts/height_field.gd", ("\tvp.positional_shadow_atlas_size = 0\n", "\tvp.positional_shadow_atlas_size = 0\n\tvp.use_hdr_2d = MetalLook.on()\n"))
edit("scripts/ship_shadow.gd", ("\t\tvp.positional_shadow_atlas_size = 0\n", "\t\tvp.positional_shadow_atlas_size = 0\n\t\tvp.use_hdr_2d = MetalLook.on() and i == 0\n"))
shutil.copy(os.path.join(here, "metal_trial.gd"), "pixel/metal_trial.gd")
edit("pixel/feedback.gd", ("\tAppStart.shown()\n", "\tAppStart.shown()\n\tMetalTrial.begin(main)\n"))
edit("pixel/app_start.gd", ("static func begin() -> void:\n", "static func begin() -> void:\n\tMetalTrial.guard()\n"))
edit("pixel/valley_main.gd", ("\tCityStreet.opts_for(opts)\n", "\topts.merge(MetalTrial.START)\n\tCityStreet.opts_for(opts)\n"))
# the choice between the two, read by the engine before it starts to draw
edit("project.godot", ("[application]\n", "[application]\n\nconfig/project_settings_override=\"user://graphics.cfg\"\n"))
shutil.copy(os.path.join(here, "metal_shot.gd"), "tests/metal_shot.gd")
print("graphics trial: ready")
