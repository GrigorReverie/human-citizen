class_name ShipDecks
extends RefCounted
## A ship you can walk through on more than one storey (Brask round 1, 12-31; the pattern for every larger ship).
## Everything about one ship is data: <ship>_inside.json (made by blender/pixel_ships/<ship>_decks.py, checked there: every
## room reached, every door passed) and a floor map per storey (0.1 m a cell: red = room number, green = floor height).
##   level        the storey he is on: "" outside or on the ramp, "main", "up"
##   walk / route his steps and his ways inside: along the walls, through doors, up the stairs
##   show / tick  the cutaway of his storey, cross-faded; doors that slide open; the lift car
##   markers / press   LIFT, LADDER and the pilot's seat (play/pixel_play.gd asks)
## All spots are ship-local like ShipKind's: x east (nose), y up from the ground under her, z south.

const SPLIT := 4.3                   # between the storeys: over this he sees the upper one
const STEP := 0.05
const RISE := 0.35                   # most the floor may differ from one step to the next
const LIFT_V := 1.35                 # m/s
const CLIMB_V := 1.25               # m/s, the step or two to a ladder
const DOOR_R := 1.5
const DOOR_S := 0.32
const FADE_S := 0.35
const JOG := 3.6

var main: Node3D
var js := {}
var level := ""
var maps := {}                       # storey -> PackedByteArray (3 a cell)
var car_y := 0.0
var car_to := 0.0
var _w := 0
var _h := 0
var _res := 0.1
var _o := Vector2.ZERO
var _ids := {}                       # room key -> number
var _kind := {}                      # number -> room / corr / svc
var _astar := {}
var _hull := PackedVector2Array()
var _half := 0.0                    # her hull's half width: wider than this is outdoors
var _pre := ""
var _doors: Array = []
var _shown := false
var _up_k := 0.0
var _have := []                      # what the cutaway chunks hold now
var _bits := []
var _side := 1.0
var lift := Vector2.ZERO


static func from(path: String, pre: String) -> ShipDecks:
	var d := ShipDecks.new()
	d._pre = pre
	d.js = JSON.parse_string(FileAccess.get_file_as_string(path))
	d._w = int(d.js["w"])
	d._h = int(d.js["h"])
	d._res = float(d.js["res"])
	d._o = Vector2(d.js["x0"], d.js["z0"])
	for i in (d.js["rooms"] as Array).size():
		var r: Array = d.js["rooms"][i]
		d._ids[r[0]] = i + 1
		d._kind[i + 1] = r[2]
	for k in d.js["decks"]:
		d.maps[k] = (load(d.js["decks"][k]["map"]) as Texture2D).get_image()
		(d.maps[k] as Image).convert(Image.FORMAT_RGB8)
		d.maps[k] = (d.maps[k] as Image).get_data()
	for p in d.js["hull"]:
		d._hull.append(Vector2(p[0], p[1]))
		d._half = maxf(d._half, absf(p[1]) + 0.1)
	d.lift = Vector2(d.js["lift"]["x"], d.js["lift"]["z"])
	d.car_y = d.stop_y("main")
	d.car_to = d.car_y
	for q in d.js["doors"]:
		var a := Vector2(q["x"], q["z"])
		var dir := Vector2(q["d"][0], q["d"][1])
		# it slides away along the wall, to the side where the wall goes on
		var free := [0, 0]
		for s in 2:
			for t in [0.7, 1.0, 1.3]:
				var c: Vector2 = a + dir * (float(q["w"]) * t) * (1.0 if s == 0 else -1.0)
				free[s] += 1 if d.room(q["deck"], c.x, c.y) > 0 else 0
		d._doors.append({"deck": q["deck"], "at": Vector3(a.x, q["y"], a.y), "dir": dir * (1.0 if free[0] <= free[1] else -1.0), "w": float(q["w"]),
			"pic": "%s_leaf_%s%s" % [pre, q["t"], "x" if absf(dir.x) > absf(dir.y) else "y"], "k": 0.0})
	return d


