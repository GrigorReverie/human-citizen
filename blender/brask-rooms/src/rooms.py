"""Upper deck rooms of the Brask (layout v3, ship metres, deck floor = z 0). Doors come from the v3 DOORS table.
sides: S starboard (far, y1), A aft (far, x0), P port (near, y0, knee cut), F forward (near, x1, knee cut). 'H' hull lining, 'F' flat.
items: wall items {n, side, at, off} or free items {n, x, y, rot}. n = kit module (kits 1-3) or props part."""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
V3 = None
for p in (os.path.join(HERE, 'v3'), '/mnt/project-files/human-citizen/brask-blueprint/v3'):
    if os.path.isfile(os.path.join(p, 'data.py')): V3 = p; break
sys.path.insert(0, V3)
import data as D

# HEADING 0 (2026-12-14): camera from aft-port, so far walls are S + F. Wall items and inserts that were
# designed for the old far aft wall move to the forward wall (same position along it); glass stays where it is.
HDG0 = True
FAR = 'SF' if HDG0 else 'SA'
SWAP = {'A': 'F', 'F': 'A'}
def to_hdg0(R):
    if not HDG0: return R
    for it in R.get('items', []):
        if it.get('side') in SWAP: it['side'] = SWAP[it['side']]
    R['inserts'] = [(SWAP.get(sd, sd) if 'window' not in mod else sd, pos, mod) for (sd, pos, mod) in R.get('inserts', [])]
    return R

SYSK = dict(Power='PWR', Coolant='CLN', Fuel='FUE', Hydraulics='HYD', Air='AIR', Data='DAT', Water='WTR')

def auto(R, deck='up'):
    """Doors, service panels, emergency lockers and fire points from the v3 tables, on this room's walls."""
    x0, x1, y0, y1 = R['x0'], R['x1'], R['y0'], R['y1']
    R.setdefault('doors', []); R.setdefault('inserts', []); R.setdefault('items', [])
    k = 0
    for (dk, x, y, ax, w, ty) in D.DOORS:
        if dk != deck: continue
        side = pos = None
        if ax == 'x' and y0 - .01 <= y <= y1 + .01:
            if abs(x - x0) < .05: side, pos = 'A', y
            elif abs(x - x1) < .05: side, pos = 'F', y
        if ax == 'y' and x0 - .01 <= x <= x1 + .01:
            if abs(y - y1) < .05: side, pos = 'S', x
            elif abs(y - y0) < .05: side, pos = 'P', x
        if side and side in R['sides']:
            ty = {'w': 'r' if w > 4 else 'w'}.get(ty, ty)
            R['doors'].append(dict(id='%s%d' % (side, k), side=side, pos=pos, type=ty, w=w)); k += 1
    def near_side(x, y, tol):
        best = None
        for side, d, pos in (('S', abs(y - y1), x), ('P', abs(y - y0), x), ('A', abs(x - x0), y), ('F', abs(x - x1), y)):
            if side in R['sides'] and d < tol and (best is None or d < best[1]): best = (side, d, pos)
        return best
    if R.get('auto_panels', True):
        for (dk, x, y, sysn, room) in D.PANELS:
            if dk == deck and room == R['id']:
                b = near_side(x, y, .5)
                if b: R['inserts'].append((b[0], b[2], R['sides'][b[0]] + '_svc_' + SYSK[sysn]))
    for (dk, x, y, wh) in D.EL:
        if R.get('no_el'): break
        if dk == deck and x0 <= x <= x1 and y0 <= y <= y1:
            b = near_side(x, y, .6)
            if b and b[0] in R.get('far', FAR): R['items'].append(dict(n='B_emlocker', side=b[0], at=b[2]))
    for (dk, x, y) in D.FS:
        if R.get('no_fs'): break
        if dk == deck and x0 <= x <= x1 and y0 <= y <= y1:
            b = near_side(x, y, .6)
            if b and b[0] in R.get('far', FAR): R['items'].append(dict(n='B_firepoint', side=b[0], at=b[2]))
    return R

def room(id, **k):
    r = [q for q in D.ROOMS if q['id'] == id][0]
    R = dict(id=id, title=r['n'], x0=r['x0'], x1=r['x1'], y0=r['y0'], y1=r['y1'], deck=r['deck'])
    R.update(k)
    return auto(to_hdg0(R), r['deck'])

