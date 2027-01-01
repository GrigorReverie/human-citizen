class_name Fauna
extends Node3D
## The animals of the planet (01-01, Grigor: "There's not much of animals for the rest of the planet ... anything that is
## like what about a lizard size and above"). What lives where is data (pixel/library/fauna_kits.gd); this sets it out round
## him, lets it live and draws it.
##
## Where: the land is cut in squares of 128 m. Each square always holds the same groups (seeded with its place on the
## planet), as its land's list says, and a slow pattern over the land makes some stretches full of life and leaves others
## empty ("busy areas and more vast plane empty spaces"). Only the squares near the view are alive.
## How they live: a herd grazes, moves on, goes down to the water at dawn and dusk, lies down at night; young keep to a
## grown one. One that sees trouble takes all of them with it. Bold ones warn first, then charge, then let him go. Packs
## follow a herd, pick one and run it down; most get away. Birds of the shallows take wing together and come down somewhere
## else, lizards lie still and dash, whales come up to breathe.
## The pictures: blender/pixel_fauna, one pack a land, two sizes. Nothing is drawn before its picture is here.

const CELL := 128.0
const MOST := 110                     # animals alive at once
const SHADER := preload("res://pixel/fauna.gdshader")
const SHADOW := preload("res://pixel/fauna_shadow.gdshader")
const DIR := "res://pixel/fauna/"
const UP_K := 0.819                   # a metre of height on the screen
const FINE_KEEP := 3.0

var main: Node
var on := true
var tame := false                     # for stills: he does not trouble them (link tame=1)
var art := {}                         # kind -> its pictures {json, mat, smat, mi, si, mm, tex, fine, idle}
var groups: Array = []
var cells := {}                       # square (planet numbers) -> true while it is alive
var hunts := 0                        # for tests and the log: how many hunts began, and were won
var kills := 0
var _rng := RandomNumberGenerator.new()
var _t := 0.0
var _look := 0.0
var _n := 0
var _focus := Vector2.ZERO
var _reach := 130.0
var _seen := {}                       # group id -> when he last had it in the picture (the field guide)
var _flies: CPUParticles3D
var _packs := {}                      # pack -> here
var _bell := 0                        # the next group's number
var _noise := FastNoiseLite.new()
var _been := {}                       # lands he has set foot in since the game began
var _last := Vector2.INF              # where the picture was a moment ago, in planet numbers
var _came := 0.0                      # > 0: he was put down here this many moments ago (a jump, the start), not flown


func setup(valley: Node) -> void:
	main = valley
	on = str(main.opts.get("fauna", "1")) != "0"
	tame = str(main.opts.get("tame", "0")) == "1"
	_rng.seed = int(main.opts.get("faunaseed", "5"))
	_noise.seed = 31
	_noise.frequency = 1.0 / 1500.0
	_noise.fractal_octaves = 2
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX


# ------------------------------------------------------------------ the land as an animal knows it
func _org() -> Vector2:
	var pl = main.ground.planet
	return Vector2(pl.origin) if pl != null else Vector2.ZERO


## x the height of what one stands on, y how deep the water is over it (under 0 = dry), z how steep, w 1 = sea
func land(p: Vector2) -> Vector4:
	var g: PixelGround = main.ground
	if g.planet != null and g.planet_w(p.x, p.y) > 0.5:
		var w: Vector4 = g.planet.ground(p.x, p.y)
		if g.planet.sights.barred(p.x, p.y) or g.planet.sights.heat(p.x, p.y) > 0.5:
			return Vector4(w.x, -1.0, 9.0, 0.0)                  # lava and its burning edge, boiling mud: no water to drink at, no ground to step on
		var d := w.w
		return Vector4(w.x - maxf(d, 0.0), d, sqrt(w.y * w.y + w.z * w.z), 1.0 if w.x + minf(d, 0.0) <= PlanetRecipe.SEA_Y + 0.02 else 0.0)
	var h := g.height_at(p.x, p.y)
	var k: Color = g.kinds_at(p.x, p.y)
	var sl := Vector2(g.height_at(p.x + 2.0, p.y) - h, g.height_at(p.x, p.y + 2.0) - h).length() * 0.5
	var dep := k.g * 2.0 if k.g > 0.03 else -1.0
	if WideMap.in_valley(p.x, p.y) and ValleyMap.creek_on(p.x):
		var c := absf(p.y - ValleyMap.creek_z(p.x))
		dep = maxf(dep, -0.3) if c < 9.0 else dep
	return Vector4(h, dep, sl, 0.0)


## the land's id in FaunaKits.LANDS at a spot; "" = nothing lives there
func land_id(p: Vector2, roll := 0.5) -> String:
	var g: PixelGround = main.ground
	if g.planet != null and g.planet_w(p.x, p.y) > 0.5:
		var w: Vector4 = g.planet.ground(p.x, p.y)
		if w.w > 0.0 and w.x <= PlanetRecipe.SEA_Y + 0.02:
			return "sea"
		if g.planet.snow_at(p.x, p.y) > 0.3:
			return "snow"
		var id := String(PlanetRecipe.LANDS[g.planet.land_for(p.x, p.y, roll)]["id"])
		if w.w > -3.0 and w.x + w.w < PlanetRecipe.SEA_Y + 0.02 and w.w < 0.0 or id == "coast":
			return "coast"
		return id
	if g.kinds_at(p.x, p.y).r > 0.35:
		return "forest"
	if WideMap.in_valley(p.x, p.y):
		return "desert" if p.distance_to(Vector2.ZERO) > 260.0 else ""
	return {"The Pale Flats": "salt", "The Red Steps": "canyon", "Tarrow Forest": "forest", "The Shoulder": "high", "The Dune Sea": "dunes"}.get(main.land.region(p), "desert")


## may an animal stand there: no place of people, no road, nothing solid; slow, so it is asked of goals, not of steps
func _free(p: Vector2, room := 12.0) -> bool:
	if absf(p.x) < 60.0 and absf(p.y) < 60.0 and _org() == Vector2.ZERO:
		return false
	return main.land._clear(p.x, p.y, room) and not main._solid(Vector3(p.x, 0.0, p.y))


func _fits(where: String, p: Vector2, g: Vector4) -> bool:
	match where:
		"land", "flat":
			return g.y < -0.15 and g.z < 0.45
		"steep":
			return g.y < -0.2 and g.z < 1.1
		"shore":
			return g.y < -0.08 and g.y > -2.4 and g.w > 0.5
		"bank":
			return g.y > -0.45 and g.y < 0.55
		"wet":
			return g.y > 0.03 and g.y < 0.45
		"deep":
			return g.y > 2.5
	return true


## a spot of that sort near p, or INF
func _spot(where: String, p: Vector2, r0: float, r1: float, tries := 14, rng: RandomNumberGenerator = null) -> Vector2:
	var q := rng if rng != null else _rng
	var best := Vector2.INF
	var score := -INF
	for i in tries:
		var a := q.randf() * TAU
		var s := p + Vector2(cos(a), sin(a)) * sqrt(q.randf()) * (r1 - r0) + Vector2(cos(a), sin(a)) * r0
		var g := land(s)
		if not _fits(where, s, g) or not _free(s, 6.0):
			continue
		var v := q.randf()
		if where == "steep":
			v += minf(g.z, 0.7) * 3.0
		if v > score:
			score = v
			best = s
		if where != "steep":
			break
	return best


# ------------------------------------------------------------------ who is here
func _view() -> void:
	var c: Vector3 = main.rig.target.global_position
	_focus = Vector2(c.x, c.z)
	var size: float = main.rig.camera.size
	var f: Vector3 = -main.rig.camera.global_basis.z
	if main.core != null and f.y < -0.05:
		var gy: float = main.ground.height_at(c.x, c.z)
		_focus += Vector2(f.x, f.z) * (clampf(c.y - gy, 0.0, 600.0) / -f.y)
	_reach = clampf(size * 1.7, 130.0, 380.0)


