"""Brask damage model (round 14, 2026-12-11): damage per ZONE (13 zones x levels 0-3), presets 0-3 = the round 13 story.

What the art shows is what the ship suffers. Every damage mark in art.py (holes, missing parts, hanging doors)
belongs to a ZONE; each zone feeds SYSTEMS (thrust, lift, power, life support, fuel, flight control, comms) and,
when it opens a pressurised COMPARTMENT, starts atmosphere venting through a choked orifice.

Plain Python, no Blender: the game reads damage_model.json (written by `python damage_model.py`), or ports the
same few formulas. Numbers are first-pass, tuned by the team (Sam systems, Pip balance) and easy to change here.

Run: python damage_model.py [out_dir]  -> damage_model.json + damage_table.html + a printed report.
"""
import json, math, os, sys

# ------------------------------------------------------------------ ship
SHIP = dict(mass_t=260.0,            # loaded (empty ~210 t + 50 t cargo)
            pod_thrust_MN=1.05,      # each of 4 pods, at full power
            pods={"1": dict(x=9.9, y=14.6, side="left"), "2": dict(x=9.9, y=-14.6, side="right"),
                  "3": dict(x=-21.1, y=15.0, side="left"), "4": dict(x=-21.1, y=-15.0, side="right")},
            cg_x=-5.6,               # midway between front and rear pods, so equal thrust balances
            wing_area_m2=220.0, cl_max=0.62, cd0=0.032,
            reactor_MW=24.0, o2_bottles=44, o2_hours_per_bottle=0.45,  # 22 per side bay; 4 crew + team of 4
            fuel_t=38.0)

# pressurised compartments (volume m3) and the hatches between them (auto-seal when one side drops fast)
COMPARTMENTS = {
    "cockpit":     dict(V=42.0,   note="flight deck, glazed"),
    "crew_deck":   dict(V=880.0,  note="upper deck: galley, mess, med bay, cabins (x -12..13, z 5.4+)"),
    "engineering": dict(V=260.0,  note="reactor, power, shield room (x 0..8, under the roof spine)"),
    "hold":        dict(V=1320.0, note="lower deck cargo hold + ramp (x -22..-8)"),
}
HATCHES = [("cockpit", "crew_deck"), ("crew_deck", "engineering"), ("crew_deck", "hold"), ("engineering", "hold")]
HATCH_SEAL_S = 4.0           # pressure hatches swing shut this long after a fast drop is sensed
FAST_DROP_KPA_S = 0.5

# unpressurised spaces: damage there costs stores or systems, never cabin air
OPEN_SPACES = {"side_bay_R": "O2 bottles, scrubber canisters, manifold (armoured blister, right)",
               "side_bay_L": "same, left", "fuel_bay": "fuel + quantum drive blisters", "wings": "spars, fuel, hydraulic, power lines",
               "avionics_bay": "under the cockpit floor: scanner, radar, flight computers (nose)"}

ENVIRONMENTS = {   # outside pressure kPa, breathable?, gravity m/s2, air density kg/m3
    "ground":   dict(p=101.3, breathable=True,  g=9.81, rho=1.20, label="Landed, breathable air"),
    "thin_air": dict(p=22.0,  breathable=False, g=9.81, rho=0.30, label="High altitude / thin, toxic air"),
    "space":    dict(p=0.0,   breathable=False, g=0.0,  rho=0.0,  label="Space"),
}

# thresholds (cabin pressure kPa) the crew feel
P_ALARM, P_SUITS, P_ARMSTRONG = 75.0, 50.0, 6.3

# ------------------------------------------------------------------ damage zones (round 14: every zone has its own level)
# level 0 clean, 1 light, 2 heavy, 3 wrecked. Sides: L = +y (left/port), R = -y (right/starboard).
# Pods: 1 front-left, 2 front-right, 3 rear-left, 4 rear-right (stencilled ENG 1-4 on the cheeks).
# box = hit boxes in model coordinates (metres, before the 2.4 m gear lift): (x0, x1, y0, y1, z0, z1). The game maps a hit
# to a zone with these; the export uses the same boxes to cut the switchable damage panels.
LEVELS = ["clean", "light", "heavy", "wrecked"]
def _mir(b, s):
    x0, x1, y0, y1, z0, z1 = b
    return (x0, x1, y0, y1, z0, z1) if s < 0 else (x0, x1, -y1, -y0, z0, z1)