ROOMS = {}
def add(R): ROOMS[R['id']] = R; return R

# ---------------------------------------------------------------- crew quarters: 3 two-bunk cabins + commons
add(room('crew', sides=dict(S='H', A='F', P='F', F='F'),
    parts=[(1.2, 2.6, 1.7, 2.6), (3.2, 2.6, 4.3, 2.6), (5.8, 2.6, 6.9, 2.6), (8.4, 2.6, 9.0, 2.6),
           (3.8, 2.65, 3.8, 6.3), (6.4, 2.65, 6.4, 6.3)],
    pdoors=[dict(id='c1', type='d', x=2.45, y=2.6, rot=0, dir=1), dict(id='c2', type='d', x=5.05, y=2.6, rot=0, dir=1),
            dict(id='c3', type='d', x=7.65, y=2.6, rot=0, dir=1)],
    inserts=[('S', 2.0, 'H_porthole'), ('S', 5.1, 'H_porthole'), ('S', 8.2, 'H_porthole'), ('A', -1.0, 'F_screen')],
    items=[dict(n='B_bunks2', side='S', at=1.95), dict(n='B_bunks2', side='S', at=4.55), dict(n='B_bunks2', side='S', at=7.15),
           dict(n='B_lockers', side='A', at=3.7), dict(n='B_lockers', x=3.8, y=3.7, rot=90), dict(n='B_lockers', x=6.4, y=3.7, rot=90),
           dict(n='charttable', x=5.1, y=-.2, rot=0), dict(n='bench', side='P', at=4.5, rot=0),
           dict(n='B_crewboard', side='A', at=-.4)]))

# ---------------------------------------------------------------- galley + mess (muster point)
add(room('galley', sides=dict(S='H', A='F', P='F', F='F'), no_el=True, no_fs=True,
    inserts=[('A', 4.3, 'F_screen'), ('S', -3.0, 'H_porthole'), ('S', -8.0, 'H_vent'), ('A', -.5, 'F_vent')],
    items=[dict(n='b_galley', side='S', at=-10.75), dict(n='b_galley', side='S', at=-9.35), dict(n='b_messtable', side='S', at=-6.0),
           dict(n='charttable', x=-7.95, y=1.9), dict(n='charttable', x=-6.05, y=1.9),
           dict(n='B_tankwall', side='A', at=1.0), dict(n='B_shelf', side='A', at=2.31), dict(n='B_crewboard', side='A', at=4.355),
           dict(n='B_lockers', side='A', at=5.535, sx=.97), dict(n='B_emlocker', side='A', at=-1.5), dict(n='B_firepoint', side='A', at=3.37),
           dict(n='B_lockers', side='S', at=-2.75)]))

# ---------------------------------------------------------------- med bay
add(room('med', sides=dict(S='H', A='F', P='F', F='F'), no_el=True, no_fs=True,
    inserts=[('S', -.4, 'H_porthole'), ('A', -1.3, 'F_screen')],
    items=[dict(n='medbed', side='S', at=-.4), dict(n='b_medlocker', side='A', at=2.6), dict(n='sink', side='A', at=3.9),
           dict(n='B_lockers', side='A', at=5.4), dict(n='firstaid', side='A', at=-.6), dict(n='B_emlocker', side='A', at=-1.55),
           dict(n='medkit', x=.2, y=5.0, z=.92)]))

# ---------------------------------------------------------------- captain's quarters: day cabin + sleeping cabin + head
add(room('cap', title="Captain's quarters", sides=dict(S='H', A='F', P='F', F='F'), no_el=True, no_fs=True,
    parts=[(9.0, 2.0, 10.15, 2.0), (11.65, 2.0, 14.0, 2.0), (12.3, 3.6, 14.0, 3.6), (12.3, 3.6, 12.3, 4.0)],
    pdoors=[dict(id='bed', type='d', x=10.9, y=2.0, rot=0, dir=1), dict(id='head', type='d', x=12.3, y=4.75, rot=90, dir=1)],
    inserts=[('A', -1.3, 'F_screen')],
    items=[dict(n='capdesk', side='A', at=-1.3), dict(n='charttable', x=12.4, y=.2), dict(n='safe', side='A', at=1.85),
           dict(n='capbed', side='S', at=10.35, off=.27, sx=.89), dict(n='B_lockers', side='A', at=3.0),
           dict(n='head', side='S', at=12.85, off=.08), dict(n='K_shower', x=13.92, y=4.2, rot=-90), dict(n='B_firepoint', side='A', at=.02)]))