# ------------------------------------------------------------------ the floor maps
func _cell(lx: float, lz: float) -> int:
	var x := floori((lx - _o.x) / _res)
	var z := floori((lz - _o.y) / _res)
	return -1 if x < 0 or z < 0 or x >= _w or z >= _h else (z * _w + x) * 3


## which room (its number, 0 = wall, furniture or air)
func room(lv: String, lx: float, lz: float) -> int:
	if not maps.has(lv):
		return 0
	var c := _cell(lx, lz)
	return 0 if c < 0 else (maps[lv] as PackedByteArray)[c]


func room_key(lv: String, lx: float, lz: float) -> String:
	var r := room(lv, lx, lz)
	return "" if r == 0 else String(js["rooms"][r - 1][0])


## the room's name on her plan ("" in a corridor or a passage)
func room_name(lv: String, lx: float, lz: float) -> String:
	var r := room(lv, lx, lz)
	return "" if r == 0 else String(js["rooms"][r - 1][1])


func y_at(lv: String, lx: float, lz: float) -> float:
	var c := _cell(lx, lz) if maps.has(lv) else -1
	if c < 0 or (maps[lv] as PackedByteArray)[c] == 0:
		return NAN
	return (maps[lv] as PackedByteArray)[c + 1] * float(js["g_m"])


func _on_lift(lv: String, lx: float, lz: float) -> bool:
	return room(lv, lx, lz) == int(js["lift"]["id"])


## "hold", "cabin" or "" for a point, as someone on this storey counts it. From outside only the hold is reached; over the
## open hold the floor is the one below
func zone(lx: float, lz: float, lv := "?") -> String:
	if lv == "?":
		lv = level
	var r := room("main" if lv == "" else lv, lx, lz)
	if lv == "up" and r == 0 and room("main", lx, lz) == _ids["hold"]:
		return "hold"
	if r == _ids["hold"]:
		return "hold"
	return "" if r == 0 or lv == "" else "cabin"


func floor_at(lx: float, lz: float) -> float:
	var y := y_at("main" if level == "" else level, lx, lz)
	if level == "" and room("main", lx, lz) != _ids["hold"]:
		return NAN
	return y_at("main", lx, lz) if is_nan(y) and level == "up" else y


## under her belly: shut, but for the open ground round the lift while nobody is up inside
func under(lx: float, lz: float) -> bool:
	if level == "" and lx > 13.0 and absf(lz) < 6.5:
		return false
	return Geometry2D.is_point_in_polygon(Vector2(lx, lz), _hull)


## the nearest floor to a point, within r metres (Vector2.INF = none)
func nearest(lv: String, lx: float, lz: float, r := 1.5) -> Vector2:
	if room(lv, lx, lz) > 0 and not _on_lift(lv, lx, lz):
		return Vector2(lx, lz)
	var best := Vector2.INF
	var bd := r * r
	var n := ceili(r / _res)
	for iz in range(-n, n + 1):
		for ix in range(-n, n + 1):
			var d := (ix * ix + iz * iz) * _res * _res
			if d < bd and room(lv, lx + ix * _res, lz + iz * _res) > 0 and not _on_lift(lv, lx + ix * _res, lz + iz * _res):
				bd = d
				best = Vector2(lx + ix * _res, lz + iz * _res)
	return best


# ------------------------------------------------------------------ his steps
func _may(lv: String, a: Vector2, b: Vector2) -> bool:
	var ya := y_at(lv, a.x, a.y)
	var yb := y_at(lv, b.x, b.y)
	if lv == "main" and b.x < -21.8:                        # the mouth of the hold: out on to the ramp, if it is down
		if not main.ramp_open or absf(b.y) > main.sk.ramp_z.y - main.sk.ramp_side:
			return false
		if is_nan(yb):
			return b.x < main.sk.ramp_x.y
	if is_nan(yb):
		return false
	if not is_nan(ya) and absf(ya - yb) > RISE:
		return false
	if _on_lift(lv, b.x, b.y) and absf(car_y - stop_y(lv)) > 0.02:
		return false                                          # the car is elsewhere: a hole
	if lv == "main" and main.rover != null and not main.rover.aboard and main.rover.visible and main.rover.has_method("blocks"):
		var p: Vector3 = main._ship_at + Vector3(b.x, yb, b.y)
		if main.rover.blocks(p) and not main.rover.blocks(main._ship_at + Vector3(a.x, yb, a.y)):
			return false
	return true


