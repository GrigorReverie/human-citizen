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
            ty = {'w': 'p'}.get(ty, ty)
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
            if b and b[0] in R.get('far', 'SA'): R['items'].append(dict(n='B_emlocker', side=b[0], at=b[2]))
    for (dk, x, y) in D.FS:
        if R.get('no_fs'): break
        if dk == deck and x0 <= x <= x1 and y0 <= y <= y1:
            b = near_side(x, y, .6)
            if b and b[0] in R.get('far', 'SA'): R['items'].append(dict(n='B_firepoint', side=b[0], at=b[2]))
    return R

def room(id, **k):
    r = [q for q in D.ROOMS if q['id'] == id][0]
    R = dict(id=id, title=r['n'], x0=r['x0'], x1=r['x1'], y0=r['y0'], y1=r['y1'], deck=r['deck'])
    R.update(k)
    return auto(R, r['deck'])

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
    items=[dict(n='b_galley', side='S', at=-11.0), dict(n='b_galley', side='S', at=-9.55), dict(n='b_messtable', side='S', at=-6.0),
           dict(n='charttable', x=-7.95, y=1.9), dict(n='charttable', x=-6.05, y=1.9),
           dict(n='B_tankwall', side='A', at=1.0), dict(n='B_shelf', side='A', at=2.4), dict(n='B_crewboard', side='A', at=4.3),
           dict(n='B_lockers', side='A', at=5.6), dict(n='B_emlocker', side='A', at=-1.5), dict(n='B_firepoint', side='A', at=3.3),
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
    inserts=[('S', 10.4, 'H_porthole'), ('A', -1.3, 'F_screen')],
    items=[dict(n='capdesk', side='A', at=-1.3), dict(n='charttable', x=12.4, y=.2), dict(n='safe', side='A', at=1.85),
           dict(n='capbed', side='S', at=10.45), dict(n='B_lockers', side='A', at=3.0), dict(n='B_shelf', side='A', at=4.6),
           dict(n='head', side='S', at=12.85), dict(n='shower', x=13.42, y=4.2), dict(n='B_firepoint', side='A', at=-.1)]))

# ---------------------------------------------------------------- lift lobby (top stop of the lift)
add(room('lobby', title='Lift lobby', sides=dict(S='H', A='F', P='H', F='F'), no_fs=True,
    inserts=[('S', 18.2, 'H_screen')],
    items=[dict(n='lift', x=16.5, y=0), dict(n='suitlocker', side='A', at=2.75), dict(n='suitlocker', side='A', at=4.05),
           dict(n='rescuesuit', side='A', at=-5.25), dict(n='bench', side='S', at=16.4), dict(n='B_firepoint', side='A', at=5.1),
           dict(n='helmethook', side='S', at=14.8), dict(n='helmethook', side='S', at=15.3)]))

# ---------------------------------------------------------------- survey bay (big outer door on the port hull)
add(room('survey', title='Survey bay', sides=dict(S='F', A='F', P='H', F='F'), no_fs=True,
    doors=[dict(id='bay', side='P', pos=-5.5, type='b')],
    items=[dict(n='scanstation', side='A', at=-7.35), dict(n='dronerack', side='S', at=-5.6), dict(n='b_workbench', side='S', at=-3.3),
           dict(n='samplelocker', side='S', at=-.25, off=.33), dict(n='samplelocker', side='S', at=.5, off=.33),
           dict(n='B_firepoint', side='S', at=-7.75), dict(n='cradle', x=-8.4, y=-6.0, rot=90), dict(n='drone', x=-8.4, y=-6.0, z=1.0),
           dict(n='drone', x=-2.0, y=-7.2), dict(n='B_toolboard', side='A', at=-4.3)]))

# ---------------------------------------------------------------- washroom
add(room('wash', title='Washroom', sides=dict(S='F', A='F', P='H', F='F'),
    items=[dict(n='head', side='A', at=-5.95), dict(n='head', side='A', at=-4.85), dict(n='shower', x=4.4, y=-6.0), dict(n='shower', x=3.3, y=-6.0),
           dict(n='sink', side='S', at=1.9), dict(n='sink', side='S', at=4.4)]))

# ---------------------------------------------------------------- armoury
add(room('arms', title='Armoury', sides=dict(S='F', A='F', P='H', F='F'),
    items=[dict(n='weaponrack', side='A', at=-4.9), dict(n='B_lockers', side='S', at=9.75), dict(n='chargebench', side='P', at=8.4),
           dict(n='gearrack', side='P', at=8.4, z=0, off=0, tag='item', mirror=False) if False else dict(n='B_suitrack', side='S', at=6.95)]))

# ---------------------------------------------------------------- locker alcove (open to the corridor)
add(room('alcove', title='Locker alcove', sides=dict(A='F', P='H', F='F'), no_el=True, no_fs=True,
    items=[dict(n='B_lockers', side='A', at=-5.25), dict(n='B_lockers', side='A', at=-4.0), dict(n='B_lockers', side='F', at=-5.25),
           dict(n='B_lockers', side='F', at=-4.0), dict(n='B_emlocker', side='P', at=11.6), dict(n='B_firepoint', side='P', at=12.6),
           dict(n='B_lockers', side='P', at=13.2)]))

# ---------------------------------------------------------------- mid-ship ladder trunk
add(room('trunkU', title='Ladder trunk', sides=dict(A='F', P='H', F='F'), no_el=True, no_fs=True,
    floors=[(5.0, -6.4, 6.4, -5.05)],
    items=[dict(n='D_ladder', x=5.7, y=-4.3, tag='well'), dict(n='B_shelf', side='A', at=-5.7)]))

# ---------------------------------------------------------------- upper corridor (pressure doors split it into sections)
add(room('corrU', title='Upper corridor', sides=dict(S='F', A='F', P='F', F='F'), gaps=[('P', 5.0, 6.4), ('P', 10.4, 14.0)],
    pdoors=[dict(id='pd1', type='p', x=1.2, y=-2.9, rot=90, dir=1), dict(id='pd2', type='p', x=9.0, y=-2.9, rot=90, dir=1)],
    lamps=[(-12 + 1.6 + 3.25 * i, -2.9) for i in range(8)], lampW=60))