# ---------------------------------------------------------------- lift lobby (top stop of the lift)
add(room('lobby', title='Lift lobby', sides=dict(S='H', A='F', P='H', F='F'), no_fs=True,
    inserts=[('S', 18.2, 'H_screen')],
    items=[dict(n='lift', x=16.5, y=0, tag='itemc'), dict(n='suitlocker', side='A', at=2.75), dict(n='suitlocker', side='A', at=4.05),
           dict(n='rescuesuit', side='A', at=-5.25), dict(n='bench', side='S', at=16.4), dict(n='B_firepoint', side='A', at=5.1),
           dict(n='helmethook', side='S', at=14.8), dict(n='helmethook', side='S', at=15.3)]))

for _it in ROOMS['lobby']['items']:
    if _it['n'] == 'B_emlocker' and abs(_it.get('at', 0) + 4.6) < .05: _it['at'] = -4.54
# ---------------------------------------------------------------- survey bay (big outer door on the port hull)
add(room('survey', title='Survey bay', sides=dict(S='F', A='F', P='H', F='F'), no_fs=True,
    doors=[dict(id='bay', side='P', pos=-5.5, type='b')],
    items=[dict(n='scanstation', side='A', at=-7.35), dict(n='dronerack', side='S', at=-5.6), dict(n='b_workbench', side='S', at=-3.3),
           dict(n='samplelocker', side='S', at=-.25, off=.33), dict(n='samplelocker', side='S', at=.5, off=.33),
           dict(n='B_firepoint', side='S', at=-7.75), dict(n='cradle', x=-8.4, y=-6.0, rot=90), dict(n='drone', x=-8.4, y=-6.0, z=1.0),
           dict(n='drone', x=-2.0, y=-7.2), dict(n='B_toolboard', side='A', at=-4.47)]))

# ---------------------------------------------------------------- washroom
add(room('wash', title='Washroom', sides=dict(S='F', A='F', P='H', F='F'),
    items=[dict(n='K_shower', side='A', at=-6.1), dict(n='K_shower', side='A', at=-5.12), dict(n='head', side='P', at=2.95, off=.08), dict(n='head', side='P', at=4.1, off=.08),
           dict(n='sink', side='S', at=1.9), dict(n='sink', side='S', at=4.4)]))

# ---------------------------------------------------------------- armoury
add(room('arms', title='Armoury', sides=dict(S='F', A='F', P='H', F='F'),
    items=[dict(n='weaponrack', side='A', at=-5.17, sx=.85), dict(n='B_lockers', side='S', at=9.75), dict(n='chargebench', side='P', at=8.4),
           dict(n='gearrack', side='P', at=8.4, z=0, off=0, tag='item', mirror=False) if False else dict(n='B_suitrack', side='S', at=7.15, sx=.85)]))

# ---------------------------------------------------------------- locker alcove (open to the corridor)
add(room('alcove', title='Locker alcove', sides=dict(A='F', P='H', F='F'), no_el=True, no_fs=True,
    items=[dict(n='B_lockers', side='A', at=-5.3, sx=.96), dict(n='B_lockers', side='A', at=-4.1, sx=.96), dict(n='B_lockers', side='F', at=-5.3, sx=.96),
           dict(n='B_lockers', side='F', at=-4.1, sx=.96), dict(n='B_emlocker', side='P', at=11.6), dict(n='B_firepoint', side='P', at=12.6)]))

# ---------------------------------------------------------------- mid-ship ladder trunk
add(room('trunkU', title='Ladder trunk', sides=dict(A='F', P='H', F='F'), no_el=True, no_fs=True,
    floors=[(5.0, -6.4, 6.4, -5.05)],
    items=[dict(n='D_ladder', x=5.7, y=-4.3, tag='well'), dict(n='B_shelf', side='A', at=-5.7)]))

