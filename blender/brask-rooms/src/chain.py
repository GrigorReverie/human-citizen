"""Run steps one after another (the job runner starts jobs side by side). blender -b -P chain.py -- <wait.done|-> <steps.json>
steps.json: list of [script, arg, arg, ...]; each runs as its own background blender with --factory-startup."""
import sys, os, json, time, subprocess
import bpy
argv = sys.argv[sys.argv.index('--') + 1:]
wait, steps = argv[0], json.load(open(argv[1]))
t0 = time.time()
while wait != '-' and not os.path.exists(wait) and time.time() - t0 < 4 * 3600:
    time.sleep(20)
print('CHAIN start after', int(time.time() - t0), 's', flush=True)
for st in steps:
    cmd = [bpy.app.binary_path, '-b', '--factory-startup', '-P', st[0], '--'] + st[1:]
    print('CHAIN RUN', ' '.join(cmd), flush=True)
    r = subprocess.run(cmd, capture_output=True, text=True)
    print((r.stdout or '')[-3000:], (r.stderr or '')[-1500:], flush=True)
    print('CHAIN STEP DONE', st[0], r.returncode, flush=True)
print('CHAIN DONE', flush=True)