## one frame's walk from p (world) along dir: along the walls instead of dead against them
func walk(p: Vector3, dir: Vector3, dist: float) -> Vector3:
	var at := Vector2(p.x - main._ship_at.x, p.z - main._ship_at.z)
	var d := Vector2(dir.x, dir.z).normalized()
	while dist > 0.001:
		var st := minf(dist, STEP)
		dist -= st
		var moved := false
		for a in [0.0, 0.35, 0.7, 1.05, 1.35]:
			for s in [_side, -_side]:
				var q := at + d.rotated(a * s) * st * maxf(cos(a), 0.3)
				if _may(level, at, q):
					at = q
					if a > 0.0:
						_side = s
					moved = true
					break
			if moved:
				break
		if not moved:
			break
	return Vector3(main._ship_at.x + at.x, p.y, main._ship_at.z + at.y)


## which storey he is on, each frame before he moves
func tick(delta: float) -> void:
	if main._parked:
		_level_tick()
	else:
		level = ""
		car_y = stop_y("main")
		car_to = car_y
	if car_y != car_to:
		car_y = move_toward(car_y, car_to, LIFT_V * delta)
	_show_tick(delta)


## a loaded game that was saved in here: he stands on that storey again
func wake(lv: String, at := Vector2.INF) -> void:
	var c: Vector3 = (main.captain.position if at == Vector2.INF else Vector3(at.x, 0, at.y)) - main._ship_at
	if not maps.has(lv):
		return
	var n := nearest(lv, c.x, c.z, 1.5)
	if n == Vector2.INF:
		return
	level = lv
	main.captain.position = main._ship_at + Vector3(n.x, y_at(lv, n.x, n.y), n.y)


func _level_tick() -> void:
	var c: Vector3 = main.captain.position - main._ship_at
	if main.aboard_parked:
		level = "up"
		return
	if not main.captain.visible:
		level = ""
		return
	if riding():
		return
	if level == "":
		if c.y > SPLIT and room("up", c.x, c.z) > 0:
			level = "up"
		elif c.y > 2.0 and room("main", c.x, c.z) > 0:
			level = "main"
		return
	if level == "main" and c.x < main.sk.ramp_x.y and room("main", c.x, c.z) == 0:
		level = ""                                          # down the ramp
	elif room(level, c.x, c.z) == int(js["stairs"]):
		level = "up" if c.y >= SPLIT else "main"
	elif room(level, c.x, c.z) == 0:
		var n := nearest(level, c.x, c.z, 1.0)
		if n == Vector2.INF:                                 # taken somewhere else (a load, a jump)
			level = ""
		elif not main.auto_busy():
			main.captain.position.x = main._ship_at.x + n.x
			main.captain.position.z = main._ship_at.z + n.y


# ------------------------------------------------------------------ ways through her
func _grid(lv: String) -> AStarGrid2D:
	if _astar.has(lv):
		return _astar[lv]
	var g := AStarGrid2D.new()
	g.region = Rect2i(0, 0, _w, _h)
	g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	g.update()
	var m: PackedByteArray = maps[lv]
	var li := int(js["lift"]["id"])
	for z in _h:
		var x0 := -1
		for x in _w + 1:
			var shut := x < _w and (m[(z * _w + x) * 3] == 0 or m[(z * _w + x) * 3] == li)
			if shut and x0 < 0:
				x0 = x
			elif not shut and x0 >= 0:
				g.fill_solid_region(Rect2i(x0, z, x - x0, 1))
				x0 = -1
	# the stairs are walked from their foot and their head, never on or off over the side
	# (a city house lists its stairs, each its own floor: CityStreet; they have walls of their own)
	var sid := -1 if js["stairs"] is Array else int(js["stairs"])
	for z in range(1, _h - 1):
		for x in range(1, _w - 1):
			var c := (z * _w + x) * 3
			if m[c] != sid:
				continue
			for n in [3, -3, _w * 3, -_w * 3]:
				if m[c + n] != 0 and absf(int(m[c + n + 1]) - int(m[c + 1])) * float(js["g_m"]) > RISE:
					g.set_point_solid(Vector2i(x, z), true)
					break
	_astar[lv] = g
	return g