ZONES = {}
for n, (front, s) in {"1": (True, 1), "2": (True, -1), "3": (False, 1), "4": (False, -1)}.items():
    b = (2.8, 16.0, -18.6, -12.0, 3.8, 10.6) if front else (-28.4, -14.8, -18.6, -12.2, 5.4, 13.4)
    ZONES[f"pod_{n}"] = dict(label=f"Engine {n}", kind="pod", side="L" if s > 0 else "R", front=front, pod=n, box=[_mir(b, s)])
for w, (front, s, pod) in {"FL": (True, 1, "1"), "FR": (True, -1, "2"), "RL": (False, 1, "3"), "RR": (False, -1, "4")}.items():
    b = [(2.4, 15.6, -12.0, -5.8, 5.2, 9.4), (5.6, 14.2, -10.4, -5.8, 0.2, 5.2)] if front else \
        [(-26.8, -13.0, -12.2, -6.2, 6.6, 10.8), (-24.6, -17.8, -10.6, -6.2, 0.2, 6.6)]   # wing, gear sponson under it
    ZONES[f"wing_{w}"] = dict(label=f"{'Front' if front else 'Rear'} {'left' if s > 0 else 'right'} wing + gear", kind="wing",
                              side="L" if s > 0 else "R", front=front, pod=pod, box=[_mir(x, s) for x in b])
for sd, s in (("L", 1), ("R", -1)):
    ZONES[f"side_bay_{sd}"] = dict(label=f"Side bay {'left' if s > 0 else 'right'} (O2 stores) + flank", kind="side_bay", side=sd,
                                   box=[_mir((-13.4, 5.2, -9.6, -6.2, 3.8, 9.4), s)])
ZONES["roof"] = dict(label="Roof spine + engineering", kind="roof", side=None, box=[(-1.0, 8.4, -4.4, 4.4, 9.4, 12.6)])
ZONES["cockpit"] = dict(label="Cockpit + nose (avionics bay)", kind="cockpit", side=None, box=[(14.2, 29.5, -6.0, 6.0, 1.6, 9.4)])
ZONES["hold"] = dict(label="Cargo hold + belly", kind="hold", side=None, box=[(-24.4, -13.6, -8.2, 8.2, 1.2, 9.6), (-13.6, 15.0, -6.6, 6.6, 0.6, 2.4), (-24.4, -13.6, -6.2, 6.2, 9.6, 12.4)])
ZONE_IDS = list(ZONES)

