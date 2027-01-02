class_name V3Rides
extends Node
## The trucks and pickups that stand about, and how he comes to drive one (Grigor 2027-01-02: "I want the vehicles that are in
## game to be able to be driver by my character too. Maybe I need to be able to unlock with a mini game and then Hotwire with
## another mini game to be innitially able to start using it"). Each has a place, somebody it belongs to (or nobody), a lock
## and wires; both are beaten once (RideBench) and then she opens and starts for good. Noise brings people: they look, the
## owner comes running, and a town that saw him drive off thinks less of him and talks about it (V3Factions). A town or an
## owner that likes him leaves the keys in. Rook does door and wires for him, quietly. Out on the roads he can wave down a
## driver and ride along. Nobody is ever dragged out of a cab.
## The pictures are Truck's, what she is VehicleKind's; how she drives, slides, digs in and breaks: DriveVehicle, asked in _roll.
## A new vehicle to take is a line in STAND; every generated town adds the work truck TownGen parks there.

## kind: Truck.KINDS, at + h: where she stands, place: whose streets ("" = nobody's), owner: who in V3People (by id, or by role)
const STAND := [
	{"id": "h_tools", "kind": "p_tools", "place": "halden", "at": Vector2(131, -10), "h": 2.9, "owner": "juno"},
	{"id": "h_crates", "kind": "p_crates", "place": "halden", "at": Vector2(86, -6), "h": 1.87, "owner": "ama"},
	{"id": "h_trader", "kind": "trader", "place": "halden", "at": Vector2(142, -24), "h": -1.57, "owner": "teodor"},
	# his own: the rally car, by the pad, never locked
	{"id": "rally", "kind": "rally", "place": "", "at": Vector2(56, 2), "h": 0.25, "hot": true},
	{"id": "h_saloon", "kind": "saloon", "place": "halden", "at": Vector2(78, -26), "h": 0.0, "owner": "senna"},
	{"id": "h_estate", "kind": "estate", "place": "halden", "at": Vector2(156, -23), "h": 0.1, "owner": "petr"},
	# left where it gave up: nobody's any more, the door hangs open, the key is long gone
	{"id": "x_drums", "kind": "p_drums", "place": "", "at": Vector2(286, -86), "h": 0.75},
]
const SHOW_R := 330.0
const HIDE_R := 470.0
const DOOR_R := 3.4                   # this near her side he can open her
const LEND := 25.0                    # they like him this much: the keys are in
const SEEN_R := 26.0
const EAR := [0.0, 18.0, 46.0]        # m a slip is heard, by how loud it was
const RUN_V := 3.5
const ROOK_S := {"pickup": 9.0, "truck": 15.0}
const WAVE_R := 20.0

var main
var play
var list: Array = []                  # every vehicle: {id, kind, place, owner, spot, h0, at, h, open, hot, lent, took, blamed, stir, node, rects}
var cur := {}                         # the one he sits in
var bench: RideBench
var body: DriveVehicle                # she drives under his hand (null: she stands, or does not run)
var aside := []                       # [{pr, home}]: whoever jumped out of her way
var lift := {}                        # a driver he waved down: {r: Traffic round, t, in: bool}
var riders := {}                      # name -> {st: "go" | "in" | "out", n}
var rook := {}                        # {ride, st: "go" | "work", t}
var runner := {}                      # {ride, pr, t}: the owner on the way
var homing: Array = []                # [{pr, to}]: back to where they stood, before he called them out
var _look := 0.0
var _say_t := 0.0
var _out_q := 0.0
var _stuck_t := 0.0


static func wanted(opts) -> bool:
	return str(opts.get("rides", "1")) != "0"


func setup(m: Node3D, p: Node) -> void:
	main = m
	play = p
	name = "Rides"
	bench = RideBench.new(self)
	if not wanted(main.opts):
		return
	for e in STAND:
		_add(e, e["at"], e["h"])
	if main.land != null and main.land.on:
		for id in WideLand.BUILD:
			var k := 0
			for q in main.land.made(id).get("trucks", []):
				_add({"id": "t_%s%s" % [id, "" if k == 0 else str(k)], "kind": q["id"], "place": id, "owner": "", "look": int(hash(id + str(k)) % 9973) + 1}, WideMap.PLACES[id]["at"] + Vector2(q["x"], q["z"]), q["h"])
				k += 1


func _add(e: Dictionary, at: Vector2, h: float) -> void:
	var free: bool = e["place"] == ""
	list.append({"id": e["id"], "kind": e["kind"], "place": e["place"], "owner": e.get("owner", ""), "spot": at, "h0": h, "at": at, "h": h,
		"open": free, "hot": e.get("hot", false), "lent": false, "took": false, "blamed": false, "look": e.get("look", 0), "care": null, "stir": 0, "node": null, "rects": []})


func of_id(id: String) -> Dictionary:
	for r in list:
		if r["id"] == id:
			return r
	return {}


# ------------------------------------------------------------------ for the rest of the game
## he sits in one of them, at the wheel or beside a driver
func aboard() -> bool:
	return not cur.is_empty() or lift.get("in", false)


func driving() -> bool:
	return not cur.is_empty() and body != null


## what he rides in (null = nothing)
func node() -> Node3D:
	if lift.get("in", false):
		return lift["r"]["truck"]
	return cur.get("node")


func small(r: Dictionary) -> bool:
	return VehicleKind.of(r["kind"])["frame"] != "truck"


func noun(r: Dictionary) -> String:
	return VehicleKind.of(r["kind"])["frame"]


## who owns her, if they are about (V3People's record), {} = nobody known
func owner_of(r: Dictionary) -> Dictionary:
	if r["place"] == "" or not play.people._bound:
		return {}
	if play.people.by_id.has(r["owner"]):
		return play.people.by_id[r["owner"]]
	if r["owner"] == "":                            # a generated town: the first of its people
		for pr in play.people.people:
			if pr.get("place", "") == r["place"]:
				return pr
	return {}


