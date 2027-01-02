#!/usr/bin/env python3
"""The regular health check of Version 3 (Grigor 12-31: "I want you to monitor the code").

Runs every Version 3 test on a cloud computer, a few at a time, without drawing what nobody looks at, and writes down
which passed, which failed, which hung, and every script error the game printed on the way, also in tests that passed.
Undrawn, a game second takes a tenth of a second, so what waits for a finger held for a real half second fails: what
fails is run again at the pace of a real clock, still undrawn, and what fails then a last time drawn.
Tests that judge the picture itself (SEEN) are only run drawn.
"passes" = in one of those three. Work on a copy of the game while it runs (--game), or a half-made change fails tests.

  python3 tools/health_check.py [--out /tmp/health.json] [--before old.json] [--jobs 4] [--limit 240] [name ...]

name = part of a test's file name, or all of it; none = all. --before compares with an earlier report: newly broken, mended.
How a test wants to be started is read from the "xvfb-run ... -- a=b mode=x|y" line in its own header; x|y = two runs.
Every run has a home folder of its own, so saved games never meet. The exit code of Godot says nothing here (it aborts
on the way out after a good run), so a run counts by what it printed."""
import argparse, concurrent.futures, glob, json, os, re, shutil, subprocess, sys, tempfile, time

GAME = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GODOT = os.environ.get("GODOT", "godot")
OURS = re.compile(r"PlaySave|pixel_valley\.tscn|res://pixel/")
SLOW = {"play_job_run_test": 3, "v3_job_book_test": 2, "v3_road_drive_test": 3, "v3_storm_test": 2, "v3_rain_test": 2, "play_save_test": 2}      # times the limit
# they judge the picture itself: undrawn it is all black, and a black picture passed v3_sun_fade_test for days
SEEN = ["app_notes_test", "feet_ground_test", "sights_test", "v3_globe_flight_test", "v3_globe_height_test", "v3_lamp_memory_test",
        "v3_mover_flicker_test", "v3_ship_ramp_test", "v3_ship_slope_test", "v3_sun_fade_test", "v3_wide_fade_test"]
# (nothing to do with the game: no sound card here)
QUIET = re.compile(r"ERR_CANT_OPEN|status < 0|audio|ALSA", re.I)


def runs_of(path):
    """[(label, resolution, [user args])]"""
    src = open(path, encoding="utf-8").read()
    head = "\n".join(l for l in src.split("\n")[:40] if l.startswith("##"))
    size = re.search(r"--resolution (\d+x\d+)", head)
    size = size.group(1) if size else "393x852"
    args = []
    m = re.search(r"_test\.gd[^\S\n]*(?:\n##)?[^\S\n]*-- ([^\[\n(]*)", head)
    if m:
        args = [a for a in m.group(1).split() if re.match(r"^\w+=[\w.|,:-]+$", a) and not re.match(r"(shots?|out)=", a)]
    sets = [[]]
    for a in args:
        k, v = a.split("=", 1)
        sets = [s + ["%s=%s" % (k, one)] for s in sets for one in v.split("|")]
    name = os.path.basename(path)[:-3]
    split = [a.split("=")[0] for a in args if "|" in a]
    return [(name + "".join(" " + a for a in s if a.split("=")[0] in split), size, s) for s in sets]


FAST, CLOCK, DRAWN = 0, 1, 2


