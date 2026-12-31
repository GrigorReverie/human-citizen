class_name V3CaveLife
extends Node
## What lives in Lowhollow (cave round 9, 12-29). Small and cheap, all of it a few art pixels, drawn as one mesh:
##   crickets   pale cave crickets on the floor. They sit in the dark and scatter from his light and his boots
##   eyes       now and then a pair of eyes at the edge of what he can see, deeper in. They blink, and are gone when
##              he comes nearer or turns the torch on them. Nothing ever comes of it
##   drips      water off the roof at a few steady places: a falling glint and a ring where it lands
## and the daylight: seen from inside, the way out is a pale glow at the end of the tunnel (by day)

const HOMES := [[2.0, 13.5], [-2.6, 15.0], [6.0, 16.4], [-9.5, 27.2], [-13.6, 27.9], [3.2, 33.6], [6.4, 34.0], [13.8, 26.0], [16.2, 42.6], [-15.0, 19.3]]
const PER := 3
const DRIPS := [[3.4, 17.6, 3.1], [-6.4, 13.7 + 2.0, 4.3], [6.2, 13.2, 2.6], [-10.4, 30.4, 5.2], [5.0, 35.2, 3.7], [15.2, 41.0, 2.9], [-8.9, 42.0, 4.7]]
const FALL_S := 0.75
const BUG := Color(0.80, 0.76, 0.66)

var main: Node3D
var cave: Node
var bugs: Array = []                 # {p, h, v, wait}
var eye := {}                        # {p, t, life, gone}
var eyes_seen := 0
var _eye_in := 40.0
var _clock := 0.0
var _t := 0.0
var _n: MeshInstance3D
var _mesh: ImmediateMesh
var _rng := RandomNumberGenerator.new()


func setup(m: Node3D, c: Node) -> void:
	main = m
	cave = c
	name = "Life"
	new_site()


## the crickets' homes and the drips of the cave he is at (a generated one's plan has its own)
var _drips: Array = DRIPS

func new_site() -> void:
	_rng.seed = 2209
	bugs.clear()
	eye = {}
	_drips = cave.spec().get("drips", DRIPS)
	for h in cave.spec().get("homes", HOMES):
		for i in PER:
			bugs.append({"p": Vector2(h[0], h[1]) + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(0.2, 1.0),
				"h": Vector2(h[0], h[1]), "a": _rng.randf() * TAU, "run": 0.0, "wait": _rng.randf_range(0.5, 5.0)})


func _open(l: Vector2) -> bool:
	var w := V3Cave.pt(l.x, l.y)
	return main.scatter.over_cave(w.x, w.y) and (not main.scatter.below or main.scatter.cave_walkable(w.x, w.y))


func _in_beam(l: Vector2, c: Vector2, far: float) -> bool:
	var d := l - c
	var f: Vector2 = main.captain.facing
	return cave.marks.torch_lit() and d.length() < far and d.normalized().dot(Vector2(f.x, -f.y).normalized()) > 0.8


const EYE_ON := 0.45            # the faint light round him with the torch on ...
const EYE_OFF := 1.0           # ... and once his eyes are used to the dark (about 3 s)
var _eye := EYE_ON

func _process(delta: float) -> void:
	if main != null and cave != null and cave.marks != null:
		var lit_now: bool = cave.marks.torch_lit()
		_eye = move_toward(_eye, EYE_ON if lit_now else EYE_OFF, delta * (0.5 if lit_now else 0.18))
	if main == null or cave.spec().is_empty():
		return
	if not cave.inside:
		if _n != null and _n.visible:
			_n.visible = false
		eye = {}
		return
	if _n == null:
		_make()
	_n.visible = true
	delta = minf(delta, 0.1)
	_clock += delta
	_t += delta
	if _t < 0.033:
		return
	var dt := _t
	_t = 0.0
	var c := V3Cave.local(cave._cap())
	for b in bugs:
		if (b["p"] as Vector2).distance_to(c) < 22.0:
			_bug(b, dt, c)
	_eyes(dt, c)
	_draw(c)


func _bug(b: Dictionary, dt: float, c: Vector2) -> void:
	var p: Vector2 = b["p"]
	if b["run"] <= 0.0:
		b["wait"] -= dt
		if p.distance_to(c) < 1.8 or (_in_beam(p, c, 7.0) and _rng.randf() < dt * 1.6):
			b["a"] = (p - c).angle() + _rng.randf_range(-0.7, 0.7)
			b["run"] = _rng.randf_range(0.35, 0.8)
			b["v"] = 3.2
		elif b["wait"] <= 0.0:
			# a few slow steps, back toward home when it has strayed
			b["a"] = ((b["h"] as Vector2) - p).angle() + _rng.randf_range(-1.0, 1.0) if p.distance_to(b["h"]) > 1.4 else _rng.randf() * TAU
			b["run"] = _rng.randf_range(0.2, 0.7)
			b["v"] = 0.5
			b["wait"] = _rng.randf_range(1.5, 7.0)
		return
	b["run"] -= dt
	var q := p + Vector2.from_angle(b["a"]) * float(b["v"]) * dt
	if _open(q):
		b["p"] = q
	else:
		b["a"] += 1.9


