class_name V3Breakdowns
extends Node
## Vehicles that give up on him (Grigor 2027-01-02: "vehicle breakdowns that will require minigames to fix them, such as
## changing tires and all sorts of other things that could break. They would break based on crashes and random events").
## It owns what the rover is made of (VehicleCare), watches how he drives her, tells him by what he sees and hears (steam,
## a lean, a word from Rook), and opens the part he stands at (VehicleBench). Somebody broken down on the road (V3Encounters)
## is mended the same way, when he has agreed to help.
##   care            the rover's. _feel() works it from outside; once she drives by DriveBody she takes care.drive() herself,
##                   calls roll and knock, and says so with `var own_care := true`
##   join(ride)      any other vehicle he drives: {who, care, name, paint, at: Callable(part) -> Vector3, still: Callable() -> bool}.
##                   Whoever drives her rolls and knocks her care; the news, the steam, the marks and the repairs come from here
##   leave(who)      she is gone
##   press(id)       brk:check            the rover's worst part
##                   brk:open:<who>:<part>
## Rules: nothing gives by itself in a town, a cave, a fight or a storm, nor while Rook drives; and nothing ever strands
## him, since everything can be mended without a part.

const REACH := 3.6
const MATE_S := 15.0
const START := {"tyre": 1, "belt": 1, "coolant": 1}        # in the rover's box
const SAY := {                                            # [by herself, in a crash]
	"tyre": ["That's a flat. Ease off, she'll chew the rim.", "We've burst a tyre."],
	"radiator": ["She's boiling over. Let's stop before it's the whole engine.", "That went into the radiator."],
	"battery": ["Dead. Not a light on the panel.", "The battery's jumped its cables."],
	"belt": ["Hear that? No, you don't. The belt's gone.", "That threw the belt."],
	"fuel": ["She's choking. Something's in the fuel line.", "The fuel line took a knock."],
	"brakes": ["Brakes are going soft. Leave yourself room.", "No bite in the brakes after that."],
	"spring": ["That knock is a spring. Was a spring.", "There goes a spring."],
	"body": ["The arch is down on the tyre.", "The arch is bent onto the tyre. Hear it rub?"],
}

var main
var play
var care: VehicleCare
var bench: VehicleBench
var live := true                     # off in tests that are about something else
var stocked := false
var sag := Vector2.ZERO              # how she hangs: roll (right side up +), pitch. The rover's picture asks
var _rover := {}                     # the rides
var _road := {}
var rides := {}                      # who -> ride: what else he drives (join)
var _v := 0.0
var _p := Vector2.INF
var _quiet_m := 0.0                  # m in which a knock breaks nothing more
var _told := false
var _fx := {}                        # "steam" / "spark" -> puffs
var _coast := 0.0
var _tick := 0.0
var _rough := 0.3


func setup(m: Node3D, p: Node) -> void:
	main = m
	play = p
	name = "Breaks"
	bench = VehicleBench.new(self)
	live = get_tree().get_script() == null or str(main.opts.get("breaks", "0")) == "1"
	var n := 6
	if main.rover != null:
		n = main.rover.WHEELS.size()
	care = VehicleCare.new(VehicleCare.kit(n))
	for id in care.parts:
		care.parts[id] = care.rng.randf_range(0.84, 0.97)       # she has seen a few roads
	_rover = {"who": "rover", "care": care, "name": main.rover.title if main.rover != null else "Rover", "paint": Color("d8d2c2"), "at": part_at, "mine": true}


func sound(n: String, vol := 1.0) -> void:
	if play.on("sound") and play.sound.life != null:
		play.sound.life.one(n, null, vol)


func cap2() -> Vector2:
	var p: Vector3 = main.captain.global_position
	return Vector2(p.x, p.z)


func _there() -> bool:
	return main.rover != null and is_instance_valid(main.rover) and main.rover.visible