## the rover standing in the hold: ways go round her
var _car_at := Vector3.INF
var _car_cells: Array = []

func _in_car(q: Vector2) -> bool:
	return _car_at != Vector3.INF and main.rover.blocks(main._ship_at + Vector3(q.x, main.sk.floor_y, q.y))


func _car_tick() -> void:
	var at: Vector3 = Vector3(main.rover.position.x, main.rover.heading, main.rover.position.z) if main.rover != null and not main.rover.aboard and main.rover_zone() == "hold" and main.rover.has_method("blocks") else Vector3.INF
	if at == _car_at:
		return
	var g := _grid("main")
	for c in _car_cells:
		g.set_point_solid(c, false)
	_car_cells = []
	_car_at = at
	if at == Vector3.INF:
		return
	var o := Vector2i(floori((at.x - main._ship_at.x - _o.x) / _res), floori((at.z - main._ship_at.z - _o.y) / _res))
	for z in range(o.y - 50, o.y + 51):
		for x in range(o.x - 50, o.x + 51):
			var c := Vector2i(x, z)
			if g.is_in_boundsv(c) and not g.is_point_solid(c) and _in_car(_o + (Vector2(c) + Vector2(0.5, 0.5)) * _res):
				g.set_point_solid(c, true)
				_car_cells.append(c)


func _see(lv: String, a: Vector2, b: Vector2) -> bool:
	var n := maxi(1, ceili(a.distance_to(b) / STEP))
	var y := y_at(lv, a.x, a.y)
	for i in range(1, n + 1):
		var q := a.lerp(b, float(i) / n)
		var yq := y_at(lv, q.x, q.y)
		if is_nan(yq) or absf(yq - y) > RISE or _on_lift(lv, q.x, q.y) or lv == "main" and q.x < -4.0 and _in_car(q):
			return false
		y = yq
	return true


## the corners of the way from a to b on one storey ([] = no way)
func path(lv: String, a: Vector2, b: Vector2) -> Array:
	if lv == "main":
		_car_tick()
	var s := nearest(lv, a.x, a.y, 1.6)
	var e := nearest(lv, b.x, b.y, 1.6)
	if s == Vector2.INF or e == Vector2.INF:
		return []
	if _see(lv, s, e):
		return [e]
	var c := func(p: Vector2) -> Vector2i: return Vector2i(floori((p.x - _o.x) / _res), floori((p.y - _o.y) / _res))
	var ids := _grid(lv).get_id_path(c.call(s), c.call(e))
	if ids.is_empty():
		return []
	var pts := ids.map(func(i): return _o + (Vector2(i) + Vector2(0.5, 0.5)) * _res)
	var out := []
	var at := s
	var i := 0
	while i < pts.size() - 1:
		var j := mini(i + 1, pts.size() - 1)
		var far := j
		var hop := 1
		while j < pts.size() and _see(lv, at, pts[j]):        # as far as he sees along it
			far = j
			hop = mini(hop * 2, 16)
			if j == pts.size() - 1:
				break
			j = mini(j + hop, pts.size() - 1)
		at = pts[far]
		out.append(at)
		i = far
	return out


static func _len(a: Vector2, pts: Array) -> float:
	var l := 0.0
	for p in pts:
		l += a.distance_to(p)
		a = p
	return l