func _their(r: Dictionary) -> String:
	var o := owner_of(r)
	return String(o["name"]) + "'s" if not o.is_empty() else "somebody's"


## standing vehicles that hold people and traffic up: [where, half width, how it moves] (Traffic)
func in_road() -> Array:
	var out := []
	for r in list:
		if r["node"] == null:
			continue
		var f := Vector2(cos(r["h"]), -sin(r["h"]))
		var hf: Vector2 = Truck.body_of(r["kind"])["half"]
		for x in [-0.72, 0.0, 0.72]:
			out.append([r["at"] + f * hf.x * x, hf.y - 0.35, f * body.speed if driving() and r == cur else Vector2.ZERO])
	return out


## headlights
func lamps() -> Array:
	if not driving() or main.night < 0.1:
		return []
	var t: Node3D = cur["node"]
	var p := t.position + Basis(Vector3.UP, cur["h"]) * Vector3(float(Truck.body_of(cur["kind"])["half"].x) + 3.6, 0, 0)
	p.y = main.ground.height_at(p.x, p.z) + 1.1
	return [[p, Color(1.0, 0.80, 0.55) * main.night, 12.0, -1.0]]


## what wears and gives on her (VehicleCare), made when it is first asked for
func care_of(r: Dictionary) -> VehicleCare:
	if r["care"] == null:
		r["care"] = VehicleCare.new(VehicleCare.kit(Truck.body_of(r["kind"])["axles"].size() * 2))
	return r["care"]


## would she start? (a flat battery: then the wires only click; V3Breakdowns has the part he can put right)
func runs(r: Dictionary) -> bool:
	return r["care"] == null or bool(care_of(r).drive()["runs"])


## the repairs' word for her: her news, her steam and the marks where he can put his hands come from V3Breakdowns
func _join(r: Dictionary) -> void:
	if play.breaks == null or play.breaks.rides.has(r["id"]):
		return
	var b := Truck.body_of(r["kind"])
	play.breaks.join({"who": r["id"], "care": care_of(r), "name": "The " + noun(r), "paint": VehicleKit.colours((r["node"] as Truck).recipe)[0],
		"at": func(part: String) -> Vector3: return _part_at(r, part, b), "still": func() -> bool: return not (driving() and cur == r)})


func _part_at(r: Dictionary, part: String, b: Dictionary) -> Vector3:
	var hf: Vector2 = b["half"]
	var q := Vector2(hf.x * 0.92, 0.0)                        # most of it is under the hood
	var high: float = b["top"] * 0.5
	var i := VehicleCare.wheel_of(part)
	if i >= 0:
		q = Vector2(b["axles"][i / 2], hf.y * (1.0 if i % 2 else -1.0))
		high = b["wr"]
	elif part in ["fuel", "spring"]:
		q = Vector2(-hf.x * 0.5, hf.y)
	elif part in ["body", "brakes"]:
		q = Vector2(b["axles"][0], -hf.y)
	var f := Vector2(cos(r["h"]), -sin(r["h"]))
	var p: Vector2 = r["at"] + f * q.x + Vector2(-f.y, f.x) * q.y
	return Vector3(p.x, main.ground.height_at(p.x, p.y) + high, p.y)


func sound(n: String, vol := 1.0) -> void:
	if play.on("sound") and play.sound.life != null:
		play.sound.life.one(n, null, vol)


# ------------------------------------------------------------------ the frame
func _process(dt: float) -> void:
	if main == null or list.is_empty():
		return
	_say_t -= dt
	_stuck_t -= dt
	_look -= dt
	if _look <= 0.0:
		_look = 0.25
		_stream()
	if bench.on():
		bench.tick(dt)
	if not cur.is_empty():
		_ride(dt)
	if not lift.is_empty():
		_lift_step(dt)
	if not rook.is_empty():
		_rook_step(dt)
	_riders_step(dt)
	if not runner.is_empty():
		_runner_step(dt)
	if not homing.is_empty():
		_homing_step()


func _stream() -> void:
	var tg: Node3D = main.rig.target
	if tg == null or main.ground.planet != null and main.ground.planet.home_at() != Vector2.ZERO:
		return
	var here := Vector2(tg.global_position.x, tg.global_position.z)
	var far: float = maxf(0.0, main.rig.size * 1.6 - 170.0)
	for r in list:
		var d: float = (r["at"] as Vector2).distance_to(here)
		if r["node"] == null and d < SHOW_R + far:
			_show(r)
		elif r["node"] != null and d > HIDE_R + far and r != cur:
			_gone_from(r)


func _show(r: Dictionary) -> void:
	var t := Truck.new()
	t.setup(main, r["kind"], r["at"], r["h"], r["look"])
	t.set_meta("care", care_of(r))
	main.add_child(t)
	r["node"] = t
	_join(r)
	_ground(r, true)
	main._hf_added = true


func _gone_from(r: Dictionary) -> void:
	_ground(r, false)
	if play.breaks != null:
		play.breaks.leave(r["id"])
	r["node"].queue_free()
	r["node"] = null


## she stands there, solid to everybody / she doesn't
func _ground(r: Dictionary, on: bool) -> void:
	for q in r["rects"]:
		main.scatter.solids.erase(q)
	r["rects"] = []
	if on:
		r["rects"] = Truck.solids(r["at"], r["h"], r["kind"])
		main.scatter.solids.append_array(r["rects"])


# ------------------------------------------------------------------ standing beside one
func _cap() -> Vector2:
	return Vector2(main.captain.position.x, main.captain.position.z)


