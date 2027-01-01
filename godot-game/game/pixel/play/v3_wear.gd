class_name V3Wear
extends Node
## G4: the Brask wears out (Version 2's ShipWear rules on the Brask's ShipState): parts wear with flying and with
## time, dirt builds up, hard landings knock the hull and engines. Worn engine pods take her top speeds and pick-up
## down (applied to each new flight core). He repairs at her ramp: the spare from his pack or her shelf plus the
## right tool job (V3Kit). Read as words, or as numbers with the hand scanner in the pack.

## part -> [label, spare item, tool job] (Version 2's ShipWear.PARTS, copied: referencing ShipWear loads T20Ship and
## with it the T-20 meshes, about 57 MB of graphics memory)
const PARTS := {
	"engines": ["Engine pods", "coil", "bolt"],
	"hull": ["Hull plating", "patch", "seal"],
	"airlock": ["Airlock hatch", "seal", "pry"],
	"filter": ["Air filter", "filter", "fuse"],
	"coils": ["Power coils", "coil", "fuse"],
	"seals": ["Door seals", "seal", "seal"],
}
const FIX_TO := 0.95

var parts_t: Dictionary = PARTS       # what this ship has (V3ShipSys: ShipKind.systems)
var main: Node3D
var play: Node
var state: ShipState
var dirt := {"engines": 0.1, "hull": 0.2, "airlock": 0.1, "filter": 0.1, "coils": 0.0, "seals": 0.0}
var fixing := ""
var last_landing_vs := 0.0
var _core_done: Object = null
var _base := {}
var _was_parked := true
var _hours_seen := -1.0


func setup(m: Node3D, p: Node) -> void:
	main = m
	play = p
	state = play.kit.brask


func eff(part: String) -> float:
	return clampf(float(state.parts[part]) * (1.0 - 0.2 * float(dirt.get(part, 0.0))), 0.0, 1.0)


func read(part: String) -> String:
	if play.kit.pack.count("scanner") > 0:
		return "%d%%" % int(round(eff(part) * 100.0))
	return word(eff(part))


func worst() -> String:
	var w := ""
	var v := 2.0
	for k in parts_t:
		if eff(k) < v:
			v = eff(k)
			w = k
	return w


func bump(part: String, amount: float) -> void:
	if state.parts.has(part):
		state.parts[part] = clampf(float(state.parts[part]) - amount, 0.0, 1.0)


func hard_landing(vs: float) -> void:
	if vs > 3.0:
		bump("hull", 0.03 * (vs - 3.0))
		bump("engines", 0.02 * (vs - 3.0))
		play.note("Hard landing (%.1f m/s). The hull took a knock." % vs)


func _process(dt: float) -> void:
	if main == null or play.people == null:
		return
	var hrs: float = play.people.game_hours()
	var dh := maxf(0.0, hrs - _hours_seen) if _hours_seen >= 0.0 else 0.0
	_hours_seen = hrs
	var flying: bool = main.in_air()
	var core = main.get("core")
	if flying and core != null:
		bump("engines", dt / 6000.0)
		dirt["engines"] = minf(1.0, float(dirt["engines"]) + dt / 9000.0)
		dirt["hull"] = minf(1.0, float(dirt["hull"]) + dt / 12000.0)
		last_landing_vs = maxf(0.0, -float(core.vy))
		if core != _core_done:
			_apply(core)
	if not flying and not _was_parked:
		hard_landing(last_landing_vs)
	_was_parked = not flying
	bump("coils", dt / 30000.0 + dh * 0.002)
	bump("filter", dh * 0.02)
	bump("seals", dh * 0.008)
	bump("airlock", dh * 0.004)
	var leak := (1.0 - eff("hull")) * 0.5 + (1.0 - eff("seals")) * 0.3 + (1.0 - eff("airlock")) * 0.2
	state.air = clampf(state.air + dt * (eff("filter") * 0.004 - leak * 0.006 - 0.0005), 0.0, 1.0)