func _crowd() -> void:
	var o := _org()
	var c := ((_focus + o) / CELL).floor()
	var r := int(ceilf(_reach / CELL)) + 1
	var keep := (_reach + CELL) * 1.3
	for k in cells.keys():
		if ((Vector2(k) + Vector2(0.5, 0.5)) * CELL - o).distance_to(_focus) > keep:
			cells.erase(k)
	for g in groups.duplicate():
		if g["at"].distance_to(_focus) > keep + 60.0:
			groups.erase(g)
	var todo := []
	for j in range(-r, r + 1):
		for i in range(-r, r + 1):
			var k := Vector2i(c) + Vector2i(i, j)
			var d := ((Vector2(k) + Vector2(0.5, 0.5)) * CELL - o).distance_to(_focus)
			if not cells.has(k) and d < _reach + CELL * 0.5:
				todo.append([d, k])
	todo.sort_custom(func(a, b): return a[0] < b[0])
	for e in todo.slice(0, 40 if _n < 4 else 2):
		cells[e[1]] = true
		_settle(e[1], o)
	if _last == Vector2.INF or _last.distance_to(_focus + o) > 1500.0:
		_came = 3.0
	_last = _focus + o
	_came -= 0.3
	_greet()


## the first time he sets foot in a land, something that lives there is in sight: after a jump it stands there already,
## after a landing it comes walking in from outside the picture. From then on he has to find them.
func _greet() -> void:
	if main.core != null or main.captain == null or not main.captain.visible or str(main.opts.get("faunagreet", "1")) == "0":
		return
	var me := Vector2(main.captain.global_position.x, main.captain.global_position.z)
	var id := land_id(me)
	if _been.has(id) or not FaunaKits.LANDS.has(id) or me.length() < 400.0 and _org() == Vector2.ZERO:
		return
	_been[id] = true
	for g in groups:
		for a in g["who"]:
			if _in_picture(a["p"], 0.06) and g["at"].distance_to(me) < 60.0:
				return
	for e in FaunaKits.LANDS[id]:
		var kd: Dictionary = FaunaKits.KINDS[e[0]]
		if kd["mood"] == "hunt" or kd["body"] == "sky" or kd["body"] == "flock" or kd["body"] == "sea" or String(kd.get("when", "any")) == ("day" if main.night > 0.5 else "night"):
			continue
		for i in 90:
			var way := Vector2.RIGHT.rotated(_rng.randf() * TAU)
			var at := me + way * (float(kd["near"]) + _rng.randf_range(3.0, 20.0))
			if not _in_picture(at, 0.14) or not _fits(kd["where"], at, land(at)) or not _free(at, 6.0) or _behind(at):
				continue
			if _came > 0.0:
				add(e[0], at)
				return
			var far := at
			for k in 20:
				far += way * 5.0
				if not _in_picture(far, -0.12):
					break
			far += way * 8.0
			if kd["body"] == "crawl" or not _fits(kd["where"], far, land(far)) or not _free(far, 6.0):
				continue
			var g := add(e[0], far)
			g["at"] = at
			g["state"] = "move"
			g["t"] = 90.0
			return


## is that spot of ground in the picture, and not in its outermost part (edge: 0.1 = a tenth from the rim; under 0: beyond it)
func _in_picture(p: Vector2, edge := 0.0) -> bool:
	var cam: Camera3D = main.rig.camera
	var s := cam.get_viewport().get_visible_rect().size
	var q := cam.unproject_position(Vector3(p.x, main.ground.height_at(p.x, p.y), p.y)) / s
	return q.x > edge and q.x < 1.0 - edge and q.y > edge and q.y < 1.0 - edge


## does something solid stand between it and the camera: a ship, a rock, a trunk
func _behind(p: Vector2) -> bool:
	for d in [2.0, 4.5, 7.0, 9.5]:
		var q: Vector2 = p + Vector2(-0.7071, 0.7071) * d
		if main._solid(Vector3(q.x, 0.0, q.y)):
			return true
	return false


## how full of life a stretch of land is, 0 (empty) .. 2
func busy(p: Vector2) -> float:
	var q := p + _org()
	var v := _noise.get_noise_2d(fposmod(q.x, 65536.0), fposmod(q.y, 65536.0))
	return smoothstep(-0.30, 0.45, v) * 2.0


func count() -> int:
	var n := 0
	for g in groups:
		n += g["who"].size()
	return n


func _settle(k: Vector2i, o: Vector2) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(k.x, k.y, 4711))
	var c := (Vector2(k) + Vector2(rng.randf_range(0.2, 0.8), rng.randf_range(0.2, 0.8))) * CELL - o
	var b := busy(c)
	var had := []
	# a square may lie across two lands, or on a beach: what its corners are counts too
	var lands := {}
	for q in [c, c + Vector2(44, 0), c - Vector2(44, 0), c + Vector2(0, 44), c - Vector2(0, 44)]:
		var id := land_id(q, rng.randf())
		if id != "":
			lands[id] = q
	for id in lands:
		if not FaunaKits.LANDS.has(id):
			continue
		for e in FaunaKits.LANDS[id]:
			var roll := rng.randf()
			var want: float = float(e[1]) * b
			if had.has("drumback") and e[0] == "reedhorn" or had.has("reedhorn") and e[0] == "drumback":
				want = 0.75
			if roll > want or count() > MOST:
				continue
			var kd: Dictionary = FaunaKits.KINDS[e[0]]
			var where: String = kd["where"]
			var at: Vector2 = _spot(where, lands[id], 0.0, 50.0, 10 if where != "wet" and where != "bank" else 30, rng) if where != "any" else lands[id]
			if at == Vector2.INF or at.distance_to(_focus) < 22.0 and _n > 4 or e[0] == "goldhound" and had.is_empty() and rng.randf() < 0.5:
				continue
			add(e[0], at, 0, rng)
			had.append(e[0])


## a group of a kind, set down at a spot (n = 0: as many as they usually are)
func add(kind: String, at: Vector2, n := 0, rng: RandomNumberGenerator = null) -> Dictionary:
	var q := rng if rng != null else _rng
	var kd: Dictionary = FaunaKits.KINDS[kind]
	if n <= 0:
		n = q.randi_range(kd["herd"][0], kd["herd"][1])
	_bell += 1
	var g := {"id": _bell, "kind": kind, "at": at, "state": "calm", "t": q.randf_range(3.0, 30.0), "who": [], "fear": Vector2.INF, "fear_t": 0.0, "hungry": q.randf_range(15.0, 150.0),
		"prey": null, "way": Vector2.RIGHT.rotated(q.randf() * TAU), "cool": 0.0, "ang": q.randf() * TAU, "high": 0.0, "turn": 1.0 if q.randf() < 0.5 else -1.0}
	if kd.has("high"):
		g["high"] = q.randf_range(kd["high"][0], kd["high"][1])
		g["ring"] = q.randf_range(kd["ring"][0], kd["ring"][1])
	var spread := _spread(kind) * sqrt(float(n))
	var room := clampf(_spread(kind) * 0.85, 0.5, 4.0)
	for i in n:
		var p: Vector2 = at
		for k in 8:                        # (nobody stands in a rock, a trunk, on a ship or in one another)
			p = at + Vector2.RIGHT.rotated(q.randf() * TAU) * sqrt(q.randf()) * spread * (1.0 + 0.1 * k)
			var tight := false
			for b in g["who"]:
				if b["p"].distance_squared_to(p) < room * room:
					tight = true
			if tight and k < 7:
				continue
			if kd["where"] == "any" or kd["where"] == "deep" or not main._solid(Vector3(p.x, 0.0, p.y)) and _step_ok(kind, land(p)):
				break
			p = at
		_one(g, kind, p, q, i)
	if kd.has("with"):
		for i in q.randi_range(kd["with"][1], kd["with"][2]):
			_one(g, kd["with"][0], at + Vector2.RIGHT.rotated(q.randf() * TAU) * q.randf_range(2.0, 9.0), q, i + 1)
	groups.append(g)
	return g


func _spread(kind: String) -> float:
	return clampf(float({"rosewader": 1.5, "seagull": 1.6, "snowhare": 3.0, "shoreseal": 1.6, "woolhorn": 3.6, "tallneck": 4.0, "goldhound": 2.2, "palewolf": 2.4}.get(kind, 2.9)), 1.0, 6.0)