## metres from his feet to her side
func _gap(r: Dictionary, p: Vector2) -> float:
	var d: Vector2 = p - r["at"]
	var f := Vector2(cos(r["h"]), -sin(r["h"]))
	var hf: Vector2 = Truck.body_of(r["kind"])["half"]
	return Vector2(maxf(absf(d.dot(f)) - hf.x, 0.0), maxf(absf(d.dot(f.orthogonal())) - hf.y, 0.0)).length()


func near() -> Dictionary:
	if aboard() or not main.captain.visible or main.aloft.on or main.scatter.below:
		return {}
	var best := {}
	var bd := DOOR_R
	for r in list:
		if r["node"] == null:
			continue
		var d := _gap(r, _cap())
		if d < bd:
			bd = d
			best = r
	return best


## beside her driver's door (left), or the other one where that side is shut
func door(r: Dictionary, other := false) -> Vector2:
	var f := Vector2(cos(r["h"]), -sin(r["h"]))
	var s := Vector2(-f.y, f.x)                      # her right
	var hf: Vector2 = Truck.body_of(r["kind"])["half"]
	var x := hf.x * (0.18 if small(r) else 0.55)
	var l: Vector2 = r["at"] + f * x - s * (hf.y + 0.62)
	var q: Vector2 = r["at"] + f * x + s * (hf.y + 0.62)
	if other:
		return q
	return q if _shut(l) and not _shut(q) else l


func _shut(p: Vector2) -> bool:
	return main._solid(Vector3(p.x, main.ground.height_at(p.x, p.y), p.y))


func _step_of(r: Dictionary) -> Vector3:
	var d := door(r)
	var q := d.lerp(r["at"], 0.3)
	return Vector3(q.x, main.ground.height_at(d.x, d.y) + (0.45 if small(r) else 0.95), q.y)


func _p3(p: Vector2) -> Vector3:
	return Vector3(p.x, main.ground.height_at(p.x, p.y), p.y)


## the context buttons on foot (valley_main.ui_actions)
func actions() -> Array:
	var out := []
	var r := near()
	if not r.is_empty():
		if rook.get("ride", {}) == r:
			out.append({"id": "p:ride:rook_stop", "label": "Rook's on it", "icon": "wrench"})
		elif r["open"] or lends(r):
			out.append({"id": "p:ride:in", "label": "Get in", "icon": "drive", "main": true})
		else:
			out.append({"id": "p:ride:unlock", "label": "Unlock", "icon": "lock", "main": true})
		if rook.is_empty() and not (r["open"] and r["hot"]) and not lends(r) and _rook_free():
			out.append({"id": "p:ride:rook", "label": "Ask Rook", "icon": "wrench"})
	if out.is_empty():
		if not lift.is_empty() and lift["r"]["broken"] and _lift_gap() < DOOR_R:
			out.append({"id": "p:ride:climb", "label": "Climb in", "icon": "enter", "main": true})
		elif lift.is_empty() and not _driver_near().is_empty():
			out.append({"id": "p:ride:wave", "label": "Wave", "icon": "hand", "main": true})
	return out


## and in the cab
func seat_actions() -> Array:
	if lift.get("in", false):
		return [{"id": "p:ride:out", "label": "Stopping" if lift["r"].get("halt", false) else "Get out", "icon": "exit", "main": true, "off": lift["r"].get("halt", false)}]
	if not cur["hot"]:
		var out := [{"id": "p:ride:wires", "label": "Hotwire", "icon": "bolt", "main": true}, {"id": "p:ride:out", "label": "Get out", "icon": "exit"}]
		return out
	if body == null:
		return [{"id": "p:ride:out", "label": "Get out", "icon": "exit", "main": true}]
	return [{"id": "p:ride:brake", "label": "Handbrake", "icon": "stop", "main": true},          # (held, not tapped: _roll)
		{"id": "p:ride:out", "label": "Get out", "icon": "exit", "off": body.body.speed() > 4.0}, {"id": "p:ride:horn", "label": "Horn", "icon": "ping"}]


func press(id: String) -> String:
	var what := id.split(":")[1] if ":" in id else ""
	var r := near()
	match what:
		"unlock":
			if not r.is_empty():
				return _try_door(r)
		"in":
			if not r.is_empty():
				if not r["open"] and lends(r):
					_lend(r)
				get_in(r)
		"wires":
			if not cur.is_empty() and not cur["hot"]:
				if not runs(cur):
					sound("ui_release", 1.4)
					return "She only clicks. Something in her is broken."
				bench.open(cur, "wires")
		"out":
			get_out()
		"horn":
			if not cur.is_empty():
				play.sound.life.one("rover_horn", cur["node"].position, 0.8)
				_heads(cur["at"], 30.0)
		"rook":
			if not r.is_empty() and _rook_free():
				_send_rook(r)
		"rook_stop":
			_rook_back()
			return "Rook: Leaving it, then."
		"wave":
			return _wave()
		"climb":
			_climb()
	return ""


# ------------------------------------------------------------------ the door
func lends(r: Dictionary) -> bool:
	if r["place"] == "" or r["blamed"]:
		return false
	var o := owner_of(r)
	return play.factions.standing(r["place"]) >= LEND or float(o.get("tie", 0.0)) >= LEND


func _lend(r: Dictionary) -> void:
	r["open"] = true
	r["hot"] = true
	r["lent"] = true
	var o := owner_of(r)
	if not o.is_empty() and play.people.shown(o) and play.people.pos_of(o).distance_to(main.captain.position) < 30.0:
		play.people._face(o)
		play.people.say(o, "Take her, Captain. Keys are in. Bring her back in one piece.")
	else:
		play.note("The keys are in. They trust you here.")


func _watched(r: Dictionary) -> Dictionary:
	var o := owner_of(r)
	if o.is_empty() or not play.people.shown(o) or o["folk"].has("bld"):
		return {}
	return o if (o["folk"]["p"] as Vector2).distance_to(r["at"]) < 11.0 and not _asleep() else {}


