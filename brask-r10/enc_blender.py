# Encode a frame folder into an H.264 MP4 with Blender's own FFmpeg (no external tools).
import os as _o, sys as _s
_p = _o.path.join(_o.path.dirname(_o.path.abspath(__file__)), "pylib")
if _o.path.isdir(_p): _s.path.append(_p)
# blender -b -P enc_blender.py -- <frames_dir> <out.mp4> [fps]   (forward, hold 2 s, reverse = take-off, hold 1 s)
import bpy, sys, os, glob
a = sys.argv[sys.argv.index("--") + 1:]
src, out = os.path.abspath(a[0]), os.path.abspath(a[1]);   # relative paths do not resolve in background mode
 fps = int(a[2]) if len(a) > 2 else 12
fs = sorted(glob.glob(os.path.join(src, "*.png")))
seq = fs + [fs[-1]] * (2 * fps) + fs[::-1] + [fs[0]] * fps
bpy.ops.wm.read_homefile(use_empty=True)
sc = bpy.context.scene
from PIL import Image  # noqa (only to read the size if available)
w, h = Image.open(fs[0]).size if True else (1000, 708)
sc.render.resolution_x, sc.render.resolution_y = w - w % 2, h - h % 2; sc.render.resolution_percentage = 100
sc.render.fps = fps; sc.frame_start = 1; sc.frame_end = len(seq)
se = sc.sequence_editor_create()
strips = se.strips if hasattr(se, "strips") else se.sequences   # empty strips is falsy, .sequences gone in 5.3
for i, f in enumerate(seq):
    st = strips.new_image(name=f"f{i}", filepath=f, channel=1, frame_start=i + 1)
    st.frame_final_duration = 1
im = sc.render.image_settings
im.media_type = 'VIDEO'; im.file_format = 'FFMPEG'
ff = sc.render.ffmpeg; ff.format = 'MPEG4'; ff.codec = 'H264'; ff.constant_rate_factor = 'MEDIUM'; ff.ffmpeg_preset = 'GOOD'
sc.render.filepath = out
bpy.ops.render.render(animation=True)
print("encoded", out, len(seq), flush=True)