# effects: thrust{pod: factor}, lift{wing: factor}, breach{compartment: area m2}, o2_lost bottles, power factor,
# fuel_leak kg/s (until isolated), drag + yaw stability factors, sensors factor, cargo_lost fraction, flags.
# Events are cumulative inside a zone: level 3 also has the level 1 and 2 events.
WING_KEY = {"FL": "L_front", "FR": "R_front", "RL": "L_rear", "RR": "R_rear"}
def _events():
    ev = []
    for z, d in ZONES.items():
        k = d["kind"]; side = "left" if d.get("side") == "L" else "right"
        if k == "pod":
            n = d["pod"]; rear = not d["front"]
            ev += [dict(id=f"pod{n}_rich", zone=z, level=1, art=f"soot streaks at engine {n}'s nozzles, grazed cheek",
                        effects=dict(thrust={n: 0.92}, fuel_use=1.15), says=f"Engine {n} running rich: 92% thrust, +15% fuel."),
                   dict(id=f"pod{n}_cheek", zone=z, level=2, art=f"engine {n} armour cheek blown off" + (", fin bent 24 deg" if rear else ""),
                        effects=dict(thrust={n: 0.85}, **({"yaw_stab": 0.85} if rear else {})),
                        says=f"Engine {n} bare and derated to 85%; the next hit there goes into the core." + (" Yaw wanders." if rear else "")),
                   dict(id=f"pod{n}_burst", zone=z, level=3, art=f"engine {n} burst outward, core visible" + (", fin gone" if rear else ""),
                        effects=dict(thrust={n: 0.0}, fuel_leak=1.8, fire_risk=0.3, **({"yaw_stab": 0.7} if rear else {})),
                        says=f"Engine {n} dead. Fuel feed leaking until the wing valve shuts.")]
        elif k == "wing":
            w = z[5:]; key = WING_KEY[w]; n = d["pod"]
            ev += [dict(id=f"wing{w}_graze", zone=z, level=1, art="scorched, grazed top skin", effects=dict(drag=1.01), says="Cosmetic."),
                   dict(id=f"wing{w}_peel", zone=z, level=2, art="top panel peeled: spars, ribs, lines exposed",
                        effects=dict(lift={key: 0.8}, drag=1.05, hyd_exposed=True), says=f"{d['label'].split(' +')[0]} 80% lift; hydraulic lines exposed."),
                   dict(id=f"gear{w}_door", zone=z, level=2, art="outer gear door torn off (lies on the ground when landed)",
                        effects=dict(drag=1.03), says="Leg works; the bay stays open in flight (+3% drag)."),
                   dict(id=f"wing{w}_break", zone=z, level=3, art=f"wing broken at the peeled bay; engine {n} droops 16 deg",
                        effects=dict(lift={key: 0.0}, thrust={n: 0.0}, fuel_leak=3.5, flightworthy=False),
                        says="Wing carries nothing. Fuel line torn: leaks until isolated.")]
        elif k == "side_bay":
            ev += [dict(id=f"bay{d['side']}_graze", zone=z, level=1, art="glancing hits on the blister", effects=dict(armour=0.85),
                        says="Armour scored, still whole."),
                   dict(id=f"bay{d['side']}_door", zone=z, level=2, art="side-bay armour door hanging by one hinge", effects=dict(drag=1.06),
                        says="Bay open to the air. Drag +6%, rattles at speed."),
                   dict(id=f"bay{d['side']}_rounds", zone=z, level=2, art="two rounds through the blister (O2 bottles behind)",
                        effects=dict(o2_lost=3), says="3 O2 bottles holed. The bay is unpressurised: no cabin venting."),
                   dict(id=f"bay{d['side']}_breach", zone=z, level=3, art="door gone, blister + hull breach (frames, deck, stores visible)",
                        effects=dict(breach={"crew_deck": 6.5}, o2_lost=8), says="Crew deck open (6.5 m2). 8 more O2 bottles gone."),
                   dict(id=f"bay{d['side']}_plate", zone=z, level=3, art="flank plate hanging by its last bolt", effects=dict(armour=0.4, drag=1.04),
                        says=f"The {side} side armour is down to 40%.")]
        elif k == "roof":
            ev += [dict(id="roof_scorch", zone=z, level=1, art="scorched spine plates", effects=dict(power=0.95), says="Radiator spine scorched: power 95%."),
                   dict(id="roof_fire", zone=z, level=2, art="fire vented through the roof between the spine plates",
                        effects=dict(breach={"engineering": 1.1}, power=0.6, fire_out_by_vent=True),
                        says="Engineering open to the outside (1.1 m2). Power 60%. In vacuum the fire dies with the air."),
                   dict(id="roof_burn", zone=z, level=3, art="roof burn-through grows, antenna mast gone",
                        effects=dict(breach={"engineering": 3.8}, power=0.35, comms="short range only"),
                        says="Engineering open 3.8 m2. Power 35%: shields off. Long-range comms lost.")]
        elif k == "cockpit":
            ev += [dict(id="pane_crack", zone=z, level=1, art="one cracked side pane", effects=dict(pane_risk=0.15),
                        says="Pane holds; 15% chance per hard manoeuvre in vacuum that it lets go."),
                   dict(id="pane_crack2", zone=z, level=2, art="second side pane cracked", effects=dict(pane_risk=0.3),
                        says="Two cracked panes: 30% chance of losing one under load in vacuum."),
                   dict(id="nose_rounds", zone=z, level=2, art="two rounds through the nose skin into the avionics bay",
                        effects=dict(sensors=0.5), says="Avionics hit: scanner and radar range halved."),
                   dict(id="pane_gone", zone=z, level=3, art="cracked side pane shattered", effects=dict(breach={"cockpit": 0.55}),
                        says="Cockpit open (0.55 m2): fly suited or from the backup seat."),
                   dict(id="nose_breach", zone=z, level=3, art="nose skin torn open: frames, avionics racks, lift shaft visible",
                        effects=dict(sensors=0.0), says="Avionics bay wrecked: scanner and radar dead.")]
        elif k == "hold":
            ev += [dict(id="belly_scrape", zone=z, level=1, art="long belly scrape + grazes on the hold roof", effects=dict(),
                        says="Cosmetic. Paint and primer gone."),
                   dict(id="hold_rounds", zone=z, level=2, art="two rounds through the hold roof (strafed from above)", effects=dict(breach={"hold": 0.25}, cargo_lost=0.1),
                        says="Hold leaking slowly (0.25 m2); some cargo hit."),
                   dict(id="hold_breach", zone=z, level=3, art="hold roof torn open: frames and cargo visible",
                        effects=dict(breach={"hold": 4.5}, cargo_lost=0.35), says="Hold open (4.5 m2). A third of the cargo is lost or ruined.")]
    return ev