func _asleep() -> bool:
	return main.hour >= V3People.NIGHT_FROM or main.hour < V3People.NIGHT_TO


func _try_door(r: Dictionary) -> String:
	if play.combat != null and play.combat.in_fight():
		return "Not now."
	var o := _watched(r)
	if not o.is_empty():
		play.people._face(o)
		play.people.say(o, ["I'm standing right here, Captain.", "That one's mine. You can look at it.", "Locked. I know it is, I locked it."][randi() % 3])
		return ""
	var d := _p3(door(r))
	main._auto_what = "To the door"
	main._auto = [{"k": "walk", "to": d, "max": 9.0}, {"k": "call", "fn": func(): _at_lock(r, d)}]
	return ""


func _at_lock(r: Dictionary, d: Vector3) -> void:
	if main.captain.position.distance_to(d) > 1.5:
		return
	var f: Vector2 = (r["at"] as Vector2) - _cap()
	main.captain.facing = f.normalized()
	main.cs.facing = f.normalized()
	bench.open(r, "lock")


## the window was shut before the work was done
func left_it() -> void:
	pass


func worked(r: Dictionary, what: String) -> void:
	if what == "lock":
		r["open"] = true
		sound("house_door", 0.8)
		get_in(r)
	else:
		r["hot"] = true
		_start(r)


# ------------------------------------------------------------------ in and out (seen, never a jump)
func get_in(r: Dictionary) -> void:
	if aboard() or not main.captain.visible or main.auto_busy() or r["node"] == null:
		return
	var up := _step_of(r)
	var seat: Vector3 = up.lerp(Vector3(r["at"].x, up.y, r["at"].y), 0.35) + Vector3(0, 0.15, 0)
	main._auto_what = "Climbing in"
	main._auto = [{"k": "walk", "to": _p3(door(r)), "max": 9.0}, {"k": "call", "fn": func(): sound("house_door", 0.7)},
		{"k": "move", "to": up, "dur": 0.6, "stance": 1, "spd": 0.5}, {"k": "move", "to": seat, "dur": 0.45, "stance": 1, "spd": 0.4},
		{"k": "call", "fn": func(): _sit(r)}]


func _sit(r: Dictionary) -> void:
	cur = r
	_hide_him(r["node"])
	if r["hot"] and runs(r):
		_start(r)
	elif r["hot"]:
		sound("ui_release", 1.4)
		play.note("She only clicks. Her battery is flat.")
	elif r["place"] == "" and not r["hot"]:
		play.note("No key. The wires are under the wheel.")


func _hide_him(n: Node3D) -> void:
	main.captain.visible = false
	main.cs.visible = false
	main.captain.position = n.position
	main.rig.target = n
	main._stick = Vector2.ZERO
	if main.ctl:
		main.ctl.clear_goto()


func _start(r: Dictionary) -> void:
	sound("rover_on", 1.0)
	_ground(r, false)
	_join(r)
	body = DriveVehicle.new()
	main.add_child(body)
	body.start(main, r["node"])
	_squad_in(r)


func get_out() -> void:
	if lift.get("in", false):
		lift["r"]["halt"] = true
		return
	if cur.is_empty() or main.auto_busy():
		return
	bench.close()
	var r := cur
	if body != null:
		if body.body.speed() > 4.0:
			return
		_stand(r)
	_step_down(r["node"], door(r), _step_of(r))
	cur = {}
	_home_again(r)
	_squad_out(r)


## on his feet at once (he is being carried off somewhere else)
func leave_now() -> void:
	bench.close()
	if not cur.is_empty() and body != null:
		_stand(cur)
	if lift.get("in", false):
		_let_go(lift["r"])
	cur = {}
	_squad_out({})
	main.captain.visible = true
	main.cs.visible = true
	main.rig.target = main.captain
	main.rig.boost = 1.0


func _stand(r: Dictionary) -> void:
	for e in aside:
		_let_be(e)
	aside = []
	if body != null:
		body.stop()                                   # (leaves her solid)
		r["at"] = body.body.at
		r["h"] = body.body.heading
		r["rects"] = Truck.solids(r["at"], r["h"], r["kind"])
	(r["node"] as Truck).driven = false
	body = null
	sound("rover_off", 0.9)


func _step_down(from: Node3D, d: Vector2, high: Vector3) -> void:
	var c := main.captain as Node3D
	c.position = high
	if _shut(d):                                      # both doors against something: the nearest free ground
		for n in 40:
			var q := Vector2(from.position.x, from.position.z) + Vector2.from_angle(n * 2.4) * (2.4 + sqrt(n) * 0.9)
			if not _shut(q):
				d = q
				break
	c.visible = true
	main.cs.visible = true
	main.rig.target = c
	main.rig.boost = 1.0
	main._foot_last = Vector3.INF
	main._auto_what = "Getting out"
	sound("house_door", 0.7)
	main._auto = [{"k": "move", "to": _p3(d), "dur": 0.75, "stance": 1, "spd": 0.5}, {"k": "wait", "dur": 0.2}]


## where he stands if the game is left now
func out_spot() -> Vector2:
	if not cur.is_empty():
		return door(cur)
	var w: FollowRoad = lift["r"]["way"]
	var f := Vector2(cos(w.facing()), -sin(w.facing()))
	return w.place() + Vector2(-f.y, f.x) * 3.2


