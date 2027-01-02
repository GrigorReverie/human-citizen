class_name VehicleCare
extends RefCounted
## What a vehicle is made of, how worn it is and what has given up (Grigor 2027-01-02: "We will later have vehicle breakdowns
## that will require minigames to fix them, such as changing tires and all sorts of other things that could break. They would
## break based on crashes and random events"). Plain numbers: it knows no game, no scene and no rover. One per vehicle.
##
##   var care := VehicleCare.new(VehicleCare.kit(4))        # four wheels; kit() says what else she has
##   care.roll(metres, rough, load, dt)                     # each frame she rolls: wear, and now and then something gives
##   care.knock(dv, dir)                                    # a hit: m/s lost at once, and where it came from (x forward, y right)
##   care.drive()                                           # what is left of the driving, for whoever turns it into forces
##   care.news                                              # what happened since somebody last looked: [what, part, why]
##
## Wheels are counted front left, front right, then back. Parts: tyre_0 .. tyre_n, radiator, battery, belt, fuel, brakes,
## spring, body. Each has a condition 1..0; `faults` holds what has given up and `warns` what is about to (the metres it
## still lasts): a driver who listens can see to it before it goes. Each part's repair is a hands-on job (VehicleJobs).
## A new part = a line in PARTS, a line in drive() for what its loss does, and a job.

## name, what it is called when it gives, the spare (Items), how likely by itself, icon, and what one hears before
const PARTS := {
	"tyre": {"name": "Tyre", "tag": "TYRE", "fault": "Flat tyre", "spare": "tyre", "odds": 1.0, "icon": "rover", "hint": "A tyre is losing air."},
	"radiator": {"name": "Radiator", "tag": "RADIATOR", "fault": "Radiator boiling over", "spare": "coolant", "odds": 0.9, "icon": "temp", "hint": "She's starting to run hot."},
	"battery": {"name": "Battery", "tag": "BATTERY", "fault": "Battery flat", "spare": "battery", "odds": 0.5, "icon": "battery", "hint": "The lamps are going dim."},
	"belt": {"name": "Drive belt", "tag": "BELT", "fault": "Belt snapped", "spare": "belt", "odds": 0.8, "icon": "settings", "hint": "The belt has started to squeal."},
	"fuel": {"name": "Fuel line", "tag": "FUEL LINE", "fault": "Fuel line blocked", "spare": "filter", "odds": 0.9, "icon": "fuel", "hint": "The engine coughs now and then."},
	"brakes": {"name": "Brakes", "tag": "BRAKES", "fault": "Air in the brakes", "spare": "seal", "odds": 0.5, "icon": "hand", "hint": "The brakes feel soft."},
	"spring": {"name": "Spring", "tag": "SPRING", "fault": "Spring broken", "spare": "clamp", "odds": 0.4, "icon": "legs", "hint": "Something knocks underneath."},
	"body": {"name": "Wheel arch", "tag": "ARCH", "fault": "Arch bent onto the tyre", "spare": "patch", "odds": 0.0, "icon": "wrench", "hint": ""},
}
const KNOCK := 5.5                   # m/s lost at once: less than this is a bump
const EVERY := 7000.0                # m of ordinary ground between two failures, a sound vehicle
const REST := 3000.0                 # m after one before the next can come by itself
const LASTS := Vector2(700, 1600)    # m from the first sign to the failure
const WEAR := 1.0 / 260000.0         # a metre of ordinary ground
const SERVED := 0.78                 # put right without a new part
const CARE := 0.85                   # a clean job wears this much slower till the next repair
const LOW := 0.35

var wheels := 4
var parts := {}                      # id -> 1..0
var faults := {}                     # id -> seconds since it gave
var warns := {}                      # id -> metres left
var hand := {}                       # id -> true: clean work by hand
var news: Array = []
var chance := true                   # things may give by themselves
var careful := false                 # a knock only wears her (she has had enough for now)
var spare := []                      # parts that may not give by themselves just now
var heat := 0.0                      # 0..1, with a boiling radiator
var odo := 0.0
var rng := RandomNumberGenerator.new()
var _since := 0.0
var _next := 0.0
var _t := 0.0
var _out := {}


static func kit(n_wheels: int, without: Array = []) -> Dictionary:
	var ids := []
	for i in n_wheels:
		ids.append("tyre_%d" % i)
	for p in PARTS:
		if p != "tyre" and not p in without:
			ids.append(p)
	return {"wheels": n_wheels, "parts": ids}


func _init(k: Dictionary = {}) -> void:
	var q := k if not k.is_empty() else kit(4)
	wheels = int(q["wheels"])
	for id in q["parts"]:
		parts[id] = 1.0
	var one := []
	var no := []
	for i in wheels:
		one.append(1.0)
		no.append(1.0)
	_out = {"power": 1.0, "top": 1.0, "brake": 1.0, "steer_pull": 0.0, "grip": one, "drag": no, "runs": true}
	rng.randomize()
	_next = _draw()