# ---------------------------------------------------------------- upper corridor (pressure doors split it into sections)
add(room('corrU', title='Upper corridor', sides=dict(S='F', A='F', P='F', F='F'), gaps=[('P', 5.0, 6.4), ('P', 10.4, 14.0)],
    pdoors=[dict(id='pd1', type='p', x=1.2, y=-2.9, rot=90, dir=1), dict(id='pd2', type='p', x=9.0, y=-2.9, rot=90, dir=1)],
    lamps=[(-12 + 1.6 + 3.25 * i, -2.9) for i in range(8)], lampW=60))


# ================================================================ MAIN DECK (deck floor z 0 here; +3.0 m below the upper deck)
SV = lambda side, at, sysk, kind='F': (side, at, kind + '_svc_' + sysk)

# ---------------------------------------------------------------- cargo hold: double height aft of the forward gallery,
# catwalks along both sides at the upper level, ship stairs to the gallery, stern ladder, ramp aft
_hold = room('hold', title='Cargo hold', sides=dict(S='H', A='F', P='H', F='F'), auto_panels=False, no_el=True, no_fs=True,
    doors=[dict(id='crS', side='S', pos=-11.0, type='c'), dict(id='crP', side='P', pos=-11.0, type='c')],
    inserts=[SV('S', -20.0, 'HYD', 'H'), SV('S', -15.5, 'FUE', 'H'), SV('S', -8.0, 'PWR', 'H'), SV('A', -5.2, 'HYD')],
    upper=[('S', -23.4, -12.0, 'H', 3.0), ('A', -6.6, 6.6, 'F', 3.0)],
    upper_corners=[(-23.4, 6.6, 3.0)],
    floors=[(-23.4, -6.6, -4.5, 6.6)],   # catwalks + gallery live on the upper deck (room holdU) so they never hide the captain below
    lamps=[(x, y, z) for x in (-20.5, -15.5) for y in (-3.0, 3.0) for z in (5.2,)] + [(x, y) for x in (-10.0, -6.5) for y in (-3.5, 0.0, 3.5)],
    lampW=90,
    items=[dict(n='stairs', x=-15.75, y=-5.15, rot=180),   # against the port hull, foot aft at x -16.9, top at the landing grate x -14.6 (Grigor 2026-12-14: keep the hold floor clear)
           # cargo floor stays EMPTY: crates and loose gear only appear when the player loads them (Grigor 2026-12-14)
           dict(n='cargonet', side='S', at=-15.6),
           dict(n='B_emlocker', side='A', at=-5.85), dict(n='B_firepoint', side='S', at=-21.0),
           dict(n='B_lockers', side='S', at=-6.2), dict(n='B_shelf', side='S', at=-10.0)])
add(_hold)

# ---------------------------------------------------------------- hold catwalks: upper-deck level of the hold (grates + railings only;
# the hold's far walls carry on in the hold render). Kept on the upper deck so the main deck view shows the open hold floor.
def _rails(n, a0, a1, fixed, rot, off):
    L = (a1 - a0) / n; out = []
    for k in range(n):
        c = a0 + L * (k + .5)
        if rot in (0, 180): out.append(dict(n='D_rail', x=c, y=fixed + off, rot=rot, sx=L / 1.5))
        else: out.append(dict(n='D_rail', x=fixed + off, y=c, rot=rot, sx=L / 1.5))
    return out
add(auto(dict(id='holdU', title='Hold catwalks', x0=-23.4, x1=-12.0, y0=-6.6, y1=6.6, deck='up', sides={}, auto_panels=False,
    no_el=True, no_fs=True,
    floors=[(-23.4, 4.4, -13.2, 6.6, 0.0, 'G_grate'), (-23.4, -6.6, -18.2, -4.4, 0.0, 'G_grate'), (-14.5, -6.6, -13.2, -4.4, 0.0, 'G_grate'),
            (-23.4, -4.4, -21.9, 4.4, 0.0, 'G_grate'), (-13.2, -6.6, -12.0, 6.6, 0.0, 'G_grate')],
    lamps=[(x, y, 2.2) for x in (-20.5, -15.5) for y in (-3.0, 3.0)], lampW=90,
    items=_rails(6, -21.9, -13.2, 4.4, 0, .72) + _rails(3, -21.9, -18.2, -4.4, 180, -.72) + _rails(1, -6.6, -4.4, -18.2, 90, -.72)
          + _rails(1, -14.5, -13.2, -4.4, 180, -.72)
          + _rails(6, -4.4, 4.4, -21.9, 90, -.72) + _rails(6, -4.4, 4.4, -13.2, -90, .72)), 'up'))   # port catwalk opens over the wall stairs