# ------------------------------------------------------------------ at the wheel
func _ride(dt: float) -> void:
	var t: Truck = cur["node"]
	if t == null or main.rig.target != t and not main.captain.visible and main.flight.phase != "ground":
		if body != null:
			_stand(cur)
		cur = {}
		return
	if main.captain.visible:                          # (a load, a jump put him on his feet)
		if body != null:
			_stand(cur)
		cur = {}
		return
	if body != null:
		_roll(minf(dt, 0.05))
		cur["at"] = body.body.at
		cur["h"] = body.heading
		main.rig.boost = 1.0 + 0.7 * clampf(body.body.speed() / 22.0, 0.0, 1.0)
		if body.stuck > 0.5 and _stuck_t <= 0.0:
			_stuck_t = 25.0
			play.note("She has dug herself in. Gently, or back out the way you came.")
		_make_way()
		_gone(cur)
	main.captain.position = t.position


## the one place that asks how she moves
func _roll(dt: float) -> void:
	var st: Vector2 = main._stick
	var cam: Camera3D = main.rig.camera
	var x := Vector2(cam.global_basis.x.x, cam.global_basis.x.z).normalized()
	var y := Vector2(-cam.global_basis.z.x, -cam.global_basis.z.z).normalized()
	var hand: bool = main.hud != null and main.hud.held("p:ride:brake")
	body.step(dt, (x * st.x + y * st.y) if not bench.on() else Vector2.ZERO, hand)


## people see her coming and get out of the way; then they go back to what they were at
func _make_way() -> void:
	var b := body.body
	for e in aside.duplicate():
		if (e["pr"]["folk"]["p"] as Vector2).distance_to(b.at) > 11.0:
			_let_be(e)
			aside.erase(e)
	if b.speed() < 2.5 or Engine.get_process_frames() % 4 != 0:
		return
	var v := b.vel.normalized()
	var wide: float = Truck.body_of(cur["kind"])["half"].y + 1.3
	for pr in people_near(b.at + v * b.speed() * 0.7, 4.0 + b.speed() * 0.7):
		var d: Vector2 = (pr["folk"]["p"] as Vector2) - b.at
		var side := d.dot(v.orthogonal())
		if d.dot(v) < 0.0 or absf(side) > wide or pr["folk"].has("call"):
			continue
		pr["folk"]["call"] = pr["folk"]["p"] + v.orthogonal() * ((wide + 0.8) * (1.0 if side >= 0.0 else -1.0) - side)
		pr["folk"]["call_v"] = 5.5
		aside.append({"pr": pr, "home": pr["folk"]["p"]})


func _let_be(e: Dictionary) -> void:
	var f: Dictionary = e["pr"].get("folk", {})
	if runner.get("pr", {}) == e["pr"]:
		return
	f.erase("call")
	f.erase("call_at")
	if f.get("role", "") in ["loiter", "kneel", "sit"]:
		homing.append({"pr": e["pr"], "to": e["home"]})


# ------------------------------------------------------------------ whose she is
## who stands about out of doors near there, nearest first
func people_near(at: Vector2, r: float) -> Array:
	var out := []
	for pr in play.people.people:
		var f: Dictionary = pr.get("folk", {})
		if f.is_empty() or f.has("bld") or f.get("sh", "") == "in" or not play.people.shown(pr) or String(f.get("at", "")).begins_with("road:"):
			continue
		var d: float = (f["p"] as Vector2).distance_to(at)
		if d < r:
			out.append([d, pr])
	out.sort_custom(func(a, b): return a[0] < b[0])
	return out.map(func(e): return e[1])


func _heads(at: Vector2, r: float) -> Array:
	var who := people_near(at, r)
	for pr in who:
		var f: Dictionary = pr["folk"]
		f["face"] = (at - (f["p"] as Vector2)).normalized()
		f["shift"] = 5.0
	return who


## for the window: who might hear him
func ears() -> String:
	if bench.ride.is_empty() or bench.ride["place"] == "":
		return "Nobody for miles"
	var n := people_near(bench.ride["at"], EAR[2]).size()
	return "Nobody near" if n == 0 else "One person near" if n == 1 else "%d people near" % n


const LOOKED := ["What was that?", "Hey. Is that yours?", "Somebody at the truck?", "Oi! Who's there?"]
## a slip made a noise
func heard(r: Dictionary, n: int) -> void:
	if n <= 0 or r["place"] == "":
		return
	var who := _heads(r["at"], EAR[mini(n, 2)])
	if who.is_empty():
		return
	r["stir"] = int(r["stir"]) + n
	if _say_t <= 0.0:
		_say_t = 5.0
		play.people.say(who[0], LOOKED[(int(r["stir"]) + String(who[0]["name"]).length()) % LOOKED.size()])
	if int(r["stir"]) >= 2 and runner.is_empty():
		_call_owner(r, who)


func _call_owner(r: Dictionary, who: Array) -> void:
	var o := owner_of(r)
	if o.is_empty() or o.get("folk", {}).is_empty() or o["folk"].has("bld") or o["folk"].get("sh", "") == "in" or not play.people.shown(o) \
			or (o["folk"]["p"] as Vector2).distance_to(r["at"]) > 130.0:
		o = who[0]                                    # somebody who knows whose it is
	runner = {"ride": r, "pr": o, "t": 0.0, "st": "run", "home": o["folk"]["p"]}
	homing = homing.filter(func(e): return e["pr"] != o)
	o["folk"]["call"] = door(r)
	o["folk"]["call_v"] = RUN_V
	play.people.say(o, "Hey! That's my %s!" % noun(r) if o == owner_of(r) else "Hey! That's %s %s!" % [_their(r), noun(r)])