def run(job, limit, how):
    label, size, args = job
    home = tempfile.mkdtemp(prefix="hc_")
    env = dict(os.environ, XDG_DATA_HOME=home + "/data", XDG_CONFIG_HOME=home + "/config")
    cmd = ["xvfb-run", "-a", "-s", "-screen 0 2600x2600x24", GODOT, "--rendering-driver", "opengl3", "--audio-driver", "Dummy",
           "--resolution", size, "--path", GAME]
    fps = re.search(r"--fixed-fps (\d+)", open(GAME + "/tests/%s.gd" % label.split()[0], encoding="utf-8").read())
    # (with --fixed-fps Godot never waits between frames, whatever --max-fps says)
    cmd += ["--max-fps", "30"] if how == CLOCK else ["--fixed-fps", fps[1] if fps else "30"]
    if how != DRAWN:
        cmd.append("--disable-render-loop")
    cmd += ["-s", "res://tests/%s.gd" % label.split()[0], "--"] + args
    if how == FAST and label.split()[0] == "play_job_run_test":          # the longest: four times quicker without a screen
        cmd = [GODOT, "--headless"] + cmd[cmd.index("--resolution"):]
    t = time.time()
    hung = False
    limit *= SLOW.get(label.split()[0], 1)
    log = open(home + "/log", "w+", encoding="utf-8", errors="replace")
    p = subprocess.Popen(cmd, stdout=log, stderr=subprocess.STDOUT, env=env, start_new_session=True)
    try:
        p.wait(limit)
    except subprocess.TimeoutExpired:
        hung = True
        os.killpg(p.pid, 15)
        try:
            p.wait(10)
        except subprocess.TimeoutExpired:
            os.killpg(p.pid, 9)
    log.seek(0)
    txt = re.sub(r"\x1b\[[0-9;]*m", "", log.read())
    log.close()
    shutil.rmtree(home, ignore_errors=True)
    lines = txt.split("\n")
    bad = [l.strip()[:220] for l in lines if re.match(r"\s*(FAIL|BAD)\b", l)]
    good = sum(1 for l in lines if re.match(r"\s*(PASS|ok|OK)\b", l))
    errs = {}
    for i, l in enumerate(lines):
        if re.match(r"(SCRIPT ERROR|USER ERROR|ERROR|SHADER ERROR)", l) and not QUIET.search(l + (lines[i + 1] if i + 1 < len(lines) else "")):
            at = lines[i + 1].strip() if i + 1 < len(lines) else ""
            at = re.sub(r"^at: ", "", at)
            k = (l[:200] + " @ " + at[:140])
            errs[k] = errs.get(k, 0) + 1
    state = "hangs" if hung else ("fails" if bad else ("passes" if good else "says nothing"))
    return {"test": label, "state": state, "good": good, "bad": bad[:12], "errors": errs, "secs": round(time.time() - t),
            "tail": [] if state == "passes" else [l[:200] for l in lines if l.strip()][-6:]}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("names", nargs="*")
    ap.add_argument("--out", default="/tmp/health.json")
    ap.add_argument("--before")
    ap.add_argument("--jobs", type=int, default=4)
    ap.add_argument("--limit", type=int, default=240)
    ap.add_argument("--once", action="store_true", help="don't run what fails a second time")
    ap.add_argument("--game", help="the folder of the game to check (default: the one this stands in)")
    a = ap.parse_args()
    global GAME
    GAME = os.path.abspath(a.game or GAME)
    jobs = []
    for p in sorted(glob.glob(GAME + "/tests/*_test.gd")):
        if OURS.search(open(p, encoding="utf-8").read()) and (not a.names or any(n in p for n in a.names)):
            jobs += runs_of(p)
    # classes and pictures that came with a merge are unknown until the project has been imported: every test would fail
    subprocess.run([GODOT, "--headless", "--import", "--path", GAME], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=1800)
    print("%d runs" % len(jobs), flush=True)
    res = {}

    def save():
        json.dump(res, open(a.out, "w"), indent=1)

    seen = [j for j in jobs if j[0].split()[0] in SEEN]
    todo = [j for j in jobs if j not in seen]
    for how, at_once, limit in [(FAST, a.jobs, a.limit), (CLOCK, a.jobs, a.limit * 2), (DRAWN, max(1, a.jobs // 2), a.limit * 3)]:
        if how == DRAWN:
            todo = (todo if not a.once else []) + seen
        if not todo or (a.once and how == CLOCK):
            continue
        print("-- %s: %d" % (["fast, undrawn", "real clock, undrawn", "drawn"][how], len(todo)), flush=True)
        with concurrent.futures.ThreadPoolExecutor(at_once) as ex:
            for f in concurrent.futures.as_completed([ex.submit(run, j, limit, how) for j in todo]):
                r = f.result()
                was = res.get(r["test"])
                if was:
                    r["earlier"] = was.get("earlier", []) + [was["bad"] or [was["state"]]]
                res[r["test"]] = r
                print("%-12s %4d s  %s%s  %s" % (r["state"], r["secs"], r["test"], "  (%d script errors)" % len(r["errors"]) if r["errors"] else "",
                        "; ".join(r["bad"])[:180]), flush=True)
                save()
        todo = [j for j in todo if res[j[0]]["state"] not in ("passes", "says nothing")]     # (says nothing: it only measures)
    n = {}
    for r in res.values():
        n[r["state"]] = n.get(r["state"], 0) + 1
    print("SUM", n)
    errs = {}
    for r in res.values():
        for k in r["errors"]:
            errs.setdefault(k, []).append(r["test"])
    for k, v in sorted(errs.items(), key=lambda e: -len(e[1])):
        print("ERR in %d: %s  (%s)" % (len(v), k, ", ".join(v[:3])))
    if a.before:
        old = json.load(open(a.before))
        ok = ("passes", "says nothing")
        for t, r in res.items():
            was = old.get(t, {}).get("state")
            if was in ok and r["state"] not in ok:
                print("NEWLY BROKEN", t, r["bad"][:3])
            elif was and was not in ok and r["state"] in ok:
                print("MENDED", t)


if __name__ == "__main__":
    main()
