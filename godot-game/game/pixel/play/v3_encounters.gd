class_name V3Encounters
extends Node
## Whom he meets between the towns (Grigor 12-31: "random encounters on the road or in the open world. Sometimes they are broken
## down and need help too"). It counts the ground he covers on foot or in the rover, away from every town, and now and then
## somebody is there ahead of him: a driver whose pickup has given up (one of Traffic's own rounds, which stops being driven
## until he helps or goes away), or somebody on foot out in the open. Who they are and what they say: RoadKits.
## Nothing is shown on the screen. Steam over the road is the only sign, and being seen from far off is up to the land.
##
##   event(pr, words)   from a talk's effects: fix | mark <place> | off
##   cur                what is out there now: {id, kind: "ride" or "open", at, st: "wait" | "fix" | "go" | "done", near, ...}

const FIRST := 700.0                 # m before the first one
const GAP := Vector2(1400, 2600)
const GAP_S := 90.0                  # and never sooner than this
const TOWN_R := 170.0
const LOST_R := 650.0                # he went on: somebody else stopped for them
const PATIENCE := 540.0              # s they wait for someone who never comes near
const BY_R := 15.0
const HELP_S := 14.0                 # s a driver takes longer, so that he can lend a hand himself

var main
var play
var cur := {}
var gone := 0.0                      # m since the last one
var next := FIRST
var idle_s := 0.0
var last := ""
var _p := Vector2.INF
var _dir := Vector2.ZERO
var _tick := 0.0
var _rng := RandomNumberGenerator.new()
var _fx: CPUParticles3D
var _burn := []                      # flame and smoke of a walker's fire
var _said := {}                      # round id -> when its driver last called out to him
var _t := 0.0


func setup(m: Node3D, p: Node) -> void:
	main = m
	play = p
	name = "Encounters"
	_rng.randomize()
	if main.opts.has("enc"):                       # stills and tests: link enc=huck, he meets that one next
		next = -1.0


func on() -> bool:
	return play.on("encounters") and main.get("land") != null and main.land.traffic != null and main.folk != null and play.people._bound


func traffic() -> Traffic:
	return main.land.traffic


## on foot, or at the wheel of the rover; flying past does not count
func _rolls() -> bool:
	return not main.captain.visible and main.wheels() != null and main.rig.target == main.wheels()


func _here() -> Vector2:
	var q: Vector3 = main.wheels().global_position if _rolls() else main.captain.global_position
	return Vector2(q.x, q.z)


func _process(dt: float) -> void:
	if main == null or not on():
		return
	_t += dt
	var foot: bool = main.captain.visible
	if not foot and not _rolls():
		_p = Vector2.INF
		if not cur.is_empty() and _far() > LOST_R:
			_over()
		return
	var h := _here()
	if _p != Vector2.INF:
		var d := h - _p
		if d.length() < 40.0:                       # (not a jump: a load, a lift in the ship)
			gone += d.length()
			if d.length() > 0.02:
				_dir = _dir.lerp(d.normalized(), clampf(dt * 0.8, 0.0, 1.0))
	_p = h
	idle_s += dt
	if not cur.is_empty():
		_live(dt)
	_tick -= dt
	if _tick > 0.0:
		return
	_tick = 0.5
	if cur.is_empty() and gone > next and (idle_s > GAP_S or next < 0.0) and _calm(h):
		_begin(h)
	_calls(h)


func _far() -> float:
	var t: Node3D = main.captain if main.captain.visible else main.rig.target
	return INF if t == null else Vector2(t.global_position.x, t.global_position.z).distance_to(cur["at"])


## a quiet stretch of open land: no town, no cave, no fight, no storm coming over
func _calm(h: Vector2) -> bool:
	if main.scatter.in_cave(h.x, h.y) or not town_near(h, TOWN_R).is_empty():
		return false
	if play.combat != null and play.on("combat") and String(play.combat.status) == "combat":
		return false
	return main.get("storm") == null or not main.storm.indoors_now(h.y)