# ------------------------------------------------------------------ on the road
func _process(dt: float) -> void:
	if main == null or not play.on("breaks"):
		return
	bench.tick(dt)
	_others(dt)
	if live and not stocked:
		stocked = true
		for it in START:
			play.kit.rover_box.add(it, START[it])
	if not _there():
		_v = 0.0
		_p = Vector2.INF
		return
	var rv = main.rover
	var h := Vector2(rv.position.x, rv.position.z)
	var gone := h.distance_to(_p) if _p != Vector2.INF else 0.0
	_p = h
	if live and dt > 0.0 and gone < 5.0:
		if "own_care" in rv and rv.own_care:
			care.chance = rv.driving and _tick_spot(dt, h)
		else:
			_feel(rv, h, gone, dt)
		if rv.driving:
			_quiet_m = maxf(0.0, _quiet_m - gone)
	_v = rv.speed
	for n in care.news:
		_news(n)
	care.news.clear()
	_signs(rv, dt)
	_at_ship(dt)


## may something give by itself here?
func _tick_spot(dt: float, h: Vector2) -> bool:
	_tick -= dt
	if _tick <= 0.0:
		_tick = 0.5
		_ok = V3Encounters.town_near(h, 200.0) == "" and not main.scatter.in_cave(h.x, h.y) and main.city == null \
			and not (play.combat != null and play.combat.in_fight()) and not (main.get("storm") != null and main.storm.indoors_now(h.y))
		var k: Color = main.ground.kinds_at(h.x, h.y)
		var road: bool = main.get("land") != null and main.land.traffic != null and main.land.traffic.roads.off(h, 0) < 4.0
		_rough = 0.1 if road else clampf(0.35 + 0.4 * k.r, 0.0, 1.0)
	return _ok

var _ok := false


func _feel(rv, h: Vector2, gone: float, dt: float) -> void:
	care.chance = rv.driving and _tick_spot(dt, h)
	care.roll(gone, _rough, absf(rv.speed) / rv.VMAX, dt)
	var q := care.drive()
	var lost := absf(_v) - absf(rv.speed)
	if rv.driving and absf(rv.speed) < 0.01 and lost > VehicleCare.KNOCK and not _wet(rv):
		knock(lost, Vector2(signf(_v), 0.0))
	elif rv.driving and lost > 0.0 and float(q["brake"]) < 1.0 and absf(rv.speed) < rv._top():
		rv.speed = _v - (_v - rv.speed) * float(q["brake"])              # soft brakes take less off
	rv.heading -= float(q["steer_pull"]) * rv.speed / rv.WHEELBASE * dt
	if not q["runs"]:
		_coast = move_toward(minf(_coast, absf(rv.speed)) if _coast > 0.0 else absf(rv.speed), 0.0, dt * 3.0)
		rv.speed = clampf(rv.speed, -_coast, _coast)
		if rv.auto_to != null:
			rv.auto_to = null
			_tell("She won't start. The battery's flat.")
	else:
		_coast = 0.0


## deep water stopped her, not a rock
func _wet(rv) -> bool:
	var f: Vector2 = Vector2(cos(rv.heading), -sin(rv.heading)) * signf(_v) * float(rv.FRONT)
	return main.ground.kinds_at(rv.position.x + f.x, rv.position.z + f.y).g > 0.3


## a hit, from _feel or from whoever works out the crash
func knock(dv: float, dir: Vector2) -> void:
	var was: bool = care.chance
	var n := care.faults.size()
	care.careful = _quiet_m > 0.0 or n >= 3
	care.knock(dv, dir)
	care.careful = false
	care.chance = was
	if care.faults.size() > n:
		_quiet_m = 300.0


## what share of her top speed is left (OutriderRover._top)
func top() -> float:
	if not live or not play.on("breaks"):
		return 1.0
	var q := care.drive()
	return maxf(0.01, float(q["top"]) * lerpf(0.55, 1.0, float(q["power"])) * (1.0 if q["runs"] else 0.0))


# ------------------------------------------------------------------ whatever else he drives
func join(r: Dictionary) -> void:
	r["mine"] = true
	r["lent"] = true
	rides[r["who"]] = r


