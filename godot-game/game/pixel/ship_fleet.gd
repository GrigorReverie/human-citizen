class_name ShipFleet
extends RefCounted
## More than one ship of his standing about (Grigor 12-31: "Put the mule outside the pad to the southeast, and then put the
## brisk on the pad for me to test."). The game has ONE ship in use (main.sk at main._ship_at: her rooms, systems, FLY, crew
## boarding). The others stand here: drawn, solid, casting their shadow. The one he walks up to, taps or drives to becomes
## the ship in use; both stay where they stand, so nothing moves on the screen. Any number of kinds (ShipKind.by_id).
##
## On in the game itself; scripted tests and links with ship= have the one ship they ask for (link fleet=1 = both,
## fleet=0 = one).

const HOME := ["brask", "mule"]          # a new game's ships: the first takes the pad and is in use, the next the ground beside it
const BESIDE := Vector2(4.0, 32.0)       # off the pad's southeast kerb: x of her middle, z of the kerb
const KERB := 2.2                        # m clear of the kerb
const NEAR_HOME := 600.0                 # he counts as being at Halden
const HAND_OVER := 16.0                  # m from her hull: she may become the ship in use

var main
var on := false
var others: Array = []                   # {kind, at, key, pose, shut, pods, open, wear, up (drawn)}
var _late := ""                          # the ship in use by the save, her pictures still on the way


## asked: the options before the save filled them in. saved: the save as read ({} = a new game), brought up to date here
func begin(m, asked: Dictionary, saved: Dictionary, in_test: bool) -> void:
	main = m
	var want := str(asked.get("fleet", ""))
	on = want == "1" or want == "" and not in_test and not asked.has("ship") and not asked.has("ship_at") and not CityStreet.wanted(asked)
	if not on:
		return
	if not saved.is_empty() and not saved.has("ships"):
		settle_old(saved, m.opts)
	var use := String(saved.get("ship", {}).get("kind", HOME[0]))
	var list: Array = saved.get("ships", [])
	if saved.is_empty():
		for k in HOME:
			if k != use:
				var b := beside(ShipKind.by_id(k))
				list.append({"kind": k, "x": b.x, "z": b.y})
	for d in list:
		var kd := ShipKind.by_id(String(d["kind"]))
		if kd.id == use or others.any(func(e): return e["kind"].id == kd.id):
			continue
		others.append({"kind": kd, "at": Vector3(float(d["x"]), 0.0, float(d["z"])), "key": "ship%d" % (others.size() + 2), "pose": "", "shut": 0.0, "pods": 0.0,
			"open": true, "wear": d.get("wear", {}), "up": false})
	m.opts["ship"] = use
	if ShipKind.by_id(use).here():
		return
	# her pictures ride in a pack of their own and aren't here yet: one of the others is the ship in use till they are
	for e in others:
		if e["kind"].here():
			_late = use
			m.opts["ship"] = e["kind"].id
			var s: Dictionary = saved.get("ship", {})
			var o: Dictionary = {"kind": ShipKind.by_id(use), "at": Vector3(float(s.get("x", 0.0)), 0.0, float(s.get("z", 0.0))), "key": e["key"], "pose": "", "shut": 0.0, "pods": 0.0,
				"open": true, "wear": saved.get("wear", {}), "up": false}
			if (e["wear"] as Dictionary).is_empty():
				saved.erase("wear")
			else:
				saved["wear"] = e["wear"]
			m._ship_at = e["at"]
			others[others.find(e)] = o
			return


## where a ship stands beside the pad: on the ground off its southeast kerb (southeast = +z), nose the way they all stand
static func beside(kd: ShipKind) -> Vector2:
	return Vector2(BESIDE.x - kd.half.get_center().x, BESIDE.y + KERB - kd.half.position.y)