## the steps (valley_main's _auto) from a spot on one storey to a spot on another, by the stairs or a ladder. [] = no way
func route(la: String, a: Vector2, lb: String, b: Vector2, spd := JOG) -> Array:
	if la == lb:
		return _steps(path(la, a, b), spd)
	var ways := []
	var mid := _stairs_mid()
	ways.append([a.distance_to(mid) + mid.distance_to(b), mid, mid, {}, 0.0])
	for l in js["ladders"]:
		var p0 := Vector2(l["s0"][0], l["s0"][1])
		var p1 := Vector2(l["s1"][0], l["s1"][1])
		if la == "up":
			var t := p0
			p0 = p1
			p1 = t
		ways.append([a.distance_to(p0) + p1.distance_to(b) + 9.0, p0, p1, l, 9.0])
	ways.sort_custom(func(x, y): return x[0] < y[0])
	var best := []
	var bl := INF
	for w in ways:
		if float(w[0]) >= bl:
			break
		var x := path(la, a, w[1])
		var y := path(lb, w[2], b)
		if x.is_empty() or y.is_empty():
			continue
		var l := _len(a, x) + _len(w[2], y) + float(w[4])
		if l < bl:
			bl = l
			best = _steps(x, spd) + (_climb(w[3], lb) if not (w[3] as Dictionary).is_empty() else []) + _steps(y, spd)
	return best


## the same by the lift, for the long way to the pilot's seat and back (Grigor 12-31: "when I say go up and fly the brask, I want
## him to use the lift instead of the ladders"). The car is sent for as he sets off. la "ground" = he stands beside it under her
func route_lift(la: String, a: Vector2, lb: String, b: Vector2, spd := JOG) -> Array:
	if la == lb:
		return _steps(path(la, a, b), spd)
	var off := _beside(lb, b)
	var y := path(lb, off, b)
	var x := []
	if la != "ground":
		x = path(la, a, _beside(la, a))
		if x.is_empty():
			return route(la, a, lb, b, spd)
	if y.is_empty():
		return route("main" if la == "ground" else la, a, lb, b, spd)
	var st := [{"k": "call", "fn": func(): car_to = stop_y(la)}] + _steps(x, spd)
	st.append({"k": "until", "fn": func(): return absf(car_y - stop_y(la)) < 0.005, "max": 8.0})
	st.append({"k": "walk", "to": main._ship_at + Vector3(lift.x, 0, lift.y), "spd": 1.6, "max": 4.0})
	st.append({"k": "wait", "dur": 0.35})
	st.append({"k": "lift", "to": lb})
	st.append({"k": "walk", "to": main._ship_at + Vector3(off.x, 0, off.y), "spd": 1.6, "max": 4.0})
	return st + _steps(y, spd)


## where one steps on or off the car on that storey, on the side of p: the open floor next to it with the shortest way to p
func _beside(lv: String, p: Vector2) -> Vector2:
	var best := Vector2.INF
	var bl := INF
	var r: float = float(js["lift"]["r"]) + 0.35
	for i in 8:
		var q := lift + Vector2.from_angle(TAU * i / 8.0) * r
		if room(lv, q.x, q.y) <= 0 or _on_lift(lv, q.x, q.y) or not _clear_to_car(lv, q):
			continue
		var w := path(lv, q, p)
		if w.is_empty():
			continue
		var l := _len(q, w)
		if l < bl:
			bl = l
			best = q
	return best if best != Vector2.INF else lift


func _clear_to_car(lv: String, q: Vector2) -> bool:
	for i in 12:
		var s := q.lerp(lift, float(i) / 12.0)
		if room(lv, s.x, s.y) <= 0:
			return false
	return true


func _stairs_mid() -> Vector2:
	return Vector2(js["stairs_mid"][0], js["stairs_mid"][1])


func _steps(pts: Array, spd: float) -> Array:
	return pts.map(func(p): return {"k": "walk", "to": main._ship_at + Vector3(p.x, 0, p.y), "spd": spd, "max": 25.0})


func _climb(l: Dictionary, to: String) -> Array:
	return [{"k": "climb", "ride": LadderRide.new(l, to == "up"), "id": l["id"], "lv": to}]


# ------------------------------------------------------------------ the steps valley_main's _auto_step hands over: "climb" and "lift"
var _ride := 0
var ride_id := ""                     # the ladder he is on


## he is on a ladder or in the moving lift: his height is the ride's
func riding() -> bool:
	return _ride >= Engine.get_process_frames() - 1