# ---------------------------------------------------------------- power room: plant on its skid, batteries, switchboard
add(room('power', title='Power room', sides=dict(S='H', A='F', P='F', F='F'), auto_panels=False, no_fs=True,
    inserts=[SV('S', 0.0, 'CLN', 'H')],
    items=[dict(n='M_powerplant', x=-1.8, y=2.6), dict(n='batteries', side='S', at=-2.85), dict(n='B_firepoint', side='S', at=-1.0),
           dict(n='console', side='A', at=-1.25, off=.42), dict(n='fusewall', side='A', at=.1, off=.0),
           dict(n='M_cellrack', x=-0.3, y=5.5, rot=0), dict(n='B_pipe_PWR', side='A', at=5.2), dict(n='toolbox', x=-3.6, y=4.6)]))

# ---------------------------------------------------------------- workshop + fabricator
add(room('shop', title='Workshop + fabricator', sides=dict(S='H', A='F', P='F', F='F'), auto_panels=False, no_fs=True,
    inserts=[SV('S', 5.3, 'HYD', 'H')],
    items=[dict(n='fabricator', x=3.4, y=3.4), dict(n='hopper', side='S', at=1.9, off=.45), dict(n='recycler', side='S', at=4.3, off=.52),
           dict(n='console', side='A', at=-1.2, off=.42), dict(n='workbench', side='A', at=3.0, off=.57, rot=0), dict(n='toolwall', side='A', at=5.5),
           dict(n='sled', x=5.0, y=-1.1), dict(n='B_firepoint', side='A', at=-0.25), dict(n='scrap', x=4.6, y=5.0), dict(n='ingots', x=1.2, y=5.1)]))

# ---------------------------------------------------------------- grow room
add(room('grow', title='Grow room', sides=dict(S='H', A='F', P='F', F='F'), auto_panels=False, no_fs=True,
    inserts=[SV('A', 4.6, 'PWR')],
    items=[dict(n='growrack', side='S', at=7.25, sx=.95, off=.33), dict(n='growrack', side='S', at=9.25, sx=.95, off=.33),
           dict(n='growbed', x=8.1, y=2.6), dict(n='seedlings', side='A', at=3.0, off=.24), dict(n='tanks', x=6.9, y=4.6),
           dict(n='B_firepoint', side='A', at=-0.55), dict(n='workbench', x=9.35, y=-1.25, rot=180), dict(n='plantpot', x=9.0, y=-1.1, z=.95)]))

# ---------------------------------------------------------------- life support
add(room('life', title='Life support', sides=dict(S='H', A='F', P='F', F='F'), auto_panels=False, no_fs=True,
    inserts=[SV('A', 4.9, 'WTR')],
    items=[dict(n='scrubber', side='S', at=12.2, off=.32), dict(n='waterrec', x=11.9, y=2.7), dict(n='tanks', x=13.5, y=3.0, rot=90),
           dict(n='K_airhandler', x=13.1, y=-1.3, tag='itemc'), dict(n='B_scrubwall', side='A', at=3.3), dict(n='B_firepoint', side='A', at=-0.75)]))

# ---------------------------------------------------------------- general stores (port side, along the corridor)
add(room('store', title='General stores', sides=dict(S='F', A='F', P='H', F='F'), auto_panels=False, no_fs=True,
    inserts=[SV('S', 1.5, 'DAT')],
    items=[dict(n='matbins', side='S', at=-2.85, off=.51), dict(n='partsrack', side='S', at=-0.3, off=.28),
           dict(n='B_firepoint', side='S', at=4.4), dict(n='B_shelf', side='A', at=-5.95),
           dict(n='crate', x=-2.0, y=-5.85), dict(n='crate', x=-0.95, y=-5.85), dict(n='crate', x=-2.0, y=-5.85, z=.95),
           dict(n='ore', x=0.3, y=-5.8), dict(n='ore', x=0.9, y=-5.35, rot=25), dict(n='scrap', x=1.8, y=-5.7), dict(n='ingots', x=-0.95, y=-5.9, z=.95),
           dict(n='fuelcell', x=2.6, y=-5.9), dict(n='fuelcell', x=2.85, y=-5.85), dict(n='cablespool', x=3.4, y=-5.8)]))

