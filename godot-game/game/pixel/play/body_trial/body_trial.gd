class_name BodyTrial
extends Node
## The side-by-side trial of the live body (Grigor 2027-01-02, "Go"): link trial=1. The captain on the live body, the
## drawn captain beside him doing the same, two people on live bodies to bump into, and buttons that push him, change
## the ground, the weather and his clothes. Nothing of it runs in the game itself.

const OLD_OFF := Vector3(-0.35, 0, -1.85)     # where the drawn captain stands from him: beside him on the steps, never in front
const STEP_UP := 0.42

var main: Node3D
var cs: CaptainSprite
var yard: TrialYard
var ui: BodyTrialUi
var old: CaptainSprite
var old_on := true
var _old_at: Node3D
var folk: Array = []                       # [{node, cs, path, i, v}]
var crowd: Array = []
var wx := "calm"
var ramp := {"wind": 0.0, "sand": 0.0, "rain": 0.0, "cold": 0.0}
var load_on := false
var tired_on := false
var wound: StringName = &""
var route: Array = []                      # a walk the button started: points to go through
var route_v := 1.5
var vel := Vector2.ZERO
var _vy := 0.0
var _air := false
var _bump_t := 0.0
var _after := Callable()
var _was_surface: Object
var _puffs: CPUParticles3D


func setup(m: Node3D) -> void:
	main = m
	cs = main.cs
	name = "BodyTrial"
	yard = TrialYard.new()
	main.add_child(yard)
	yard.setup(main)
	cs.go_live(true)
	_wire(cs, main.captain)
	old = CaptainSprite.new()
	_old_at = Node3D.new()
	main.add_child(_old_at)
	_old_at.add_child(old)
	old.camera = main.rig.camera
	old.ghost_on = false
	_was_surface = CaptainSprite.surface
	CaptainSprite.surface = self               # what the yard's patches do; everywhere else the world's own rules
	CaptainSprite.moves = null
	CaptainSprite.storm = null
	main.captain.position = TrialYard.AT + Vector3(-4.9, 0, 2.6)
	main.captain.position.y = yard.height(main.captain.position.x, main.captain.position.z)
	cs.facing = Vector2(0.5, 0.85).normalized()
	cs.coat.clean(true)
	folk.append(_person("sand", [Vector2(-6.5, 5.2), Vector2(9.5, 5.2)], 1.25))
	folk.append(_person("light", [Vector2(9.5, 4.9), Vector2(-6.5, 4.9)], 1.05))
	_puffs = _dust()
	ui = BodyTrialUi.new()
	ui.trial = self
	var layer := CanvasLayer.new()
	layer.layer = 50
	main.add_child(layer)
	layer.add_child(ui)


## what a live body asks the yard
func _wire(s: CaptainSprite, holder: Node3D) -> void:
	s.live.ground = yard.height
	s.live.near = func(p: Vector2, r: float) -> Array: return yard.near(p, r, holder.global_position.y)


func _person(look: String, path: Array, v: float) -> Dictionary:
	var n := Node3D.new()
	main.add_child(n)
	var s := CaptainSprite.new()
	n.add_child(s)
	s.camera = main.rig.camera
	s.ghost_on = false
	s.go_live(true, Wardrobe.LOOKS[look])
	_wire(s, n)
	var a: Vector2 = path[0]
	n.position = Vector3(TrialYard.AT.x + a.x, 0, TrialYard.AT.z + a.y)
	n.position.y = yard.height(n.position.x, n.position.z)
	return {"node": n, "cs": s, "path": path, "i": 1, "v": v, "vel": Vector2.ZERO, "cool": 0.0, "wait": 0.0}


# ------------------------------------------------------------------ buttons
func shove(v: float) -> void:
	# from the side he can be seen best from: across the picture
	var r: Vector3 = main.rig.camera.global_basis.x
	var d := Vector2(r.x, r.z).normalized() * (1.0 if randf() < 0.5 else -1.0)
	d = d.rotated(randf_range(-0.5, 0.5))
	cs.live.shove(d * v)
	if old_on and v > 3.0:
		old.play_once("slip")
	elif old_on:
		old.jolt(d)


