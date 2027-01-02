# the skeleton the game uses: 45 of the body's 163 bones. Everything else hangs on its nearest kept neighbour
KEEP = ['root', 'pelvis.L', 'pelvis.R'] + [b + s for s in ('.L', '.R') for b in ('upperleg01', 'upperleg02', 'lowerleg01', 'lowerleg02', 'foot', 'toe2-1')] \
     + ['spine05', 'spine04', 'spine03', 'spine02', 'spine01'] + [b + s for s in ('.L', '.R') for b in ('clavicle', 'shoulder01', 'upperarm01', 'upperarm02', 'lowerarm01', 'lowerarm02', 'wrist', 'finger1-1', 'finger1-2', 'finger3-1', 'finger3-2')] \
     + ['neck01', 'neck02', 'neck03', 'head', 'jaw']
def kept(rig):
    """every bone -> the kept bone that carries it, and each kept bone's kept parent"""
    KS = set(KEEP); to = {}
    for b in rig.data.bones:
        n = b.name; s = n[-2:]
        if n in KS: to[n] = n; continue
        if n.startswith('toe'): to[n] = 'toe2-1' + s; continue
        if n.startswith('finger1'): to[n] = 'finger1-2' + s; continue
        if n.startswith('finger'): to[n] = ('finger3-1' if n[8] == '1' else 'finger3-2') + s; continue
        q = b
        while q and q.name not in KS: q = q.parent
        to[n] = q.name if q else 'root'
    par = {}
    for n in KEEP:
        q = rig.data.bones[n].parent
        while q and q.name not in KS: q = q.parent
        par[n] = q.name if q else None
    order = []
    def go(n):
        order.append(n)
        for m in KEEP:
            if par[m] == n: go(m)
    for n in KEEP:
        if par[n] is None: go(n)
    return to, par, order