static func town_near(p: Vector2, r: float) -> String:
	if ValleyMap.OUTPOST.grow(r * 0.5).has_point(p) or p.distance_to(ValleyMap.PAD) < r:
		return "halden"
	for id in WideMap.PLACES:
		if p.distance_to(WideMap.PLACES[id]["at"]) < r:
			return id
	return ""


# ------------------------------------------------------------------ somebody ahead
func times(id: String) -> int:
	return int(play.story.f.get(id + "_n", 0))


func _begin(h: Vector2) -> void:
	var want := String(main.opts.get("enc", ""))
	var road: bool = traffic().roads.off(h, 0) < 70.0
	var ride := RoadKits.KITS.filter(func(k): return k.has("ride") and k["id"] != last)
	var open := RoadKits.KITS.filter(func(k): return not k.has("ride") and times(k["id"]) == 0)
	if want != "":
		var k := RoadKits.kit(want)
		if main.opts.has("enc_at"):                 # (exactly there)
			var a := String(main.opts["enc_at"]).split(",")
			_count(k)
			cur = {"id": want, "kind": "ride" if k.has("ride") else "open", "at": Vector2(float(a[0]), float(a[1])), "st": "wait", "near": false, "age": 0.0, "set": false}
			if k.has("ride"):
				cur["s"] = traffic().round_of(k["ride"])["way"].nearest(cur["at"])
				cur["left"] = 9.0
				_stop(traffic().round_of(k["ride"]))
			main.opts.erase("enc")
			return
		if _break_down(k, h) if k.has("ride") else _camp(k, h):
			main.opts.erase("enc")
		return
	var both := [ride, open] if _rng.randf() < (0.75 if road else 0.0) else [open, ride] if not road or _rng.randf() < 0.5 else [ride]
	for list in both:
		list.shuffle()
		list.sort_custom(func(a, b): return times(a["id"]) < times(b["id"]))        # (whom he doesn't know yet comes first)
		for k in (list as Array).slice(0, 4):
			if _break_down(k, h) if k.has("ride") else _camp(k, h):
				return
	next = gone + 60.0                              # nobody fits here: a little further on


## the test menu asks for somebody now (kind: ride = broken down on the road, open = out in the land). "" = there is one
func summon(kind: String) -> String:
	if not on():
		return "Nobody is about in this link."
	if not cur.is_empty():
		_over()
	var h := _here()
	var was := _dir
	_dir = Vector2.ZERO                             # any way round him will do
	_asked = true
	var ks := RoadKits.KITS.filter(func(k): return k.has("ride") == (kind == "ride") and k["id"] != last)
	ks.shuffle()
	ks.sort_custom(func(a, b): return times(a["id"]) < times(b["id"]))
	for k in ks:
		if _break_down(k, h) if kind == "ride" else _camp(k, h):
			break
	_dir = was
	_asked = false
	if cur.is_empty():
		return "No truck road within 500 m of you. Halden has one." if kind == "ride" else "No open ground near enough. Move on a little."
	return ""

var _asked := false


## how far ahead: past the edge of what he sees, and there before he has forgotten the road
func _reach() -> Vector2:
	if _asked:
		return Vector2(60, 500)
	return Vector2(240, 430) if _rolls() else Vector2(130, 230)


