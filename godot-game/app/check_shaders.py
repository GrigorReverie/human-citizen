#!/usr/bin/env python3
"""What an iPhone takes in one drawing program, counted before the app is built: 16 handed-on values (varyings, Godot refuses
more there; the cloud's graphics take 32 and never complain). Apple's own limit is tighter: 15 in all, and the engine hands on
some itself. On 01-01 it took programs with 13 of ours and refused them with 14, so 13 it is. The pictures, 16 at most, are checked by the "GL check" run. Code behind #ifdef counts too, so a program can
read a little higher than it is.  python3 check_shaders.py GAME_DIR"""
import glob, os, re, sys

os.chdir(sys.argv[1])


def whole(p, seen):
    if p in seen or not os.path.exists(p):
        return ""
    seen.add(p)
    out = ""
    for l in open(p, encoding="utf-8"):
        m = re.match(r'\s*#include\s+"(?:res://)?([^"]+)"', l)
        if m:
            out += whole(m[1] if os.path.exists(m[1]) else os.path.join(os.path.dirname(p), m[1]), seen)
        else:
            out += re.sub(r"//.*", "", l)
    return out


bad = 0
top = (0, "")
for p in sorted(glob.glob("**/*.gdshader", recursive=True)):
    s = whole(p, set())
    v = 0
    for n in re.findall(r"^\s*varying\s+[^;]*?(\[\s*\d+\s*\])?\s*;", s, re.M):
        v += int(n.strip("[] ")) if n else 1
    top = max(top, (v, p))
    if v > 13:
        bad += 1
        print("TOO MANY handed-on values for an iPhone: %s has %d, keep to 13" % (p, v))
print("most handed-on values: %d in %s" % top)
sys.exit(1 if bad else 0)