func _runner_step(dt: float) -> void:
	var r: Dictionary = runner["ride"]
	var f: Dictionary = runner["pr"].get("folk", {})
	runner["t"] = float(runner["t"]) + dt
	if f.is_empty() or not is_instance_valid(f.get("node")) or float(runner["t"]) > 70.0:
		_done_running()
		return
	var d: float = (f["p"] as Vector2).distance_to(r["at"])
	match String(runner["st"]):
		"run":
			if driving() and cur == r and d > 30.0:           # gone: shouts after him and gives up
				play.people.say(runner["pr"], "Come back here!")
				_done_running()
				return
			f["call"] = door(r)
			if d < 4.6 or f.get("call_at", false):
				runner["st"] = "there"
				runner["t"] = 0.0
				_caught(r, runner["pr"])
		"there":
			f["call"] = f["p"]
			f["face"] = ((r["at"] as Vector2) - f["p"]).normalized()
			if float(runner["t"]) > 22.0:
				_done_running()


## whoever has one spot of their own walks back to it; walkers and carriers pick their way up by themselves
func _done_running() -> void:
	var f: Dictionary = runner["pr"].get("folk", {})
	if not f.is_empty():
		f.erase("call")
		f.erase("call_at")
		if f.get("role", "") in ["loiter", "kneel", "sit"]:
			homing.append({"pr": runner["pr"], "to": runner["home"]})
	runner = {}


func _homing_step() -> void:
	for e in homing.duplicate():
		var f: Dictionary = e["pr"].get("folk", {})
		if f.is_empty() or f.get("call_at", false) or (f["p"] as Vector2).distance_to(e["to"]) < 0.4:
			f.erase("call")
			f.erase("call_at")
			homing.erase(e)
			continue
		f["call"] = e["to"]
		f["call_v"] = 1.3


func _caught(r: Dictionary, pr: Dictionary) -> void:
	var here: bool = cur == r or main.captain.visible and _gap(r, _cap()) < 9.0
	if not here:
		play.people.say(pr, "Gone. They'll be back, that sort.")
		return
	if bench.on() and bench.what == "lock":
		sound("ui_close")
		bench.close()
	_rook_back()
	if not r["blamed"]:
		r["blamed"] = true
		play.factions.did(r["place"], "ride", "gave", {"who": _name(r), "thing": noun(r)})
		play.people.bump(pr, -8.0)
	play.people.say(pr, "Out of there. Now." if cur == r else "Hands off. Next time I call the Watch." if r["place"] == "halden" else "Hands off. We know your face now.")


func _name(r: Dictionary) -> String:
	var o := owner_of(r)
	return o["name"] if not o.is_empty() else "somebody"


## on the move: has he taken her, and did anybody see?
func _gone(r: Dictionary) -> void:
	var d: float = (r["at"] as Vector2).distance_to(r["spot"])
	if r["place"] == "" or r["lent"]:
		if d > 40.0:
			r["took"] = true
		return
	if not r["took"]:
		if d > 24.0:
			r["took"] = true
			if int(r["stir"]) > 0 or not _asleep() and not people_near(r["spot"], SEEN_R).is_empty():
				_blame(r)
		return
	if r.get("told", false) or _look > 0.02:
		return
	var o := owner_of(r)                              # seen in her later, by whoever she was taken from
	if not o.is_empty() and not o.get("folk", {}).is_empty() and not o["folk"].has("bld") and play.people.shown(o) and o["folk"].get("sh", "") != "in" \
			and (o["folk"]["p"] as Vector2).distance_to(r["at"]) < SEEN_R and d > 30.0:
		_blame(r)


func _blame(r: Dictionary) -> void:
	r["told"] = true
	r["blamed"] = true
	play.factions.did(r["place"], "ride", "bad", {"who": _name(r), "thing": noun(r)})
	if r["place"] == "halden":
		play.jobs.standing = clampf(play.jobs.standing + play.factions.WORTH["bad"], -100.0, 100.0)
	var o := owner_of(r)
	if not o.is_empty():
		play.people.bump(o, -25.0)
	var who := _heads(r["at"], 40.0)
	if not who.is_empty():
		play.people.say(who[0], "That's my %s! Stop!" % noun(r) if who[0] == o else "That's not your %s, Captain!" % noun(r))
	play.note("They saw you take her.")


## he leaves her where she belongs
func _home_again(r: Dictionary) -> void:
	if r["place"] == "" or not r["took"] or (r["at"] as Vector2).distance_to(r["spot"]) > 26.0:
		return
	r["took"] = false
	r["stir"] = 0
	var o := owner_of(r)
	var near_by: bool = not o.is_empty() and play.people.shown(o) and play.people.pos_of(o).distance_to(main.captain.position) < 30.0
	if r["lent"]:
		if not o.is_empty():
			play.people.bump(o, 2.0)
		if near_by:
			play.people.say(o, "And she still runs. Thank you, Captain.")
	elif r.get("told", false):
		r["told"] = false
		r["blamed"] = false
		play.factions.did(r["place"], "ride", "half", {"who": _name(r), "thing": noun(r)})
		if r["place"] == "halden":
			play.jobs.standing = clampf(play.jobs.standing + play.factions.WORTH["half"], -100.0, 100.0)
		if not o.is_empty():
			play.people.bump(o, 10.0)
		if near_by:
			play.people.say(o, "You brought her back. I don't know what to say to that.")
		else:
			play.note("She's back where she belongs. Somebody will have seen that too.")


# ------------------------------------------------------------------ Rook does it
func _mate(n: String) -> Dictionary:
	return play.crew.members().get(n, {}) if play.crew != null and play.crew.rover() != null else {}


func _rook_free() -> bool:
	if play.roles == null or play.roles.skill("Rook", "mechanic") <= 0.0:
		return false
	var c := _mate("Rook")
	return not c.is_empty() and c["state"] in ["order", "out"] and not play.crew.flown.has("Rook") and (c["node"] as Node3D).visible \
		and not play.combat.in_fight() and c["node"].global_position.distance_to(main.captain.position) < 40.0


func _send_rook(r: Dictionary) -> void:
	_mate("Rook")["state"] = "ride"
	rook = {"ride": r, "st": "go", "t": 0.0}
	play.crew._say("Rook", "Give me a minute. Watch the street.")