func _break_down(k: Dictionary, h: Vector2) -> bool:
	var r := traffic().round_of(k["ride"])
	if r.is_empty() or r["broken"] or (r["truck"] != null and r["truck"].position.distance_to(main.captain.global_position) < 260.0):
		return false
	var way: FollowRoad = r["way"]
	var reach := _reach()
	var best := -1.0
	var worth := -INF
	var s := 0.0
	while s < way.length:
		var q := way.at(s)
		var d := q.distance_to(h)
		if d < reach.x or d > reach.y:
			s += maxf(20.0, (d - reach.y) * 0.9 if d > reach.y else 20.0)
			continue
		var w := _dir.dot((q - h).normalized()) + _rng.randf() * 0.3
		if w > worth and w > 0.45 * _dir.length() and _straight(way, s) and town_near(q, TOWN_R * 0.7) == "" \
				and not traffic().rounds.any(func(o): return o != r and o["way"].place().distance_to(q) < 30.0):
			worth = w
			best = s
		s += 20.0
	if best < 0.0:
		return false
	_count(k)
	var t: Dictionary = k["trouble"][mini(times(k["id"]), k["trouble"].size()) - 1]
	cur = {"id": k["id"], "kind": "ride", "s": best, "at": way.at(best), "st": "wait", "near": false, "age": 0.0, "left": float(t["s"]), "part": t.get("part", "")}
	_stop(r)
	return true


func _stop(r: Dictionary) -> void:
	var way: FollowRoad = r["way"]
	way.s = float(cur["s"])
	way.speed = 0.0
	way.waiting = 0.0
	way.aim = 0.0
	way.side = 1.5                                  # rolled out onto the shoulder
	r["broken"] = true
	cur["at"] = way.place()


func _straight(way: FollowRoad, s: float) -> bool:
	var a := way.at(s - 14.0)
	var b := way.at(s)
	var c := way.at(s + 14.0)
	if absf((b - a).angle_to(c - b)) > 0.12:
		return false
	return absf(main.ground.height_at(a.x, a.y) - main.ground.height_at(c.x, c.y)) < 1.6


func _camp(k: Dictionary, h: Vector2) -> bool:
	var reach := _reach()
	for n in 24:
		var a := (_dir.angle() if _dir.length() > 0.3 else _rng.randf() * TAU) + _rng.randf_range(-0.6, 0.6)
		var q := h + Vector2.from_angle(a) * _rng.randf_range(reach.x, reach.y)
		var off: float = traffic().roads.off(q)
		if off < 16.0 or town_near(q, 140.0) != "" or not _flat(q, 6.0) or not play.world.charted(q):
			continue
		if not (k.get("land", []) as Array).is_empty() and not main.land.region(q) in k["land"]:
			continue
		_count(k)
		cur = {"id": k["id"], "kind": "open", "at": q, "st": "wait", "near": false, "age": 0.0, "set": false}
		return true
	return false


func _flat(q: Vector2, r: float) -> bool:
	var h: float = main.ground.height_at(q.x, q.y)
	if main.ground.kinds_at(q.x, q.y).g > 0.04 or main.ground.lava_near(q.x, q.y, r + 3.0):
		return false
	for i in 8:
		var e := q + Vector2.from_angle(TAU * i / 8.0) * r
		if absf(main.ground.height_at(e.x, e.y) - h) > 0.7 or main.ground.kinds_at(e.x, e.y).g > 0.04:
			return false
	return true


func _count(k: Dictionary) -> void:
	last = k["id"]
	play.story.f[k["id"] + "_n"] = times(k["id"]) + 1
	play.story.f[k["id"] + "_st"] = "broke"
	gone = 0.0
	idle_s = 0.0
	next = _rng.randf_range(GAP.x, GAP.y)


