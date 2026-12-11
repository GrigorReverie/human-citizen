extends RefCounted
class_name DamageModel
## The Brask's damage rules, read from damage_model.json (written by brask-r10/damage_model.py).
## Ports state(), hover() and landing_speed() one to one, and runs the air venting live
## (same choked-orifice formula and hatch rule as vent_network(), stepped in real time).

const GAMMA := 1.4
const R_AIR := 287.0
const T_CABIN := 293.0
const CD := 0.62
const HATCH_AREA := 1.6
const HATCH_SEAL_S := 4.0
const FAST_DROP_KPA_S := 0.5

var data: Dictionary
var ship: Dictionary
var events: Array
var zones: Dictionary
var envs: Dictionary
var thresholds: Dictionary
var repairs: Dictionary
var compartments: Dictionary
var hatches: Array


func _init(path := "res://ships/brask/damage_model.json") -> void:
	data = JSON.parse_string(FileAccess.get_file_as_string(path))
	ship = data["ship"]
	events = data["events"]
	zones = data["zones"]
	envs = data["environments"]
	thresholds = data["thresholds"]
	repairs = data["repairs"]
	compartments = data["compartments"]
	hatches = data["hatches"]


func events_for(levels: Dictionary) -> Array:
	var out := []
	for e in events:
		if int(e["level"]) <= int(levels.get(e["zone"], 0)):
			out.append(e)
	return out


## Same as damage_model.state(zones) in Python.
func state(levels: Dictionary) -> Dictionary:
	var s := {
		"thrust": {"1": 1.0, "2": 1.0, "3": 1.0, "4": 1.0},
		"lift": {"L_front": 1.0, "R_front": 1.0, "L_rear": 1.0, "R_rear": 1.0},
		"breach": {}, "o2": float(ship["o2_bottles"]), "power": 1.0, "drag": 1.0, "yaw": 1.0,
		"fuel_leak": 0.0, "pane_risk": 0.0, "flightworthy": true, "comms": "full", "fuel_use": 1.0,
		"sensors": 1.0, "cargo_lost": 0.0, "armour": {"L": 1.0, "R": 1.0}, "events": [], "says": [],
	}
	for e in events_for(levels):
		var fx: Dictionary = e["effects"]
		for k in fx.get("thrust", {}):
			s["thrust"][k] = minf(s["thrust"][k], fx["thrust"][k])
		for k in fx.get("lift", {}):
			s["lift"][k] = minf(s["lift"][k], fx["lift"][k])
		for k in fx.get("breach", {}):
			var id: String = e["id"]
			if id.ends_with("breach") and id.begins_with("bay"):
				s["breach"][k] = s["breach"].get(k, 0.0) + fx["breach"][k]
			else:
				s["breach"][k] = maxf(s["breach"].get(k, 0.0), fx["breach"][k])
		s["o2"] -= fx.get("o2_lost", 0.0)
		s["power"] = minf(s["power"], fx.get("power", 1.0))
		s["drag"] *= fx.get("drag", 1.0)
		s["yaw"] = minf(s["yaw"], fx.get("yaw_stab", 1.0))
		s["fuel_leak"] += fx.get("fuel_leak", 0.0)
		s["pane_risk"] = maxf(s["pane_risk"], fx.get("pane_risk", 0.0))
		s["fuel_use"] *= fx.get("fuel_use", 1.0)
		s["sensors"] = minf(s["sensors"], fx.get("sensors", 1.0))
		s["cargo_lost"] = maxf(s["cargo_lost"], fx.get("cargo_lost", 0.0))
		if fx.has("armour"):
			var sd: String = zones[e["zone"]]["side"]
			s["armour"][sd] = minf(s["armour"][sd], fx["armour"])
		if fx.get("flightworthy", true) == false:
			s["flightworthy"] = false
		if fx.has("comms"):
			s["comms"] = fx["comms"]
		s["events"].append(e["id"])
		s["says"].append(e.get("says", ""))
	s["o2"] = maxf(0.0, s["o2"])
	return s


## Best balanced hover thrust with the pods down, as thrust / weight (None in 0 g -> -1).
func hover(thrust: Dictionary, g: float) -> float:
	if g <= 0.0:
		return -1.0
	var pods: Dictionary = ship["pods"]
	var T := {}
	for k in pods:
		T[k] = float(ship["pod_thrust_MN"]) * float(thrust.get(k, 1.0))
	var a: float = pods["1"]["x"] - ship["cg_x"]
	var b: float = ship["cg_x"] - pods["3"]["x"]
	var best := 0.0
	var n := 60
	for i in n + 1:
		var t1: float = T["1"] * i / n
		for j in n + 1:
			var t2: float = T["2"] * j / n
			var front := t1 + t2
			var rear := front * a / b
			var t3 := (rear + (t2 - t1)) / 2.0
			var t4 := rear - t3
			if t3 < -1e-9 or t4 < -1e-9 or t3 > T["3"] + 1e-9 or t4 > T["4"] + 1e-9:
				continue
			best = maxf(best, front + rear)
	var W: float = float(ship["mass_t"]) * 1000.0 * g / 1e6
	return snappedf(best / W, 0.01)


## Forward speed (m/s) the wings need when the pods can't hold the ship up. -1 = no answer.
func landing_speed(tw: float, lift_factor: float, env: Dictionary) -> float:
	if env["g"] <= 0.0 or env["rho"] <= 0.0:
		return -1.0
	if tw >= 1.05:
		return 0.0
	var need: float = float(ship["mass_t"]) * 1000.0 * env["g"] * (1.0 - minf(maxf(tw, 0.0), 1.0) * 0.9)
	var L1: float = 0.5 * env["rho"] * ship["wing_area_m2"] * ship["cl_max"] * lift_factor
	return roundf(sqrt(need / L1)) if L1 > 0.0 else -1.0


