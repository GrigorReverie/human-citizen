class_name ShipWear
extends Node
## Ship wear and repair (ported from the old game's ship parts + tool-box work): parts wear out with use and time,
## dirt builds up, how well a part works is condition x (1 - 0.2 x dirt), and he fixes them with the parts stock:
## a spare from the pack or the ship shelf plus the right tool job, done by holding at the machinery bay.
## What the parts do: engine pods scale the T-20's speeds, power coils the battery drain, the filter keeps the cabin
## air fresh, hull and seals and airlock decide how fast air leaks out. Bad air hurts (Lifeline). Supplies are bought
## at a shop (a point on the map) with credits.

## part -> [label, spare item, tool job]
const PARTS := {
	"engines": ["Engine pods", "coil", "bolt"],
	"hull": ["Hull plating", "patch", "seal"],
	"airlock": ["Airlock hatch", "seal", "pry"],
	"filter": ["Air filter", "filter", "fuse"],
	"coils": ["Power coils", "coil", "fuse"],
	"seals": ["Door seals", "seal", "seal"],
}
const PRICES := {"meal": 6, "water": 3, "patch": 18, "coil": 60, "seal": 12, "filter": 25, "ammo": 15, "chalk": 2, "medkit": 30, "o2can": 22}
const BAY := Vector2(-1.4, -0.8)        # machinery bay, Blender x y
const BAY_REACH := 1.8
const FIX_TO := 0.95                    # condition a replaced part comes up to

var main: Node3D
var state: ShipState
var t20: T20Ship
var dirt := {"engines": 0.1, "hull": 0.2, "airlock": 0.1, "filter": 0.1, "coils": 0.0, "seals": 0.0}
var shops: Array = [Vector2(57.0, 6.0)]      # world x z of places that sell supplies (the Halden pad store)
var fixing := ""                            # the part being repaired right now
var last_said := ""
var _base := {}
var _hours_seen := 0.0


func setup(m: Node3D, ship: T20Ship, st: ShipState) -> void:
	main = m
	t20 = ship
	state = st
	var P = t20.core.P
	_base = {"hover_top": P.hover_top, "flight_top": P.flight_top, "hover_acc": P.hover_acc, "flight_acc": P.flight_acc}


static func word(h: float) -> String:
	return "good" if h >= 0.85 else "worn" if h >= 0.6 else "poor" if h >= 0.35 else "failing" if h >= 0.12 else "dead"


func eff(part: String) -> float:
	return clampf(float(state.parts[part]) * (1.0 - 0.2 * float(dirt.get(part, 0.0))), 0.0, 1.0)


## a part reads as a number with a hand scanner (the diagnostics tablet) in the pack, as a word without
func read(part: String) -> String:
	var sy = main.systems
	if sy and sy.pack and sy.pack.count("scanner") > 0:
		return "%d%%" % int(round(eff(part) * 100.0))
	return word(eff(part))


func report() -> Array:
	var out := []
	for k in PARTS:
		out.append("%s: %s%s" % [PARTS[k][0], read(k), "  (dirty)" if float(dirt[k]) > 0.5 else ""])
	return out


func worst() -> String:
	var w := ""
	var v := 2.0
	for k in PARTS:
		if eff(k) < v:
			v = eff(k)
			w = k
	return w


## wear one part by a fraction; hull knocks, hard landings and the like call this
func bump(part: String, amount: float) -> void:
	if state.parts.has(part):
		state.parts[part] = clampf(float(state.parts[part]) - amount, 0.0, 1.0)


func hard_landing(vs: float) -> void:
	if vs > 3.0:
		bump("hull", 0.03 * (vs - 3.0))
		bump("engines", 0.02 * (vs - 3.0))