# ------------------------------------------------------------------ while it lasts
func _live(dt: float) -> void:
	var d := _far()
	var k := RoadKits.kit(cur["id"])
	cur["age"] += dt
	if d < 60.0:
		cur["near"] = true
	if d > LOST_R or (not cur["near"] and float(cur["age"]) > PATIENCE) or (cur["st"] == "done" and d > 160.0):
		_over()
		return
	if cur["kind"] == "open":
		if not cur["set"] and d < 105.0:
			if not _settle_camp(k):
				play.story.f[k["id"] + "_n"] = 0        # no room there after all: they are met another time
				cur = {}
				next = gone + 120.0
		return
	var r := traffic().round_of(k["ride"])
	if r["truck"] != null and not cur.has("f") and cur["st"] in ["wait", "fix"]:
		_out(k, r)
	if not cur.has("f"):
		return
	var f: Dictionary = cur["f"]
	match String(cur["st"]):
		"fix":
			if main.hud != null and main.hud.get("talk") != null and main.hud.talk.is_open():
				return
			f["role"] = "kneel"
			f["face"] = cur["look"]
			f["home_face"] = cur["look"]
			if _hands_on():
				return
			if d < 45.0:
				cur["left"] = float(cur["left"]) - dt
			if float(cur["left"]) <= 0.0:
				_runs(k, r, f)
		"go":
			cur["left"] = float(cur["left"]) - dt
			if f["role"] == "in" or float(cur["left"]) < -14.0:
				_drives(r)


## the driver beside it, on the side he can see, and what comes out of it
func _out(k: Dictionary, r: Dictionary) -> void:
	var way: FollowRoad = r["way"]
	var h := way.facing()
	var f := Vector2(cos(h), -sin(h))
	var bz: Vector3 = main.rig.camera.global_basis.z
	var p := Vector2(-f.y, f.x)
	if p.dot(Vector2(bz.x, bz.z)) < 0.0:
		p = -p
	var half: Vector2 = Truck.body_of(r["kind"])["half"]
	var t: Dictionary = k["trouble"][mini(times(k["id"]), k["trouble"].size()) - 1]
	var along: float = {"front": half.x * 0.72, "side": half.x * 0.1, "back": -half.x * 0.75}[t["at"]]
	var at := way.place() + f * along + p * (half.y + 0.75)
	cur["look"] = -p
	cur["part"] = t.get("part", "")
	cur["hand"] = Vector3(at.x - p.x * 0.6, 1.0, at.y - p.y * 0.6) + Vector3(f.x, 0, f.y) * 0.9
	cur["door"] = way.place() + f * half.x * 0.25 + p * (half.y + 0.55)
	cur["f"] = main.folk.stranger(RoadKits.person(k), at, p, cur["door"])
	if t["fx"] == "steam" and cur["st"] == "wait":
		_steam(way.place() + f * half.x * 0.7)


## his own hands in it (VehicleBench)
func _hands_on() -> bool:
	return play.breaks != null and play.breaks.bench.on() and not play.breaks.bench.ride["mine"]


## where on the truck the trouble is
func help_at() -> Vector3:
	var h: Vector3 = cur.get("hand", Vector3(cur["at"].x, 1.0, cur["at"].y))
	return Vector3(h.x, main.ground.height_at(h.x, h.z) + h.y, h.z)


## he has mended it himself: the thanks come at once, and a clean job is worth something to them
func mended(clean: bool) -> void:
	if cur.is_empty() or cur["st"] != "fix":
		return
	cur["left"] = 0.0
	var k := RoadKits.kit(cur["id"])
	play.story.f[k["id"] + "_hands"] = int(play.story.f.get(k["id"] + "_hands", 0)) + 1
	if clean:
		var more := int(round(float(k.get("pay", 0)) * 0.5))
		play.jobs.credits += more
		play.note("%s saw good work: %d credits more." % [k["name"], more])


func _steam(at: Vector2) -> void:
	_no_steam()
	_fx = V3ShipSys.puffs("steam")
	(_fx.mesh as QuadMesh).size = Vector2(0.42, 0.42)
	_fx.amount = 44
	_fx.lifetime = 3.4
	_fx.preprocess = 3.0
	_fx.spread = 14.0
	_fx.gravity = Vector3(0.25, 0.35, 0.0)
	main.add_child(_fx)
	_fx.global_position = Vector3(at.x, main.ground.height_at(at.x, at.y) + 1.25, at.y)


