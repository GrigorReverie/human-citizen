#!/usr/bin/env python3
"""Finds local variables in drawing code that have the name of a setting (uniform) of the program, or of another program that takes
the same shared file in. In a browser that is fine; Godot's other renderers, Metal's among them, read the setting where the
local is meant, mostly without an error (4.7.1, shader_compiler.cpp; parameters are safe).   python3 check_names.py GAME_DIR"""
import glob, os, re, sys

os.chdir(sys.argv[1])
TYPE = r"(?:bool|int|uint|float|[iub]?vec[234]|mat[234])"


def whole(p, seen, out):
    if p in seen or not os.path.exists(p):
        return
    seen.add(p)
    for i, l in enumerate(open(p, encoding="utf-8"), 1):
        m = re.match(r'\s*#include\s+"(?:res://)?([^"]+)"', l)
        if m:
            whole(m[1] if os.path.exists(m[1]) else os.path.join(os.path.dirname(p), m[1]), seen, out)
        else:
            out.append((p, i, re.sub(r"//.*", "", l)))


def names(l):
    """the variables that a line declares inside a function"""
    for m in re.finditer(r"(?:^|[{;(])\s*(?:const\s+)?%s\s+(?=\w+\s*[=;,\[])" % TYPE, l):
        deep, word, want = 0, "", True
        for c in l[m.end():] + ";":
            if want and re.match(r"\w", c):
                word += c
                continue
            if want and word:
                yield word
                word, want = "", False
            deep += (c in "([{") - (c in ")]}")
            if deep < 0 or (c == ";" and deep == 0):
                break
            if c == "," and deep == 0:
                want = True


bad = {}
for p in sorted(glob.glob("**/*.gdshader", recursive=True)):
    L = []
    whole(p, set(), L)
    at, sets, depth = {}, set(), 0
    for f, i, l in L:
        u = re.match(r"\s*(?:global\s+|instance\s+)?uniform\s+(?:(?:low|medium|high)p\s+)?\w+\s+(\w+)", l)
        if u and depth == 0:
            sets.add(u[1])
            continue
        body = l if depth else l[l.index("{"):] if "{" in l else ""
        for n in names(body):
            at.setdefault(n, set()).add("%s:%d" % (f, i))
        depth += l.count("{") - l.count("}")
    for n in sets & set(at):
        for w in at[n]:
            bad.setdefault((w, n), set()).add(p)
for (w, n), ps in sorted(bad.items()):
    print("RENAME THIS LOCAL: %s  '%s' is also a setting of %s" % (w, n, ", ".join(sorted(ps))))
sys.exit(1 if bad else 0)