EVENTS = _events()

# the round 12/13 story as presets: raiders caught the ship on its right side in flight, engine 2 burst,
# a fire in engineering vented through the roof, then a hard landing.
PRESETS = {
    0: {},
    1: {"pod_2": 1, "side_bay_R": 1, "cockpit": 1, "hold": 1},
    2: {"pod_2": 3, "pod_4": 2, "wing_FR": 2, "side_bay_R": 2, "roof": 2, "cockpit": 2, "hold": 1},
    3: {"pod_2": 3, "pod_4": 3, "wing_FR": 3, "side_bay_R": 3, "roof": 3, "cockpit": 3, "hold": 2},
}
# a few other mixes the game can produce (used for the tests + the table)
MIXES = {
    "left engines shot out": {"pod_1": 3, "pod_3": 2, "wing_FL": 1, "side_bay_L": 1},
    "nose-first crash": {"cockpit": 3, "wing_FL": 2, "wing_FR": 2, "hold": 1},
    "hold raid": {"hold": 3, "side_bay_L": 2, "side_bay_R": 2},
    "rear wing lost": {"wing_RL": 3, "pod_3": 2, "roof": 1},
}

# parts the fixes take (the ship carries a small stock; the rest is bought at a port)
def _repairs():
    r = {}
    for e in EVENTS:
        i = e["id"]
        r[i] = ({"rich": ["injector set x1"], "cheek": ["armour cheek (shop)"], "burst": ["engine core (shop)", "cowl panel x2"],
                 "graze": ["armour filler x1"], "peel": ["skin panel x1", "hydraulic line x1"], "door": ["hinge kit x1"],
                 "rounds": ["O2 bottle x3", "patch plate x2"], "breach": ["frame section (shop)", "patch plate x6", "O2 bottle x8"],
                 "plate": ["bolts + bracket x1"], "break": ["outer wing (shop)", "fuel line x1", "hydraulic line x1"]}
                .get(i.split("_")[-1], []))
        if i.startswith("gear"): r[i] = ["gear door x1"]
        if i.startswith("pod") and i.endswith("cheek") and e["zone"] in ("pod_3", "pod_4"): r[i] = r[i] + ["fin (shop) or straighten"]
    r.update({"roof_scorch": [], "roof_fire": ["patch plate x3", "wiring loom x2", "power coupling x1"],
              "roof_burn": ["patch plate x6", "wiring loom x4", "antenna mast x1"], "pane_crack": ["side pane x1"], "pane_crack2": ["side pane x1"],
              "nose_rounds": ["avionics card x2", "patch plate x2"], "pane_gone": ["side pane x1"],
              "nose_breach": ["avionics rack (shop)", "patch plate x4"], "belly_scrape": [], "hold_rounds": ["patch plate x2"],
              "hold_breach": ["frame section (shop)", "patch plate x6"]})
    for e in EVENTS:
        if e["id"].startswith("wing") and e["id"].endswith("graze"): r[e["id"]] = []
        if e["id"].startswith("bay") and e["id"].endswith("graze"): r[e["id"]] = ["armour filler x1"]
    return r
REPAIRS = _repairs()

# ------------------------------------------------------------------ physics
GAMMA, R_AIR, T_CABIN, CD = 1.4, 287.0, 293.0, 0.62

