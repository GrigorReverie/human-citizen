"""Brask damage model (round 13, 2026-12-11).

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
            reactor_MW=24.0, o2_bottles=22, o2_hours_per_bottle=0.9,   # 4 crew + team of 4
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
               "side_bay_L": "same, left", "fuel_bay": "fuel + quantum drive blisters", "wing_R_front": "spars, fuel, hydraulic, power lines"}

ENVIRONMENTS = {   # outside pressure kPa, breathable?, gravity m/s2, air density kg/m3
    "ground":   dict(p=101.3, breathable=True,  g=9.81, rho=1.20, label="Landed, breathable air"),
    "thin_air": dict(p=22.0,  breathable=False, g=9.81, rho=0.30, label="High altitude / thin, toxic air"),
    "space":    dict(p=0.0,   breathable=False, g=0.0,  rho=0.0,  label="Space"),
}

# thresholds (cabin pressure kPa) the crew feel
P_ALARM, P_SUITS, P_ARMSTRONG = 75.0, 50.0, 6.3

# ------------------------------------------------------------------ damage events, one per thing the art shows
# effects: thrust{pod: factor}, lift{wing: factor}, breach{compartment: area m2}, o2_lost bottles, power factor,
# fuel_leak kg/s (until isolated), drag + yaw stability factors, flags
EVENTS = [
    # --- stage 1, light
    dict(id="graze_armour", stage=1, zone="armour_R", art="glancing hits on the blister + rear cheek (grazes)",
         effects=dict(armour_R=0.85), says="Armour scored, still whole."),
    dict(id="belly_scrape", stage=1, zone="belly", art="long belly scrape (hard set-down)",
         effects=dict(), says="Cosmetic. Paint and primer gone."),
    dict(id="pane_crack", stage=1, zone="cockpit", art="one cracked side pane",
         effects=dict(pane_risk=0.15), says="Pane holds; 15% chance per hard manoeuvre in vacuum that it lets go."),
    dict(id="pod2_rich", stage=1, zone="pod_2", art="soot streaks at engine 2's nozzles",
         effects=dict(thrust={"2": 0.92}, fuel_use=1.15), says="Engine 2 running rich: 92% thrust, +15% fuel."),
    # --- stage 2, heavy
    dict(id="baydoor_hang", stage=2, zone="side_bay_R", art="side-bay armour door hanging by one hinge",
         effects=dict(drag=1.06), says="Bay open to the air. Drag +6%, rattles at speed."),
    dict(id="bay_rounds", stage=2, zone="side_bay_R", art="two rounds through the blister (O2 bottles behind)",
         effects=dict(o2_lost=3), says="3 O2 bottles holed. Bay is unpressurised: no cabin venting."),
    dict(id="roof_fire", stage=2, zone="engineering", art="fire vented through the roof between the spine plates",
         effects=dict(breach={"engineering": 1.1}, power=0.6, fire_out_by_vent=True),
         says="Engineering open to the outside (1.1 m2). Power 60%. In vacuum the fire dies with the air."),
    dict(id="pod2_burst", stage=2, zone="pod_2", art="engine 2 burst outward, core visible; cheek gone",
         effects=dict(thrust={"2": 0.0}, fuel_leak=1.8, fire_risk=0.3), says="Engine 2 dead. Fuel feed leaking until the wing valve shuts."),
    dict(id="pod4_cheek", stage=2, zone="pod_4", art="rear-right armour cheek blown off",
         effects=dict(armour_pod4=0.0), says="Engine 4 runs, but bare: the next hit there goes into the core."),
    dict(id="wing_peel", stage=2, zone="wing_R_front", art="wing top panel peeled; spars, ribs, lines exposed",
         effects=dict(lift={"R_front": 0.8}, drag=1.05, hyd_exposed=True), says="Right front wing 80% lift; hydraulic lines exposed."),
    dict(id="gear_door", stage=2, zone="gear_R_front", art="outer gear door torn off on touchdown (on the ground)",
         effects=dict(drag=1.03), says="Leg works; the bay stays open in flight (+3% drag)."),
    dict(id="fin_bent", stage=2, zone="pod_4", art="rear-right fin bent 24 deg",
         effects=dict(yaw_stab=0.8), says="Yaw wanders; the autopilot holds it at a cost."),
    dict(id="pane_crack2", stage=2, zone="cockpit", art="second side pane cracked",
         effects=dict(pane_risk=0.3), says="Two cracked panes: 30% chance of losing one under load in vacuum."),
    # --- stage 3, wrecked
    dict(id="hull_breach", stage=3, zone="crew_deck", art="blister + hull breach: frames, deck, stores visible",
         effects=dict(breach={"crew_deck": 6.5}, o2_lost=8), says="Crew deck open (6.5 m2). 8 more O2 bottles gone."),
    dict(id="wing_break", stage=3, zone="wing_R_front", art="right front wing broken at the peeled bay; pod droops",
         effects=dict(lift={"R_front": 0.0}, thrust={"2": 0.0}, fuel_leak=3.5, flightworthy=False),
         says="Wing carries nothing. Fuel line torn: leaks until isolated."),
    dict(id="pane_gone", stage=3, zone="cockpit", art="cracked side pane shattered",
         effects=dict(breach={"cockpit": 0.55}), says="Cockpit open (0.55 m2): fly suited or from the backup seat."),
    dict(id="fin_antenna", stage=3, zone="spine", art="fin and antenna gone",
         effects=dict(yaw_stab=0.6, comms="short range only"), says="Long-range comms lost; yaw stability 60%."),
    dict(id="flank_plate", stage=3, zone="armour_R", art="flank plate hanging by its last bolt",
         effects=dict(armour_R=0.4, drag=1.04), says="Right side armour 40%."),
    dict(id="roof_fire_big", stage=3, zone="engineering", art="roof burn-through grows",
         effects=dict(breach={"engineering": 3.8}, power=0.35), says="Engineering open 3.8 m2. Power 35%: shields off."),
]

# parts the fixes take (the ship carries a small stock; the rest is bought at a port)
REPAIRS = {
    "graze_armour": ["armour filler x1"], "belly_scrape": [], "pane_crack": ["side pane x1"],
    "pod2_rich": ["injector set x1"], "baydoor_hang": ["hinge kit x1"], "bay_rounds": ["O2 bottle x3", "patch plate x2"],
    "roof_fire": ["patch plate x3", "wiring loom x2", "power coupling x1"], "pod2_burst": ["engine core (shop)", "cowl panel x2"],
    "pod4_cheek": ["armour cheek (shop)"], "wing_peel": ["skin panel x1", "hydraulic line x1"], "gear_door": ["gear door x1"],
    "fin_bent": ["fin (shop) or straighten"], "pane_crack2": ["side pane x1"], "hull_breach": ["frame section (shop)", "patch plate x6", "O2 bottle x8"],
    "wing_break": ["outer wing (shop)", "fuel line x1", "hydraulic line x1"], "pane_gone": ["side pane x1"],
    "fin_antenna": ["antenna mast x1"], "flank_plate": ["bolts + bracket x1"], "roof_fire_big": ["patch plate x6", "wiring loom x4"],
}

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

# ------------------------------------------------------------------ state per stage
def state(stage):
    ev = [e for e in EVENTS if e["stage"] <= stage]
    s = dict(thrust={k: 1.0 for k in SHIP["pods"]}, lift={"L_front": 1.0, "R_front": 1.0, "L_rear": 1.0, "R_rear": 1.0},
             breach={}, o2=SHIP["o2_bottles"], power=1.0, drag=1.0, yaw=1.0, fuel_leak=0.0, pane_risk=0.0,
             flightworthy=True, comms="full", fuel_use=1.0)
    for e in ev:
        fx = e["effects"]
        for k, v in fx.get("thrust", {}).items(): s["thrust"][k] = min(s["thrust"][k], v)
        for k, v in fx.get("lift", {}).items(): s["lift"][k] = min(s["lift"][k], v)
        for k, v in fx.get("breach", {}).items(): s["breach"][k] = max(s["breach"].get(k, 0), v)
        s["o2"] -= fx.get("o2_lost", 0); s["power"] = min(s["power"], fx.get("power", 1.0))
        s["drag"] *= fx.get("drag", 1.0); s["yaw"] = min(s["yaw"], fx.get("yaw_stab", 1.0))
        s["fuel_leak"] = max(s["fuel_leak"], fx.get("fuel_leak", 0.0)); s["pane_risk"] = max(s["pane_risk"], fx.get("pane_risk", 0.0))
        s["fuel_use"] *= fx.get("fuel_use", 1.0)
        if fx.get("flightworthy") is False: s["flightworthy"] = False
        if "comms" in fx: s["comms"] = fx["comms"]
    s["events"] = [e["id"] for e in ev]
    return s

def report(stage):
    s = state(stage); out = dict(stage=stage, state=s, env={})
    for ek, env in ENVIRONMENTS.items():
        r = dict(label=env["label"], compartments=vent_network(s["breach"], env["p"]) if s["breach"] else {})
        tw = hover(s["thrust"], SHIP["mass_t"], env["g"])
        lift_f = sum(s["lift"].values()) / 4
        r["hover_tw"] = tw
        r["can_hover"] = (tw is None) or (tw >= 1.05)
        r["landing_speed_ms"] = landing_speed(tw, lift_f, env) if s["flightworthy"] else None
        r["can_fly"] = s["flightworthy"] and (env["g"] == 0 or r["can_hover"] or (r["landing_speed_ms"] or 999) < 140)
        r["o2_hours"] = round(s["o2"] * SHIP["o2_hours_per_bottle"], 1)
        # crew: who needs a suit, and how soon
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
            name, _, n = p.rpartition(" x")
            if not name or not n.isdigit(): name, n = p, "1"
            cnt[name] = cnt.get(name, 0) + int(n)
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

def html_table(reps):
    names = ["clean", "light", "heavy", "wrecked"]
    rows = []
    for r in reps:
        s = r["state"]; sp = r["env"]["space"]["compartments"]; th = r["env"]["thin_air"]["compartments"]
        def vtxt(d):
            parts = []
            for c, v in d.items():
                nm = c.replace('_', ' ')
                if v["breached"]: parts.append(f"{nm}: open, helmets in {v['suits']:.0f} s" if "suits" in v else f"{nm}: open, down to {v['final_kPa']:.0f} kPa")
                else: parts.append(f"{nm}: hatch shut at {v['after_seal_kPa']:.0f} kPa")
            return "; ".join(parts) or "no venting"
        vent_sp, vent_th = vtxt(sp), vtxt(th)
        thr = " / ".join(f"{int(s['thrust'][k] * 100)}" for k in "1234")
        rows.append(f"<tr><td><b>{names[r['stage']]}</b></td><td>{thr}</td><td>{int(s['power'] * 100)}%</td>"
                    f"<td>{r['env']['ground']['o2_hours']} h</td><td>{vent_sp}</td><td>{vent_th}</td>"
                    f"<td>{verdict(r, 'ground')}</td><td>{verdict(r, 'space')}</td></tr>")
    return ("<table class='dm'><tr><th>State</th><th>Thrust % (engines 1/2/3/4)</th><th>Power</th><th>O2 reserve</th>"
            "<th>In space: venting</th><th>In thin air: venting</th><th>On a 1 g planet</th><th>In space</th></tr>" + "".join(rows) + "</table>")

if __name__ == "__main__":
    out_dir = sys.argv[1] if len(sys.argv) > 1 else os.path.dirname(os.path.abspath(__file__))
    reps = [report(st) for st in range(4)]
    data = dict(ship=SHIP, compartments=COMPARTMENTS, hatches=HATCHES, open_spaces=OPEN_SPACES, environments=ENVIRONMENTS,
                thresholds=dict(alarm=P_ALARM, suits=P_SUITS, armstrong=P_ARMSTRONG), events=EVENTS, repairs=REPAIRS, stages=reps)
    json.dump(data, open(os.path.join(out_dir, "damage_model.json"), "w"), indent=1)
    open(os.path.join(out_dir, "damage_table.html"), "w").write(html_table(reps))
    for r in reps:
        print(f"--- stage {r['stage']}: thrust {r['state']['thrust']} power {r['state']['power']} O2 {r['state']['o2']} breach {r['state']['breach']}")
        for ek in ENVIRONMENTS:
            e = r["env"][ek]; print(f"   {ek:8s} {verdict(r, ek)} | vent {e['compartments']} | fire {e['fire']}")
        print("   repairs:", ", ".join(r["repairs"]))
