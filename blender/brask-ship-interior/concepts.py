# Three overall concepts for the rugged Brask (58 m). Each build_X() returns (labels, decks).
# labels: list of (key, text, (x,y,z)) anchor points; decks: list of (name, z, x0, x1) floor lines for the side view.
from kit import *

def stern_ramp(P, x0, z0, x1, w=5.4):
    beam("ramp", (x0, 0, z0 - 0.15), (x1, 0, 0.12), w, 0.35, P['plate'], 0.05)
    for s in (-1, 1):
        beam(f"ramp_rail{s}", (x0, s * (w / 2 - 0.1), z0 + 0.1), (x1, s * (w / 2 - 0.1), 0.35), 0.12, 0.25, P['orange'], 0.02)

# ---------------------------------------------------------------- A: STRIDER (closest to the Cutlass grammar)
def build_A():
    P = palette()
    loft("A_hull", [
        (-23.6, prof(2.8, 9.0, 4.4, 8.0, 4.2, 3.4, 2.6, 2.4, 0.2)),
        (-20, prof(3.0, 9.5, 4.8, 8.2, 4.6, 3.2, 2.6, 2.0, 0.4)),
        (-10, prof(3.2, 9.7, 5.0, 8.4, 4.8, 3.0, 2.4, 1.6, 0.5)),
        (4, prof(3.2, 9.7, 5.0, 8.4, 4.8, 3.0, 2.4, 1.6, 0.5)),
        (14, prof(2.6, 9.3, 4.0, 8.0, 3.8, 3.4, 2.0, 2.0, 0.3)),
        (20.5, prof(1.6, 8.6, 2.6, 7.4, 2.4, 3.6, 1.4, 2.8))], P['hull'], 0.15)
    loft("A_chin", [
        (20.3, prof(1.6, 5.4, 2.6, 5.2, 2.4, 3.6, 1.4, 2.8)),
        (25, prof(1.4, 5.2, 2.3, 5.0, 2.1, 3.8, 1.2, 3.2, 0.1)),
        (27.8, prof(0.8, 5.0, 1.4, 4.8, 1.3, 4.1, 0.7, 3.8))], P['plate'], 0.1)
    def can(w, top, zb=5.0):
        return [(w, zb), (w * 1.06, zb + 1.5), (w * 0.86, zb + (top - zb) * 0.8), (w * 0.42, top), (-w * 0.42, top),
                (-w * 0.86, zb + (top - zb) * 0.8), (-w * 1.06, zb + 1.5), (-w, zb)]
    cs = [(19.5, can(2.4, 8.9)), (23, can(2.25, 8.6)), (26.4, can(1.75, 7.6)), (28.3, can(1.0, 6.0, 5.0))]
    loft("A_canopy", cs, P['glass'], 0.0)
    canopy_frames("A_cf", [(x, [(y * 1.02, z + 0.02) for y, z in p]) for x, p in cs], P)
    # arrowhead deck plate that overhangs the tub (the Cutlass top-deck idea), layered
    roofplate("A_deck", [(20.6, 0.2), (17, 3.0), (12, 5.6), (4, 9.0), (-6, 10.0), (-11, 9.6), (-14, 6.6), (-20, 5.4), (-25, 4.9), (-26.6, 4.0)], 9.3, P, 'plate', 0.9)
    roofplate("A_deck2", [(15, 0.2), (8, 2.6), (-4, 3.4), (-19, 3.4), (-24.4, 2.4)], 10.3, P, 'dark', 0.6)
    for s in (-1, 1):
        box(f"A_vent{s}", (-9, s * 6.6, 10.0), (5.0, 1.4, 0.4), P['dark'], 0.05)
    # dorsal sensor mast + docking collar over the airlock
    box("A_mast", (5, 0, 11.3), (2.2, 1.6, 0.9), P['dark'], 0.15)
    beam("A_antenna", (4.2, 0.4, 11.7), (1.0, 0.4, 13.0), 0.12, 0.12, P['frame'])
    collar(P, 16.5, 10.3)
    for s in (-1, 1):
        # side saddle bays under the overhang (doors from the galley), with the drop-fin landing legs on the outer edge
        slab(f"A_bay{s}", [(2, s * 4.6), (0, s * 9.4), (-11, s * 9.4), (-13.5, s * 4.6)] if s > 0 else
             [(2, s * 4.6), (-13.5, s * 4.6), (-11, s * 9.4), (0, s * 9.4)], 5.2, 4.2, P['hull'], 0.14)
        fin(f"A_fin{s}", [(3, 9.4), (-10, 9.4), (-11.5, 3.0), (-8.5, 1.4), (-1.5, 1.4), (3, 6.0)], s * 9.9, 0.8, P['plate'], cant=10)
        box(f"A_finlatch{s}", (1.0, s * 10.4, 7.4), (1.2, 0.3, 0.5), P['orange'], 0.04)
        leg(f"A_fleg{s}", (-5, s * 11.2, 2.2), (-3.2, s * 11.5, 1.2), (-5, s * 11.6, 0), P, 0.65)
        # flank armour layer
        fin(f"A_flank{s}", [(10, 7.8), (-18, 7.8), (-20, 4.2), (8, 4.2)], s * 5.2, 0.3, P['plate'], cant=-4)
        # rear pylons + swivel engine pods (crawlway inside the pylon)
        slab(f"A_pylon{s}", [(-13, s * 4.6), (-15.5, s * 12.4), (-22.5, s * 12.4), (-22.5, s * 4.6)] if s > 0 else
             [(-13, s * 4.6), (-22.5, s * 4.6), (-22.5, s * 12.4), (-15.5, s * 12.4)], 7.0, 1.3, P['plate'], 0.12)
        nacelle(f"A_eng{s}", -21.5, s * 14.4, 7.8, 15.0, 2.55, P, 10)
        leg(f"A_rleg{s}", (-18.5, s * 10.8, 6.9), (-16.2, s * 11.2, 3.2), (-19, s * 11.4, 0), P, 0.75)
        box(f"A_rcs_n{s}", (21, s * 2.5, 7.6), (0.8, 0.5, 0.5), P['dark'], 0.05)
        box(f"A_rcs_t{s}", (-24.5, s * 4.9, 9.3), (0.9, 0.6, 0.5), P['dark'], 0.05)
        box(f"A_lamp{s}", (27.0, s * 1.2, 4.3), (0.4, 0.5, 0.25), P['frame'], 0.03)
    leg("A_nleg", (21, 0, 2.9), (22.6, 0, 1.5), (21.2, 0, 0), P, 0.6)
    box("A_sterndoor", (-23.62, 0, 4.6), (0.2, 5.6, 4.6), P['dark'], 0.05)
    stern_ramp(P, -23.6, 2.4, -28.9)
    labels = [
        ("cockpit", "Cockpit: pilot + co-pilot under a framed canopy", (25, 0, 7.6)),
        ("airlock", "Airlock room: suit lockers + lift (roof hatch / belly)", (17.2, 0, 6.6)),
        ("collar", "Docking collar on the roof hatch", (16.5, 0, 10.9)),
        ("upper", "Upper deck: bunks, med bay + respawn bed, galley", (5, 0, 6.8)),
        ("lower", "Lower deck: hold + catwalk, engineering, suit room", (-14, 0, 3.6)),
        ("ramp", "Rear ramp 5.4 m (vehicles, cargo)", (-26.6, 0, 1.2)),
        ("bays", "Side bays off the galley (lockable doors)", (-10, -7.5, 7.8)),
        ("fins", "Drop-fins = front landing legs", (-3.5, -11.3, 4.4)),
        ("engines", "Engine pods swivel for hover; crawlway in pylon", (-21.5, -14.4, 7.8)),
        ("rlegs", "Rear digitigrade legs", (-16.6, -11.2, 3.0)),
        ("nleg", "Nose leg", (21.6, 0, 1.0)),
    ]
    decks = [("lower deck", 2.2, -23.4, 15.0), ("upper deck", 5.3, -22.0, 27.5)]
    return labels, decks