# ---------------------------------------------------------------- ladder trunk, main deck stop
add(room('trunkM', title='Ladder trunk (main)', sides=dict(A='F', P='H', F='F'), no_el=True, no_fs=True, auto_panels=False,
    floors=[(5.0, -6.3, 6.4, -5.05)],
    items=[dict(n='D_ladder', x=5.7, y=-4.3, tag='well')]))

# ---------------------------------------------------------------- main corridor (doors into every room on the starboard side)
add(room('corrM', title='Main corridor', sides=dict(S='F', A='F', P='H', F='F'), gaps=[('P', 5.0, 6.4)], auto_panels=False, no_el=True, no_fs=True,
    doors=[dict(id='dPw', side='S', pos=-1.6, type='d'), dict(id='dSh', side='S', pos=3.0, type='d'), dict(id='dGr', side='S', pos=8.2, type='d'),
           dict(id='dLi', side='S', pos=11.6, type='d')],
    pdoors=[dict(id='pd1', type='p', x=0.5, y=-3.0, rot=90, dir=1), dict(id='pd2', type='p', x=10.3, y=-3.0, rot=90, dir=1)],
    inserts=[SV('S', -3.5, 'PWR'), SV('S', 1.4, 'AIR'), SV('S', 5.2, 'WTR'), SV('S', 6.6, 'HYD'), SV('S', 13.0, 'DAT')],
    items=[dict(n='B_emlocker', side='S', at=4.4), dict(n='B_emlocker', side='S', at=13.75), dict(n='B_firepoint', side='S', at=9.6),
           dict(n='B_firepoint', side='S', at=-0.3)],
    lamps=[(-4.5 + 1.6 + 3.1 * i, -3.0) for i in range(6)], lampW=60))

# ---------------------------------------------------------------- prep room (bottom stop of the lift, dust stops here)
add(room('prep', title='Prep room', sides=dict(S='H', A='F', P='H', F='F'), auto_panels=False, no_el=True, no_fs=True,
    inserts=[SV('S', 19.6, 'HYD', 'H')],
    items=[dict(n='lift', x=16.5, y=0, tag='itemc'), dict(n='suitlocker', side='A', at=2.35, sx=.9), dict(n='suitlocker', side='A', at=3.47, sx=.9),
           dict(n='suitlocker', side='A', at=4.59, sx=.9), dict(n='bench', side='S', at=16.8), dict(n='gearrack', side='S', at=19.15, sx=.9),
           dict(n='helmethook', side='S', at=15.0), dict(n='bootwash', x=15.3, y=-4.6), dict(n='B_firepoint', side='A', at=-4.6),
           dict(n='B_emlocker', side='A', at=-0.55), dict(n='rescuesuit', side='A', at=-1.45)]))

# ---------------------------------------------------------------- avionics bay (under the flight deck)
add(room('av', title='Avionics bay', sides=dict(S='H', A='F', P='H', F='F'), auto_panels=False, no_el=True, no_fs=True,
    inserts=[SV('A', -2.4, 'DAT')],
    items=[dict(n='comprack', side='S', at=22.4, off=.35), dict(n='flightcomp', x=23.5, y=-2.75), dict(n='M_cellrack', x=21.6, y=-2.9),
           dict(n='console', x=22.5, y=0.3, rot=0), dict(n='B_emlocker', side='A', at=2.6), dict(n='B_firepoint', side='A', at=1.55)]))