def mass_flow(p_in, p_out, area):
    """kg/s of air through a hole (orifice, discharge coefficient CD). Choked below the critical ratio."""
    if p_in <= p_out or area <= 0: return 0.0
    p_in, p_out = p_in * 1000.0, p_out * 1000.0
    crit = (2 / (GAMMA + 1)) ** (GAMMA / (GAMMA - 1))
    rho = p_in / (R_AIR * T_CABIN)
    if p_out / p_in <= crit:   # choked: sonic in the hole
        return CD * area * p_in * math.sqrt(GAMMA / (R_AIR * T_CABIN)) * (2 / (GAMMA + 1)) ** ((GAMMA + 1) / (2 * (GAMMA - 1)))
    r = p_out / p_in
    return CD * area * math.sqrt(2 * rho * p_in * (GAMMA / (GAMMA - 1)) * (r ** (2 / GAMMA) - r ** ((GAMMA + 1) / GAMMA)))

def vent(V, area, p_out, p0=101.3, t_max=3600.0):
    """pressure history of one sealed compartment venting through `area`. Returns times (s) to the thresholds."""
    m = p0 * 1000 * V / (R_AIR * T_CABIN); t = 0.0; p = p0; out = {}
    marks = [("alarm", P_ALARM), ("suits", P_SUITS), ("armstrong", P_ARMSTRONG)]
    while t < t_max:
        md = mass_flow(p, p_out, area)
        if md <= 1e-6: break
        dt = max(0.01, min(2.0, 0.02 * m / md))
        m -= md * dt; t += dt; p = m * R_AIR * T_CABIN / V / 1000
        for k, lim in marks:
            if k not in out and p <= lim: out[k] = round(t, 1)
    out["final_kPa"] = round(max(p, p_out), 1)
    return out

HATCH_AREA = 1.6   # m2, an open pressure hatch

def vent_network(breach, p_out, t_end=120.0):
    """all compartments at once: air leaves through the breaches and flows between rooms through open hatches.
    A hatch shuts HATCH_SEAL_S after either side drops faster than FAST_DROP_KPA_S. Returns per room:
    seconds to the alarm / suits / Armstrong marks (None if never), pressure when the hatches have shut, final pressure."""
    rooms = list(COMPARTMENTS); V = {c: COMPARTMENTS[c]["V"] for c in rooms}
    m = {c: 101.3 * 1000 * V[c] / (R_AIR * T_CABIN) for c in rooms}
    P = lambda c: m[c] * R_AIR * T_CABIN / V[c] / 1000
    shut_at = {h: None for h in HATCHES}; sensed = {h: None for h in HATCHES}
    marks = {c: {} for c in rooms}; t = 0.0; prev = {c: P(c) for c in rooms}; seal_p = {}
    dt = 0.01
    while t < t_end:
        flow = {c: 0.0 for c in rooms}
        for c, a in breach.items(): flow[c] -= mass_flow(P(c), p_out, a)
        for h in HATCHES:
            if shut_at[h] is not None and t >= shut_at[h]: continue
            a_, b_ = h; pa, pb = P(a_), P(b_)
            md = mass_flow(max(pa, pb), min(pa, pb), HATCH_AREA)
            if pa > pb: flow[a_] -= md; flow[b_] += md
            else: flow[b_] -= md; flow[a_] += md
        for c in rooms: m[c] = max(0.0, m[c] + flow[c] * dt)
        t += dt
        for c in rooms:
            p = P(c); rate = (prev[c] - p) / dt; prev[c] = p
            for k, lim in (("alarm", P_ALARM), ("suits", P_SUITS), ("armstrong", P_ARMSTRONG)):
                if k not in marks[c] and p <= lim: marks[c][k] = round(t, 1)
            for h in HATCHES:
                if c in h and sensed[h] is None and rate > FAST_DROP_KPA_S:
                    sensed[h] = t; shut_at[h] = t + HATCH_SEAL_S
        if all(s is not None and t >= s + 0.5 for s in shut_at.values()) and not seal_p:
            seal_p = {c: round(P(c), 1) for c in rooms}
        if t > 10: dt = 0.05
    out = {}
    for c in rooms:
        if c in breach or P(c) < 100.0:
            out[c] = dict(marks[c], after_seal_kPa=seal_p.get(c, round(P(c), 1)), final_kPa=round(max(P(c), p_out), 1), breached=c in breach)
    return out