## worn engine pods: lower top speeds and slower pick-up, set once on each new flight core (the valley makes one per take-off)
func _apply(core) -> void:
	_core_done = core
	var P = core.P
	_base = {"hover_top": P.hover_top, "flight_top": P.flight_top, "hover_acc": P.hover_acc, "flight_acc": P.flight_acc}
	var e := 0.35 + 0.65 * eff("engines")
	P.hover_top = _base["hover_top"] * e
	P.flight_top = _base["flight_top"] * e
	P.hover_acc = _base["hover_acc"] * (0.5 + 0.5 * e)
	P.flight_acc = _base["flight_acc"] * (0.5 + 0.5 * e)


func repair(part := "") -> String:
	if part == "":
		part = worst()
	if not parts_t.has(part):
		return ""
	if float(state.parts[part]) >= 0.9 and float(dirt[part]) < 0.5:
		return "%s is %s. Nothing to fix." % [parts_t[part][0], word(eff(part))]
	if not play.kit.brask_near():
		return "Repairs are done at the ship."
	var spare: String = parts_t[part][1]
	if play.kit.pack.count(spare) <= 0 and state.supplies.count(spare) <= 0:
		return "No %s in your pack or on her shelf. The traders in Halden sell them." % Items.name_of(spare)
	fixing = part
	var r: String = play.kit.start_job(parts_t[part][2], "repair_" + part, _repaired)
	if not r.ends_with("..."):
		fixing = ""
	return r


func _repaired() -> void:
	var part := fixing
	fixing = ""
	if part == "":
		return
	var spare: String = parts_t[part][1]
	_use_spare(part, spare)
	state.parts[part] = maxf(float(state.parts[part]), FIX_TO)
	dirt[part] = 0.0
	play.note("%s replaced: now %s." % [parts_t[part][0], word(eff(part))])


func _use_spare(_part: String, spare: String) -> void:
	if play.kit.pack.take(spare, 1) <= 0:
		state.supplies.take(spare, 1)


func clean() -> String:
	var w := ""
	var d := 0.0
	for k in dirt:
		if float(dirt[k]) > d:
			d = float(dirt[k])
			w = k
	if d < 0.15:
		return "Everything is clean enough."
	dirt[w] = 0.0
	return "Cleaned the %s." % String(parts_t[w][0]).to_lower()


func report() -> Array:
	var out := []
	for k in parts_t:
		out.append({"part": k, "name": parts_t[k][0], "read": read(k), "value": eff(k), "dirty": float(dirt[k]) > 0.5,
			"spare": parts_t[k][1], "tool": parts_t[k][2]})
	return out


## items on the Brask's ramp marker
func ship_items() -> Array:
	var out := []
	var w := worst()
	if w != "" and (float(state.parts[w]) < 0.9 or float(dirt[w]) >= 0.5):
		out.append(["REPAIR %s (%s)" % [String(parts_t[w][0]).to_upper(), read(w)], "repair:" + w, false])
	var dmax := 0.0
	for k in dirt:
		dmax = maxf(dmax, float(dirt[k]))
	if dmax >= 0.15:
		out.append(["CLEAN", "clean", false])
	out.append(["LIGHTS OFF" if state.lights_on else "LIGHTS ON", "ship_lights", false])
	return out


## her nav lights and the ramp glow (round G7: Version 2's ship controls LIGHTS; off = she is hard to spot at night)
func lights() -> bool:
	return state.lights_on


func toggle_lights() -> String:
	state.lights_on = not state.lights_on
	return "Ship lights on." if state.lights_on else "Ship lights off. She's dark."


func press(id: String) -> String:
	var a := id.split(":")
	match a[0]:
		"repair": return repair(a[1] if a.size() > 1 else "")
		"clean": return clean()
		"ship_lights": return toggle_lights()
	return ""


func save_state() -> Dictionary:
	return {"parts": state.parts.duplicate(), "dirt": dirt.duplicate(), "air": state.air, "lights": state.lights_on}


func load_state(d) -> void:
	if not (d is Dictionary):
		return
	state.lights_on = bool(d.get("lights", true))
	if d.get("parts") is Dictionary:
		for k in d["parts"]:
			state.parts[k] = float(d["parts"][k])
	if d.get("dirt") is Dictionary:
		for k in d["dirt"]:
			dirt[k] = float(d["dirt"][k])
	state.air = float(d.get("air", 1.0))


static func word(h: float) -> String:
	return "good" if h >= 0.85 else "worn" if h >= 0.6 else "poor" if h >= 0.35 else "failing" if h >= 0.12 else "dead"