## a save from when there was one ship: she and the other go to their places at Halden. Is he far from home with her, or
## in the air, he keeps her there; the other waits at Halden
static func settle_old(d: Dictionary, opts: Dictionary) -> void:
	var o: Array = d.get("planet", [0, 0])
	var s: Dictionary = d.get("ship", {})
	var was := String(s.get("kind", "mule"))
	var c: Dictionary = d.get("captain", {})
	var cap := Vector2(float(c.get("x", 0.0)), float(c.get("z", 0.0)))
	var home := _this_way_round(-Vector2(float(o[0]), float(o[1])), cap)
	var her := Vector2(float(s.get("x", 0.0)), float(s.get("z", 0.0)))
	var stays: bool = not bool(s.get("parked", true)) or her.distance_to(home) > 150.0 and cap.distance_to(home) > NEAR_HOME
	var use: String = was if stays else String(HOME[0])
	for w in d.get("cargo", {}).get("crates", []) if d.get("cargo") is Dictionary else []:
		if w.get("s", "") == "hold" and not w.has("ship"):
			w["ship"] = was                     # they stay in the hold they are in
	d["ships"] = []
	for k in HOME:
		if k == use:
			continue
		var at: Vector2 = home + (beside(ShipKind.by_id(k)) if k != HOME[0] else Vector2.ZERO)
		var e := {"kind": k, "x": at.x, "z": at.y}
		if k == was and d.has("wear"):
			e["wear"] = d["wear"]
			d.erase("wear")
		d["ships"].append(e)
	if stays:
		s["kind"] = use
		d["ship"] = s
		return
	if was != use or her.distance_to(home) > 1.0:
		c.erase("deck")
	d["ship"] = {"kind": use, "parked": true, "x": home.x, "y": 0.0, "z": home.y}
	# the rover isn't left under either of them (in the big one's hold she may stay)
	var r: Dictionary = d.get("rover", {})
	if r.has("x"):
		var at := Vector2(float(r["x"]), float(r["z"])) - home
		var in_hold: bool = was == use and her.distance_to(home) <= 1.0 and ShipKind.by_id(use).zone(at.x, at.y, "") == "hold"
		for k in HOME:
			var kd := ShipKind.by_id(k)
			var box := Rect2(kd.half.position + (Vector2.ZERO if k == use else beside(kd)), kd.half.size).grow(3.0)
			if box.has_point(at) and not in_hold:
				r["x"] = home.x + V3Welcome.START_ROVER.x
				r["z"] = home.y + V3Welcome.START_ROVER.y
				opts["rover_at"] = "%f,%f" % [r["x"], r["z"]]


## is a ship he should have still on her way?
func coming() -> bool:
	if _late == "":
		return false
	var kd := ShipKind.by_id(_late)
	return not kd.here() and OutfitPack.state(kd.pack) != "fail"


## before the save puts him in his place: the ship he left the game in takes over, if her pictures are here
func ready_for_save() -> void:
	if _late == "":
		return
	var i := index(_late)
	if i >= 0 and others[i]["kind"].here():
		_draw(others[i])
		_trade(i)
	_late = ""


func index(id: String) -> int:
	for i in others.size():
		if others[i]["kind"].id == id:
			return i
	return -1


# ------------------------------------------------------------------ each frame
func tick() -> void:
	if others.is_empty():
		return
	stand()
	if not at_ease():
		return
	if _late != "" and not coming():
		ready_for_save()
		main._unstick()
		return
	var p: Vector2 = _him()
	var best := -1
	var bd := minf(HAND_OVER, _gap(main.sk, main._ship_at, p) - 1.5)
	for i in others.size():
		var g := _gap(others[i]["kind"], others[i]["at"], p)
		if others[i]["up"] and g < bd:
			best = i
			bd = g
	if best < 0:
		return
	# somebody on the way up the ramp isn't sent to the other ship because he walks past her: only when he goes to her
	if bd > 3.0 and main.play != null and main.play.crew != null and not (main.play.crew._boarding as Dictionary).is_empty():
		return
	_trade(best)


## he is outside, on foot or at the wheel, and nothing of the ship in use is moving
func at_ease() -> bool:
	var r = main.rover
	var driving: bool = r != null and r.aboard
	if not main.landed() or main.aloft.busy() or main.flight.phase != "ground" or main.aboard_parked or not (main.captain.visible or driving) or not main._auto.is_empty():
		return false
	if main._ramp_move > 0.0 or main._hand != null or main._pods_k != main._pods_goal or main._shut_k != (0.0 if main.ramp_open else 1.0):
		return false
	return main.in_ship(Vector3(_him().x, 0.0, _him().y)) == "" and (driving or main.in_ship(main.captain.position) == "")