func _one(g: Dictionary, kind: String, p: Vector2, q: RandomNumberGenerator, i: int) -> void:
	var body: String = FaunaKits.KINDS[kind]["body"]
	var young: bool = body == "walk" and i > 1 and q.randf() < 0.22 and kind != "crowndeer"
	var a := {"k": kind, "p": p, "off": p - g["at"], "face": Vector2.RIGHT.rotated(q.randf() * TAU), "mv": {"sky": "glide", "flock": "fly", "sea": "swim"}.get(body, "idle"), "f": q.randf() * 8.0, "st": "stand", "t": q.randf_range(0.5, 6.0), "goal": p, "v": 0.0, "h": 0.0,
		"size": q.randf_range(0.93, 1.07) * (q.randf_range(0.55, 0.72) if young else 1.0), "tint": q.randf_range(0.80, 1.12), "young": young, "y": NAN, "sink": 0.0, "k0": q.randf(), "in": 0.0, "key": "fa_%d_%d" % [g["id"], i], "down": false}
	if body == "sea":
		a["t"] = q.randf_range(1.0, 25.0)
		a["face"] = g["way"]
	g["who"].append(a)


# ------------------------------------------------------------------ each moment
func _process(dt: float) -> void:
	if main == null or main.rig == null or main.rig.target == null:
		return
	visible = on and not main.pieces.deep and not main.aloft.on
	if not visible:
		return
	dt = minf(dt, 0.1)
	_n += 1
	_t += dt
	_look -= dt
	_view()
	if _look <= 0.0 or _n < 4:
		_look = 0.3
		_crowd()
		_notice()
	var flying := main.core != null
	for g in groups:
		# what is far off thinks less often, and in bigger steps
		var far: float = g["at"].distance_to(_focus)
		var every := 1 if far < _reach * 0.7 else 3
		if (_n + int(g["id"])) % every == 0:
			_live(g, dt * every, flying)
	_draw(dt)
	_fireflies()


## who he is to them: [spot, how much he is noticed (1 = a man walking upright), is he running]
var him := {"p": Vector2.ZERO, "v": Vector2.ZERO, "loud": 1.0, "on_foot": false, "ship": null, "car": null}
func _notice() -> void:
	var cap: Node3D = main.captain
	var foot: bool = cap != null and cap.visible and main.core == null
	var p := Vector2(cap.global_position.x, cap.global_position.z) if cap != null else Vector2.ZERO
	var v: Vector2 = (p - him["p"]) / 0.3
	him["v"] = v if v.length() < 15.0 else Vector2.ZERO
	him["p"] = p
	him["on_foot"] = foot
	var st: int = maxi(main.play.stance() if main.play != null else 0, 0 if main.low_up else main.stance_pick)
	him["loud"] = [1.0, 0.5, 0.35][clampi(st, 0, 2)] * (1.35 if v.length() > 3.6 else 0.85 if v.length() < 0.3 else 1.0)
	var rv = main.rover
	him["car"] = Vector2(rv.global_position.x, rv.global_position.z) if rv != null and rv.visible and rv.aboard else null
	him["ship"] = null
	if main.core != null and main.ship != null and main.flight.alt < 70.0:
		him["ship"] = Vector2(main.ship.global_position.x, main.ship.global_position.z)
	# whoever he has in sight goes into the field guide
	if foot and main.play != null and main.play.on("world"):
		for g in groups:
			if g["at"].distance_to(p) < 34.0 and not _seen.has(g["kind"]) and art_ready(g["kind"]):
				_seen[g["kind"]] = true
				main.play.world.meet(g["kind"])


## a shot, a horn, a blast: everything near enough to hear it goes
func scare(from: Vector2, r: float) -> int:
	var n := 0
	for g in groups:
		if g["state"] != "flee" and g["at"].distance_to(from) < r:
			_bolt(g, from, 1.3)
			n += 1
	return n


func _bolt(g: Dictionary, from: Vector2, hard := 1.0) -> void:
	var body: String = FaunaKits.KINDS[g["kind"]]["body"]
	if body == "sky" or body == "sea" or body == "flock":
		return
	g["state"] = "flee"
	g["fear"] = from
	g["fear_t"] = _rng.randf_range(3.5, 6.0) * hard
	g["prey"] = null
	var away: Vector2 = (g["at"] - from).normalized()
	if away == Vector2.ZERO:
		away = Vector2.RIGHT.rotated(_rng.randf() * TAU)
	# the way out with the best ground under it
	var best := away
	var score := -INF
	for a in [0.0, 0.5, -0.5, 1.0, -1.0, 1.5, -1.5]:
		var w := away.rotated(a + _rng.randf_range(-0.15, 0.15))
		var s := -absf(a)
		for d in [18.0, 42.0]:
			var q: Vector2 = g["at"] + w * d
			s -= 0.0 if _step_ok(g["kind"], land(q)) and main.land._clear(q.x, q.y, 10.0) else 1.3
		if s > score:
			score = s
			best = w
	g["way"] = best
	for a in g["who"]:
		if a["down"]:
			continue
		a["t"] = _rng.randf_range(0.0, 0.45) + a["p"].distance_to(from) * 0.012
		a["st"] = "start"
		a["k0"] = _rng.randf()


func _step_ok(kind: String, g: Vector4) -> bool:
	match String(FaunaKits.KINDS[kind]["where"]):
		"wet", "flat":
			return g.y < 0.5
		"bank":
			return g.y > -4.0 and g.y < 1.4
		"shore":
			return g.y < 0.6 and g.y > -6.0
		"steep":
			return g.y < 0.2
		"deep":
			return g.y > 2.0
	return g.y < 0.35 and g.z < 1.0


func _live(g: Dictionary, dt: float, flying: bool) -> void:
	var kd: Dictionary = FaunaKits.KINDS[g["kind"]]
	g["t"] -= dt
	g["cool"] -= dt
	match String(kd["body"]):
		"sky":
			_sky(g, kd, dt)
			return
		"flock":
			_flock(g, kd, dt)
			return
		"sea":
			_sea(g, kd, dt)
			return
	_sense(g, kd, flying)
	if g["state"] != "flee" and g["state"] != "charge":
		match String(kd["mood"]):
			"hunt":
				_hunt(g, kd, dt)
			_:
				if kd.has("prey"):
					_hunt(g, kd, dt)
	match String(g["state"]):
		"calm":
			if g["t"] <= 0.0:
				_plan(g, kd)
		"move", "drink_go":
			if g["t"] <= 0.0 or _mean(g).distance_to(g["at"]) < 6.0:
				g["state"] = "drink" if g["state"] == "drink_go" else "calm"
				g["t"] = _rng.randf_range(18.0, 45.0)
		"drink", "sleep":
			if g["t"] <= 0.0:
				g["state"] = "calm"
				g["t"] = _rng.randf_range(4.0, 12.0)
		"flee":
			g["fear_t"] -= dt
			if g["fear_t"] <= 0.0:
				var m := _mean(g)
				g["at"] = m
				g["state"] = "watch"
				g["t"] = _rng.randf_range(5.0, 9.0)
		"watch":
			if g["t"] <= 0.0:
				g["state"] = "calm"
				g["t"] = _rng.randf_range(2.0, 10.0)
		"feast":
			if g["t"] <= 0.0:
				g["state"] = "calm"
				g["hungry"] = _rng.randf_range(240.0, 480.0)
	var lead: Vector2 = _mean(g) if g["state"] in ["flee", "chase"] else g["at"]
	for a in g["who"]:
		_do(g, kd, a, dt, lead)
	if g["state"] == "flee":
		g["at"] = lead


func _mean(g: Dictionary) -> Vector2:
	var m := Vector2.ZERO
	var n := 0
	for a in g["who"]:
		if not a["down"]:
			m += a["p"]
			n += 1
	return m / n if n > 0 else g["at"]


## the next thing a calm herd does
func _plan(g: Dictionary, kd: Dictionary) -> void:
	var hr: float = main.hour
	var night := hr > 20.5 or hr < 5.0
	var when := String(kd.get("when", "any"))
	if night and when != "night" and not (kd["mood"] == "hunt"):
		g["state"] = "sleep"
		g["t"] = _rng.randf_range(40.0, 120.0)
		return
	var dusk := hr > 17.5 and hr < 20.5 or hr > 5.0 and hr < 8.0
	if dusk and kd["where"] == "land" and _rng.randf() < 0.6:
		var w := _water(g["at"], 130.0)
		if w != Vector2.INF:
			g["at"] = w
			g["state"] = "drink_go"
			g["t"] = 90.0
			return
	g["t"] = _rng.randf_range(20.0, 60.0)
	if String(kd["body"]) == "crawl" or _rng.randf() < 0.35:
		return
	var far := 44.0 if kd.has("line") or kd["mood"] == "hunt" else 26.0
	var to := _spot(kd["where"], g["at"] + g["way"] * far * 0.8, 0.0, far * 0.6, 8)
	if to == Vector2.INF:
		g["way"] = g["way"].rotated(_rng.randf_range(1.5, 4.5))
		return
	g["way"] = (to - g["at"]).normalized().rotated(_rng.randf_range(-0.4, 0.4))
	g["at"] = to
	g["state"] = "move"