def hover(thrust, mass_t, g):
    """best balanced hover thrust with pods out (pitch + roll balance about the CG), as thrust/weight."""
    if g <= 0: return None
    T = {k: SHIP["pod_thrust_MN"] * thrust.get(k, 1.0) for k in SHIP["pods"]}
    a = SHIP["pods"]["1"]["x"] - SHIP["cg_x"]; b = SHIP["cg_x"] - SHIP["pods"]["3"]["x"]
    # pitch: (T1+T2) a = (T3+T4) b ; roll: T1+T3 = T2+T4 (pods mirror in y). Scan for the largest balanced total.
    best = 0.0; n = 60
    for i in range(n + 1):
        t1 = T["1"] * i / n
        for j in range(n + 1):
            t2 = T["2"] * j / n
            front = t1 + t2; rear = front * a / b
            # split rear so roll balances: t3 - t4 = t2 - t1
            t3 = (rear + (t2 - t1)) / 2; t4 = rear - t3
            if t3 < -1e-9 or t4 < -1e-9 or t3 > T["3"] + 1e-9 or t4 > T["4"] + 1e-9: continue
            best = max(best, front + rear)
    W = mass_t * 1000 * g / 1e6
    return round(best / W, 2)

def landing_speed(tw, lift_factor, env):
    """if hover can't hold the ship, the wings must: forward speed for the rest of the weight (m/s)."""
    if env["g"] <= 0 or env["rho"] <= 0: return None
    if tw is not None and tw >= 1.05: return 0.0
    need = SHIP["mass_t"] * 1000 * env["g"] * (1 - min(tw or 0, 1.0) * 0.9)
    L1 = 0.5 * env["rho"] * SHIP["wing_area_m2"] * SHIP["cl_max"] * lift_factor
    return round(math.sqrt(need / L1), 0) if L1 > 0 else None

# ------------------------------------------------------------------ state of a damage mix
def norm(zones):
    """zones = {zone: level} or a preset number (0-3). Unknown zones raise; levels clamp to 0..3."""
    if isinstance(zones, int): zones = PRESETS[zones]
    out = {}
    for z, l in (zones or {}).items():
        if z not in ZONES: raise KeyError(f"unknown damage zone {z!r}; zones: {', '.join(ZONE_IDS)}")
        l = max(0, min(3, int(l)))
        if l: out[z] = l
    return out

def events_for(zones):
    zones = norm(zones)
    return [e for e in EVENTS if e["level"] <= zones.get(e["zone"], 0)]

def state(zones):
    zones = norm(zones); ev = events_for(zones)
    s = dict(thrust={k: 1.0 for k in SHIP["pods"]}, lift={"L_front": 1.0, "R_front": 1.0, "L_rear": 1.0, "R_rear": 1.0},
             breach={}, o2=SHIP["o2_bottles"], power=1.0, drag=1.0, yaw=1.0, fuel_leak=0.0, pane_risk=0.0,
             flightworthy=True, comms="full", fuel_use=1.0, sensors=1.0, cargo_lost=0.0, armour={"L": 1.0, "R": 1.0})
    for e in ev:
        fx = e["effects"]
        for k, v in fx.get("thrust", {}).items(): s["thrust"][k] = min(s["thrust"][k], v)
        for k, v in fx.get("lift", {}).items(): s["lift"][k] = min(s["lift"][k], v)
        for k, v in fx.get("breach", {}).items(): s["breach"][k] = s["breach"].get(k, 0) + v if e["id"].endswith("breach") and e["id"].startswith("bay") else max(s["breach"].get(k, 0), v)
        s["o2"] -= fx.get("o2_lost", 0); s["power"] = min(s["power"], fx.get("power", 1.0))
        s["drag"] *= fx.get("drag", 1.0); s["yaw"] = min(s["yaw"], fx.get("yaw_stab", 1.0))
        s["fuel_leak"] += fx.get("fuel_leak", 0.0); s["pane_risk"] = max(s["pane_risk"], fx.get("pane_risk", 0.0))
        s["fuel_use"] *= fx.get("fuel_use", 1.0); s["sensors"] = min(s["sensors"], fx.get("sensors", 1.0))
        s["cargo_lost"] = max(s["cargo_lost"], fx.get("cargo_lost", 0.0))
        if "armour" in fx:
            sd = ZONES[e["zone"]]["side"]; s["armour"][sd] = min(s["armour"][sd], fx["armour"])
        if fx.get("flightworthy") is False: s["flightworthy"] = False
        if "comms" in fx: s["comms"] = fx["comms"]
    s["o2"] = max(0, s["o2"]); s["drag"] = round(s["drag"], 3); s["fuel_use"] = round(s["fuel_use"], 3)
    s["events"] = [e["id"] for e in ev]; s["zones"] = zones
    return s