func leave(who: String) -> void:
	if rides.has(who):
		_puff(who + ":steam", false, Vector3.ZERO)
		rides.erase(who)


func _others(dt: float) -> void:
	for who in rides:
		var r: Dictionary = rides[who]
		var c: VehicleCare = r["care"]
		var at: Vector3 = r["at"].call("radiator")
		if not r["still"].call():
			c.chance = live and _tick_spot(dt, Vector2(at.x, at.z))
		for n in c.news:
			if n[1] == "":                       # (a knock that broke nothing)
				continue
			if n[0] == "warn":
				play.note(VehicleCare.info(n[1])["hint"])
			elif n[0] == "broke":               # (a knock has no part)
				play.note("%s: %s." % [r["name"], String(VehicleCare.info(n[1])["fault"]).to_lower()])
				sound("breakers_off")
		c.news.clear()
		_puff(who + ":steam", c.faults.has("radiator") and cap2().distance_to(Vector2(at.x, at.z)) < 120.0, at)


func _rook() -> bool:
	return _there() and main.rover.crew.has("Rook") and main.rover.crew["Rook"]["state"] == "in"


func _tell(t: String) -> void:
	if _rook():
		main.rover._say("Rook: " + t)
	else:
		play.note(t)


func _news(n: Array) -> void:
	var id: String = n[1]
	match String(n[0]):
		"warn":
			_tell(VehicleCare.info(id)["hint"])
		"broke":
			var words: Array = SAY[VehicleCare.sort_of(id)]
			if _rook():
				_tell(words[1] if n[2] == "crash" else words[0])
			else:
				play.note("%s: %s." % [main.rover.title, String(VehicleCare.info(id)["fault"]).to_lower()])
			sound("breakers_off")
			if not _told:
				_told = true
				play.note("Stop and get out. The mark on her shows where to put your hands.")


# ------------------------------------------------------------------ what he sees
func _signs(rv, dt: float) -> void:
	var s := Vector2.ZERO
	for i in care.wheels:
		if care.faults.has("tyre_%d" % i):
			s += Vector2(0.03 if i % 2 == 0 else -0.03, 0.02 * (1.0 if i >= care.wheels - 2 else -1.0 if i < 2 else 0.0))
	if care.faults.has("spring"):
		s.x -= 0.03
	sag = sag.lerp(s, 1.0 - exp(-dt * 3.0))
	var near: bool = Vector2(rv.position.x, rv.position.z).distance_to(Vector2(main.rig.target.global_position.x, main.rig.target.global_position.z)) < 120.0 if main.rig.target != null else false
	_puff("steam", near and care.faults.has("radiator") and (care.heat > 0.1 or float(care.faults["radiator"]) < 90.0), part_at("radiator"))
	_puff("spark", near and care.faults.has("body") and absf(rv.speed) > 2.0, part_at("body"))


func _puff(kind: String, want: bool, at: Vector3) -> void:
	if want and not _fx.has(kind):
		var what := kind.get_slice(":", kind.get_slice_count(":") - 1)
		var p := V3ShipSys.puffs(what)
		if what == "steam":
			(p.mesh as QuadMesh).size = Vector2(0.3, 0.3)          # a column off the nose that widens and thins
			p.amount = 90
			p.lifetime = 2.6
			p.direction = Vector3(0.15, 1, 0.1)
			p.spread = 14.0
			p.initial_velocity_min = 1.1
			p.initial_velocity_max = 2.0
			var wide := Curve.new()
			wide.max_value = 2.6
			wide.add_point(Vector2(0, 0.6))
			wide.add_point(Vector2(1, 2.6))
			p.scale_amount_curve = wide
			p.color_ramp.set_color(0, Color(0.92, 0.96, 1.0, 0.62))
		main.add_child(p)
		_fx[kind] = p
	elif not want and _fx.has(kind):
		var p: CPUParticles3D = _fx[kind]
		p.emitting = false
		get_tree().create_timer(3.0).timeout.connect(p.queue_free)
		_fx.erase(kind)
	if _fx.has(kind):
		var cam: Camera3D = get_viewport().get_camera_3d()      # (towards the eye, or her own picture covers it)
		_fx[kind].global_position = at + (cam.global_basis.z * 2.5 if cam != null else Vector3.ZERO)