## the edge of the nearest shallow water
func _water(p: Vector2, r: float) -> Vector2:
	for ring in [25.0, 50.0, 80.0, r]:
		for i in 10:
			var a: float = TAU * i / 10.0 + ring
			var q: Vector2 = p + Vector2(cos(a), sin(a)) * ring
			if land(q).y > 0.0:
				# back along the way until it is dry
				for s in 12:
					q = q.move_toward(p, 3.0)
					if land(q).y < -0.02:
						return q if main.land._clear(q.x, q.y, 10.0) else Vector2.INF
				return Vector2.INF
	return Vector2.INF


## does he (or what he drives and flies) trouble them
func _sense(g: Dictionary, kd: Dictionary, flying: bool) -> void:
	if g["state"] == "flee":
		return
	var near := float(kd["near"])
	if him["ship"] != null and g["at"].distance_to(him["ship"]) < 60.0 + near:
		_bolt(g, him["ship"], 1.4)
		return
	if him["car"] != null and _closest(g, him["car"])[1] < near * 1.5 + 6.0:
		_bolt(g, him["car"], 1.1)
		return
	if flying or not him["on_foot"] or tame:
		return
	var c := _closest(g, him["p"])
	var d: float = c[1]
	var r: float = near * him["loud"]
	match String(kd["mood"]):
		"shy", "hunt":
			if d < r and g["state"] != "feast" or d < r * 0.6:
				_bolt(g, him["p"])
		"calm":
			if d < r * 0.5:
				_bolt(g, him["p"], 0.6)
			elif d < r and g["state"] != "move":
				var w: Vector2 = (g["at"] - him["p"]).normalized()
				var to := _spot(kd["where"], g["at"] + w * 20.0, 0.0, 9.0, 6)
				if to != Vector2.INF:
					g["at"] = to
					g["state"] = "move"
					g["t"] = 14.0
		"bold":
			if d < r and g["cool"] <= 0.0 and g["state"] != "charge":
				if kd.has("bite") or kd.has("hide"):
					_charge(g, c[0])                     # (it does not warn: it lay in wait)
				else:
					g["state"] = "warn"
					g["cool"] = 1000.0
					g["t"] = 2.2
					c[0]["st"] = "warn"
					g["angry"] = c[0]
			elif g["state"] == "warn" and g["t"] <= 0.0:
				if d < r * 0.95 or him["v"].dot(c[0]["p"] - him["p"]) > 1.0 and d < r * 1.25:
					_charge(g, c[0])
				else:
					g["state"] = "watch"
					g["t"] = 4.0
					g["cool"] = 5.0


func _charge(g: Dictionary, a: Dictionary) -> void:
	g["state"] = "charge"
	g["angry"] = a
	g["t"] = 5.0
	g["cool"] = 1000.0
	a["st"] = "charge"


func _closest(g: Dictionary, p: Vector2) -> Array:
	var best: Dictionary = g["who"][0]
	var d := INF
	for a in g["who"]:
		if a["down"] or a["young"] and g["who"].size() > 1 and FaunaKits.KINDS[g["kind"]]["mood"] == "bold":
			continue
		var q: float = a["p"].distance_to(p)
		if q < d:
			d = q
			best = a
	return [best, d]


# ------------------------------------------------------------------ hunters
func _hunt(g: Dictionary, kd: Dictionary, dt: float) -> void:
	g["hungry"] -= dt
	match String(g["state"]):
		"calm", "move", "watch":
			if g["hungry"] > 0.0:
				return
			g["hungry"] = 12.0
			for h in groups:
				if h["kind"] in kd["prey"] and h["state"] != "flee" and h["at"].distance_to(g["at"]) < 150.0:
					g["prey"] = h
					g["state"] = "stalk"
					g["t"] = 60.0
					hunts += 1
					return
		"stalk":
			var h = g["prey"]
			if h == null or not groups.has(h) or g["t"] <= 0.0:
				_give_up(g)
				return
			g["at"] = h["at"]
			var d := INF
			for a in g["who"]:
				d = minf(d, _closest(h, a["p"])[1])
			if d < 26.0 or h["state"] == "flee":
				# the weakest of them: a young one, or the one that stands apart
				var pick: Dictionary = h["who"][0]
				var s := -INF
				for a in h["who"]:
					if a["down"] or a["size"] > 0.8 and h["kind"] in ["drumback", "woolhorn"]:
						continue
					var q: float = (2.0 if a["young"] else 0.0) + a["off"].length() * 0.1 + _rng.randf()
					if q > s:
						s = q
						pick = a
				_bolt(h, _mean(g), 2.6)
				if s == -INF:
					_give_up(g)
					return
				g["pick"] = pick
				g["state"] = "chase"
				g["t"] = _rng.randf_range(7.0, 12.0)
				g["luck"] = _rng.randf() < 0.36
		"chase":
			var h = g["prey"]
			var a: Dictionary = g["pick"]
			if h == null or not groups.has(h):
				_give_up(g)
				return
			h["fear_t"] = maxf(h["fear_t"], 1.0)
			h["fear"] = _mean(g)
			g["at"] = a["p"]
			if g["t"] <= 0.0 and not g["luck"]:
				_give_up(g)
				return
			var d: float = _closest(g, a["p"])[1]
			a["tired"] = clampf(1.0 - g["t"] / 8.0, 0.0, 1.0) * (0.45 if g["luck"] else 0.0)
			if g["luck"] and d < 1.6:
				a["down"] = true
				a["mv"] = "lie"
				a["st"] = "down"
				kills += 1
				g["state"] = "feast"
				g["at"] = a["p"]
				g["t"] = _rng.randf_range(45.0, 90.0)
			elif g["t"] < -14.0:
				_give_up(g)


func _give_up(g: Dictionary) -> void:
	g["prey"] = null
	g["at"] = _mean(g)
	g["state"] = "sleep"                 # they lie down where they stand, sides going
	g["t"] = _rng.randf_range(15.0, 30.0)
	g["hungry"] = _rng.randf_range(120.0, 260.0)