# ------------------------------------------------------------------ what a part is
static func sort_of(id: String) -> String:
	return "tyre" if id.begins_with("tyre_") else id


static func info(id: String) -> Dictionary:
	return PARTS[sort_of(id)]


static func wheel_of(id: String) -> int:
	return int(id.substr(5)) if id.begins_with("tyre_") else -1


## "Front left tyre", "Radiator"
func name_of(id: String) -> String:
	var i := wheel_of(id)
	if i < 0:
		return info(id)["name"]
	var row := i >> 1
	var rows := (wheels + 1) >> 1
	return "%s %s tyre" % ["Front" if row == 0 else "Rear" if row == rows - 1 else "Middle", "left" if i % 2 == 0 else "right"]


func eff(id: String) -> float:
	var e := float(parts.get(id, 1.0))
	return e * 0.3 if faults.has(id) else e


func sound() -> bool:
	return faults.is_empty() and warns.is_empty()


static func word(v: float) -> String:
	return "fine" if v >= 0.7 else "worn" if v >= LOW else "bad"


## the worst first: what has given, what is about to, what is worn
func worst() -> Array:
	var ids := parts.keys()
	ids.sort_custom(func(a, b): return _rank(a) < _rank(b))
	return ids


func _rank(id: String) -> float:
	return eff(id) - (2.0 if faults.has(id) else 1.0 if warns.has(id) else 0.0)


# ------------------------------------------------------------------ on the road
func _draw() -> float:
	return EVERY * rng.randf_range(0.45, 1.5)


## m: how far she rolled, rough 0..1: how hard the ground is on her (a road 0.1, open land 0.5, rocks 1), load 0..1: how hard she works
func roll(m: float, rough: float, load: float, dt: float) -> void:
	_t += dt
	m = absf(m)
	odo += m
	for f in faults:
		faults[f] += dt
	var hot := faults.has("radiator")
	heat = move_toward(heat, 1.0 if hot and m > 0.0 else 0.0, dt * ((0.012 + 0.03 * load) if hot else 0.03))
	if m <= 0.0:
		return
	var w := m * WEAR * (0.4 + 1.6 * rough)
	for id in parts:
		var k := 2.0 if id.begins_with("tyre_") else 1.0 + load if id in ["belt", "radiator"] else 1.0
		if faults.has(id):
			k *= 12.0
		parts[id] = maxf(0.05, float(parts[id]) - w * k * (CARE if hand.has(id) else 1.0))
	for id in warns.keys():
		warns[id] -= m * (0.5 + rough)
		if warns[id] <= 0.0:
			give(id, "wear")
	_since += m
	if not chance or not faults.is_empty() or not warns.is_empty() or _since < REST:
		return
	_next -= m * (0.5 + rough) * (1.0 + 2.0 * (1.0 - _mean()))
	if _next <= 0.0:
		_pick()


func _mean() -> float:
	var s := 0.0
	for id in parts:
		s += float(parts[id])
	return s / maxf(parts.size(), 1.0)


## the more worn, the likelier; a nail in the road asks nobody
func _pick() -> void:
	_next = _draw()
	var bag := []
	var sum := 0.0
	for id in parts:
		if id in spare:
			continue
		var o: float = float(info(id)["odds"]) * (0.35 + 2.0 * (1.0 - float(parts[id])))
		if id.begins_with("tyre_"):
			o *= 1.4 / wheels
		sum += o
		bag.append([id, sum])
	if sum <= 0.0:
		return
	var r := rng.randf() * sum
	for e in bag:
		if r <= e[1]:
			if sort_of(e[0]) == "tyre" and rng.randf() < 0.5:
				give(e[0], "nail")
			else:
				warn(e[0])
			return


func warn(id: String) -> void:
	if not parts.has(id) or faults.has(id) or warns.has(id):
		return
	warns[id] = rng.randf_range(LASTS.x, LASTS.y)
	parts[id] = minf(float(parts[id]), 0.5)
	news.append(["warn", id, "wear"])


func give(id: String, why := "wear") -> void:
	if not parts.has(id) or faults.has(id):
		return
	warns.erase(id)
	hand.erase(id)
	faults[id] = 0.0
	parts[id] = minf(float(parts[id]), 0.4)
	_since = 0.0
	news.append(["broke", id, why])


## a hit. dv: m/s lost at once; dir: where it came from, x forward, y right. How hard it was, 0..1
func knock(dv: float, dir: Vector2) -> float:
	dv = absf(dv)
	if dv < KNOCK:
		return 0.0
	var hard := clampf((dv - KNOCK) / 10.0, 0.0, 1.0)
	var d := dir.normalized() if dir.length() > 0.01 else Vector2.RIGHT
	var near := _near(d)
	for id in near:
		parts[id] = maxf(0.05, float(parts[id]) - (0.05 + 0.3 * hard) * rng.randf_range(0.5, 1.0))
	var n := 0 if careful else 2 if dv > 15.0 else 1 if rng.randf() < 0.08 + 0.9 * hard else 0
	var say := []
	for id in near:
		if say.size() < n and not faults.has(id):
			say.append(id)
	for id in say:
		give(id, "crash")
	if say.is_empty():
		news.append(["knock", "", "crash"])
	return hard