func blast() -> void:
	var a := randf() * TAU
	var at: Vector3 = main.captain.global_position + Vector3(cos(a), 0, sin(a)) * 3.0
	at.y = yard.height(at.x, at.z)
	_puffs.global_position = at + Vector3(0, 0.2, 0)
	_puffs.restart()
	cs.live.blast(at, 8.5)
	for f in folk + crowd:
		f["cs"].live.blast(at, 7.0)


func wear(look: Array) -> void:
	cs.live.change(look)


func weather(k: String) -> void:
	wx = k
	var s = main.storm
	if s == null:
		return
	# what blew before is over at once, the new one is already here
	if s.on:
		s.stop()
		s.skip(30.0)
	if s.rain_node.on:
		s.rain_node.stop()
		s.rain_node.skip(60.0)
	match k:
		"sand":
			s.start(0, 60.0)
			s.skip(34.0)
		"rain":
			s.rain_node.start("rain")
			s.rain_node.skip(24.0)
		"gale":
			s.rain_node.start("pour")
			s.rain_node.skip(20.0)
	main.opts["blow"] = {"wind": "1.0", "gale": "1.25", "sand": "1.2", "rain": "0.5"}.get(k, "0.3")


func go(k: String) -> void:
	route = []
	route_v = 1.5
	var p := {
		"steps": [[-4.6, 1.2], [-0.6, 1.2], [0.6, 1.2], [4.6, 1.2]],
		"gap": [[6.93, 2.4], [6.93, -2.4], [6.93, 2.6]],
		"mud": [[-7.8, 7.6], [-3.0, 7.6]], "snow": [[-4.0, 7.8], [1.0, 7.8]], "ice": [[0.2, 7.6], [5.0, 7.6]], "water": [[4.3, 7.7], [9.0, 7.7]],
		"edge": [[-4.6, 1.2], [-0.5, 1.2], [-0.5, 3.4]], "crates": [[1.2, 3.5], [3.3, 3.5], [3.2, 4.4], [4.9, 4.2]]}
	var l: Array = p[k]
	# he starts beside it, so nobody waits for a walk
	var a := Vector3(TrialYard.AT.x + l[0][0], 0, TrialYard.AT.z + l[0][1])
	if Vector2(a.x - main.captain.position.x, a.z - main.captain.position.z).length() > 3.0:
		main.captain.position = Vector3(a.x, yard.height(a.x, a.z), a.z)
	for i in range(0, l.size()):
		route.append(Vector2(TrialYard.AT.x + l[i][0], TrialYard.AT.z + l[i][1]))


func set_crowd(n: int) -> void:
	for c in crowd:
		c["node"].queue_free()
	crowd = []
	var looks: Array = Wardrobe.LOOKS.keys()
	for i in n:
		# on the open sand round him, each between two places of their own
		var a := Vector2(-10.5 + fmod(i * 2.63, 6.0), -3.5 + fmod(i * 4.17, 9.5))
		var b := Vector2(-10.5 + fmod(i * 3.71 + 2.4, 6.0), -3.5 + fmod(i * 5.9 + 4.0, 9.5))
		var c := _person(looks[i % looks.size()], [a, b], 0.9 + 0.1 * (i % 6))
		c["cs"].live.plain = i >= 3
		crowd.append(c)


