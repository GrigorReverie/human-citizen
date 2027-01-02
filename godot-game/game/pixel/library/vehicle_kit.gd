class_name VehicleKit
extends RefCounted
## Puts vehicles together: which paints there are, which parts go with which, and a new one out of a seed. The parts themselves are
## drawn by blender/vehicles (parts.js) and lie in pixel/vehicles, a few to a sheet; which vehicles have a name is VehicleKind's.
##
##   VehicleKit.another("p_wool", 12)        one more herder's pickup: its own nose, load, wheels, paint, rust and knocks (0 = the plain one)
##   VehicleKit.any("car", 12)               any car at all
##   VehicleKit.another("trader", 3, {"paints": [7, 10], "rust": 0.3, "dirt": Color(...)})       what a place does to all of its own
##
## A new part: draw it, bake it, name it in its list below. A recipe is {kind, name, frame, drive, parts, wheel, paint, rust, dust, dirt, dents, seed}.

const DIR := "res://pixel/vehicles/"
## three colours each: the body, the second colour (roof, back), the third (stripes, covers, rims)
const PAINTS := [
	{"name": "Rust orange", "c": ["c8603a", "efe6d2", "efe6d2"]},
	{"name": "Race blue", "c": ["2f5f8f", "efe6d2", "e9b23c"]},
	{"name": "Cream and teal", "c": ["e6dfcc", "2f6f86", "c8553a"]},
	{"name": "Sage", "c": ["6f7f63", "d8c59b", "d8cfb8"]},
	{"name": "Sun yellow", "c": ["d9a03c", "3a3f42", "3a3f42"]},
	{"name": "Brick", "c": ["a4553a", "8d8f8b", "5f6f78"]},
	{"name": "Pond blue", "c": ["7fa3a2", "e9e6da", "a5694a"]},
	{"name": "Sand", "c": ["c98d4c", "e6d3ab", "a8623a"]},
	{"name": "Moss", "c": ["5f7352", "c9b98d", "7d6a4a"]},
	{"name": "Oxblood", "c": ["8a3b35", "d9cdb4", "d9cdb4"]},
	{"name": "Bone", "c": ["cfc4ab", "7a8b6a", "cfc4ab"]},
	{"name": "Night grey", "c": ["4b5768", "dc9230", "4b5768"]},
]
## sheets that hold one big part each; every other part lies in its frame's small-parts sheet
const OWN := ["car_sedan", "car_estate", "pick_nose", "pick_flat", "truck_cab", "truck_logs", "truck_tank", "truck_crane", "truck_cover", "bed_crates", "bed_drums", "bed_wool", "bed_tools"]
## which cab a pickup's load fits behind
const BEDS := {"bed_crates": ["nose", "flat"], "bed_wool": ["nose"], "bed_drums": ["flat"], "bed_tools": ["flat"]}
const WHEELS := {"car": ["wheel_rally", "wheel_steel", "wheel_knob"], "pickup": ["wheel_p_steel", "wheel_p_spoke"], "truck": ["wheel_t_plate", "wheel_t_steel"]}
const DIRT := Color(0.78, 0.58, 0.36)


static func sheet(part: String) -> String:
	if part in OWN:
		return part
	if part.begins_with("wheel_p"):
		return "pick_wheels"
	if part.begins_with("wheel_t"):
		return "truck_wheels"
	if part.begins_with("wheel"):
		return "car_wheels"
	return part.get_slice("_", 0) + "_bits"


static func all_sheets() -> Array:
	return OWN + ["car_bits", "pick_bits", "truck_bits", "car_wheels", "pick_wheels", "truck_wheels"]


## the sheets a recipe draws from, the body's first
static func sheets(r: Dictionary) -> Array:
	var out := []
	for p in r["parts"] + [r["wheel"]]:
		if not sheet(p) in out:
			out.append(sheet(p))
	return out


static func colours(r: Dictionary) -> Array:
	return PAINTS[int(r["paint"]) % PAINTS.size()]["c"].map(func(h): return Color(h))