func _rook_back() -> void:
	if rook.is_empty():
		return
	rook = {}
	play.crew.order("Rook", "follow")


func _rook_step(dt: float) -> void:
	var c := _mate("Rook")
	if c.is_empty() or c["state"] != "ride" or play.combat.in_fight():
		rook = {}
		return
	var r: Dictionary = rook["ride"]
	rook["t"] = float(rook["t"]) + dt
	if rook["st"] == "go":
		if _walk(c, door(r), dt) or float(rook["t"]) > 25.0:
			rook["st"] = "work"
			rook["t"] = 0.0
		return
	c["cs"].facing = ((r["at"] as Vector2) - Vector2(c["node"].position.x, c["node"].position.z)).normalized()
	c["cs"].drive(dt, 0.0, 1)
	var need: float = ROOK_S["pickup" if small(r) else "truck"] * (1.0 if not r["open"] else 0.6)
	if fmod(float(rook["t"]), 2.4) < dt:
		play.sound.life.one("ui_tick", c["node"].position, 0.7)
	if float(rook["t"]) >= need:
		r["open"] = true
		r["hot"] = true
		_rook_back()
		play.crew._say("Rook", "Door's open and she'll start. I was never here.")


## one step of somebody of the crew toward a spot; true once there
func _walk(c: Dictionary, to: Vector2, dt: float) -> bool:
	var n: Node3D = c["node"]
	var p := Vector2(n.global_position.x, n.global_position.z)
	var d := to - p
	if d.length() < 0.35:
		c["cs"].drive(dt, 0.0, 0)
		return true
	var v := 3.6 if d.length() > 6.0 else 2.0
	var aim: Vector3 = main.walker().steer("ride_" + n.name, _p3(p), _p3(to), dt) if d.length() > 1.6 else _p3(to)
	var a := Vector2(aim.x, aim.z) - p
	if a.length() < 0.02:
		c["cs"].drive(dt, 0.0, 0)
		return false
	p += a.normalized() * minf(v * dt, a.length())
	n.global_position = _p3(p)
	c["cs"].facing = a.normalized()
	c["cs"].drive(dt, v, 0)
	return false


# ------------------------------------------------------------------ whoever follows him rides along
func _squad_in(r: Dictionary) -> void:
	if play.crew == null or play.crew.rover() == null:
		return
	for n in play.crew.orders.keys():
		var c := _mate(n)
		if play.crew.orders.get(n, "") == "follow" and not c.is_empty() and c["state"] == "order" and not play.crew.flown.has(n) \
				and c["node"].global_position.distance_to(r["node"].position) < 28.0:
			c["state"] = "ride"
			riders[n] = {"st": "go", "t": 0.0}


func _squad_out(_r: Dictionary) -> void:
	_out_q = 0.5
	for n in riders:
		riders[n]["st"] = "out" if riders[n]["st"] == "in" else "back"


func _riders_step(dt: float) -> void:
	_out_q -= dt
	for n in riders.keys():
		var c := _mate(n)
		var e: Dictionary = riders[n]
		if c.is_empty() or c["state"] != "ride":          # another order took them
			if not c.is_empty():
				c["node"].visible = true
			riders.erase(n)
			continue
		var t: Node3D = node()
		e["t"] = float(e["t"]) + dt
		match String(e["st"]):
			"go":
				var at := door(cur, true) if not cur.is_empty() else Vector2(main.captain.position.x, main.captain.position.z)
				if t == null or c["node"].global_position.distance_to(t.position) > 24.0 or float(e["t"]) > 30.0:
					e["st"] = "back"
				elif _walk(c, at, dt) or c["node"].global_position.distance_to(Vector3(at.x, c["node"].global_position.y, at.y)) < 0.9 and (body.body.speed() if body != null else 0.0) < 1.5:
					e["st"] = "in"
					c["node"].visible = false
					sound("house_door", 0.5)
			"in":
				if t != null:
					c["node"].global_position = t.position
			"out":
				if _out_q <= 0.0:
					_out_q = 0.45
					var d := main.captain.position as Vector3
					var ride := _nearest(d)
					var q := door(ride, true) if not ride.is_empty() else Vector2(d.x + 1.0, d.z)
					if _shut(q) and not ride.is_empty():
						q = door(ride)
					c["node"].global_position = _p3(q)
					c["node"].visible = true
					e["st"] = "back"
			"back":
				riders.erase(n)
				play.crew.order(n, "follow")


func _nearest(p: Vector3) -> Dictionary:
	var best := {}
	var bd := 12.0
	for r in list:
		if r["node"] != null and r["node"].position.distance_to(p) < bd:
			bd = r["node"].position.distance_to(p)
			best = r
	return best


# ------------------------------------------------------------------ a driver he waves down
func _traffic() -> Traffic:
	return main.land.traffic if main.land != null else null


func _driver_near() -> Dictionary:
	if _traffic() == null or not main.captain.visible or main.auto_busy() or main.aloft.on or play.combat.in_fight():
		return {}
	for r in _traffic().rounds:
		if r["truck"] != null and not r["broken"] and float(r.get("no", 0.0)) < Time.get_ticks_msec() / 1000.0 and r["truck"].position.distance_to(main.captain.position) < WAVE_R:
			return r
	return {}


func _driver(r: Dictionary) -> String:
	var k := RoadKits.of_round(r["id"])
	return k["name"] if not k.is_empty() and int(play.story.f.get(k["id"] + "_n", 0)) > 0 else "Driver"


func _towns(r: Dictionary) -> Array:
	for e in Traffic.ROUNDS:
		if e[0] == r["id"]:
			return e[2].map(func(id): return play.factions.name_of(id))
	return ["the road"]