# ------------------------------------------------------------------ the captain's own walking, on the yard's rules
func walk(delta: float) -> void:
	var cap: Node3D = main.captain
	var b: LiveBody = cs.live
	_bump_t -= delta
	var v: Vector2 = main._stick
	var dir := Vector3.ZERO
	var want := 0.0
	if b.carried != Vector3.ZERO:
		cap.position += b.carried
		b.carried = Vector3.ZERO
	if v.length() > 0.12:
		route = []
		var r := Vector3(main.rig.camera.global_basis.x.x, 0, main.rig.camera.global_basis.x.z).normalized()
		var u := Vector3(-main.rig.camera.global_basis.z.x, 0, -main.rig.camera.global_basis.z.z).normalized()
		dir = (r * v.x + u * v.y).normalized()
		want = 4.4 if v.length() > 0.88 else 1.9 * minf(v.length() / 0.8, 1.0)
	elif not route.is_empty():
		var to: Vector2 = route[0] - Vector2(cap.position.x, cap.position.z)
		if to.length() < 0.15:
			route.pop_front()
		else:
			dir = Vector3(to.x, 0, to.y).normalized()
			want = route_v
	var kind := yard.patch(cap.position.x, cap.position.z)
	want *= {"mud": 0.55, "snow": 0.55, "water": 0.65, "ice": 0.8}.get(kind, 1.0)
	want *= (1.0 - 0.25 * b.load_k) * (1.0 - 0.3 * b.tired) * (0.6 if wound == &"leg" else 1.0)
	var head := b.wind.dot(dir) if want > 0.0 else 0.0
	want *= clampf(1.0 + head * 0.018, 0.5, 1.15)
	if b.dressing():
		want = minf(want, 1.2)
	if b.down:
		want = 0.0
	var tv := Vector2(dir.x, dir.z) * want
	vel = vel.move_toward(tv, delta * (2.2 if kind == "ice" else 9.0 if tv.length() > vel.length() else 12.0))
	if b.down and b._rag == null:
		vel = Vector2.ZERO
	var mv := vel + b.drift
	var np := cap.position + Vector3(mv.x, 0, mv.y) * delta
	# walls: pushed out of them; meeting one with speed rocks him
	for it in 2:
		for o in yard.near(Vector2(np.x, np.z), 0.27, cap.position.y):
			var q: Vector2 = o[0]
			var off := Vector2(np.x, np.z) - q
			var n := off.normalized() if off.length() > 0.001 else -Vector2(mv.x, mv.y).normalized()
			np.x = q.x + n.x * 0.272
			np.z = q.y + n.y * 0.272
			var hit := -mv.dot(n)
			if hit > 1.6 and _bump_t <= 0.0:
				_bump_t = 0.7
				b.struck(n * hit * (0.55 if hit < 3.0 else 0.75), signf(b._to_body(Vector3(-n.x, 0, -n.y)).x), minf(1.3, float(o[1])))
				vel -= n * vel.dot(n) * 1.3
				if old_on:
					old.jolt(n)
	if main._solid(np) and not main._solid(cap.position):
		np = cap.position
		vel = Vector2.ZERO
	for f in folk + crowd:
		if _meet_folk(np, f, delta):
			var d := Vector2(np.x - f["node"].position.x, np.z - f["node"].position.z)
			if d.length() < 0.46 and d.length() > 0.01:
				var k := d.normalized() * (0.46 - d.length())
				np += Vector3(k.x, 0, k.y)
	cap.position.x = np.x
	cap.position.z = np.z
	# up and down with the floor; off an edge he drops
	var gy := yard.height(np.x, np.z)
	if _air or cap.position.y - gy > 0.34:
		_air = true
		_vy -= 9.8 * delta
		cap.position.y += _vy * delta
		if cap.position.y <= gy:
			cap.position.y = gy
			b.land(-_vy)
			_air = false
			_vy = 0.0
	else:
		cap.position.y = move_toward(cap.position.y, gy, delta * (1.2 + 1.3 * vel.length()))
	if vel.length() > 0.15 and not b.down and not b.dressing():
		cs.facing = vel.normalized()
	elif dir != Vector3.ZERO and not b.down:
		cs.facing = Vector2(dir.x, dir.z)
	cap.facing = cs.facing
	_feel(b, delta)
	cs.health = wound if wound != &"" else (&"tired" if tired_on else &"")
	cs.load_up = false
	cs.drive(delta, vel.length() if not b.down else 0.0, 0)
	# whoever comes near gets a glance
	b.look_at = Vector3.INF
	var best := 3.2
	for f in folk:
		var e: float = f["node"].position.distance_to(cap.position)
		if e < best and e > 0.6:
			best = e
			b.look_at = f["node"].position + Vector3(0, 1.6, 0)
	_old(delta)