## a vehicle as it is named, or (seed above 0) one more of that kind out of the same parts
static func another(kind: String, seed := 0, place := {}) -> Dictionary:
	var k := VehicleKind.of(kind)
	var r := {"kind": kind, "name": k["name"], "frame": k["frame"], "drive": k["drive"], "parts": k["parts"].duplicate(), "wheel": k["wheel"], "paint": k["paint"],
		"rust": k["rust"], "dust": 0.3, "dirt": place.get("dirt", DIRT), "dents": [], "seed": posmod(seed, 97) + 3}
	if seed <= 0:
		return r
	var d := RandomNumberGenerator.new()
	d.seed = hash(kind) * 31 + seed * 7919
	d.randi()
	r["paint"] = d.randi() % PAINTS.size()
	if place.has("paints"):
		r["paint"] = place["paints"][d.randi() % place["paints"].size()]
	r["rust"] = clampf(d.randf() * d.randf() * 1.1 + float(place.get("rust", 0.0)), 0.0, 1.0)
	r["dust"] = 0.15 + d.randf() * 0.5
	r["wheel"] = _pick(d, WHEELS[r["frame"]])
	match String(r["frame"]):
		"car":
			r["parts"] = _car(d, "car_estate" if kind == "estate" else "car_sedan", kind == "rally")
		"pickup":
			r["parts"] = _pickup(d, k["parts"][1])
		"truck":
			r["parts"] = _truck(d, k["parts"][1])
	r["dents"] = knocks(d, r["frame"], int(d.randf() * float(r["rust"]) * 7.0))
	return r


## any vehicle that stands on this frame (car, pickup, truck)
static func any(frame: String, seed: int, place := {}) -> Dictionary:
	var of := VehicleKind.KINDS.keys().filter(func(n): return VehicleKind.KINDS[n]["frame"] == frame and n != "rally")
	return another(of[posmod(hash(seed * 131 + 7), of.size())], maxi(1, seed), place)


## n old dents along her sides and ends: [x, y, z, how deep 0..1] on her, z = her right
static func knocks(d: RandomNumberGenerator, frame: String, n: int) -> Array:
	var f: Dictionary = VehicleKind.FRAMES[frame]
	var half: Vector2 = f["half"]
	var out := []
	for i in mini(n, 6):
		var side := 1.0 if d.randf() < 0.5 else -1.0
		var end := d.randf() < 0.4
		out.append(Vector4(side * half.x * 0.95 if end else d.randf_range(-0.8, 0.8) * half.x, float(f["dent"]) * d.randf_range(0.8, 1.25),
			d.randf_range(-0.7, 0.7) * half.y if end else side * half.y * 0.95, d.randf_range(0.25, 0.7)))
	return out


static func _pick(d: RandomNumberGenerator, a: Array) -> String:
	return a[d.randi() % a.size()]


static func _some(d: RandomNumberGenerator, out: Array, chance: float, part: String) -> void:
	if d.randf() < chance:
		out.append(part)


static func _car(d: RandomNumberGenerator, body: String, race: bool) -> Array:
	var out := [body, _pick(d, ["car_bull", "car_bumper"])]
	_some(d, out, 0.7 if race else 0.25, "car_lamps")
	_some(d, out, 0.6, "car_flaps")
	_some(d, out, 0.7 if race else 0.0, "car_cage")
	_some(d, out, 0.8 if race else 0.05, "car_number")
	_some(d, out, 0.3, "car_snorkel")
	_some(d, out, 0.25, "car_roof_lamps")
	var top: String = _pick(d, ["car_wing", "car_scoop", "car_spare"]) if race else _pick(d, ["car_rack", "car_load", "car_spare"])
	if body == "car_estate" and top in ["car_wing", "car_spare"]:          # (made for the four-door's tail)
		top = "car_load"
	if top == "car_load" or top == "car_rack":
		out.erase("car_roof_lamps")
	out.append(top)
	return out


static func _pickup(d: RandomNumberGenerator, bed: String) -> Array:
	var n := _pick(d, BEDS[bed])
	var out := ["pick_" + n, bed]
	_some(d, out, 0.6, "pick_bumper")
	out.append("pick_%s_%s" % [n, _pick(d, ["top", "load"])])
	_some(d, out, 0.4, "pick_spare")
	return out


static func _truck(d: RandomNumberGenerator, back: String) -> Array:
	var out := ["truck_cab", back, _pick(d, ["truck_rack", "truck_load"])]
	_some(d, out, 0.6, "truck_lamps")
	_some(d, out, 0.6, "truck_visor")
	_some(d, out, 0.8, "truck_stack")
	_some(d, out, 0.6, "truck_spare")
	_some(d, out, 0.4, "truck_bull")
	return out