# ------------------------------------------------------------------ one animal
func _do(g: Dictionary, kd: Dictionary, a: Dictionary, dt: float, lead: Vector2) -> void:
	if a["down"]:
		return
	a["t"] -= dt
	var body: String = FaunaKits.KINDS[a["k"]]["body"]
	var pace: Array = kd["pace"]
	var st: String = a["st"]
	var gs: String = g["state"]
	if a.has("tree"):
		_climb(a, dt)
		return
	if a["h"] > 0.0 or st == "fly":
		_fly(g, kd, a, dt)
		return
	# what the group is about decides first
	match gs:
		"flee":
			if st == "start":
				if a["t"] > 0.0:
					return
				if body == "wade":
					a["st"] = "fly"
					a["mv"] = "fly"
					a["goal"] = Vector2.INF
					a["f"] = a["k0"] * 6.0
					return
				a["st"] = "flee"
			elif st != "flee":
				a["st"] = "flee"
			if kd.has("climbs") and _to_tree(a, 16.0, pace[1] * 0.9, dt):
				return
			var away: Vector2 = g["way"]
			# together, but not in one clump: each keeps its own side of the herd
			var to: Vector2 = lead + away * 16.0 + a["off"].limit_length(16.0) * 1.1
			if g["fear"] != Vector2.INF and a["p"].distance_to(g["fear"]) < 9.0:
				to = a["p"] + (a["p"] - g["fear"]).normalized() * 14.0
			var v: float = pace[1] * (0.90 + 0.14 * a["k0"]) * (0.92 if a["young"] else 1.0) * (1.0 - a.get("tired", 0.0))
			_run(a, to, v * (0.25 if body == "hop" else 1.0), dt, 4.5)
			return
		"chase":
			var q: Dictionary = g["pick"]
			var side: float = (a["k0"] - 0.5) * 6.0
			var dr: Vector2 = (q["p"] - a["p"]).normalized()
			a["st"] = "chase"
			_run(a, q["p"] + dr.orthogonal() * side * clampf(a["p"].distance_to(q["p"]) / 14.0, 0.0, 1.0), pace[1] * (0.95 + 0.1 * a["k0"]), dt, 5.0)
			return
		"stalk":
			a["st"] = "stalk"
			_run(a, lead + a["off"] * 1.4, pace[0] * 1.15, dt, 3.0)
			return
		"feast":
			var ring := Vector2.RIGHT.rotated(a["k0"] * TAU) * 1.3
			if a["p"].distance_to(g["at"] + ring) > 0.5 and a["st"] != "eat":
				_run(a, g["at"] + ring, pace[0] * 1.8, dt, 5.0)
			else:
				a["st"] = "eat"
				a["face"] = (-ring).normalized()
				_play(a, "eat", dt)
			return
		"charge":
			if a == g["angry"]:
				_rush(g, kd, a, dt)
				return
		"warn":
			if a == g["angry"]:
				a["face"] = _turn(a["face"], (him["p"] - a["p"]).normalized(), 5.0 * dt)
				_play(a, "warn" if art_has(a["k"], "warn") else "idle", dt)
				return
			a["face"] = _turn(a["face"], (him["p"] - a["p"]).normalized(), 1.5 * dt)
			_play(a, "idle", dt)
			return
		"watch":
			if a["st"] != "stand":
				a["st"] = "stand"
				a["goal"] = a["p"]
				a["off"] = (a["p"] - g["at"]).limit_length(14.0)
				a["t"] = _rng.randf_range(3.0, 8.0)
			if g["fear"] != Vector2.INF and a["k0"] < 0.7:
				a["face"] = _turn(a["face"], (g["fear"] - a["p"]).normalized(), 3.0 * dt)
			_play(a, "idle", dt)
			return
	# its own small life round its place in the herd
	var home: Vector2 = g["at"] + a["off"]
	if kd.has("line") and gs == "move":
		var i: int = g["who"].find(a)          # one behind the other
		if i > 0:
			home = g["who"][i - 1]["p"] - g["who"][i - 1]["face"] * 3.4
	elif a["young"] and g["who"].size() > 1:
		var m: Dictionary = g["who"][0 if g["who"][1] == a else 1 - int(a["k0"] > 0.5)]
		home = m["p"] + Vector2.RIGHT.rotated(a["k0"] * TAU) * 1.9
	var off: float = a["p"].distance_to(home)
	if off > (3.5 if gs in ["move", "drink_go"] else 9.0) or (a["st"] == "go" and off > 1.2) or gs == "drink" and off > 2.0:
		a["st"] = "go"
		var quick: float = 2.6 if off > 22.0 and gs != "move" else 1.0 + 0.25 * a["k0"]
		if not _run(a, home, pace[0] * quick, dt, 2.2):
			a["off"] = (a["p"] - g["at"]).limit_length(16.0)
			a["st"] = "stand"
		return
	if a["st"] in ["go", "flee", "start", "chase", "stalk", "charge", "warn"]:
		a["st"] = "stand"
		a["t"] = _rng.randf_range(0.5, 3.0)
	match gs:
		"sleep":
			if a["t"] <= 0.0 or a["st"] == "lie":
				a["st"] = "lie"
				_play(a, "lie" if art_has(a["k"], "lie") else "idle", dt)
				return
		"drink":
			if body == "walk":
				a["face"] = _turn(a["face"], _to_water(a["p"], a["face"]), 2.0 * dt)
				_play(a, "eat", dt)
				return
	if a["st"] == "tree":
		if a["t"] > 0.0 and _to_tree(a, 14.0, pace[0] * 1.6, dt):
			return
		a["st"] = "stand"
		a["t"] = _rng.randf_range(1.0, 4.0)
	if a["t"] <= 0.0:
		var r := _rng.randf()
		if kd.has("climbs") and r < 0.30:
			a["st"] = "tree"
			a["t"] = 12.0
			a.erase("trunk")
			return
		if kd.has("lazy"):
			a["st"] = "lie" if r < 0.7 else "stand"
			a["t"] = _rng.randf_range(12.0, 40.0)
		elif body == "crawl" or body == "hop":
			a["t"] = _rng.randf_range(6.0, 24.0) if r < 0.75 or kd.has("hide") and r < 0.93 else 4.0
			a["st"] = "stand" if a["t"] > 5.0 else "stroll"
		elif r < 0.52:
			a["st"] = "eat"
			a["t"] = _rng.randf_range(4.0, 12.0)
		elif r < 0.78:
			a["st"] = "stand"
			a["t"] = _rng.randf_range(1.5, 5.0)
		elif r < 0.84 and art_has(a["k"], "lie") and gs == "calm":
			a["st"] = "lie"
			a["t"] = _rng.randf_range(14.0, 40.0)
		else:
			a["st"] = "stroll"
			a["t"] = _rng.randf_range(3.0, 6.0)
		if kd.has("sits") and a["st"] in ["eat", "lie"]:
			a["st"] = "sit"
		if a["st"] == "stroll":
			a["goal"] = home + Vector2.RIGHT.rotated(_rng.randf() * TAU) * _rng.randf_range(1.5, 5.0)
	match String(a["st"]):
		"stroll":
			if not _run(a, a["goal"], pace[0], dt, 2.2) or a["p"].distance_to(a["goal"]) < 0.4:
				a["st"] = "stand"
				a["t"] = _rng.randf_range(1.0, 5.0)
		"eat", "lie", "sit":
			_play(a, a["st"] if art_has(a["k"], a["st"]) else "idle", dt)
		_:
			_play(a, "idle", dt)


## what climbs runs to the nearest trunk and goes up it; false when there is none
func _to_tree(a: Dictionary, reach: float, v: float, dt: float) -> bool:
	if not a.has("trunk") or a["trunk"] is bool and float(a.get("seek", 0.0)) < _t:
		a["seek"] = _t + 2.0
		a["trunk"] = false
		var best := reach
		if main.play != null and main.play.props != null:
			for e in main.play.props.near(a["p"], reach):
				if e.get("cls", "") != "trunk" or not String(e.get("id", "")) in CLIMBED:
					continue
				var d: float = a["p"].distance_to(e["pos"])
				if d < best:
					best = d
					a["trunk"] = e["pos"]
					a["girth"] = float(e["r"])
	if a["trunk"] is bool:
		return false
	var to: Vector2 = a["trunk"]
	if a["p"].distance_to(to) < float(a["girth"]) + 1.0:
		a["tree"] = a["trunk"]
		a["top"] = _rng.randf_range(3.6, 5.2)
		a["up"] = 1.0
		a["quick"] = 3.0 if a["st"] == "flee" else 1.5
		a["stay"] = _rng.randf_range(12.0, 40.0)
		a["st"] = "climb"
		return true
	return _run(a, to, v, dt, 6.0)


const CLIMBED := ["ju_broad", "ju_kapok", "we_cypress", "gr_acacia", "acacia"]


## up the side of the trunk that faces the camera, into the leaves, a while up there, and down again head first
func _climb(a: Dictionary, dt: float) -> void:
	var b: Vector3 = main.rig.camera.global_basis.z
	var side: Vector2 = a["tree"] + Vector2(b.x, b.z).normalized() * (float(a["girth"]) * 0.7 + 0.25)
	a["p"] = a["p"].move_toward(side, 3.0 * dt)
	a["y"] = NAN
	a["mv"] = "walk"
	if float(a["up"]) > 0.0:
		a["pin"] = 4
		a["h"] = minf(a["h"] + float(a["quick"]) * dt, a["top"])
		if a["h"] >= float(a["top"]):
			a["out"] = false
			a["in"] = maxf(0.0, a["in"] - 2.5 * dt)
			a["stay"] = float(a["stay"]) - dt
			if a["stay"] <= 0.0 and a["p"].distance_to(him["p"]) > 7.0:
				a["up"] = -1.0
				a["f"] = 0.0
			return
	else:
		a["pin"] = 0
		a["in"] = minf(1.0, a["in"] + 2.5 * dt)
		a["h"] = maxf(0.0, a["h"] - 1.3 * dt)
		if a["h"] <= 0.0:
			for k in ["tree", "trunk", "pin", "out"]:
				a.erase(k)
			a["st"] = "stand"
			a["t"] = 1.0
			return
	a["f"] += dt * 9.0


func _to_water(p: Vector2, old: Vector2) -> Vector2:
	for i in 8:
		var w := Vector2.RIGHT.rotated(TAU * i / 8.0)
		if land(p + w * 3.0).y > 0.0:
			return w
	return old