func ride_step(s: Dictionary, delta: float) -> bool:
	_ride = Engine.get_process_frames()
	var cap: Node3D = main.captain
	var at: Vector3 = cap.position - main._ship_at
	if s["k"] == "lift":
		var to: float = stop_y(s["to"])
		if car_to != to:
			car_to = to
		if to > 0.5 and level == "":
			level = "main"                                    # she opens up round him as he rises
		at.y = car_y + float(js["lift"]["car_h"])
		var done := absf(car_y - to) < 0.005
		if done:
			at.y = to
			level = "" if s["to"] == "ground" else String(s["to"])
		elif to > 0.5 or car_y > SPLIT:
			level = "up" if car_y > SPLIT else "main"
		cap.position = main._ship_at + at
		return done
	# to the foot of it (or beside its opening), then the way of the pictures (LadderRide), and on his feet again
	var r: LadderRide = s["ride"]
	ride_id = s["id"]
	var cs: CaptainSprite = main.cs
	if not s.has("on"):
		if main.play != null and main.play.crew != null and main.play.crew.posts != null and main.play.crew.posts.crew_on(s["id"]) and float(s.get("t", 0.0)) < 9.0:
			s["wait"] = float(s.get("wait", 0.0)) + delta      # one of the crew is on it: he lets them off first
			return false
		var d := r.start - at
		if d.length() > CLIMB_V * delta and float(s.get("t", 0.0)) - float(s.get("wait", 0.0)) < 3.0:
			at += d.normalized() * CLIMB_V * delta
			cs.facing = Vector2(d.x, d.z).normalized() if Vector2(d.x, d.z).length() > 0.1 else r.face
			cap.facing = cs.facing
			cap.position = main._ship_at + at
			return false
		s["on"] = 0.0
	var was: float = s["on"]
	s["on"] = was + delta
	var a := r.at(s["on"])
	cap.position = main._ship_at + (a["p"] as Vector3)
	level = "up" if (a["p"] as Vector3).y > SPLIT + 0.4 else "main"
	r.show_on(cs, a)
	cap.facing = cs.facing
	if r.rung(was) != r.rung(s["on"]) and main.play != null and main.play.sound != null:
		main.play.sound.life.one("st_deck", null, 0.55)
	if s["on"] < r.time:
		return false
	LadderRide.done_on(cs)
	level = String(s["lv"])
	var f := nearest(level, r.end.x, r.end.z, 0.4)      # (the floor map is in 10 cm squares)
	if f != Vector2.INF:
		cap.position.x = main._ship_at.x + f.x
		cap.position.z = main._ship_at.z + f.y
	return true


# ------------------------------------------------------------------ the lift
func stop_y(id: String) -> float:
	for s in js["lift"]["stops"]:
		if s[0] == id:
			return float(s[1])
	return 0.0


func here() -> String:
	return "ground" if level == "" else level


## to the car, in, and to that stop
func ride(to: String) -> void:
	if main.auto_busy() or not main.captain.visible:
		return
	var c: Vector3 = main.captain.position - main._ship_at
	var st := []
	var from := here()
	var near := Vector2(c.x - lift.x, c.z - lift.y).length() < 1.0
	if not near:
		var side := Vector2(c.x, c.z) - lift
		var by := lift + side.normalized() * minf(side.length(), 1.7)
		if from == "ground":
			for p in main.walk_route(main.captain.position, main._ship_at + Vector3(by.x, 0, by.y)):
				st.append({"k": "walk", "to": p, "spd": 2.6, "max": 8.0})
		else:
			st = route(from, Vector2(c.x, c.z), from, by, 2.6)
		if absf(car_y - stop_y(from)) > 0.02:
			st.append({"k": "until", "fn": func(): return car_y == car_to, "max": 8.0})
			car_to = stop_y(from)
	st.append({"k": "walk", "to": main._ship_at + Vector3(lift.x, 0, lift.y), "spd": 1.6})
	st.append({"k": "wait", "dur": 0.35})
	st.append({"k": "lift", "to": to})
	main.walk_steps(st, "Lift")


# ------------------------------------------------------------------ the cutaway of his storey
func lamps() -> Array:
	return js["decks"]["up" if level == "up" else "main"]["lamps"]