func _process(dt: float) -> void:
	if state == null:
		return
	var flying: bool = t20.phase != "parked"
	var hrs: float = main.systems.now_hours()
	var dh := maxf(0.0, hrs - _hours_seen) if _hours_seen > 0.0 else 0.0
	_hours_seen = hrs
	if flying:
		bump("engines", dt / 6000.0)
		dirt["engines"] = minf(1.0, float(dirt["engines"]) + dt / 9000.0)
		dirt["hull"] = minf(1.0, float(dirt["hull"]) + dt / 12000.0)
	bump("coils", dt / 30000.0 + dh * 0.002)
	bump("filter", dh * 0.02)
	bump("seals", dh * 0.008)
	bump("airlock", dh * 0.004)
	if t20.inside:
		dirt["filter"] = minf(1.0, float(dirt["filter"]) + dt / 20000.0)
	# what the parts do
	var P = t20.core.P
	var e := 0.35 + 0.65 * eff("engines")
	P.hover_top = _base["hover_top"] * e
	P.flight_top = _base["flight_top"] * e
	P.hover_acc = _base["hover_acc"] * (0.5 + 0.5 * e)
	P.flight_acc = _base["flight_acc"] * (0.5 + 0.5 * e)
	var leak := (1.0 - eff("hull")) * 0.5 + (1.0 - eff("seals")) * 0.3 + (1.0 - eff("airlock")) * 0.2
	var fresh := eff("filter")
	state.air = clampf(state.air + dt * (fresh * 0.004 - leak * 0.006 - 0.0005), 0.0, 1.0)
	if t20.inside and state.air <= 0.02:
		var ll = main.systems.lifeline
		if ll:
			ll.damage(dt * 0.004, "stale air")
	# a job in hand
	if fixing != "":
		_job_step(dt)


func at_bay() -> bool:
	var c: Vector2 = main.systems.life.cabin_pos()
	return c.x != INF and c.distance_to(BAY) < BAY_REACH


## start the repair of the worst part (or a named one): needs the spare and the tool
func repair(part := "") -> String:
	if part == "":
		part = worst()
	if state.parts[part] >= 0.9 and float(dirt[part]) < 0.5:
		return "%s is %s. Nothing to fix." % [PARTS[part][0], word(eff(part))]
	var sy = main.systems
	var spare: String = PARTS[part][1]
	if sy.pack.count(spare) <= 0 and state.supplies.count(spare) <= 0:
		return "No %s in the parts stock. Buy one at a shop." % Items.name_of(spare)
	var n: Dictionary = sy.jobs.need(PARTS[part][2])
	if not n["ok"]:
		return n["says"]
	sy.jobs.begin(PARTS[part][2])
	fixing = part
	return "%s: %s. Stay at the bay." % [PARTS[part][0], n["says"]]


func _job_step(dt: float) -> void:
	var sy = main.systems
	if not at_bay() or sy.jobs.job == "":
		sy.jobs.cancel()
		fixing = ""
		last_said = "Stopped: the job is not finished."
		main.ui.toast(last_said)
		return
	if sy.jobs.work(dt):
		var spare: String = PARTS[fixing][1]
		if sy.pack.take(spare, 1) <= 0:
			state.supplies.take(spare, 1)
		state.parts[fixing] = maxf(float(state.parts[fixing]), FIX_TO)
		dirt[fixing] = 0.0
		last_said = "%s replaced: now %s." % [PARTS[fixing][0], word(eff(fixing))]
		fixing = ""
		main.ui.toast(last_said)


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
	return "Cleaned the %s." % PARTS[w][0].to_lower()


func near_shop() -> bool:
	var c: Vector3 = main.captain.global_position
	for s in shops:
		if Vector2(c.x, c.z).distance_to(s) < 6.0:
			return true
	return false


func buy(id: String, n := 1) -> String:
	if not PRICES.has(id):
		return "Not sold here."
	if not near_shop():
		return "No shop here."
	var cost: int = int(PRICES[id]) * n
	if state.credits < cost:
		return "Not enough credits (%d needed, you have %d)." % [cost, state.credits]
	var k := state.supplies.add(id, n)
	if k <= 0:
		return "The ship's shelf has no room."
	state.credits -= int(PRICES[id]) * k
	return "Bought %d %s for %d credits (%d left)." % [k, Items.name_of(id), int(PRICES[id]) * k, state.credits]


func shop_list() -> Array:
	var out := []
	for id in PRICES:
		out.append([id, Items.name_of(id), int(PRICES[id])])
	return out
