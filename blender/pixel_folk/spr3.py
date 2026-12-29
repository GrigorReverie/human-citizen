# like spr2 but one set-up per pose: the eight views share the evaluated person (persistent data), so a frame costs a fraction
_src = open(os.environ.get('CREWSPR', '/mnt/project-files/human-citizen/pixel-pivot/crew-looks/crewspr.py')).read().split('# ---------------- spr.py')[1]
_src = _src.replace("NAME", "w")
bind(p); relink(p)
rig = p.rig; moves = os.environ['SPR'].split('+'); dirs = [int(d) for d in os.environ['DIRS'].split(',')]; spp = int(os.environ.get('SPP', '16')); outdir = os.path.join(OUT, w)
a = _src.index("for mv in moves:\n    set_res(mv)"); b = _src.index("json.dump(dict(cams=info")
exec(_src[:a])
s.render.use_persistent_data = True
if os.environ.get('LINES', '0') == '0': s.render.use_freestyle = False          # 3 of every 3.6 s; the packer draws the lines itself (lines.py)
for d in dirs: info[str(d)] = place(d*22.5)
for mv in moves:
    set_res(mv); R = rng[mv]
    for i, t in enumerate(PLAN[mv]):
        f = R['start'] + t; done = True
        for d in dirs:
            fn = os.path.join(outdir, f'{mv}_{d:02d}_{i:02d}.exr')
            if os.path.exists(fn) and os.path.getsize(fn) > 1000: continue
            if done: s.frame_set(int(math.floor(f)), subframe=f - math.floor(f)); done = False
            t0 = time.time(); place(d*22.5); s.render.filepath = fn; bpy.ops.render.render(write_still=True)
            print('RENDERED', mv, d, i, round(time.time() - t0, 1), flush=True)
exec(_src[b:].replace("'_'.join(moves)", "moves[0]"))
