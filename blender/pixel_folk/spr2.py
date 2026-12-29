# the captain's sprite passes for one dressed person: SPR="moves" DIRS="0,2" -> OUT/<name>/<move>_<dir>_<frame>.exr
_src = open(os.environ.get('CREWSPR', '/mnt/project-files/human-citizen/pixel-pivot/crew-looks/crewspr.py')).read().split('# ---------------- spr.py')[1]
_src = _src.replace("NAME", "w")
bind(p); relink(p)
rig = p.rig; moves = os.environ['SPR'].split('+'); dirs = [int(d) for d in os.environ['DIRS'].split(',')]; spp = int(os.environ.get('SPP', '16')); outdir = os.path.join(OUT, w)
exec(_src)