func _turn(f: Vector2, to: Vector2, k: float) -> Vector2:
	if to == Vector2.ZERO:
		return f
	return Vector2.RIGHT.rotated(rotate_toward(f.angle(), to.angle(), k))


## a step towards a spot; false = the way is shut
func _run(a: Dictionary, to: Vector2, v: float, dt: float, turn: float) -> bool:
	var d: Vector2 = to - a["p"]
	if d.length() < 0.25:
		_play(a, "idle", dt)
		return true
	var kind: String = a["k"]
	a["face"] = _turn(a["face"], d.normalized(), turn * dt)
	var f: Vector2 = a["face"]
	# heavy bodies gather speed and lose it again
	a["v"] = move_toward(a["v"], v * clampf(f.dot(d.normalized()) + 0.35, 0.3, 1.0), maxf(v * 1.6, 2.0) * dt)
	var np: Vector2 = a["p"] + f * a["v"] * dt
	a["look"] = float(a.get("look", 0.0)) - dt
	if a["look"] <= 0.0:                       # (what lies ahead is asked a few times a second)
		a["look"] = 0.22
		var ahead: Vector2 = a["p"] + f * (0.9 + a["v"] * 0.3)
		a["shut"] = 0.0
		if not _step_ok(kind, land(ahead)) or main._solid(Vector3(ahead.x, 0.0, ahead.y)):
			for s in [0.7, -0.7, 1.4, -1.4, 2.3]:
				var w := f.rotated(s)
				var q: Vector2 = a["p"] + w * (1.2 + a["v"] * 0.3)
				if _step_ok(kind, land(q)) and not main._solid(Vector3(q.x, 0.0, q.y)):
					a["shut"] = s
					break
			if a["shut"] == 0.0:
				a["shut"] = 9.0
	var sh: float = a["shut"] if a.has("shut") else 0.0
	if sh > 5.0:
		a["v"] = 0.0
		_play(a, "idle", dt)
		return false
	if sh != 0.0:
		a["face"] = f.rotated(sh * minf(1.0, 6.0 * dt))
		np = a["p"] + f.rotated(sh) * a["v"] * dt
	a["p"] = np
	a["y"] = NAN
	# feet go by the ground covered, never by the clock
	var j: Dictionary = art.get(kind, {})
	if j.is_empty() or not j.has("json"):
		return true
	var cy: Dictionary = j["json"]["cycle"]
	var pace: Array = FaunaKits.KINDS[kind]["pace"]
	var mv := "run" if cy.has("run") and a["v"] > minf(pace[0] * 2.2, pace[1] * 0.5) else "walk"
	if a["mv"] != mv:
		a["mv"] = mv
	a["f"] += a["v"] * dt / (float(cy.get(mv, 1.0)) * a["size"]) * int(j["json"]["moves"][mv]["n"])
	if j.get("prints", false) and a["p"].distance_squared_to(him["p"]) < 1600.0 and main.trail != null and main.opts.get("ruts", "1") != "0":
		main.trail.hooves(a["key"], Vector3(np.x, 0.0, np.y), float(cy.get(mv, 1.0)) * 0.5)
	return true


func _play(a: Dictionary, mv: String, dt: float) -> void:
	a["v"] = move_toward(a["v"], 0.0, 12.0 * dt)
	if a["mv"] != mv:
		a["mv"] = mv
		a["f"] = a["k0"] * 3.0
	var j: Dictionary = art.get(a["k"], {})
	if j.has("json"):
		a["f"] += dt * float(j["json"]["moves"][mv]["fps"]) * (0.8 + 0.4 * a["k0"])


## it comes at him: if he is still there when it arrives he goes down; then it has made its point
func _rush(g: Dictionary, kd: Dictionary, a: Dictionary, dt: float) -> void:
	var d: float = a["p"].distance_to(him["p"])
	if g["t"] <= 0.0 or not him["on_foot"] or d > float(kd["near"]) * 2.2:
		_back_off(g, a)
		return
	a["st"] = "charge"
	if not _run(a, him["p"] + (him["p"] - a["p"]).normalized() * 2.0, float(kd["pace"][1]) * 0.95, dt, 3.2):
		_back_off(g, a)
		return
	if d < 0.9 + reach_of(a["k"]):
		_back_off(g, a)
		hits += 1
		if main.play != null and main.play.on("body"):
			main.play.body.damage(float(kd.get("hurt", 0.1)) * (0.5 if a["young"] else 1.0), "%s." % kd["one"], &"bleed" if kd.has("bite") or kd.has("hide") or a["k"] == "shadecat" else &"")
			if not kd.has("bite") and main.cs != null and main.cs.has_method("play_once") and main.cs.draws("flinch"):
				main.cs.play_once("flinch")

var hits := 0                                # times he was run into (tests)


func reach_of(kind: String) -> float:
	return float(art[kind]["json"]["len"]) * 0.42 if art.has(kind) and art[kind].has("json") else 0.8


func _back_off(g: Dictionary, a: Dictionary) -> void:
	g["cool"] = 16.0
	g["state"] = "move"
	g["t"] = 12.0
	a["st"] = "go"
	var w: Vector2 = (g["at"] - him["p"]).normalized()
	var to := _spot(FaunaKits.KINDS[g["kind"]]["where"], g["at"] + w * 14.0, 0.0, 8.0, 6)
	if to != Vector2.INF:
		g["at"] = to


# ------------------------------------------------------------------ what flies and swims
## a wader on the wing: up and away with the others, round, and down where the water is right
func _fly(g: Dictionary, kd: Dictionary, a: Dictionary, dt: float) -> void:
	var v: float = kd["pace"][1]
	if not g.has("down_at") or float(g.get("land_t", -100.0)) < _t - 60.0:
		g["land_t"] = _t
		g["down_at"] = Vector2.INF
	if g["down_at"] == Vector2.INF:
		for i in 3:
			var s := _spot(kd["where"], g["at"] + g["way"] * _rng.randf_range(50.0, 110.0), 0.0, 40.0, 10)
			if s != Vector2.INF and s.distance_to(him["p"]) > 32.0:
				g["down_at"] = s
				g["state"] = "aloft"
				break
		if g["down_at"] == Vector2.INF:
			g["way"] = g["way"].rotated(0.9)
	g["state"] = "aloft"
	var to: Vector2 = g["down_at"] + a["off"] if g["down_at"] != Vector2.INF else a["p"] + g["way"] * 30.0
	var d: float = a["p"].distance_to(to)
	a["face"] = _turn(a["face"], (to - a["p"]).normalized(), (1.6 if d > 14.0 else 6.0) * dt)
	var top: float = 7.0 + 4.0 * a["k0"]
	a["h"] = move_toward(a["h"], minf(top, d * 0.42), (2.6 if d > 20.0 else 3.4) * dt)
	a["v"] = move_toward(a["v"], v * (0.45 if d < 7.0 else 1.0), 7.0 * dt)
	a["p"] += a["face"] * minf(a["v"] * dt, d)
	a["y"] = NAN
	var mv: String = "glide" if d < 16.0 and d > 4.0 or fmod(_t * 0.4 + a["k0"] * 3.0, 2.2) < 0.5 and a["h"] > 4.0 else "fly"
	a["mv"] = mv
	a["f"] += dt * float(art[a["k"]]["json"]["moves"][mv]["fps"]) * (0.9 + 0.2 * a["k0"]) if art_ready(a["k"]) else 0.0
	a["st"] = "fly"
	if d < 0.7 and a["h"] < 0.4:
		a["h"] = 0.0
		a["st"] = "stand"
		a["t"] = _rng.randf_range(1.0, 5.0)
		g["at"] = g["down_at"]
		if g["who"].all(func(b): return b["h"] <= 0.0):
			g["state"] = "calm"
			g["t"] = _rng.randf_range(10.0, 30.0)
			g["land_t"] = -100.0