## where a part sits on the rover, in the world
func part_at(id: String) -> Vector3:
	var rv = main.rover
	var q := Vector3.ZERO
	var i := VehicleCare.wheel_of(id)
	var nose: float = rv.BODY_X.y
	var side: float = rv.BODY_HW
	if i >= 0:
		var g: Vector2 = rv.WHEELS.values()[i]
		q = Vector3(g.x, 0.9, g.y)
	else:
		q = {"radiator": Vector3(nose, 1.3, 0.0), "belt": Vector3(nose * 0.9, 1.3, side * 0.6), "battery": Vector3(nose * 0.9, 1.3, -side * 0.6),
			"fuel": Vector3(rv.BODY_X.x * 0.8, 1.3, -side * 0.8), "brakes": Vector3(rv.WHEELS.values()[0].x, 1.2, -side), "spring": Vector3(0.3, 1.0, side),
			"body": Vector3(rv.WHEELS.values()[0].x, 1.6, side)}[id]
	return rv.position + Basis(Vector3.UP, rv.heading) * q


# ------------------------------------------------------------------ the marks
func here(r: Dictionary) -> bool:
	if r.is_empty():
		return false
	if r.has("lent"):
		return rides.get(r["who"]) == r and r["still"].call()
	return _there() and absf(main.rover.speed) < 0.3 if r["mine"] else r == _road and road_ride() == r


## the one broken down on the road, once he has agreed to help
func road_ride() -> Dictionary:
	var e = play.encounters
	if e == null or e.cur.is_empty() or e.cur.get("kind", "") != "ride" or e.cur["st"] != "fix" or not e.cur.has("f") or String(e.cur.get("part", "")) == "":
		_road = {}
		return _road
	if _road.get("who", "") != e.cur["id"]:
		var k := RoadKits.kit(e.cur["id"])
		var b := Truck.body_of(e.traffic().round_of(k["ride"])["kind"])
		var c := VehicleCare.new(VehicleCare.kit(b["axles"].size() * 2))
		var id: String = e.cur["part"]
		if id == "tyre":
			id = "tyre_0"
		c.give(id)
		_road = {"who": e.cur["id"], "care": c, "part": id, "name": k["name"] + "'s truck", "paint": Color("a8735a"), "at": func(_p): return e.help_at(), "mine": false}
	return _road


func markers() -> Array:
	var out := []
	if not main.captain.visible or main.city != null or main.aloft.on:
		return out
	for o in [_rover] + rides.values():
		if not here(o):
			continue
		var c: VehicleCare = o["care"]
		for id in c.parts:
			if c.faults.has(id) or c.warns.has(id):
				var at: Vector3 = o["at"].call(id)
				if cap2().distance_to(Vector2(at.x, at.z)) < 9.0:
					out.append(_mark(o, id, at, "bad" if c.faults.has(id) else "worn"))
	var r := road_ride()
	if not r.is_empty():
		var at: Vector3 = r["at"].call("")
		if cap2().distance_to(Vector2(at.x, at.z)) < 9.0:
			out.append(_mark(r, r["part"], at, "bad"))
	return out


func _mark(r: Dictionary, id: String, at: Vector3, tone: String) -> Dictionary:
	var f := VehicleCare.info(id)
	return {"key": "brk_%s_%s" % [r["who"], id], "title": r["care"].name_of(id), "label": r["care"].name_of(id), "tag": f["tag"], "icon": f["icon"], "pos": at, "r": REACH,
		"tone": tone, "value": f["fault"] if tone == "bad" else "giving out", "items": [["MEND", "brk:open:%s:%s" % [r["who"], id], true]]}


func press(id: String) -> String:
	var w := id.split(":")
	match w[1]:
		"check":
			if not here(_rover):
				return "Stop her first."
			return open(_rover, care.worst()[0])
		"open":
			return open(_rover if w[2] == "rover" else rides[w[2]] if rides.has(w[2]) else road_ride(), w[3])
	return ""