## what lies on that side of her, shuffled, the likeliest first
func _near(d: Vector2) -> Array:
	var bag := []
	var rows := (wheels + 1) >> 1
	for i in wheels:
		var at := Vector2(1.0 - 2.0 * (i >> 1) / maxf(rows - 1.0, 1.0), -0.8 if i % 2 == 0 else 0.8).normalized()
		bag.append(["tyre_%d" % i, at.dot(d)])
	for e in [["radiator", Vector2(1, 0)], ["belt", Vector2(0.9, 0.2)], ["body", Vector2(0.7, signf(d.y) * 0.7)], ["spring", Vector2(0.1, signf(d.y))], ["fuel", Vector2(-1, 0)], ["brakes", Vector2(-0.4, signf(d.y) * 0.9)]]:
		if parts.has(e[0]):
			bag.append([e[0], (e[1] as Vector2).normalized().dot(d)])
	bag = bag.filter(func(e): return e[1] > 0.55)
	for e in bag:
		e[1] += rng.randf() * 0.9
	bag.sort_custom(func(a, b): return a[1] > b[1])
	return bag.map(func(e): return e[0])


# ------------------------------------------------------------------ what is left of the driving
## power, top, brake: shares of her own. steer_pull: rad she pulls to the right by herself. grip, drag: one for each wheel,
## times her own (a flat one drags six times as much). runs: the engine turns. All 1, 0 and true while she is sound.
func drive() -> Dictionary:
	var power := 1.0
	var top := 1.0
	var pull := 0.0
	for i in wheels:
		var id := "tyre_%d" % i
		var flat := faults.has(id)
		var soft := warns.has(id)
		_out["grip"][i] = 0.45 if flat else 0.85 if soft else lerpf(0.8, 1.0, clampf(float(parts.get(id, 1.0)) / 0.5, 0.0, 1.0))
		_out["drag"][i] = 6.0 if flat else 1.6 if soft else 1.0
		if flat:
			top = minf(top, 0.45 if wheels <= 4 else 0.6)
			pull += (1.0 if i % 2 else -1.0) * (0.09 if i < 2 else 0.04) * 4.0 / wheels
	if faults.has("spring"):
		top = minf(top, 0.55)
	if faults.has("body"):
		top = minf(top, 0.65)
		pull += 0.04
	if faults.has("belt"):
		power *= 0.5
		top = minf(top, 0.6)
	elif warns.has("belt"):
		power *= 0.9
	if faults.has("radiator"):
		power *= lerpf(0.9, 0.35, heat)
		top = minf(top, lerpf(0.9, 0.35, heat))
	if faults.has("fuel"):                       # she coughs
		power *= 0.25 if sin(_t * 2.1) * sin(_t * 5.3) > 0.25 else 0.7
		top = minf(top, 0.55)
	elif warns.has("fuel") and sin(_t * 1.1) * sin(_t * 3.7) > 0.75:
		power *= 0.4
	_out["power"] = power
	_out["top"] = top
	_out["steer_pull"] = pull
	_out["brake"] = 0.35 if faults.has("brakes") else 0.75 if warns.has("brakes") else 1.0
	_out["runs"] = not faults.has("battery")
	return _out


# ------------------------------------------------------------------ put right
func mend(id: String, to: float, with_part: bool, clean := false) -> void:
	if not parts.has(id):
		return
	faults.erase(id)
	warns.erase(id)
	hand.erase(id)
	if with_part and clean:
		hand[id] = true
	parts[id] = maxf(float(parts[id]), to)
	if id == "radiator":
		heat = 0.0


func all_new() -> void:
	for id in parts:
		mend(id, 1.0, true)


func state() -> Dictionary:
	return {"parts": parts.duplicate(), "faults": faults.duplicate(), "warns": warns.duplicate(), "hand": hand.keys(), "odo": odo, "since": _since, "next": _next, "heat": heat}


func load_state(d: Dictionary) -> void:
	for id in parts:
		parts[id] = clampf(float(d.get("parts", {}).get(id, parts[id])), 0.05, 1.0)
	faults.clear()
	warns.clear()
	hand.clear()
	for id in d.get("faults", {}):
		if parts.has(id):
			faults[id] = float(d["faults"][id])
	for id in d.get("warns", {}):
		if parts.has(id):
			warns[id] = float(d["warns"][id])
	for id in d.get("hand", []):
		hand[String(id)] = true
	odo = float(d.get("odo", 0.0))
	heat = float(d.get("heat", 0.0))
	_since = float(d.get("since", 0.0))
	_next = float(d.get("next", _next))