## Flight numbers for a damage state in one environment.
func flight(s: Dictionary, env_key: String) -> Dictionary:
	var env: Dictionary = envs[env_key]
	var tw := hover(s["thrust"], env["g"])
	var lift_f := 0.0
	for k in s["lift"]:
		lift_f += s["lift"][k] / 4.0
	var can_hover := tw < 0.0 or tw >= 1.05
	var ls := landing_speed(tw, lift_f, env) if s["flightworthy"] else -1.0
	var can_fly: bool = s["flightworthy"] and (env["g"] == 0.0 or can_hover or (ls >= 0.0 and ls < 140.0))
	return {"tw": tw, "can_hover": can_hover, "landing_speed": ls, "can_fly": can_fly, "lift": lift_f,
		"o2_hours": snappedf(s["o2"] * float(ship["o2_hours_per_bottle"]), 0.1)}


func repair_list(s: Dictionary) -> Array:
	var cnt := {}
	var order := []
	for id in s["events"]:
		for p in repairs.get(id, []):
			var name: String = p
			var n := 1
			var at: int = String(p).rfind(" x")
			if at > 0 and String(p).substr(at + 2).is_valid_int():
				name = String(p).substr(0, at)
				n = int(String(p).substr(at + 2))
			if not cnt.has(name):
				order.append(name)
			cnt[name] = cnt.get(name, 0) + n
	var out := []
	for k in order:
		out.append(k if (k.ends_with(")") or k.contains(" or ")) else "%s x%d" % [k, cnt[k]])
	return out


# ------------------------------------------------------------------ live air venting
static func mass_flow(p_in: float, p_out: float, area: float) -> float:
	if p_in <= p_out or area <= 0.0:
		return 0.0
	p_in *= 1000.0
	p_out *= 1000.0
	var crit := pow(2.0 / (GAMMA + 1.0), GAMMA / (GAMMA - 1.0))
	var rho := p_in / (R_AIR * T_CABIN)
	if p_out / p_in <= crit:
		return CD * area * p_in * sqrt(GAMMA / (R_AIR * T_CABIN)) * pow(2.0 / (GAMMA + 1.0), (GAMMA + 1.0) / (2.0 * (GAMMA - 1.0)))
	var r := p_out / p_in
	return CD * area * sqrt(2.0 * rho * p_in * (GAMMA / (GAMMA - 1.0)) * (pow(r, 2.0 / GAMMA) - pow(r, (GAMMA + 1.0) / GAMMA)))


class Vent:
	## All four pressurised rooms at once. Air leaves through the breaches and moves between rooms
	## through open hatches; a hatch shuts 4 s after either side drops faster than 0.5 kPa/s.
	var dm
	var m := {}
	var V := {}
	var prev := {}
	var shut_at := {}
	var t := 0.0
	var marks := {}
	var outflow := {}     # kg/s leaving each room through its breach (drives the plumes)

	func _init(model) -> void:
		dm = model
		reset()

	func reset() -> void:
		t = 0.0
		for c in dm.compartments:
			V[c] = float(dm.compartments[c]["V"])
			m[c] = 101.3 * 1000.0 * V[c] / (R_AIR * T_CABIN)
			prev[c] = 101.3
			marks[c] = {}
			outflow[c] = 0.0
		for h in dm.hatches:
			shut_at[_hk(h)] = -1.0

	func _hk(h: Array) -> String:
		return "%s-%s" % [h[0], h[1]]

	func p(c: String) -> float:
		return m[c] * R_AIR * T_CABIN / V[c] / 1000.0

	func hatch_shut(h: Array) -> bool:
		var s: float = shut_at[_hk(h)]
		return s >= 0.0 and t >= s

	func step(delta: float, breach: Dictionary, p_out: float) -> void:
		var sub := 0.01 if t < 10.0 else 0.05
		var left := delta
		while left > 1e-6:
			var dt := minf(sub, left)
			left -= dt
			var flow := {}
			for c in m:
				flow[c] = 0.0
				outflow[c] = 0.0
			for c in breach:
				var md: float = DamageModel.mass_flow(p(c), p_out, breach[c])
				flow[c] -= md
				outflow[c] = md
			for h in dm.hatches:
				if hatch_shut(h):
					continue
				var pa := p(h[0])
				var pb := p(h[1])
				var md: float = DamageModel.mass_flow(maxf(pa, pb), minf(pa, pb), HATCH_AREA)
				if pa > pb:
					flow[h[0]] -= md
					flow[h[1]] += md
				else:
					flow[h[1]] -= md
					flow[h[0]] += md
			for c in m:
				m[c] = maxf(0.0, m[c] + flow[c] * dt)
			t += dt
			for c in m:
				var pc := p(c)
				var rate: float = (prev[c] - pc) / dt
				prev[c] = pc
				for k in ["alarm", "suits", "armstrong"]:
					if not marks[c].has(k) and pc <= float(dm.thresholds[k]):
						marks[c][k] = snappedf(t, 0.1)
				for h in dm.hatches:
					if c in h and shut_at[_hk(h)] < 0.0 and rate > FAST_DROP_KPA_S:
						shut_at[_hk(h)] = t + HATCH_SEAL_S