func _no_steam() -> void:
	if _fx != null and is_instance_valid(_fx):
		_fx.emitting = false
		get_tree().create_timer(4.0).timeout.connect(_fx.queue_free)
	_fx = null


func _runs(k: Dictionary, r: Dictionary, f: Dictionary) -> void:
	_no_steam()
	play.story.f[k["id"] + "_st"] = "ok"
	play.story.f[k["id"] + "_helped"] = int(play.story.f.get(k["id"] + "_helped", 0)) + 1
	var line: String = k["done"][mini(times(k["id"]), k["done"].size()) - 1]
	_say(f["node"], k["name"], line)
	if int(k.get("pay", 0)) > 0:
		play.jobs.credits += int(k["pay"])
		play.note("%s gave you %d credits." % [k["name"], int(k["pay"])])
	if k.has("gift"):
		play.kit.pack.add(k["gift"][0], int(k["gift"][1]))
		play.note("%s gave you: %s." % [k["name"], Items.name_of(k["gift"][0]).to_lower()])
	play.factions.did(k["home"], "road", "word", {"who": k["name"]})
	f["role"] = "cab"
	f["wait"] = 2.2                                 # a last look at it
	cur["st"] = "go"
	cur["left"] = 0.0
	traffic().honk(r)


func _drives(r: Dictionary) -> void:
	main.folk.gone(cur["id"])
	cur.erase("f")
	cur["st"] = "done"
	r["broken"] = false
	r["way"].aim = 0.0
	_said[r["id"]] = _t


## it is over: they drive on, or walk on
func _over() -> void:
	var k := RoadKits.kit(cur["id"])
	_no_steam()
	main.folk.gone(cur["id"])
	if k.has("ride"):
		traffic().round_of(k["ride"])["broken"] = false
	else:
		main.pieces.drop_chunk("enc")
		for pf in _burn:
			pf.queue_free()
		_burn.clear()
	if play.story.f.get(k["id"] + "_st", "") == "broke":
		play.story.f[k["id"] + "_st"] = ""
	cur = {}
	gone = 0.0


## somebody on foot: the ground round there is drawn by now, so what stands on it is known
func _settle_camp(k: Dictionary) -> bool:
	var run = play.jobs.book
	var c: Vector2 = cur["at"]
	var tall: Array = run._tall_near(c, 34.0)
	for n in 60:
		var q := c + Vector2.from_angle(n * 2.4) * sqrt(n) * 3.4
		if not _flat(q, 4.0) or not run._open(q) or run._hidden(q, tall) \
				or tall.any(func(t): return Vector2(t[0].x, t[0].z).distance_to(q) < float(t[1]) + 4.0):        # out in the light, not under a tree
			continue
		var ok := true
		for e in k["props"]:
			for i in 5:
				ok = ok and run._open(q + Vector2(e[1], e[2]) + (Vector2.from_angle(TAU * i / 4.0) * 1.1 if i < 4 else Vector2.ZERO))
		if not ok:
			continue
		cur["at"] = q
		cur["set"] = true
		main.pieces.begin_chunk("enc")
		for e in k["props"]:
			var w := q + Vector2(e[1], e[2])
			main.pieces.add(e[0], Vector3(w.x, main.ground.height_at(w.x, w.y), w.y), 1.0, false)
		main.pieces.end_chunk()
		for e in k["props"].filter(func(p): return p[0] == "camp_fire"):
			for pf in V3Camp.fire_puffs(main):
				main.add_child(pf)
				pf.global_position = Vector3(q.x + e[1], main.ground.height_at(q.x + e[1], q.y + e[2]) + (0.15 if pf.name.begins_with("Flame") else 1.0), q.y + e[2])
				_burn.append(pf)
		main._hf_added = true
		cur["f"] = main.folk.stranger(RoadKits.person(k), q, Vector2(0.2, 1).normalized(), q)
		if k.get("sit", false):
			cur["f"]["role"] = "sit"
		return true
	return false