def collar(P, x, z, r=1.35):
    n = 14
    # ring of short beams forms a raised docking ring
    for i in range(n):
        a1, a2 = 2 * math.pi * i / n, 2 * math.pi * (i + 1) / n
        beam(f"collar{i}", (x + r * math.cos(a1), r * math.sin(a1), z + 0.25), (x + r * math.cos(a2), r * math.sin(a2), z + 0.25), 0.35, 0.5, P['steel'], 0.03)
    box("collar_hatch", (x, 0, z + 0.12), (1.9, 1.9, 0.2), P['orange'], 0.1)

# ---------------------------------------------------------------- B: BULLDOG (low, wide, armoured hauler)
def build_B():
    P = palette()
    loft("B_hull", [
        (-25.5, prof(3.8, 8.6, 5.6, 7.8, 5.6, 3.2, 3.6, 2.4)),
        (-20, prof(4.4, 9.2, 6.2, 8.2, 6.2, 2.9, 3.8, 1.8, 0.3)),
        (-4, prof(4.6, 9.4, 6.4, 8.4, 6.4, 2.8, 3.8, 1.6, 0.4)),
        (10, prof(4.2, 9.2, 6.0, 8.2, 6.0, 2.9, 3.4, 1.8, 0.3)),
        (18, prof(3.2, 8.6, 5.0, 7.6, 4.6, 3.2, 2.6, 2.4, 0.1)),
        (23, prof(2.2, 7.6, 3.8, 6.6, 3.4, 3.6, 1.8, 3.0))], P['hull'], 0.18)
    # armoured wedge nose with a brow over a wraparound slit canopy
    loft("B_nose", [
        (22.8, prof(2.2, 5.6, 3.8, 5.4, 3.4, 3.6, 1.8, 3.0)),
        (26.5, prof(1.4, 5.3, 2.6, 5.1, 2.2, 3.9, 1.0, 3.5)),
        (28.6, prof(0.6, 4.9, 1.2, 4.7, 1.0, 4.2, 0.4, 4.0))], P['plate'], 0.12)
    cs = [(20.5, [(3.9, 5.5), (3.7, 7.0), (2.4, 7.8), (-2.4, 7.8), (-3.7, 7.0), (-3.9, 5.5)]),
          (24.5, [(3.1, 5.4), (2.9, 6.6), (1.8, 7.2), (-1.8, 7.2), (-2.9, 6.6), (-3.1, 5.4)]),
          (27.2, [(1.9, 5.2), (1.6, 5.9), (0.9, 6.2), (-0.9, 6.2), (-1.6, 5.9), (-1.9, 5.2)])]
    loft("B_canopy", cs, P['glass'], 0.0)
    canopy_frames("B_cf", [(x, [(y * 1.02, z + 0.02) for y, z in p]) for x, p in cs], P)
    roofplate("B_brow", [(16.5, 4.9, 8.5), (20.5, 4.2, 7.9), (24.5, 3.2, 7.2), (26.6, 1.8, 6.4)], 0, P, 'dark', 0.5)
    roofplate("B_roof", [(17.5, 0.3, 8.9), (15, 4.4), (-23, 4.6), (-26, 3.4)], 9.1, P, 'plate', 0.5)
    beam("B_rail", (10, 0, 10.1), (-22, 0, 10.1), 2.4, 0.5, P['dark'], 0.1)
    box("B_crane", (-14, 0, 10.75), (3.0, 2.0, 0.9), P['orange'], 0.1)
    collar(P, 14.5, 9.7)
    box("B_mast", (2, 0, 10.35), (1.6, 1.2, 0.9), P['dark'], 0.1)
    for s in (-1, 1):
        # sponsons: full-length armoured side blocks holding the bays and the main engines
        def sp(pts): return [(s * y, z) for y, z in (pts if s > 0 else list(reversed(pts)))]
        loft(f"B_spon{s}", [
            (-28.2, sp([(6.0, 6.0), (10.0, 6.0), (11.2, 5.2), (11.4, 3.8), (10.4, 3.0), (6.0, 3.0)])),
            (-24, sp([(6.0, 7.0), (10.8, 7.0), (12.6, 5.8), (12.8, 3.6), (11.4, 2.4), (6.0, 2.4)])),
            (0, sp([(6.0, 7.0), (10.8, 7.0), (12.6, 5.8), (12.8, 3.6), (11.4, 2.4), (6.0, 2.4)])),
            (6, sp([(6.0, 6.8), (10.0, 6.8), (11.6, 5.6), (11.8, 3.8), (10.6, 2.6), (6.0, 2.6)])),
            (11.5, sp([(5.6, 5.6), (7.4, 5.6), (8.2, 4.9), (8.2, 4.0), (7.4, 3.3), (5.6, 3.3)]))], P['hull'], 0.16)
        roofplate(f"B_sponplate{s}", [(10, 0.4, 6.4), (6, 2.0, 6.75), (-22, 2.2, 6.95), (-27.5, 1.6, 5.9)], 0, P, 'plate', 0.3)
        for o in [bpy.data.objects[f"B_sponplate{s}"]]: o.location.y = s * 8.6
        nacelle(f"B_eng{s}", -26.2, s * 8.7, 4.6, 6.0, 1.9, P, 8)
        nacelle(f"B_lift{s}", 7.0, s * 13.3, 4.9, 5.6, 1.55, P, 8)
        box(f"B_hatch{s}", (-6, s * 12.85, 4.8), (3.0, 0.2, 2.0), P['dark'], 0.05)
        box(f"B_latch{s}", (-6, s * 12.95, 6.2), (1.0, 0.15, 0.4), P['orange'], 0.03)
        box(f"B_lamp{s}", (27.8, s * 0.9, 4.4), (0.4, 0.5, 0.25), P['frame'], 0.03)
        # stub anhedral wings -> legs
        leg(f"B_fleg{s}", (4, s * 11.6, 2.6), (6, s * 12.3, 1.3), (4, s * 12.6, 0), P, 0.8)
        leg(f"B_rleg{s}", (-19, s * 11.8, 2.6), (-17, s * 12.5, 1.3), (-19, s * 12.8, 0), P, 0.8)
    leg("B_nleg", (23, 0, 3.0), (24.6, 0, 1.6), (23.2, 0, 0), P, 0.65)
    box("B_sterndoor", (-25.6, 0, 4.7), (0.2, 6.0, 4.6), P['dark'], 0.05)
    stern_ramp(P, -25.6, 2.5, -29.0, 6.0)
    labels = [
        ("cockpit", "Cockpit under an armoured brow (wrap glass)", (24.5, 0, 6.6)),
        ("airlock", "Airlock room: suit lockers + lift (roof hatch / belly)", (15.5, 0, 6.6)),
        ("collar", "Docking collar on the roof hatch", (14.5, 0, 10.3)),
        ("upper", "Upper deck: bunks, med bay + respawn bed, galley", (-4, 0, 6.9)),
        ("lower", "Lower deck: double-height hold, engineering, suit room", (-10, 0, 3.6)),
        ("ramp", "Rear ramp 6 m between the engines", (-27.4, 0, 1.2)),
        ("bays", "Side bays in the sponsons (doors from the galley)", (-6, -12.85, 4.8)),
        ("lift", "Forward lift pods swivel for hover", (7.0, -13.3, 4.9)),
        ("engines", "Main engines in the sponson tails", (-28.2, -8.7, 4.6)),
        ("legs", "Four short heavy legs", (-17.4, -12.5, 1.6)),
        ("crane", "Roof crane rail", (-14, 0, 11.3)),
    ]
    decks = [("lower deck", 2.2, -25.4, 18.0), ("upper deck", 5.4, -24.0, 27.6)]
    return labels, decks