func _him() -> Vector2:
	var p: Vector3 = main.rover.position if main.rover != null and main.rover.aboard else main.captain.position
	return Vector2(p.x, p.z)


static func _gap(kd: ShipKind, at: Vector3, p: Vector2) -> float:
	var h := kd.half
	var q := p - Vector2(at.x, at.z)
	return Vector2(maxf(maxf(h.position.x - q.x, q.x - h.end.x), 0.0), maxf(maxf(h.position.y - q.y, q.y - h.end.y), 0.0)).length()


## he taps her or holds a finger on her: she is the ship in use from now on. True = she is
func take(id: String) -> bool:
	if main.sk.id == id:
		return true
	var i := index(id)
	if i < 0 or not others[i]["up"] or not at_ease():
		return false
	_trade(i)
	return true


## a tap on the ground under one of them means her
func tapped(p: Vector3) -> void:
	for e in others:
		if _gap(e["kind"], e["at"], Vector2(p.x, p.z)) < 1.0:
			take(e["kind"].id)
			return


## the ship in use and this one change roles. Her pictures stay as they are: only who owns which changes
func _trade(i: int) -> void:
	var m = main
	var e: Dictionary = others[i]
	var pl = m.play
	others[i] = {"kind": m.sk, "at": m._ship_at, "key": m._ship_key, "pose": m._pose, "shut": m._shut_k, "pods": m._pods_k, "open": m.ramp_open,
		"wear": pl.wear.save_state() if pl != null and pl.wear != null else {}, "aboard": pl.crew.flown.duplicate() if pl != null and pl.crew != null else {}, "up": true}
	m.sk = e["kind"]
	m._ship_at = e["at"]
	m._ship_key = e["key"]
	m._pose = e["pose"]
	m._shut_k = e["shut"]
	m._pods_k = e["pods"]
	m._pods_goal = e["pods"]
	m.ramp_open = e["open"]
	m._ss_ready = false
	if pl != null and pl.asks != null:
		pl.asks.other_ship()
	m._room["spec"] = {"lamps": m.sk.lamps}       # (the same entry: the walk-in rooms are known by their place in the list)
	m._room["zoom"] = m.sk.room_zoom
	m._place_room()
	if pl != null:
		pl.new_ship(e["wear"])
		if pl.crew != null:
			pl.crew._boarding.clear()
			pl.crew.flown.clear()
			pl.crew.flown.merge(e.get("aboard", {}))


# ------------------------------------------------------------------ standing there
func stand() -> void:
	for e in others:
		if not e["up"] and e["kind"].here():
			_draw(e)


## a ship he can't see keeps no pictures in the phone's memory (PixelPieces.sight); the faster he goes, the earlier they come
func in_sight() -> void:
	var c: Vector3 = main.rig.camera.global_position
	var dt: float = maxf(main.get_process_delta_time(), 0.001)
	_pace = lerpf(_pace, minf(c.distance_to(_cam_at) / dt, 60.0), minf(dt * 4.0, 1.0))
	_cam_at = c
	for k in [main._ship_key] + others.map(func(e): return e["key"]):
		main.pieces.sight(k, main.rig.camera, 6.0 + _pace)

var _cam_at := Vector3.ZERO
var _pace := 0.0


func _draw(e: Dictionary) -> void:
	var at: Vector3 = e["at"]
	at.y = main.ground.height_at(at.x, at.z)
	e["at"] = at
	e["pose"] = e["kind"].pose(e["shut"], e["pods"])
	main.pieces.drop_chunk(e["key"])
	main.pieces.begin_chunk(e["key"])
	for n in e["pose"].split("+"):
		main.pieces.add(n, at, 1.0)
	main.pieces.end_chunk()
	main.hf.mark_dirty()
	e["up"] = true


## the game's numbers jump back by whole steps far from home (valley_main._planet_step)
func shift(d3: Vector3) -> void:
	var him := Vector2(main.core.pos.x, main.core.pos.y) if main.core != null else _him()
	for e in others:
		var q := _this_way_round(Vector2(e["at"].x + d3.x, e["at"].z + d3.z), him)
		e["at"] = Vector3(q.x, e["at"].y, q.y)
		if e["up"]:
			_draw(e)