func open(r: Dictionary, id: String) -> String:
	if not here(r):
		return ""
	if play.kit.working != "":
		play.kit.stop_work()
	var at: Vector3 = r["at"].call(id)
	var d := Vector2(at.x, at.z) - cap2()
	if d.length() > 0.2:
		main.captain.facing = d.normalized()
		main.cs.facing = d.normalized()
	bench.open(r, id)
	return ""


# ------------------------------------------------------------------ put right
func _stores() -> Array:
	var k: V3Kit = play.kit
	return [k.rover_box, k.pack] + ([k.brask.supplies] if k.brask_near() or play.ore != null and play.ore._rover_at_ship() else [])


func stock(it: String) -> int:
	var n := 0
	for s in _stores():
		n += s.count(it)
	return n


func _use(it: String) -> bool:
	for s in _stores():
		if s.take(it, 1) > 0:
			return true
	return false


func hands_done(r: Dictionary, id: String, to: float, with_part: bool, clean: bool) -> void:
	if r["mine"] and with_part:
		_use(VehicleCare.info(id)["spare"])
	r["care"].mend(id, to, with_part, clean)
	_quiet_m = 300.0
	sound("breakers_on")
	if not r["mine"]:
		play.encounters.mended(clean)


## Rook, or Tomas with the Mule
func mate() -> String:
	return play.roles.rover_mechanic() if play.roles != null and play.on("roles") else ""


func _mate_task() -> Array:
	if play.roles != null:
		for n in play.roles.task:
			if play.roles.task[n].has("mend"):
				return [n, play.roles.task[n]["mend"]]
	return ["", ""]


func mate_at() -> String:
	return _mate_task()[1]


func mate_name() -> String:
	return _mate_task()[0]


func leave_it(id: String) -> String:
	var n := mate()
	if n == "" or play.roles.check_rover() != "":
		return "Nobody is free for it."
	play.roles.task[n]["mend"] = id
	play.roles.task[n]["need"] = MATE_S
	return "%s sees to it." % n


func hand_back(id: String) -> void:
	var m := _mate_task()
	if m[1] == id:
		play.roles.task.erase(m[0])
		play.crew.orders[m[0]] = "follow"


## the crew's hands are done (V3Roles)
func mate_done(id: String) -> String:
	var had := _use(VehicleCare.info(id)["spare"])
	care.mend(id, 0.95 if had else HandsBench.SERVED, had)
	return "Done. She'll roll." if had else "It'll hold. It wants a new part, though."


## what a look over her says ("" = she is sound)
func report() -> String:
	if not live:
		return ""
	var id: String = care.worst()[0]
	if care.faults.has(id):
		return "%s. It won't mend itself." % VehicleCare.info(id)["fault"]
	if care.warns.has(id):
		return VehicleCare.info(id)["hint"]
	return "%s is worn. Not today's trouble." % care.name_of(id) if care.eff(id) < 0.55 else ""


## parked at his ship, what is only worn gets looked after
func _at_ship(dt: float) -> void:
	if play.ore == null or absf(main.rover.speed) > 0.1 or not play.ore._rover_at_ship():
		return
	for id in care.parts:
		if not care.faults.has(id) and not care.warns.has(id) and care.parts[id] < 0.9:
			care.parts[id] = minf(0.9, care.parts[id] + dt * 0.004)


## the test menu
func break_now(what: String) -> String:
	if not _there():
		return "The rover isn't here."
	live = true
	if what == "none":
		care.all_new()
		return "The rover is as good as new."
	care.give("tyre_%d" % randi_range(0, care.wheels - 1) if what == "tyre" else what, "wear")
	return ""


func save_state() -> Dictionary:
	return {"care": care.state(), "stocked": stocked, "told": _told}


func load_state(d) -> void:
	if typeof(d) != TYPE_DICTIONARY or not d.has("care"):
		return
	care.load_state(d["care"])
	stocked = bool(d.get("stocked", false))
	_told = bool(d.get("told", false))