func _feel(b: LiveBody, delta: float) -> void:
	var to := {"wind": {"wind": 13.0, "gale": 22.0, "sand": 15.0, "rain": 4.0}.get(wx, 0.0), "sand": 1.0 if wx == "sand" else 0.0, "rain": {"rain": 0.7, "gale": 1.0}.get(wx, 0.0), "cold": 1.0 if wx == "cold" else 0.0}
	for k in to:
		ramp[k] = move_toward(ramp[k], to[k], delta * (9.0 if k == "wind" else 0.6))
	var kind := yard.patch(main.captain.position.x, main.captain.position.z)
	_weather_on(b)
	b.soft = {"snow": 0.34, "mud": 0.13, "water": 0.30}.get(kind, 0.0)
	b.slick = 0.85 if kind == "ice" else 0.0
	b.load_k = move_toward(b.load_k, 1.0 if load_on else 0.0, delta * 2.0)
	b.tired = move_toward(b.tired, 1.0 if tired_on else 0.0, delta * 0.8)
	b.hurt = {&"leg": {"leg.L": 1.0}, &"arm": {"arm.L": 1.0}, &"bleed": {"belly": 1.0}}.get(wound, {})


func _weather_on(b: LiveBody) -> void:
	b.wind = Vector3(1.0, 0, 0.35).normalized() * float(ramp["wind"])
	b.sand = ramp["sand"]
	b.rain = ramp["rain"]
	b.cold = ramp["cold"]


## CaptainSprite asks this for everyone it draws: what the ground does to them
func feel(s: CaptainSprite, delta: float, speed: float, stance: int) -> int:
	var p := s.global_position
	var kind := yard.patch(p.x, p.z) if absf(p.x - TrialYard.AT.x) < 14.0 and absf(p.z - TrialYard.AT.z) < 14.0 else ""
	if s.live == null and s != old:
		return _was_surface.feel(s, delta, speed, stance) if _was_surface != null else stance
	var deep: float = TrialYard.DEEP.get(kind, 0.0)
	var dip := move_toward(s.sink, deep, delta * 1.3)
	s.sink = dip
	s.water_sink = dip if kind == "water" or s.water_sink > 0.0 and dip > 0.02 and kind == "" else 0.0
	s.position.y = -dip
	s.ground = {"mud": &"mud", "snow": &"snow", "ice": &"ice", "water": &"wade"}.get(kind, &"")
	s.weather = {"wind": &"wind", "gale": &"wind", "sand": &"dust", "rain": &"rain", "cold": &"cold"}.get(wx, &"") if s == old else &""
	s.wear(delta, {"water": dip + 0.03 if kind == "water" else 0.0, "ground": {"mud": &"mud", "snow": &"snow"}.get(kind, &""), "sink": dip if kind in ["mud", "snow"] else 0.0, "speed": speed,
			"stance": stance, "temp": -5.0 if wx == "cold" else 24.0, "indoor": false, "wind": 2.0, "rain": float(ramp["rain"]), "snow": 0.0})
	return stance


func _old(delta: float) -> void:
	var p: Vector3 = main.captain.position + OLD_OFF
	var h := yard.height(p.x, p.z)
	# (he knows nothing of walls: inside a box he isn't drawn)
	var there: bool = old_on and h - main.captain.position.y < 0.6
	old.shown = there
	if not there:
		old.show_frame()
		return
	_old_at.position = Vector3(p.x, h, p.z)
	old.facing = cs.facing
	old.health = cs.health
	old.drive(delta, vel.length() if not cs.live.down else 0.0, 0)