def report(zones, name=""):
    s = state(zones); out = dict(name=name, zones=s["zones"], state=s, env={})
    for ek, env in ENVIRONMENTS.items():
        r = dict(label=env["label"], compartments=vent_network(s["breach"], env["p"]) if s["breach"] else {})
        tw = hover(s["thrust"], SHIP["mass_t"], env["g"])
        lift_f = sum(s["lift"].values()) / 4
        r["hover_tw"] = tw
        r["can_hover"] = (tw is None) or (tw >= 1.05)
        r["landing_speed_ms"] = landing_speed(tw, lift_f, env) if s["flightworthy"] else None
        r["can_fly"] = s["flightworthy"] and (env["g"] == 0 or r["can_hover"] or (r["landing_speed_ms"] or 999) < 140)
        r["o2_hours"] = round(s["o2"] * SHIP["o2_hours_per_bottle"], 1)
        suits = []
        for c, v in r["compartments"].items():
            if "suits" in v: suits.append(f"{c}: helmets on within {v['suits']:.0f} s")
            elif v["final_kPa"] < P_ALARM: suits.append(f"{c}: alarm, thin air")
        safe = [c for c in COMPARTMENTS if c not in r["compartments"]]
        if s["breach"] and safe: suits.append("safe rooms: " + ", ".join(safe))
        r["suits"] = suits
        r["fire"] = ("out (no air)" if (env["p"] < 10 and "engineering" in s["breach"]) else
                     "burning: crew fights it" if "engineering" in s["breach"] else "none")
        out["env"][ek] = r
    cnt = {}
    for e in s["events"]:
        for p in REPAIRS.get(e, []):
            name_, _, n = p.rpartition(" x")
            if not name_ or not n.isdigit(): name_, n = p, "1"
            cnt[name_] = cnt.get(name_, 0) + int(n)
    out["repairs"] = [k if (k.endswith(")") or " or " in k) else f"{k} x{v}" for k, v in cnt.items()]
    return out

def verdict(r, ek):
    e = r["env"][ek]; s = r["state"]
    if not s["flightworthy"]: return "Not flightworthy. Stay put, seal, call for help."
    if ek == "space":
        return "Flies (no gravity to fight). " + ("Venting: seal and suit up." if s["breach"] else "Holding air.")
    if e["can_hover"]: return f"Hovers (T/W {e['hover_tw']})."
    if e["landing_speed_ms"] and e["landing_speed_ms"] < 140: return f"Can't hover (T/W {e['hover_tw']}): running landing at {e['landing_speed_ms']:.0f} m/s."
    return f"Can't hover (T/W {e['hover_tw']}) and air too thin for a running landing."

def _vtxt(d):
    parts = []
    for c, v in d.items():
        nm = c.replace('_', ' ')
        if v["breached"]: parts.append(f"{nm}: open, helmets in {v['suits']:.0f} s" if "suits" in v else f"{nm}: open, down to {v['final_kPa']:.0f} kPa")
        else: parts.append(f"{nm}: hatch shut at {v['after_seal_kPa']:.0f} kPa")
    return "; ".join(parts) or "no venting"

def zone_txt(z):
    return ", ".join(f"{ZONES[k]['label'].split(' (')[0].split(' +')[0]} {LEVELS[v]}" for k, v in z.items()) or "no damage"

def html_table(reps):
    rows = []
    for r in reps:
        s = r["state"]; sp = r["env"]["space"]["compartments"]; th = r["env"]["thin_air"]["compartments"]
        thr = " / ".join(f"{int(s['thrust'][k] * 100)}" for k in "1234")
        rows.append(f"<tr><td><b>{r['name']}</b><br><small>{zone_txt(r['zones'])}</small></td><td>{thr}</td><td>{int(s['power'] * 100)}%</td>"
                    f"<td>{r['env']['ground']['o2_hours']} h</td><td>{_vtxt(sp)}</td><td>{_vtxt(th)}</td>"
                    f"<td>{verdict(r, 'ground')}</td><td>{verdict(r, 'space')}</td></tr>")
    return ("<table class='dm'><tr><th>Damage</th><th>Thrust % (engines 1/2/3/4)</th><th>Power</th><th>O2 reserve</th>"
            "<th>In space: venting</th><th>In thin air: venting</th><th>On a 1 g planet</th><th>In space</th></tr>" + "".join(rows) + "</table>")