func _sky(g: Dictionary, kd: Dictionary, dt: float) -> void:
	var out: bool = String(kd.get("when", "any")) == "any" or (main.night > 0.45) == (String(kd["when"]) == "night")
	g["at"] += g["way"] * 0.5 * dt
	var i := 0
	for a in g["who"]:
		var r: float = float(g["ring"]) * (0.8 + 0.5 * a["k0"])
		a["ang"] = float(a.get("ang", g["ang"] + i * 2.1)) + float(kd["pace"][1]) / r * dt * g["turn"]
		var w: float = a["ang"]
		a["p"] = g["at"] + Vector2(cos(w), sin(w) * 0.8) * r + Vector2(sin(w * 0.37), cos(w * 0.53)) * 6.0
		a["face"] = Vector2(-sin(w), cos(w) * 0.8).normalized() * g["turn"]
		a["h"] = float(g["high"]) * (0.9 + 0.2 * a["k0"]) + sin(_t * 0.4 + i) * 1.2
		a["y"] = NAN
		a["in"] = move_toward(a["in"], 1.0 if out else 0.0, dt * 0.5)
		a["out"] = out
		var cyc := fmod(_t + a["k0"] * 7.0, 7.0)
		var mv := "fly" if cyc < 1.8 else "glide"
		a["mv"] = mv
		if art_ready(a["k"]):
			a["f"] += dt * float(art[a["k"]]["json"]["moves"][mv]["fps"])
		i += 1


## bright birds that cross over in a loose string, turn a long way off and come back
func _flock(g: Dictionary, kd: Dictionary, dt: float) -> void:
	var out: bool = main.night < 0.45
	var v: float = kd["pace"][1]
	var tgt: Vector2 = g.get("tgt", Vector2.INF)
	if not g.has("p"):
		g["p"] = g["at"] + Vector2.RIGHT.rotated(g["ang"]) * float(g["ring"])
	if tgt == Vector2.INF or g["p"].distance_to(tgt) < 10.0:
		tgt = g["at"] + (g["at"] - g["p"]).normalized().rotated(_rng.randf_range(-0.7, 0.7)) * float(g["ring"])
		g["tgt"] = tgt
	g["way"] = _turn(g["way"], (tgt - g["p"]).normalized(), 0.9 * dt)
	g["p"] += g["way"] * v * dt
	var i := 0
	for a in g["who"]:
		var b: Vector2 = g["p"] - g["way"] * (1.7 * i) + g["way"].orthogonal() * (sin(_t * 0.7 + i * 1.3) * 1.5 + (1.3 if i % 2 == 0 else -1.3))
		var was: Vector2 = a["p"]
		a["p"] = b
		if was.distance_to(b) > 0.01 and was.distance_to(b) < 2.0:
			a["face"] = _turn(a["face"], (b - was).normalized(), 4.0 * dt)
		a["h"] = float(g["high"]) + sin(_t * 1.1 + i * 0.9) * 0.9
		a["y"] = NAN
		a["in"] = move_toward(a["in"], 1.0 if out else 0.0, dt * 0.5)
		a["out"] = out
		a["mv"] = "fly" if fmod(_t * 0.9 + a["k0"] * 3.0, 3.0) < 2.2 else "glide"
		if art_ready(a["k"]):
			a["f"] += dt * float(art[a["k"]]["json"]["moves"][a["mv"]]["fps"]) * 1.1
		i += 1


func _sea(g: Dictionary, kd: Dictionary, dt: float) -> void:
	var n := 14
	if art_ready(g["kind"]):
		n = int(art[g["kind"]]["json"]["moves"]["swim"]["n"])
	if g["t"] <= 0.0:
		g["t"] = 8.0
		if land(g["at"] + g["way"] * 60.0).y < 3.0:
			g["way"] = g["way"].rotated(1.3)
	g["at"] += g["way"] * float(kd["pace"][0]) * dt
	for a in g["who"]:
		a["face"] = g["way"]
		a["y"] = NAN
		a["mv"] = "swim"
		if a["st"] == "swim":
			a["f"] += dt * 3.2
			if a["f"] >= n:
				a["st"] = "under"
				# three breaths close together, then a long dive
				a["breath"] = int(a.get("breath", 0)) + 1
				a["t"] = _rng.randf_range(5.0, 8.0) if a["breath"] % 3 != 0 else _rng.randf_range(25.0, 50.0)
		else:
			a["t"] -= dt
			a["p"] = g["at"] + a["off"]
			if a["t"] <= 0.0:
				a["st"] = "swim"
				a["f"] = 0.0


# ------------------------------------------------------------------ fireflies (the only insects: Grigor 01-01)
func _fireflies() -> void:
	if _n % 20 != 0 or main._flies == null:
		return
	var pl = main.ground.planet
	if pl == null or main.ground.planet_w(_focus.x, _focus.y) < 0.5:
		fly_here = false
		return
	fly_here = land_id(_focus) in FaunaKits.FIREFLIES

var fly_here := false                        # valley_main asks: does this far land have them


# ------------------------------------------------------------------ the pictures
func art_ready(kind: String) -> bool:
	return art.has(kind) and art[kind].has("json")


func art_has(kind: String, mv: String) -> bool:
	return art_ready(kind) and art[kind]["json"]["moves"].has(mv)


static func _sheet(path: String, d: Dictionary) -> ImageTexture:
	var raw := FileAccess.get_file_as_bytes(path).decompress(int(d["w"]) * int(d["h"]) * 2, FileAccess.COMPRESSION_DEFLATE)
	return ImageTexture.create_from_image(Image.create_from_data(d["w"], d["h"], false, Image.FORMAT_RG8, raw))


## one kind's pictures are fetched, unpacked and handed over; one kind a frame, so nothing stutters
func _load(kind: String) -> bool:
	var a: Dictionary = art.get(kind, {})
	if a.is_empty():
		a = {"idle": 0.0}
		art[kind] = a
	if not OutfitPack.slow.is_empty() and Time.get_ticks_msec() < int(OutfitPack.slow.get(FaunaKits.pack(kind), 0)):
		return false
	if not FileAccess.file_exists(DIR + kind + ".json"):
		OutfitPack.fetch(FaunaKits.pack(kind), DIR + kind + ".json")
		if not FileAccess.file_exists(DIR + kind + ".json"):
			return false
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + kind + ".json"))
	a["cells"] = [PackedFloat32Array(j["base"]["cells"]), PackedFloat32Array(j["fine"]["cells"])]
	# where each move begins
	var at := 0
	a["first"] = {}
	for mv in j["moves"]:
		a["first"][mv] = at
		at += int(j["moves"][mv]["n"]) * 5
	a["prints"] = kind in PRINTS
	if not a.has("mi"):
		var img := Image.create(64, 1, false, Image.FORMAT_RGBA8)
		var i := 0
		for c in j["pal"]:
			img.set_pixel(i, 0, Color(c[0], c[1], c[2], c[3]))
			i += 1
		var mat := ShaderMaterial.new()
		mat.shader = SHADER
		mat.set_shader_parameter("pal", ImageTexture.create_from_image(img))
		var smat := ShaderMaterial.new()
		smat.shader = SHADOW
		var q := QuadMesh.new()
		q.size = Vector2(1, 1)
		q.center_offset = Vector3(0, 0.5, 0)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = q
		mm.instance_count = 48
		mm.visible_instance_count = 0
		for m in [mat, smat]:
			var mi := MultiMeshInstance3D.new()
			mi.name = kind + ("" if m == mat else "_shadow")
			mi.multimesh = mm
			mi.material_override = m
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.custom_aabb = AABB(Vector3(-1.0e6, -1.0e4, -1.0e6), Vector3(2.0e6, 2.0e4, 2.0e6))
			add_child(mi)
			a["mi" if m == mat else "si"] = mi
		a["mat"] = mat
		a["smat"] = smat
		a["mm"] = mm
		main._pieces_mats.append(mat)
	a["tex"] = _sheet(DIR + kind + ".bin", j["base"])
	a["fine"] = null
	a["json"] = j
	_show(a, 0)
	return true


const PRINTS := ["reedhorn", "drumback", "tallneck", "shalebuck", "dunewalker", "shagox", "crowndeer", "crownhind", "bristleback", "cliffgoat", "goldhound", "palewolf", "mudback"]


func _show(a: Dictionary, which: int) -> void:
	a["which"] = which
	a["of"] = a["json"]["fine" if which == 1 else "base"]
	var t: Texture2D = a["fine"] if which == 1 else a["tex"]
	a["mat"].set_shader_parameter("sheet", t)
	a["smat"].set_shader_parameter("sheet", t)