func _wave() -> String:
	var r := _driver_near()
	if r.is_empty():
		return ""
	var town: String = "halden"
	for e in Traffic.ROUNDS:
		if e[0] == r["id"]:
			town = e[2][0]
	if play.factions.standing(town) <= -25.0:
		_traffic().honk(r)
		r["no"] = Time.get_ticks_msec() / 1000.0 + 60.0
		play.people.said.emit(r["truck"], _driver(r), "Not you. I've heard about you.")
		return ""
	if CaptainSprite.moves != null:
		CaptainSprite.moves.once(main.cs, "wave")
	r["halt"] = true
	lift = {"r": r, "t": 26.0, "in": false}
	return ""


func _lift_gap() -> float:
	var t: Node3D = lift["r"]["truck"]
	return INF if t == null else _gap({"at": Vector2(t.position.x, t.position.z), "h": t.heading, "kind": lift["r"]["kind"]}, _cap())


func _climb() -> void:
	if lift.is_empty() or lift["r"]["truck"] == null or main.auto_busy():
		return
	var t: Truck = lift["r"]["truck"]
	var r := {"at": Vector2(t.position.x, t.position.z), "h": t.heading, "kind": lift["r"]["kind"]}
	lift["t"] = 30.0
	var d := door(r, true)
	if _shut(d):
		d = door(r)
	var up := _p3(d.lerp(r["at"], 0.3)) + Vector3(0, 0.5 if small(r) else 0.95, 0)
	main._auto_what = "Climbing in"
	main._auto = [{"k": "walk", "to": _p3(d), "max": 9.0}, {"k": "call", "fn": func(): sound("house_door", 0.7)}, {"k": "move", "to": up, "dur": 0.7, "stance": 1, "spd": 0.5},
		{"k": "call", "fn": func(): _along()}]


func _along() -> void:
	if lift.is_empty() or lift["r"]["truck"] == null:
		return
	lift["in"] = true
	lift["go"] = 1.5
	_hide_him(lift["r"]["truck"])
	_squad_in({"node": lift["r"]["truck"]})
	play.people.said.emit(lift["r"]["truck"], _driver(lift["r"]), ["Feet off the dash. Say when.", "Company! Say when you want out.", "Hold on to something. Not that."][randi() % 3])


func _lift_step(dt: float) -> void:
	var r: Dictionary = lift["r"]
	if r["truck"] == null or not _traffic().rounds.has(r):
		lift = {}
		return
	if lift["in"] and main.captain.visible:                     # (a load put him elsewhere)
		_let_go(r)
		return
	if r["broken"] and r.get("halt", false):                    # she has come to a stand
		r["halt"] = false
		if lift["in"]:
			var h := {"at": Vector2(r["truck"].position.x, r["truck"].position.z), "h": r["truck"].heading, "kind": r["kind"]}
			var d := door(h, true)
			if _shut(d):
				d = door(h)
			var from: Node3D = r["truck"]
			lift["in"] = false
			lift["t"] = 3.5
			lift["done"] = true
			_step_down(from, d, _p3(d.lerp(h["at"], 0.3)) + Vector3(0, 0.6, 0))
			_squad_out({})
			play.people.said.emit(from, _driver(r), ["Mind how you go, Captain.", "Here's as good as anywhere.", "Watch the step."][randi() % 3])
		else:
			var to := _towns(r)
			play.people.said.emit(r["truck"], _driver(r), "Going to %s. Hop in." % " and ".join(PackedStringArray(to.slice(0, 2))))
		return
	if lift["in"]:
		main.captain.position = r["truck"].position
		main.rig.boost = 1.0 + 0.4 * clampf(float(r["way"].speed) / 15.0, 0.0, 1.0)
		if lift.has("go"):
			lift["go"] = float(lift["go"]) - dt
			if float(lift["go"]) <= 0.0:
				lift.erase("go")
				r["broken"] = false
		return
	lift["t"] = float(lift["t"]) - dt
	if float(lift["t"]) <= 0.0 or not lift.get("done", false) and r["truck"].position.distance_to(main.captain.position) > 45.0:
		_let_go(r)


func _let_go(r: Dictionary) -> void:
	r["broken"] = false
	r["halt"] = false
	r["no"] = Time.get_ticks_msec() / 1000.0 + 20.0
	lift = {}


# ------------------------------------------------------------------ the save
func save_state() -> Dictionary:
	var out := {}
	for r in list:
		if r["care"] != null and not (r["care"].faults.is_empty() and r["care"].warns.is_empty()) or r["open"] and r["place"] != "" or r["hot"] and r["id"] != "rally" or r["took"] or r["blamed"] or int(r["stir"]) > 0 or (r["at"] as Vector2).distance_to(r["spot"]) > 0.5:
			out[r["id"]] = {"x": r["at"].x, "z": r["at"].y, "h": r["h"], "open": r["open"], "hot": r["hot"], "lent": r["lent"], "took": r["took"], "blamed": r["blamed"], "told": r.get("told", false), "care": care_of(r).state()}
	return out


func load_state(d) -> void:
	if typeof(d) != TYPE_DICTIONARY:
		return
	for id in d:
		var r := of_id(String(id))
		if r.is_empty() or typeof(d[id]) != TYPE_DICTIONARY:
			continue
		var e: Dictionary = d[id]
		r["at"] = Vector2(float(e.get("x", r["at"].x)), float(e.get("z", r["at"].y)))
		r["h"] = float(e.get("h", r["h"]))
		if typeof(e.get("care")) == TYPE_DICTIONARY:
			care_of(r).load_state(e["care"])
		for k in ["open", "hot", "lent", "took", "blamed", "told"]:
			r[k] = bool(e.get(k, r.get(k, false)))
		if r["node"] != null:
			_gone_from(r)