func _meet_folk(np: Vector3, f: Dictionary, _delta: float) -> bool:
	var fb: LiveBody = f["cs"].live
	if fb.down:
		return false
	var hard := BodyWorld.meet(np, vel, cs.live if f["cool"] <= 0.0 else null, f["node"].position, f["vel"], fb if f["cool"] <= 0.0 else null)
	if hard > 0.5 and f["cool"] <= 0.0:
		f["cool"] = 0.8
		f["wait"] = 0.9
		vel *= 0.45
		fb.look_at = np + Vector3(0, 1.6, 0)
	return hard > 0.0


func _process(delta: float) -> void:
	if main == null:
		return
	for f in folk + crowd:
		_walk_folk(f, delta)


func _walk_folk(f: Dictionary, delta: float) -> void:
	var n: Node3D = f["node"]
	var s: CaptainSprite = f["cs"]
	var b := s.live
	f["cool"] = float(f["cool"]) - delta
	f["wait"] = float(f["wait"]) - delta
	n.position += b.carried
	b.carried = Vector3.ZERO
	var goal: Vector2 = f["path"][f["i"]]
	var to := Vector2(TrialYard.AT.x + goal.x - n.position.x, TrialYard.AT.z + goal.y - n.position.z)
	if to.length() < 0.3:
		f["i"] = (int(f["i"]) + 1) % f["path"].size()
	var want := Vector2.ZERO if b.down or float(f["wait"]) > 0.0 else to.normalized() * float(f["v"])
	# a little round each other, not far enough to miss everybody
	for o in folk + crowd:
		if o["node"] != n:
			var d := Vector2(n.position.x - o["node"].position.x, n.position.z - o["node"].position.z)
			if d.length() < 1.1 and d.length() > 0.01:
				want += Vector2(-d.y, d.x).normalized() * 0.5 * float(f["v"]) * (1.1 - d.length())
	f["vel"] = (f["vel"] as Vector2).move_toward(want, delta * 6.0)
	var v: Vector2 = f["vel"] + b.drift
	n.position.x += v.x * delta
	n.position.z += v.y * delta
	for o in yard.near(Vector2(n.position.x, n.position.z), 0.27, n.position.y):
		var off := Vector2(n.position.x, n.position.z) - (o[0] as Vector2)
		if off.length() > 0.001:
			n.position.x = (o[0] as Vector2).x + off.normalized().x * 0.272
			n.position.z = (o[0] as Vector2).y + off.normalized().y * 0.272
	n.position.y = move_toward(n.position.y, yard.height(n.position.x, n.position.z), delta * 3.0)
	if (f["vel"] as Vector2).length() > 0.2:
		s.facing = (f["vel"] as Vector2).normalized()
	_weather_on(b)
	if float(f["wait"]) <= 0.0:
		b.look_at = main.captain.position + Vector3(0, 1.6, 0) if n.position.distance_to(main.captain.position) < 2.6 else Vector3.INF
	s.drive(delta, (f["vel"] as Vector2).length() if not b.down else 0.0, 0)


func _dust() -> CPUParticles3D:
	var e := CPUParticles3D.new()
	e.emitting = false
	e.one_shot = true
	e.amount = 46
	e.lifetime = 0.9
	e.explosiveness = 0.95
	e.direction = Vector3.UP
	e.spread = 75.0
	e.initial_velocity_min = 2.0
	e.initial_velocity_max = 6.5
	e.gravity = Vector3(0, -8, 0)
	e.scale_amount_min = 0.5
	e.scale_amount_max = 1.6
	var q := QuadMesh.new()
	q.size = Vector2(0.10, 0.10)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_color = Color(0.86, 0.68, 0.45)
	q.material = m
	e.mesh = q
	main.add_child(e)
	return e
