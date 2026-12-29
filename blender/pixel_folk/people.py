MADDER = (.52, .20, .15); INDIGO = (.20, .24, .34); OAT = (.66, .57, .44); OCHRE = (.70, .49, .20); PLUM = (.34, .20, .25); TEAL = (.17, .34, .34)
UMBER = (.31, .22, .16); RUST = (.58, .30, .16); LICHEN = (.41, .43, .27); SMOKE = (.33, .32, .33); INK = (.16, .16, .19); BRICK = (.47, .25, .19); CLAY = (.62, .42, .30); SLATE = (.33, .37, .40); SAIL = (.70, .64, .53)
MB = ('boot', 'sole', 'heel', 'tread'); WB = ('boot',); LTH = (.28, .19, .12)
def base(sex, sc, skin, hair=False, hc=(.09, .07, .06), beard=False, parts=(), **k):
    return start(sex, sc, skin, hair, hc, (MB if sex == 'm' else WB) + (('beard',) if beard else ()) + tuple(parts), boots(LTH))
one = lambda side, long=1.0, short=.42: (lambda a: short + (long - short) * (.5 + .5 * math.cos(a - (math.pi - .5 if side > 0 else .5))) ** 1.3)
# A: wind layers
def a1():
    p = base('m', 1.0, 'brown'); trousers(p, UMBER); shins(p, OAT); tunic(p, INDIGO, .62, 1.5); sash(p, MADDER, .09, .26); pouch(p, LTH, -125); cowl(p, OAT); kerchief(p, MADDER); slits(p, True); flask(p, 1); return p
def a2():
    p = base('w', 1.0, 'olive'); trousers(p, INK, .09); tunic(p, OAT, .74, 1.1, 'none', belt=True, name='und', slack=0); tunic(p, OCHRE, .36, 1.75, open_=True, push=.036, name='coat', hemc=BRICK); toggles(p, (.62, .46, .24), 3, .86, .10); cape(p, PLUM, .56, one(1)); satchel(p, -1); kerchief(p, BRICK); return p
def a3():
    p = base('m', (.97, .97, .98), 'deep', False, (.42, .40, .38), True); trousers(p, INK, .085); tunic(p, SLATE, .26, 1.6, hemc=OAT); sash(p, INK, .10, 0); cape(p, MADDER, .66, one(-1, 1, .5)); kerchief(p, INK); return p
def a4():
    p = base('w', .97, 'brown'); trousers(p, SMOKE, .105); shins(p, CLAY); tunic(p, TEAL, .52, 1.6); sash(p, OAT, .08, 0); cowl(p, MADDER, .21); kerchief(p, OAT); veil(p, OAT); carrier(p); return p
# B: padded
def b1():
    p = base('m', (1.05, 1.05, 1.0), 'fair', False, (.4, .22, .1), True); trousers(p, SMOKE, .12); shins(p, UMBER); tunic(p, OAT, .90, 1.0, 'full', belt=False, name='und', slack=0); quilt(p, INDIGO, (.10, .12, .19), .74); widehat(p, UMBER, OAT); flask(p, 1); return p
def b2():
    p = base('w', 1.0, 'deep', True, (.05, .04, .04)); trousers(p, UMBER, .10); quilt(p, TEAL, (.09, .19, .20), .40, sleeve='full', flare=1.7); sash(p, OCHRE, .08, .22, -1); bun(p, (.05, .04, .04)); return p
def b3():
    p = base('m', (1.07, 1.07, 1.02), 'medium', False, parts=()); trousers(p, INK, .12); shins(p, MADDER, .33); quilt(p, LICHEN, (.24, .25, .15), .66, sleeve='full', flare=1.2); kerchief(p, INK); slits(p, True); strap(p, LTH, 1); satchel(p, 1); return p
def b4():
    p = base('w', .98, 'light', True, (.45, .22, .10)); trousers(p, BRICK, .11); shins(p, OAT); tunic(p, OCHRE, .56, 1.45, belt=False); quilt(p, PLUM, (.20, .11, .14), .86); widehat(p, OAT, MADDER, .215); flask(p, -1); return p
# C: sailcloth
def c1():
    p = base('m', 1.02, 'olive', False, (.1, .08, .07), True); trousers(p, UMBER, .12); shins(p, SMOKE); tunic(p, SAIL, .60, 1.45, hemc=LICHEN); sash(p, UMBER, .09, .24, -1); cape(p, LICHEN, .42, None, thick=.010, bend=1.2, split=(1, .06, SAIL)); hood(p, LICHEN); pouch(p, LTH, -60); return p
def c2():
    p = base('w', 1.0, 'medium', True, (.30, .15, .08)); trousers(p, INK, .105); cape(p, SAIL, .74, lambda a: 1 + .22 * math.cos(a + 1.9), thick=.010, bend=1.0, frames=80, split=(1, .05, RUST)); storm(p, SMOKE); slits(p, False); return p
def c3():
    p = base('w', 1.0, 'deep'); trousers(p, SMOKE, .11); tunic(p, BRICK, .70, 1.3, 'half'); apron(p, SAIL, UMBER, .56, .34); cowl(p, OAT, .19); kerchief(p, TEAL); slits(p, True); flask(p, -1); return p
def c4():
    p = base('w', 1.0, 'brown'); trousers(p, UMBER, .10); tunic(p, OAT, .74, 1.1, 'none', name='und', slack=0); tunic(p, SMOKE, .22, 1.7, open_=True, push=.036); sash(p, RUST, .09, .24); cape(p, TEAL, .36, None, thick=.010, bend=1.2, split=(-1, -.05, INK)); hood(p, TEAL); veil(p, OAT); satchel(p, 1); return p
# D: the same pieces recombined
def d1():
    p = base('m', (1.03, 1.03, .99), 'medium', False, (.16, .10, .07), True); trousers(p, INK, .09); tunic(p, OAT, .74, 1.1, 'none', name='und', slack=0); tunic(p, PLUM, .30, 1.7, open_=True, push=.036, hemc=OCHRE); sash(p, OCHRE, .10, .26, -1); cowl(p, TEAL, .20); kerchief(p, OCHRE); pouch(p, LTH, -125); return p
def d2():
    p = base('w', .99, 'medium', True, (.07, .05, .05)); trousers(p, UMBER, .10); shins(p, SLATE); tunic(p, BRICK, .46, 1.6, hemc=OCHRE); sash(p, TEAL, .09, .26, 1); cape(p, INDIGO, .40, one(-1, 1, .6)); bun(p, (.07, .05, .05)); satchel(p, 1); return p
PEOPLE = {k: globals()[k] for k in ('a1', 'a2', 'a3', 'a4', 'b1', 'b2', 'b3', 'b4', 'c1', 'c2', 'c3', 'c4', 'd1', 'd2')}
