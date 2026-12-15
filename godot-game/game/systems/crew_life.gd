class_name CrewLife
extends Node
## Crew life (ported from the crew design doc and the old life-aboard rounds): watches, what the crew do on their
## own when nothing is asked of them, meals, mood, and the orders the command wheel gives. Three watches of eight
## game hours (00-08, 08-16, 16-24); each crew member has one. On watch they keep their post by the ship. Off
## watch they live: eat, read, tinker, stretch, and sleep near the ramp at night. Crew eat from the ship's
## supplies (half a meal a day each), and run short of patience when the meals run out. The wheel's orders are
## the old squad ones plus WATCH, REST and FIX. FIX sends the engineer (or whoever) to repair the worst part from
## the parts stock while the captain does something else. Idle spots only change while the T-20 is parked and the
## crew are not following, sent or held by an order.

const WATCH_HOURS := 8.0
const MEAL_PER_DAY := 0.5
const REFRESH := 12.0
const FIX_SECONDS := 18.0
const IDLE := {
	"morning": ["eating a ration by the ramp", "stretching in the sun", "checking the pod mounts"],
	"day": ["reading the pad weather", "looking over the landing gear", "wiping down the canopy", "talking shop by the crew door"],
	"evening": ["sharing a flask on the ramp", "watching the sun go", "mending a strap"],
	"night": ["asleep by the ramp", "asleep by the ramp", "keeping a quiet eye on the dark"],
}
const ORDERS := [["FOLLOW", "follow"], ["HOLD", "hold"], ["TO POST", "post"], ["TAKE WATCH", "watch"], ["OFF WATCH", "rest"], ["FIX THE SHIP", "fix"]]

var main: Node3D
var watch_of := {}                    # crew id -> 0..2
var forced := {}                      # crew id -> "watch" | "rest" (the wheel overrode the schedule)
var mood := 0.8
var _meal_acc := 0.0
var _t := 0.0
var _last_hours := -1.0
var fixes := {}                       # crew id -> {part, t}
var _hungry_said := 0.0


func setup(m: Node3D) -> void:
	main = m
	var i := 0
	for p in main.people.crew:
		watch_of[p.id] = i % 3
		i += 1


func current_watch() -> int:
	var h: float = main.systems.clock.hour if main.systems.clock else 12.0
	return int(h / WATCH_HOURS) % 3


func on_watch(p: Person) -> bool:
	if forced.has(p.id):
		return forced[p.id] == "watch"
	return int(watch_of.get(p.id, 0)) == current_watch()


func period() -> String:
	var h: float = main.systems.clock.hour if main.systems.clock else 12.0
	if h >= 22.0 or h < 5.5:
		return "night"
	if h < 11.0:
		return "morning"
	if h < 17.0:
		return "day"
	return "evening"


func roster() -> Array:
	var out := []
	for p in main.people.crew:
		out.append("%s: %s, %s" % [p.first, "on watch" if on_watch(p) else "off watch", p.act])
	return out


func orders_for(p: Person) -> Array:
	var out := []
	for o in ORDERS:
		if o[1] == "watch" and on_watch(p):
			continue
		if o[1] == "rest" and not on_watch(p):
			continue
		out.append(o)
	return out


## the wheel: one order for one crew member; returns what they say
func order(p: Person, id: String) -> String:
	var people: People = main.people
	match id:
		"follow", "hold", "post":
			people.do(p, id)
			return ""
		"watch":
			forced[p.id] = "watch"
			_refresh_one(p, true)
			return "Taking the watch."
		"rest":
			forced[p.id] = "rest"
			_refresh_one(p, true)
			return "Going off watch."
		"fix":
			return start_fix(p)
	return ""