# ================================================================ ROUND C: flight deck, service spaces, roof level
# ---------------------------------------------------------------- flight deck (rebuilt from the kit, wraparound glass)
add(room('fd', title='Flight deck', sides=dict(S='H', A='F', P='H', F='H'), auto_panels=False, no_el=True, no_fs=True,
    inserts=[('S', 22.0, 'H_window'), ('S', 23.5, 'H_window'), ('S', 25.0, 'H_window'), ('S', 26.5, 'H_window'), ('S', 27.8, 'H_window'),
             ('F', 3.6, 'H_window'), ('F', 2.1, 'H_window'), ('F', .7, 'H_window'), ('F', -.7, 'H_window'), ('F', -2.1, 'H_window'), ('F', -3.6, 'H_window')],
    items=[dict(n='K_dash', x=26.25, y=0.0), dict(n='pilotseat', x=25.35, y=0.85, rot=90), dict(n='pilotseat', x=25.35, y=-0.85, rot=90),
           dict(n='captainchair', x=22.4, y=0.0, rot=90), dict(n='B_desk', side='S', at=20.6), dict(n='B_lockers', side='A', at=-2.65),
           dict(n='B_crewboard', side='A', at=2.6), dict(n='B_emlocker', side='A', at=1.6), dict(n='B_firepoint', side='A', at=3.7),
           dict(n='D_ladder', x=21.2, y=-1.6, tag='well')]))

# ---------------------------------------------------------------- starboard service gallery (upper, in the blister)
add(room('gal', title='Starboard service gallery', sides=dict(S='H', A='F', P='F', F='F'), auto_panels=False, no_el=True, no_fs=True,
    doors=[dict(id='crH', side='P', pos=-12.05, type='c'), dict(id='bayS', side='S', pos=-8.2, type='b')],
    inserts=[SV('S', -3.4, 'CLN', 'H'), SV('A', 7.6, 'CLN')],
    items=[dict(n='cooler', x=-10.6, y=7.65), dict(n='tanks', x=-5.6, y=7.75), dict(n='tanks', x=-4.0, y=7.75),
           dict(n='suppress', side='S', at=-1.4), dict(n='B_firepoint', side='S', at=-0.2), dict(n='coolantcan', x=-6.9, y=7.9)],
    lamps=[(-11.5 + 3.0 * i, 7.6) for i in range(5)], lampW=55))

# ---------------------------------------------------------------- fuel bays (main deck blisters, crawl height)
add(room('fuelP', title='Fuel bay port', sides=dict(S='F', A='F', P='H', F='F'), wall_sz=.62, auto_panels=False, no_el=True, no_fs=True,
    doors=[dict(id='crF', side='S', pos=-11.0, type='c')],
    items=[dict(n='fueltank', x=-13.0, y=-7.75, rot=180, sx=.75), dict(n='fueltank', x=-9.0, y=-7.75, rot=180, sx=.75)],
    lamps=[(-13.0, -7.6), (-9.0, -7.6)], lampW=35))
add(room('fuelS', title='Fuel bay starboard', sides=dict(S='H', A='F', P='F', F='F'), wall_sz=.62, auto_panels=False, no_el=True, no_fs=True,
    doors=[dict(id='crF', side='P', pos=-11.0, type='c')],
    items=[dict(n='fueltank', x=-13.0, y=7.75, sx=.75), dict(n='qdrive', x=-8.6, y=7.7)],
    lamps=[(-13.0, 7.6), (-9.0, 7.6)], lampW=35))

# ---------------------------------------------------------------- nose crawlspace (sensors, crawl only)
add(room('nose', title='Nose crawlspace', sides=dict(S='H', A='F', P='H', F='F'), wall_sz=.62, auto_panels=False, no_el=True, no_fs=True,
    items=[dict(n='flightcomp', x=26.4, y=0.6), dict(n='hydpump', x=26.4, y=-0.7), dict(n='cablespool', x=25.2, y=-1.0)],
    lamps=[(25.8, 0.0)], lampW=35))

# ---------------------------------------------------------------- roof machinery flat (over the hold, standing height)
add(room('dflat', title='Roof machinery flat', sides=dict(S='H', A='F', P='H', F='F'), auto_panels=False, no_el=True, no_fs=True,
    inserts=[SV('S', -16.0, 'CLN', 'H'), SV('S', -10.0, 'PWR', 'H'), SV('A', 0.0, 'HYD')],
    items=[dict(n='shieldgen', x=-18.2, y=2.4), dict(n='shieldgen', x=-18.2, y=-2.4), dict(n='cooler', x=-11.2, y=0.0, rot=90),
           dict(n='coolheader', x=-14.4, y=0.0), dict(n='M_pump', x=-14.4, y=2.6), dict(n='D_ladder', x=-22.3, y=2.6, tag='well'),
           dict(n='B_firepoint', side='S', at=-20.5), dict(n='B_emlocker', side='S', at=-13.0), dict(n='B_junction', side='S', at=-8.7)]))

