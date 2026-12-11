# round 10 painted frames -> page/img/r10_<kind>.mp4 (forward, 2 s hold, reverse = take-off, 1 s hold) + poster
import glob, os, sys, subprocess, shutil
from PIL import Image
IMG = "/home/user/brask/page/img"; SRC = "/home/user/brask/out4"
for kind in sys.argv[1:] or ["ship", "stern"]:
    fs = sorted(f for f in glob.glob(f"{SRC}/rt_{kind}/*.png"))
    if len(fs) < 372: print(kind, "incomplete", len(fs)); continue
    tmp = f"/tmp/enc10_{kind}"; shutil.rmtree(tmp, ignore_errors=True); os.makedirs(tmp)
    seq = fs + [fs[-1]] * 24 + fs[::-1] + [fs[0]] * 12; cache = {}
    for i, f in enumerate(seq):
        if f not in cache:
            p = f"{tmp}/src_{os.path.basename(f)[:-4]}.jpg"; Image.open(f).convert("RGB").save(p, quality=95); cache[f] = p
        os.symlink(cache[f], f"{tmp}/{i:05d}.jpg")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-framerate", "12", "-i", f"{tmp}/%05d.jpg", "-c:v", "libx264", "-crf", "23",
                    "-preset", "slow", "-pix_fmt", "yuv420p", "-movflags", "+faststart", "-vf", "scale=trunc(iw/2)*2:trunc(ih/2)*2",
                    f"{IMG}/r10_{kind}.mp4"], check=True)
    Image.open(cache[fs[-1]]).save(f"{IMG}/r10_{kind}_poster.jpg", quality=84)
    print(kind, len(seq), os.path.getsize(f"{IMG}/r10_{kind}.mp4"))