func lamps() -> Array:
	if _burn.is_empty():
		return []
	var t := Time.get_ticks_msec()
	return [[_burn[0].global_position + Vector3(0, 0.45, 0), Color(1.0, 0.55, 0.22) * 0.75 * (0.88 + 0.12 * sin(t * 0.011) * sin(t * 0.0037)), 10.0, 0.3]]


# ------------------------------------------------------------------ what a talk does
func event(pr: Dictionary, words: Array) -> void:
	match String(words[0]):
		"fix":
			if cur.get("id", "") == pr["id"] and cur["st"] == "wait":
				cur["st"] = "fix"
				if String(cur.get("part", "")) != "":        # he may do it himself (V3Breakdowns): they leave him the time to start
					cur["left"] = float(cur["left"]) + HELP_S
		"mark":
			var id := String(words[1])
			if play.world.PLACES.has(id) and not play.world.known.has(id):
				play.world.rough.erase(id)
				play.world.known[id] = play.world.hours()
				play.note("On your map: %s." % play.world.PLACES[id]["name"])
		"off":
			if cur.get("id", "") == pr["id"]:
				cur["st"] = "done"


## something of his that can pull or hold a truck stands close by
func rover_near() -> bool:
	return main.rover != null and is_instance_valid(main.rover) and main.rover.visible and not cur.is_empty() \
		and Vector2(main.rover.global_position.x, main.rover.global_position.z).distance_to(cur["at"]) < 18.0


# ------------------------------------------------------------------ on the road afterwards
func _calls(h: Vector2) -> void:
	for r in traffic().rounds:
		if r["truck"] == null or r["broken"] or _t - float(_said.get(r["id"], -999.0)) < 200.0:
			continue
		var k := RoadKits.of_round(r["id"])
		if k.is_empty() or int(play.story.f.get(k["id"] + "_helped", 0)) == 0 or r["way"].speed < 2.0:
			continue
		if r["way"].place().distance_to(h) < BY_R:
			_said[r["id"]] = _t
			_say(r["truck"], k["name"], k["by"])


## he stands in somebody's way (Traffic has sounded the horn)
func held_up(r: Dictionary) -> void:
	var k := RoadKits.of_round(r["id"])
	if not on() or k.is_empty() or not main.captain.visible or r["way"].place().distance_to(_here()) > 14.0:
		return
	_say(r["truck"], k["name"] if times(k["id"]) > 0 else "Driver", k["held"])


func _say(who: Node3D, nm: String, t: String) -> void:
	play.people.said.emit(who, nm, t)


# ------------------------------------------------------------------ the save
func save_state() -> Dictionary:
	var c := {}
	if not cur.is_empty() and cur["st"] in ["wait", "fix"]:
		c = {"id": cur["id"], "kind": cur["kind"], "x": cur["at"].x, "z": cur["at"].y, "s": cur.get("s", 0.0), "st": cur["st"], "left": cur.get("left", 0.0)}
	return {"gone": gone, "next": next, "last": last, "cur": c}


func load_state(d) -> void:
	if typeof(d) != TYPE_DICTIONARY:
		return
	if main.opts.has("enc"):
		return
	gone = float(d.get("gone", 0.0))
	next = float(d.get("next", FIRST))
	last = String(d.get("last", ""))
	var c = d.get("cur", {})
	if typeof(c) != TYPE_DICTIONARY or RoadKits.kit(String(c.get("id", ""))).is_empty() or main.get("land") == null or main.land.traffic == null:
		return
	cur = {"id": c["id"], "kind": c["kind"], "at": Vector2(c["x"], c["z"]), "s": float(c["s"]), "st": c["st"], "left": float(c["left"]), "near": false, "age": 0.0, "set": false}
	if cur["kind"] == "ride":
		_stop(traffic().round_of(RoadKits.kit(cur["id"])["ride"]))