# ---------------------------------------------------------------- roof crawlway (1.3-1.5 m, along the spine)
add(room('dcrawl', title='Roof crawlway', sides=dict(S='H', A='F', P='H', F='F'), wall_sz=.62, auto_panels=False, no_el=True, no_fs=True,
    items=[dict(n='piperun', side='S', at=-4.0, off=-.0), dict(n='piperun', side='S', at=1.0), dict(n='piperun', side='S', at=6.0),
           dict(n='flightcomp', x=10.0, y=0.6), dict(n='D_ladder', x=5.7, y=-0.3, tag='well'), dict(n='cablespool', x=2.5, y=-0.7)],
    lamps=[(-6.0 + 4.0 * i, 0.0, 1.3) for i in range(6)], lampW=30))

# ---------------------------------------------------------------- roof airlock (top of the lift, under the docking collar)
add(room('lock', title='Roof airlock', sides=dict(S='H', A='F', P='H', F='F'), auto_panels=False, no_el=True, no_fs=True,
    items=[dict(n='lift', x=16.5, y=0, tag='itemc'), dict(n='suitlocker', side='S', at=18.25, sx=.9), dict(n='B_emlocker', side='A', at=1.35),
           dict(n='B_firepoint', side='A', at=-1.35)]))

# ---------------------------------------------------------------- HEADING 0: clear the forward-wall doors (Pip, 2026-12-14)
def _fix(rid, n, at=None, side='F'):
    for it in ROOMS[rid]['items']:
        if it['n'] == n and it.get('side') == side: it['at'] = at; return
    raise KeyError((rid, n))
def _ins(rid, mod, pos):
    ROOMS[rid]['inserts'] = [(s, (pos if m == mod else p), m) for (s, p, m) in ROOMS[rid]['inserts'] if pos is not None or m != mod]
if HDG0:
    _fix('galley', 'B_tankwall', -0.55); _fix('galley', 'B_emlocker', -1.85); _ins('galley', 'F_vent', None)
    _fix('cap', 'safe', 2.1); _fix('cap', 'B_firepoint', 4.4); _ins('cap', 'F_svc_DAT', 5.2)
    _fix('power', 'fusewall', 2.4)
    _fix('prep', 'B_emlocker', -2.4)
    _ins('hold', 'F_svc_HYD', 5.0)
    _ins('dflat', 'F_svc_HYD', 2.0)

# ---------------------------------------------------------------- status beacons (Grigor 2026-12-14): wall strobes on the far walls of
# every standing-height room, high in the dark band, clear of doors, tall wall items and windows. Lit by the page / game.
BW = dict(p=1.4, d=1.1, h=1.0, c=.8, b=3.2, w=3.0, r=5.0)
def _beacons(R):
    if R.get('wall_sz', 1.) < 1 or not R.get('sides'): return
    for side in FAR:
        if side not in R['sides']: continue
        a0, a1 = (R['x0'], R['x1']) if side in 'SP' else (R['y0'], R['y1'])
        L = a1 - a0; n = 1 if L < 9 else (2 if L < 16 else 3)
        block = [(d['pos'], BW.get(d['type'], 1.2) / 2 + .6) for d in R.get('doors', []) if d['side'] == side]
        block += [(it['at'], .75) for it in R.get('items', []) if it.get('side') == side]
        block += [(p, .8) for (sd, p, mod) in R.get('inserts', []) if sd == side and 'window' in mod]
        for i in range(n):
            tgt = a0 + L * (i + .5) / n
            for k in range(80):
                for c in (tgt + .1 * k, tgt - .1 * k):
                    if a0 + .6 <= c <= a1 - .6 and all(abs(c - p) > r for (p, r) in block): break
                else: continue
                break
            else: continue
            R['items'].append(dict(n='K_beacon', side=side, at=round(c, 2))); block.append((c, 1.0))
for _R in ROOMS.values(): _beacons(_R)