## the same spot of the planet, by the way round that is nearest to him (the planet repeats as in Planet.home_at)
static func _this_way_round(q: Vector2, him: Vector2) -> Vector2:
	var out := q
	for a in range(-2, 3):
		for b in range(-2, 3):
			var w := q + Vector2((a + b) * Planet.D, (a - b) * Planet.D)
			if w.distance_to(him) < out.distance_to(him) - 1.0:
				out = w
	return out


func solid(p: Vector3) -> bool:
	for e in others:
		if e["up"]:
			var dx: float = p.x - e["at"].x
			var dz: float = p.z - e["at"].z
			if main._in_outline(e["kind"].pic, dx, dz) or e["kind"].decks != null and e["kind"].decks.under(dx, dz):
				return true
	return false


## her floor under whoever or whatever stands in her, or NAN
func floor_at(x: float, z: float) -> float:
	for e in others:
		if e["up"]:
			var h: float = e["at"].y + e["kind"].floor_at(x - e["at"].x, z - e["at"].z, main.ship_ground.low(e["kind"]))
			if not is_nan(h):
				return h
	return NAN


## which of them stands in the way of the ship in use, set down here ("" = none)
func in_way(at: Vector2) -> String:
	var hr := Rect2(main.sk.half.position + at, main.sk.half.size)
	for e in others:
		var a := Vector2(e["at"].x, e["at"].z)
		if hr.intersects(Rect2(e["kind"].half.position + a, e["kind"].half.size)):
			return e["kind"].title
	return ""


## the pad under her is taken: the place beside it, if that is free
func spot_beside(pad: Vector2):
	var q := pad + beside(main.sk)
	return q if in_way(q) == "" else null


## [spot, ShipKind] of each, for maps, traffic, lamps
func standing() -> Array:
	return others.filter(func(e): return e["up"]).map(func(e): return [e["at"], e["kind"], e["open"]])


func state() -> Array:
	return others.map(func(e): return {"kind": e["kind"].id, "x": e["at"].x, "z": e["at"].z, "wear": e["wear"]})


# ------------------------------------------------------------------ YOU, Test switches
## both back to their places at Halden (one was left somewhere far, or stands on the pad the wrong way round)
func home_again() -> String:
	var pl: Planet = main.ground.planet
	var home: Vector2 = pl.home_at() if pl != null else Vector2.ZERO
	if not at_ease():
		return "Step out and stand clear of the ship first."
	if main.rover != null and main.rover.aboard:
		return "Get out of the rover first."
	if _him().distance_to(home) > NEAR_HOME:
		return "Too far out. You'd be left here without a ship."
	if others.any(func(e): return not e["up"]):
		return "The other ship is still on her way. A few seconds."
	var r = main.rover
	for k in HOME:
		var kd: ShipKind = main.sk if main.sk.id == k else others[index(k)]["kind"]
		var to: Vector2 = home + (beside(kd) if k != HOME[0] else Vector2.ZERO)
		var box := Rect2(kd.half.position + to, kd.half.size)
		var now: Vector3 = main._ship_at if main.sk.id == k else others[index(k)]["at"]
		if Vector2(now.x, now.z).distance_to(to) > 0.5 and r != null and box.grow(3.0).has_point(Vector2(r.position.x, r.position.z)):
			return "Drive the rover away from the pad first."
	for k in HOME:
		var i := index(k)
		var kd: ShipKind = main.sk if i < 0 else others[i]["kind"]
		var to: Vector2 = home + (beside(kd) if k != HOME[0] else Vector2.ZERO)
		var at := Vector3(to.x, main.ground.height_at(to.x, to.y), to.y)
		if i >= 0:
			others[i]["at"] = at
			_draw(others[i])
		elif Vector2(main._ship_at.x, main._ship_at.z).distance_to(to) > 0.5:
			main._ship_at = at
			main._set_parked_picture_at(at)
	main._unstick()
	return "The Brask is on the pad, the Mule on the ground beside it."