## which of the eight pictures: seen dead straight on a long animal reads as a post, so those two are kept for when it
## really walks at him or from him; and it holds a picture a little past its edge, so none flickers
func _row(a: Dictionary, right: Vector3, fwd: Vector3) -> int:
	if a.has("pin"):
		return a["pin"]
	var face: Vector2 = a["face"]
	var t := fposmod(atan2(-(face.x * right.x + face.y * right.z), -(face.x * fwd.x + face.y * fwd.z)) / (PI / 4.0), 8.0)
	var old: int = a.get("row", -1)
	var post := 0.55 if a["mv"] in ["walk", "run"] else 1.1
	if not FaunaKits.KINDS[a["k"]]["body"] in ["walk", "hop"]:
		post = 0.0
	var wing := 0.6 if a["mv"] in ["fly", "glide"] else 0.0      # (and on the wing side on is the poor one: two wing tips over each other)
	var best := 0
	var least := INF
	for r in 8:
		var d := absf(fposmod(t - r + 4.0, 8.0) - 4.0)
		d += post if r % 4 == 0 else (wing if r % 4 == 2 else 0.0)
		d -= 0.12 if r == old else 0.0
		if d < least:
			least = d
			best = r
	a["row"] = best
	return best


func _draw(dt: float) -> void:
	var cam: Camera3D = main.rig.camera
	var cb := cam.global_basis
	var right := Vector3(cb.x.x, 0, cb.x.z).normalized()
	var fwd := Vector3(-cb.z.x, 0, -cb.z.z).normalized()
	var vs: Vector2 = main.get_viewport().get_visible_rect().size
	var half_h: float = cam.size * 0.5
	var half_w := half_h * vs.x / vs.y
	var art_m: float = ZoomDetail.art_m(main)
	var close: float = ZoomDetail.want(main)
	var loaded := false
	var n := {}
	var near := {}
	for g in groups:
		for a in g["who"]:
			var k: String = a["k"]
			n[k] = n.get(k, 0)
			if not art_ready(k):
				if not loaded:
					loaded = _load(k)
				continue
			var A: Dictionary = art[k]
			if a["mv"] == "swim" and a["st"] != "swim" or int(n[k]) >= 48:
				continue
			if not a.has("out"):
				a["in"] = minf(1.0, a["in"] + dt * 2.0)
			elif a["in"] <= 0.0:
				continue
			var p: Vector2 = a["p"]
			if is_nan(a["y"]):
				var l := land(p)
				if a["h"] > 0.0:
					a["y"] = l.x + maxf(l.y, 0.0)
					a["sink"] = 0.0
				elif a["mv"] == "swim":
					a["y"] = l.x + maxf(l.y, 0.0)
				else:
					a["y"] = l.x if l.y > 0.0 else main.ground.height_at(p.x, p.y)
					var s := maxf(l.y, 0.0)
					var hide := float(FaunaKits.KINDS[k].get("hide", 0.0))
					if s > 0.0 and hide > 0.0:               # (it floats, its back awash)
						a["y"] = l.x + s - minf(s, hide * 1.6)
						s = minf(s, hide * 1.6)
					var deep: float = float(A["json"]["tall"]) * 0.62
					if s > deep:                             # out of its depth it swims
						a["y"] += s - deep
						s = deep
					if s <= 0.0 and main.ground.planet != null:
						var sn: float = main.ground.planet.snow_depth(p.x, p.y)
						s = minf(sn * 0.55, float(A["json"]["tall"]) * 0.28)
						a["y"] -= s
					a["sink"] = s
			var at := Vector3(p.x, a["y"] + a["h"], p.y)
			# only what is in the picture, or whose shadow is
			var e := at - cam.global_position
			var sx := e.dot(cb.x)
			var sy := e.dot(cb.y)
			var room: float = maxf(float(A["json"]["len"]), float(A["json"]["wide"])) + 3.0 + a["h"]
			if absf(sx) > half_w + room or absf(sy) > half_h + room:
				continue
			near[k] = true
			var of: Dictionary = A["of"]
			var mpp: float = float(of["mpp"]) * a["size"]
			if maxf(float(A["json"]["len"]), float(A["json"]["wide"])) * a["size"] < art_m * 3.0:
				continue                                   # (three art pixels or less: it would only blink)
			var row := _row(a, right, fwd)
			var flip := row > 4
			if flip:
				row = 8 - row
			var mv: Dictionary = A["json"]["moves"][a["mv"]] if A["json"]["moves"].has(a["mv"]) else A["json"]["moves"].values()[0]
			var fn := int(mv["n"])
			var fi := int(a["f"])
			if mv["how"] == "pingpong" and fn > 1:
				var z := posmod(fi, 2 * fn - 2)
				fi = z if z < fn else 2 * fn - 2 - z
			else:
				fi = posmod(fi, fn)
			var c := (int(A["first"].get(a["mv"], 0)) + row * fn + fi) * 6
			var cl: PackedFloat32Array = A["cells"][A["which"]]
			var w := cl[c + 2]
			var h := cl[c + 3]
			var ax := w - cl[c + 4] if flip else cl[c + 4]
			var mm: MultiMesh = A["mm"]
			var i: int = n[k]
			mm.set_instance_transform(i, Transform3D(Basis(Vector3(w * mpp, 0, 0), Vector3(0, h * mpp, 0), Vector3(-ax * mpp, -cl[c + 5] * mpp, 1)), at))
			mm.set_instance_custom_data(i, Color(cl[c], cl[c + 1], -w if flip else w, h))
			var way := 8.0 if row == 0 or row == 4 or row == 2 else (16.0 if (row == 1) != flip else 24.0)
			mm.set_instance_color(i, Color(float(a["sink"]) + way, a["tint"] * (0.8 if a["down"] else 1.0), a["h"], a["in"]))
			n[k] = i + 1
	var kk: float = CaptainSprite.sun_k if CaptainSprite.sun.y > 0.06 else 0.0
	for k in art.keys():
		var A: Dictionary = art[k]
		if not A.has("json"):
			if not n.has(k):
				art.erase(k)
			continue
		var m: int = n.get(k, 0)
		A["mm"].visible_instance_count = m
		A["mi"].visible = m > 0
		A["si"].visible = m > 0 and kk > 0.03 and not A["json"]["moves"].has("swim")
		A["smat"].set_shader_parameter("k", kk)
		# the close pictures only while he looks closely; a kind that has gone lets go of everything
		A["idle"] = 0.0 if n.has(k) else A["idle"] + dt
		if A["idle"] > 8.0:
			main._pieces_mats.erase(A["mat"])
			A["mi"].queue_free()
			A["si"].queue_free()
			art.erase(k)
			continue
		var want: bool = near.has(k) and close > 0.45
		A["away"] = 0.0 if want else float(A.get("away", 0.0)) + dt
		if want and A["which"] == 0 and not loaded and not main.pieces.making_room():
			loaded = true
			if A["fine"] == null:
				A["fine"] = _sheet(DIR + k + "_fine.bin", A["json"]["fine"])
			_show(A, 1)
		elif not want and A["which"] == 1 and (close < 0.2 or A["away"] > (120.0 if AppBuild.on() else FINE_KEEP)):
			_show(A, 0)
		if A["fine"] != null and A["which"] == 0 and A["away"] > (120.0 if AppBuild.on() else FINE_KEEP):
			A["fine"] = null


# ------------------------------------------------------------------ what others ask
## the game's numbers stepped along by d (valley_main.numbers_shift)
func shift(d: Vector2) -> void:
	for g in groups:
		for k in ["at", "fear", "down_at", "tgt", "p"]:
			if g.has(k) and g[k] is Vector2 and g[k] != Vector2.INF:
				g[k] += d
		for a in g["who"]:
			a["p"] += d
			if a["goal"] != Vector2.INF:
				a["goal"] += d
	him["p"] += d
	_focus += d


## everybody near a spot, for the scanners: [spot, kind, number, what they are doing]
func near(at: Vector2, reach: float) -> Array:
	var out := []
	for g in groups:
		var n := 0
		for a in g["who"]:
			if a["p"].distance_to(at) < reach and not a["down"] and a.get("out", true) != false:
				n += 1
		if n > 0:
			out.append([_mean(g), g["kind"], n, doing(g), g["id"]])
	return out


func doing(g: Dictionary) -> String:
	match String(g["state"]):
		"sleep": return "resting"
		"drink": return "drinking"
		"move", "drink_go": return "on the move"
		"flee": return "running from something"
		"stalk": return "creeping up on a herd"
		"chase": return "in full chase"
		"feast": return "feeding"
		"warn", "charge": return "not happy to see you"
		"watch": return "watching"
		"aloft": return "on the wing"
	return String(FaunaKits.KINDS[g["kind"]]["does"])