func start_fix(p: Person) -> String:
	var wear: ShipWear = main.systems.wear
	if wear == null:
		return "Nothing to fix."
	var part := wear.worst()
	if wear.state.parts[part] >= 0.9:
		return "She is in good shape. Nothing to fix."
	var spare: String = ShipWear.PARTS[part][1]
	if wear.state.supplies.count(spare) <= 0:
		return "No %s in the stock." % Items.name_of(spare).to_lower()
	fixes[p.id] = {"part": part, "t": 0.0}
	p.order = "hold"
	p.path.clear()
	p.act = "working on the %s" % ShipWear.PARTS[part][0].to_lower()
	return "On it. The %s." % ShipWear.PARTS[part][0].to_lower()


func _process(dt: float) -> void:
	_t += dt
	var sy: GameSystems = main.systems
	# meals: crew eat half a meal a day each from the ship's supplies
	var hrs := sy.now_hours()
	if _last_hours >= 0.0:
		var dh := maxf(0.0, hrs - _last_hours)
		_meal_acc += dh / 24.0 * MEAL_PER_DAY * float(main.people.crew.size())
	_last_hours = hrs
	if sy.life and _meal_acc >= 1.0:
		_meal_acc -= 1.0
		if sy.life.state.supplies.take("meal", 1) == 0:
			mood = maxf(0.0, mood - 0.05)
		else:
			mood = minf(1.0, mood + 0.02)
	if sy.life and sy.life.state.supplies.count("meal") == 0:
		_hungry_said -= dt
		if _hungry_said <= 0.0:
			_hungry_said = 90.0
			var crew: Array = main.people.crew
			if not crew.is_empty():
				main.people.say(crew[randi() % crew.size()], "We are out of rations, Captain.")
	# jobs in hand
	for id in fixes.keys():
		var f: Dictionary = fixes[id]
		f["t"] += dt
		if f["t"] >= FIX_SECONDS:
			var p: Person = main.people.by_id[id]
			var wear: ShipWear = sy.wear
			var spare: String = ShipWear.PARTS[f["part"]][1]
			if wear.state.supplies.take(spare, 1) > 0:
				var q := 0.9 if p.id == "tomas" else 0.7
				wear.state.parts[f["part"]] = maxf(float(wear.state.parts[f["part"]]), q)
				wear.dirt[f["part"]] = 0.0
				main.people.say(p, "%s is done, Captain." % ShipWear.PARTS[f["part"]][0])
			p.order = ""
			p.act = "back to it"
			fixes.erase(id)
	if _t >= REFRESH:
		_t = 0.0
		_refresh_all()


func _refresh_all() -> void:
	for p in main.people.crew:
		_refresh_one(p, false)


## give a crew member the spots of their watch state (only the ones left to themselves)
func _refresh_one(p: Person, now: bool) -> void:
	var t20: T20Ship = main.t20
	if t20 == null or t20.phase != "parked" or t20.flying:
		return
	if p.order != "" or main.people.squad.has(p) or p == main.people.card_person or fixes.has(p.id):
		return
	if p.mode != "world":
		return
	var key := "%s|%s|%s" % [on_watch(p), period(), "m"]
	if p.get_meta("crew_key", "") == key and not now:
		return
	p.set_meta("crew_key", key)
	var base: Vector2 = t20.pos
	var home: Vector2 = p.station["p"] if p.station.has("p") else base + Vector2(0, 6)
	p.spots.clear()
	if on_watch(p):
		p.spots.append({"m": "world", "p": home, "act": "on watch, keeping an eye on the pad"})
		p.spots.append({"m": "world", "p": home + Vector2(1.6, 0.8), "act": "on watch by the ship"})
	else:
		var pool: Array = IDLE[period()]
		var h := absi(p.id.hash())
		var near: Vector2 = home + Vector2(-1.8, 1.2) * (1.0 if period() != "night" else 0.0)
		p.spots.append({"m": "world", "p": near, "act": pool[h % pool.size()]})
		p.spots.append({"m": "world", "p": home + Vector2(1.5, 1.0), "act": pool[(h + 1) % pool.size()]})
	p.at_spot = -1
	p.dwell = 0.0
	p.act = p.spots[0]["act"]