def html_zones():
    """one row per zone: what light / heavy / wrecked look like and do."""
    rows = []
    for z, d in ZONES.items():
        cells = []
        for l in (1, 2, 3):
            ev = [e for e in EVENTS if e["zone"] == z and e["level"] == l]
            cells.append("<br>".join(f"<b>{e['art']}</b>: {e['says']}" for e in ev))
        rows.append(f"<tr><td><b>{d['label']}</b><br><small>{z}</small></td>" + "".join(f"<td>{c}</td>" for c in cells) + "</tr>")
    return ("<table class='dm'><tr><th>Zone</th><th>Light</th><th>Heavy</th><th>Wrecked</th></tr>" + "".join(rows) + "</table>")

def check():
    """self-test: every zone has all 3 levels, presets + mixes run, physics sane."""
    for z in ZONES:
        for l in (1, 2, 3): assert any(e["zone"] == z and e["level"] == l for e in EVENTS), (z, l)
    assert len({e["id"] for e in EVENTS}) == len(EVENTS), "duplicate event ids"
    for e in EVENTS: assert e["id"] in REPAIRS, e["id"]
    r0 = report(0); assert r0["env"]["ground"]["can_hover"] and not r0["env"]["ground"]["compartments"]
    r3 = report(3); assert not r3["state"]["flightworthy"]
    one = report({"pod_2": 3}); assert one["state"]["thrust"]["2"] == 0 and one["env"]["ground"]["hover_tw"] < 1.05
    mir = report({"pod_1": 3}); assert mir["env"]["ground"]["hover_tw"] == one["env"]["ground"]["hover_tw"], "left/right not symmetric"
    both = state({"side_bay_L": 3, "side_bay_R": 3}); assert both["breach"]["crew_deck"] == 13.0 and both["o2"] == SHIP["o2_bottles"] - 22
    try: norm({"engine9": 1}); raise AssertionError("bad zone accepted")
    except KeyError: pass
    return True

if __name__ == "__main__":
    out_dir = sys.argv[1] if len(sys.argv) > 1 else os.path.dirname(os.path.abspath(__file__))
    check()
    reps = [report(PRESETS[st], f"Story stage {st}: {LEVELS[st]}") for st in range(4)] + [report(z, n) for n, z in MIXES.items()]
    zone_table = {z: {str(l): report({z: l}) for l in (1, 2, 3)} for z in ZONES}
    data = dict(ship=SHIP, compartments=COMPARTMENTS, hatches=HATCHES, open_spaces=OPEN_SPACES, environments=ENVIRONMENTS,
                thresholds=dict(alarm=P_ALARM, suits=P_SUITS, armstrong=P_ARMSTRONG), levels=LEVELS, zones=ZONES, events=EVENTS,
                repairs=REPAIRS, presets={str(k): v for k, v in PRESETS.items()}, mixes=MIXES, reports=reps,
                single_zone={z: {l: dict(thrust=r["state"]["thrust"], breach=r["state"]["breach"], power=r["state"]["power"],
                                         hover_tw_1g=r["env"]["ground"]["hover_tw"], flightworthy=r["state"]["flightworthy"])
                                 for l, r in v.items()} for z, v in zone_table.items()})
    json.dump(data, open(os.path.join(out_dir, "damage_model.json"), "w"), indent=1)
    open(os.path.join(out_dir, "damage_table.html"), "w").write(html_table(reps) + "\n" + html_zones())
    for r in reps:
        print(f"--- {r['name']}: {zone_txt(r['zones'])}\n   thrust {r['state']['thrust']} power {r['state']['power']} O2 {r['state']['o2']} breach {r['state']['breach']}")
        for ek in ENVIRONMENTS:
            e = r["env"][ek]; print(f"   {ek:8s} {verdict(r, ek)} | vent {e['compartments']} | fire {e['fire']}")
        print("   repairs:", ", ".join(r["repairs"]))