## walk_in.gd: her roof is lifting off (or going back on)
func show(on: bool) -> void:
	_shown = on
	_have = []
	_bits = []
	_up_k = 1.0 if level == "up" else 0.0
	if main.pieces.mats.has(main.sk.pic_atlas):
		(main.pieces.mats[main.sk.pic_atlas] as ShaderMaterial).set_shader_parameter("own_room", 1.0 if on else 0.0)
	if not on:
		for c in ["walkin", "walkin_up", "walkin_bits"]:
			main.pieces.drop_chunk(c)
	else:
		_show_tick(0.0)


func _chunk(key: String, list: Array) -> void:
	var sh: bool = main.pieces.shadows
	main.pieces.shadows = false
	main.pieces.drop_chunk(key)
	main.pieces.begin_chunk(key)
	for e in list:
		main.pieces.add(e[0], main._ship_at + (e[1] as Vector3), 1.0)
	main.pieces.end_chunk()
	main.pieces.shadows = sh


func _show_tick(delta: float) -> void:
	if not _shown:
		return
	_up_k = move_toward(_up_k, 1.0 if level == "up" else 0.0, delta / FADE_S)
	var r := 1 if main._shut_k > 0.5 else 0
	var have := [_up_k < 1.0, _up_k > 0.0, r, main._ship_at]
	if have != _have:
		if _have.is_empty() or have[0] != _have[0] or have[3] != _have[3]:
			_chunk("walkin", [[js["decks"]["main"]["cut"], Vector3.ZERO]] if have[0] else [])
		if _have.is_empty() or have[1] != _have[1] or have[3] != _have[3]:
			_chunk("walkin_up", [[js["decks"]["up"]["cut"], Vector3.ZERO]] if have[1] else [])
		_have = have
		_bits = []
	var car := Vector4.ZERO
	if main.rover_zone() == "hold":
		car = Vector4(main.rover.position.x, main.rover.position.z, cos(main.rover.heading), sin(main.rover.heading))
	for dk in ["main", "up"]:              # indoors ends at her hull: engines and wings stay in the sun
		var ca: String = main.pieces.piece(js["decks"][dk]["cut"]).get("atlas", "")
		if main.pieces.mats.has(ca):
			(main.pieces.mats[ca] as ShaderMaterial).set_shader_parameter("room_half", _half)
			(main.pieces.mats[ca] as ShaderMaterial).set_shader_parameter("car", car)
			(main.pieces.mats[ca] as ShaderMaterial).set_shader_parameter("car_y", main._ship_at.y + main.sk.floor_y)
	var at: String = main.pieces.piece(js["decks"]["up"]["cut"]).get("atlas", "")
	if main.pieces.mats.has(at):
		(main.pieces.mats[at] as ShaderMaterial).set_shader_parameter("fade_k", _up_k)
	# doors, the lift car, the ramp
	var lv := "up" if _up_k > 0.5 else "main"
	var who := [main.captain.position] if main.captain.visible else []
	if main.play != null and main.play.get("crew") != null:
		who.append_array(main.play.crew.posts.walkers() if main.play.crew.posts.on() else [])
	var bits := [["%s_ramp%d_%s" % [_pre, r, lv], Vector3.ZERO], [_pre + "_lift", Vector3(lift.x, car_y, lift.y)]]
	for d in _doors:
		if d["deck"] != lv:
			continue
		var want := 0.0
		for w in who:
			var q: Vector3 = w - main._ship_at - (d["at"] as Vector3)
			if absf(q.y) < 1.5 and Vector2(q.x, q.z).length() < DOOR_R:
				want = 1.0
		d["k"] = move_toward(float(d["k"]), want, delta / DOOR_S)
		if float(d["k"]) < 0.96:
			var o: Vector2 = d["dir"] * float(d["w"]) * float(d["k"])
			bits.append([d["pic"], (d["at"] as Vector3) + Vector3(o.x, 0, o.y)])
	if bits != _bits:
		_bits = bits
		_chunk("walkin_bits", bits)