func _eyes(dt: float, c: Vector2) -> void:
	if eye.is_empty():
		_eye_in -= dt
		if _eye_in <= 0.0:
			_eye_in = 4.0                     # no good place just now: look again soon
			for i in 6:
				var l := c + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(8.0, 13.0)
				var w := V3Cave.pt(l.x, l.y)
				if l.y > 9.0 and _open(l) and not _in_beam(l, c, 16.0) and cave.dark.sees(cave._cap(), w):
					eye = {"p": l, "t": 0.0, "life": _rng.randf_range(5.0, 11.0), "blink": _rng.randf_range(1.0, 2.5)}
					eyes_seen += 1
					_eye_in = _rng.randf_range(70.0, 160.0)
					break
		return
	eye["t"] += dt
	if eye["t"] > eye["life"] or c.distance_to(eye["p"]) < 5.5 or _in_beam(eye["p"], c, 16.0):
		eye = {}


# ------------------------------------------------------------------ drawing
func _make() -> void:
	_mesh = ImmediateMesh.new()
	_n = MeshInstance3D.new()
	_n.name = "CaveLife"
	_n.mesh = _mesh
	var m := ShaderMaterial.new()
	m.shader = load("res://pixel/fx/cave_life.gdshader")
	m.set_shader_parameter("lift", 0.35)
	m.render_priority = 104
	_n.material_override = m
	_n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_n.extra_cull_margin = 200.0
	main.add_child(_n)


## a small upright quad facing the camera
func _dot(at: Vector3, w: float, h: float, c: Color) -> void:
	var r: Vector3 = main.rig.camera.global_basis.x * w * 0.5
	var u := Vector3.UP * h
	_mesh.surface_set_color(c)
	for v in [at - r, at + r, at + r + u, at - r, at + r + u, at - r + u]:
		_mesh.surface_add_vertex(v)


func _draw(c: Vector2) -> void:
	_mesh.clear_surfaces()
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	_dot(Vector3(0, -90, 0), 0.0, 0.0, Color(0, 0, 0, 0))
	var lit: bool = cave.marks.torch_lit()
	for b in bugs:
		var p: Vector2 = b["p"]
		var d := p.distance_to(c)
		if d > 16.0:
			continue
		var k := 0.10
		if lit:
			k = 0.55 if _in_beam(p, c, 10.0) else (0.40 if d < 3.5 else 0.12)
		var w := V3Cave.pt(p.x, p.y)
		var hop: float = absf(sin(float(b["run"]) * 14.0)) * 0.16 if b["run"] > 0.0 and b["v"] > 1.0 else 0.0
		var at: Vector3 = cave._y(w, 0.03 + hop)
		_dot(at, 0.13, 0.07, Color(BUG.r, BUG.g, BUG.b, k))
		var f := Vector2.from_angle(b["a"])
		_dot(at + Vector3(f.x, 0.0, -f.y) * 0.09 + Vector3(0, 0.05, 0), 0.05, 0.05, Color(BUG.r, BUG.g, BUG.b, k * 0.8))
	if not eye.is_empty():
		var t: float = eye["t"]
		var k := smoothstep(0.0, 0.5, t) * (1.0 - smoothstep(float(eye["life"]) - 0.4, float(eye["life"]), t))
		if fmod(t, float(eye["blink"])) < 0.13:
			k = 0.0
		var w := V3Cave.pt(eye["p"].x, eye["p"].y)
		var at: Vector3 = cave._y(w, 0.42)
		var r: Vector3 = main.rig.camera.global_basis.x * 0.11
		for s in [-1.0, 1.0]:
			_dot(at + r * s, 0.07, 0.06, Color(0.75, 1.0, 0.62, k * 0.9))
	for dr in _drips:
		var l := Vector2(dr[0], dr[1])
		if l.distance_to(c) > 16.0:
			continue
		var t := fmod(_clock + float(dr[2]) * 1.7, float(dr[2]))
		var w := V3Cave.pt(l.x, l.y)
		if t < FALL_S:
			var h := 3.4 * (1.0 - (t / FALL_S) * (t / FALL_S))
			_dot(cave._y(w, h), 0.05, 0.22, Color(0.55, 0.75, 0.85, 0.5))
		elif t < FALL_S + 0.5:
			var q := (t - FALL_S) / 0.5
			var g: Vector3 = cave._y(w, 0.05)
			for j in 8:
				var a := TAU * j / 8.0
				_dot(g + Vector3(cos(a), 0, sin(a)) * (0.08 + 0.4 * q), 0.07, 0.04, Color(0.5, 0.72, 0.85, 0.5 * (1.0 - q)))
	_mesh.surface_end()


## daylight falling in at the mouth: how he finds the way out
func lamps() -> Array:
	var c: Vector3 = main.captain.global_position
	var m := V3Cave.pt(0.9, 5.2)
	if not cave.inside:
		return []
	# 12-30 (Grigor on his phone at night: "I don't see anything inside the cave"): his eyes get used to the dark. The
	# ground and rock right round him never sink into black, and with the torch off they come up a little more. (More at
	# night: the picture's night colours darken the cave too, and under the rock the hour should make little difference)
	var out := [[Vector3(c.x, c.y + 2.6, c.z), Color(0.68, 0.76, 0.92) * _eye * (1.0 + 1.2 * float(main.night)), 7.5, -0.001, true]]
	if Vector2(c.x, c.z).distance_to(m) > 30.0:
		return out
	var day: float = clampf(1.0 - float(main.night), 0.0, 1.0)
	var col := Color(0.80, 0.90, 1.0) * lerpf(0.10, 1.15, day)
	out.append([Vector3(m.x, cave._floor(m.x, m.y) + 1.8, m.y), col, 8.5, -0.001, true])
	return out