# ---------------------------------------------------------------- C: HERON (raised cockpit, gull wings that land)
def build_C():
    P = palette()
    loft("C_hull", [
        (-26, prof(2.4, 8.4, 3.8, 7.6, 3.6, 3.6, 1.6, 2.6)),
        (-20, prof(2.8, 9.2, 4.6, 8.0, 4.6, 3.2, 1.8, 1.9, 0.5)),
        (-6, prof(3.0, 9.6, 4.9, 8.2, 4.9, 3.0, 1.6, 1.5, 0.7)),
        (8, prof(2.8, 9.4, 4.6, 8.0, 4.5, 3.2, 1.4, 1.8, 0.5)),
        (18, prof(2.0, 8.4, 3.4, 7.2, 3.0, 3.8, 0.9, 2.6, 0.2)),
        (25, prof(1.0, 6.4, 1.9, 5.8, 1.6, 4.4, 0.4, 3.6)),
        (28.8, prof(0.3, 5.2, 0.6, 5.0, 0.5, 4.6, 0.2, 4.4))], P['hull'], 0.16, smooth=False)
    # raised cockpit on a neck: the pilot sits high, looking over the nose
    loft("C_neck", [
        (4, prof(1.8, 9.9, 2.4, 9.8, 2.6, 8.6, 1.8, 8.4)),
        (11, prof(2.0, 11.0, 2.8, 10.7, 2.9, 8.4, 2.0, 8.0)),
        (16, prof(2.0, 11.0, 2.7, 10.8, 2.8, 7.8, 1.8, 7.4)),
        (20, prof(1.8, 10.1, 2.4, 9.9, 2.4, 7.0, 1.4, 6.6)),
        (23, prof(1.0, 8.8, 1.5, 8.6, 1.5, 6.2, 0.8, 5.9)),
        (25.4, prof(0.4, 6.8, 0.8, 6.6, 0.8, 5.6, 0.4, 5.4))], P['plate'], 0.12)
    cs = [(15.5, [(2.6, 10.6), (2.5, 11.8), (1.6, 12.5), (-1.6, 12.5), (-2.5, 11.8), (-2.6, 10.6)]),
          (19, [(2.3, 9.8), (2.2, 11.2), (1.4, 11.9), (-1.4, 11.9), (-2.2, 11.2), (-2.3, 9.8)]),
          (22.2, [(1.4, 8.6), (1.3, 9.6), (0.7, 10.1), (-0.7, 10.1), (-1.3, 9.6), (-1.4, 8.6)])]
    loft("C_canopy", cs, P['glass'], 0.0)
    canopy_frames("C_cf", [(x, [(y * 1.02, z + 0.02) for y, z in p]) for x, p in cs], P)
    slab("C_back", [(8, -3.0), (-22, -3.2), (-25, -2.0), (-25, 2.0), (-22, 3.2), (8, 3.0), (12, 0)], 9.4, 0.6, P['plate'], 0.12)
    collar(P, 2.0, 9.95)
    for s in (-1, 1):
        # inverted gull wing: root rises off the upper hull, bends at the engine knee, outer panel folds down into a landing leg
        wing_in = [(2, s * 4.6), (-12, s * 4.6), (-13, s * 12.0), (-5, s * 12.0)]
        if s < 0: wing_in = list(reversed(wing_in))
        slab(f"C_wingroot{s}", wing_in, 6.6, 1.1, P['plate'], 0.14)
        nacelle(f"C_eng{s}", -9, s * 13.6, 7.4, 13.0, 2.3, P, 10)
        fin(f"C_wingtip{s}", [(-4.5, 6.8), (-13.5, 6.8), (-16.5, 2.0), (-14.5, 0.9), (-8.5, 0.9), (-3.5, 3.5)], s * 15.6, 0.7, P['plate'], cant=18)
        leg(f"C_tipleg{s}", (-11.5, s * 17.8, 1.4), (-10, s * 18.0, 0.8), (-11.5, s * 18.1, 0), P, 0.6)
        # twin canted tail fins
        fin(f"C_tail{s}", [(-17, 9.6), (-26.5, 9.6), (-29, 14.0), (-25.5, 14.0)], s * 2.4, 0.5, P['plate'], cant=-22, pivot_z=9.6)
        # forward chine strake + belly legs
        leg(f"C_rleg{s}", (-19, s * 4.0, 2.6), (-17, s * 5.2, 1.3), (-19, s * 5.6, 0), P, 0.75)
        box(f"C_rcs{s}", (24, s * 1.4, 6.0), (0.8, 0.4, 0.4), P['dark'], 0.04)
    leg("C_nleg", (20, 0, 3.4), (21.6, 0, 1.6), (20.2, 0, 0), P, 0.6)
    box("C_sterndoor", (-26.05, 0, 5.0), (0.2, 4.6, 4.2), P['dark'], 0.05)
    stern_ramp(P, -26, 2.7, -29.2, 4.8)
    labels = [
        ("cockpit", "Raised cockpit, tandem seats, view over the nose", (18.5, 0, 11.0)),
        ("airlock", "Airlock + lift under the neck (roof hatch / belly)", (9.5, 0, 6.6)),
        ("collar", "Docking collar behind the neck", (2.0, 0, 10.6)),
        ("upper", "Upper deck: bunks, med bay + respawn bed, galley", (0, 0, 6.8)),
        ("lower", "Lower deck: hold + catwalk, engineering, suit room", (-21, 0, 3.6)),
        ("ramp", "Rear ramp under the tail", (-27.6, 0, 1.3)),
        ("bays", "Wing-root bays off the galley", (-1, -6.5, 7.7)),
        ("engines", "Engine pods at the wing knee swivel for hover", (-9, -13.6, 7.4)),
        ("wingleg", "Outer wings fold down as landing legs", (-12, -16.5, 3.4)),
        ("tail", "Twin canted tail fins", (-26, -4.0, 12.6)),
        ("rlegs", "Belly legs", (-19, -5.6, 0.3)),
    ]
    decks = [("lower deck", 2.2, -25.8, 18.0), ("upper deck", 5.3, -24.0, 10.0), ("cockpit", 9.0, 10.0, 21.0)]
    return labels, decks