# ------------------------------------------------------------------ marks: what he can use on this storey
func _spots() -> Array:
	var lv := here()
	var out := [{"id": "lift", "name": "Lift", "tag": "LIFT", "icon": "up", "at": Vector3(lift.x, stop_y(lv) + 1.1, lift.y), "r": 2.4}]
	if lv == "ground":
		return out
	for l in js["ladders"]:
		var s: Array = l["s0" if lv == "main" else "s1"]
		out.append({"id": "ladder_" + String(l["id"]), "name": "Ladder", "tag": "LADDER", "icon": "up" if lv == "main" else "down",
			"at": Vector3(l["x"], float(l["y0" if lv == "main" else "y1"]) + 1.1, l["z0" if lv == "main" else "z1"]), "stand": Vector2(s[0], s[1]), "r": 1.5})
	if lv == "up" and main.sk.seat != null:
		var p: Array = js["seats"]["pilot"]
		out.append({"id": "seat", "name": "Pilot's seat", "tag": "FLY", "icon": "fly", "at": Vector3(p[0], float(p[1]) + 1.4, p[2]), "stand": nearest("up", p[0], p[2]), "r": 1.7})
	return out


func _dist(s: Dictionary) -> float:
	var c: Vector3 = main.captain.position - main._ship_at
	return Vector2(c.x - s["at"].x, c.z - s["at"].z).length()


func markers() -> Array:
	var out := []
	if not main._parked or not main.captain.visible or main.aboard_parked:
		return out
	for s in _spots():
		var d := _dist(s)
		if d > (6.0 if level == "" else 13.0):
			continue
		var its := []
		if s["id"] == "lift":
			for e in [["up", "UPPER DECK"], ["main", "MAIN DECK"], ["ground", "GROUND"]]:
				if e[0] != here() and not (e[0] == "ground" and main.in_air()):
					its.append([e[1], "deck:lift:" + e[0], its.is_empty()])
		elif s["id"] == "seat":
			its = [["SIT DOWN", "sys:sit", true]]
		else:
			its = [["CLIMB UP" if level == "main" else "CLIMB DOWN", "deck:" + s["id"], true]]
		out.append({"key": "deck_" + s["id"], "title": s["name"], "label": s["name"], "tag": s["tag"], "icon": s["icon"], "pos": main._ship_at + (s["at"] as Vector3),
			"r": s["r"], "sys": true, "tone": "use", "value": "", "items": its, "small": d > 6.0})
	return out


func near(key: String) -> bool:
	for s in _spots():
		if "deck_" + s["id"] == key:
			return _dist(s) <= float(s["r"])
	return false


## a tap on a mark he is not standing at: he walks over and its menu opens there
func go(key: String) -> String:
	if main.auto_busy():
		return ""
	for s in _spots():
		if "deck_" + s["id"] != key:
			continue
		var c: Vector3 = main.captain.position - main._ship_at
		var st := []
		if level == "":
			var by := lift + (Vector2(c.x, c.z) - lift).normalized() * 1.8
			for p in main.walk_route(main.captain.position, main._ship_at + Vector3(by.x, 0, by.y)):
				st.append({"k": "walk", "to": p, "spd": 2.6, "max": 8.0})
		else:
			var to: Vector2 = s.get("stand", lift + (Vector2(c.x, c.z) - lift).normalized() * 1.7)
			st = route(level, Vector2(c.x, c.z), level, to, 2.6)
		if st.is_empty():
			return ""
		st.append({"k": "call", "fn": func(): main.hud.open_ring("m:" + key)})
		main.walk_steps(st, "Walking over")
		return ""
	return ""


func press(id: String) -> String:
	var a := id.split(":")
	if a[1] == "lift":
		ride(a[2])
	elif a[1].begins_with("ladder_") and level != "":
		for l in js["ladders"]:
			if "ladder_" + String(l["id"]) == a[1]:
				var to := "up" if level == "main" else "main"
				var s: Array = l["s0" if level == "main" else "s1"]
				var c: Vector3 = main.captain.position - main._ship_at
				main.walk_steps(route(level, Vector2(c.x, c.z), level, Vector2(s[0], s[1]), 1.9) + _climb(l, to), "Climbing")
	return ""
