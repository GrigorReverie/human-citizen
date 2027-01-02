class_name V3Snow
extends Node
## Deep snow and the cold air over it (12-31, Grigor: "there should be snow up to at least the waist in some places. Some
## places maybe just to the ankle" and "cold feeling"). The numbers and the logic are Version 2's: they sink to 0.92 of the
## depth, wade slower the deeper it is, dig a way that stays, and it is easier to walk where somebody has been.
## A child of V3Surface, which asks it for everybody it looks after (captain, squad, townsfolk, raiders). What is where:
## how deep = Planet.snow_depth; the ways = TrailMap.wade; the look = pixel/snow_ground.gdshaderinc and shaders/sprite.gdshader.
## Here: the pace, who stands in it now, where it is trodden flat (ships, camps), what flies up, breath in the cold.
## Link snow=0: none of it (the white ground as it was).

const LEG_IN := 0.92              # share of the depth a body sinks
const WADE_IN := 0.33             # metres from which the legs have to be lifted out (the high-stepping walk)
const RUN_MAX := 0.24             # nobody runs in more
const BREATH := 5.0               # colder than this (C) breath shows
const PUFFS := 24

var main
var surf
var on := true
var _feet: Array = []             # [distance to him, x, z, half width] this frame
var _pack_t := 0.0
var _packed: Array[Vector3] = []
var _flakes: CPUParticles3D
var _mm: MultiMeshInstance3D
var _puffs: Array = []            # [place, way it drifts, born, life, size]
var _next := {}                   # who -> when they breathe out next
var _now := 0.0


func setup(m, s) -> void:
	main = m
	surf = s
	name = "Snow"
	on = String(m.opts.get("snow", "1")) != "0" and m.ground.planet != null
	if not on:
		return
	m.trail.snow_at = depth_xz
	_flakes = s._bits(Color(0.80, 0.87, 0.97), 28, 0.6)
	_flakes.gravity = Vector3(0, -4.0, 0)


## metres of snow at a spot of open ground
func depth_xz(x: float, z: float) -> float:
	return main.ground.planet.snow_depth(x, z) if on else 0.0


## he is in the snow land (on foot, or flying over it)
func land_here() -> bool:
	if not on or main.ground.planet == null:
		return false
	var p: Vector3 = main.rig.target.global_position if main.rig != null and main.rig.target != null else main.captain.global_position
	return main.ground.planet_w(p.x, p.z) > 0.0 and main.ground.planet.snow_at(p.x, p.z) > 0.5


func depth(p: Vector3) -> float:
	if not on or main.ground.planet_w(p.x, p.z) <= 0.0:
		return 0.0
	return main.ground.planet.snow_depth(p.x, p.z)


## Version 2's curve, eased: at the ankle nothing, at the hips well under half; a way somebody made gives most of it back
func pace(p: Vector3) -> float:
	var d := depth(p)
	if d < 0.12:
		return 1.0
	var to := Vector2(p.x, p.z)
	if main.cs != null and to.distance_to(Vector2(main.captain.global_position.x, main.captain.global_position.z)) < 0.5:
		to += main.cs.facing.normalized() * 0.75           # (what lies before him, not the hole he stands in)
	d *= 1.0 - 0.72 * main.trail.way_at(to)
	return lerpf(1.0, 0.36, smoothstep(0.08, 1.0, d))


func run_ok(p: Vector3) -> bool:
	return depth(p) < RUN_MAX


## somebody (V3Surface.feel has worked out how deep) stands in it: his way, his place for the ground, what he kicks up
func wade(cs: CaptainSprite, s: Dictionary, p: Vector3, d: float, dip: float, speed: float, dt: float) -> void:
	main.trail.wade(cs.get_instance_id(), Vector2(p.x, p.z), d if dip > 0.04 else 0.0)
	var r := TrailMap.way_r(d) if d > TrailMap.PRINT_MAX else 0.0
	cs.snow_in = Vector3(d, dip, r) if d > TrailMap.PRINT_MAX and dip > 0.02 else Vector3(0.0, dip, 0.0)
	if speed > 0.15 and d > TrailMap.PRINT_MAX:
		s["kick"] = float(s.get("kick", 0.0)) + speed * dt
		if float(s["kick"]) > 0.5 and surf._close(p):
			s["kick"] = 0.0
			surf.puff(_flakes, p + Vector3(cs.facing.x, 0.0, cs.facing.y).normalized() * 0.25, 2 if d < 0.5 else 5)


func stand(p: Vector3, r: float) -> void:
	var c: Vector3 = main.rig.target.global_position if main.rig != null and main.rig.target != null else main.captain.global_position
	_feet.append([Vector2(p.x - c.x, p.z - c.z).length(), p.x, p.z, r])


func _process(delta: float) -> void:
	if not on or main == null or main.rig == null or main.ground.planet == null:
		return
	_now += delta
	_tell_feet()
	_pack_t -= delta
	if _pack_t <= 0.0:
		_pack_t = 0.5
		_find_packed()
		if not SnowDress.waiting.is_empty() and main.pieces.art_here("snow"):
			main.scatter.finish()
			for k in SnowDress.waiting:
				main.pieces.drop_chunk(k)
			SnowDress.waiting.clear()
	_flakes_off(delta)
	_breathe()


var _was := 0
func _tell_feet() -> void:
	for id in surf.st:
		var cs = instance_from_id(id)
		if cs != null and cs.snow_in.z > 0.0 and cs.is_visible_in_tree():
			stand(cs.global_position, cs.snow_in.z)
	if _feet.is_empty() and _was == 0:
		return
	_feet.sort_custom(func(a, b): return a[0] < b[0])
	var a := PackedVector4Array()
	for i in mini(8, _feet.size()):
		a.append(Vector4(_feet[i][1], _feet[i][2], _feet[i][3], 0.0))
	_was = a.size()
	a.resize(8)
	main.ground.mat.set_shader_parameter("snow_feet", a)
	main.ground.mat.set_shader_parameter("snow_feet_n", _was)
	_feet.clear()


## her engines blow it away where a ship lands, and a camp is trodden flat, so nobody stands a metre below his own door
func _find_packed() -> void:
	var l: Array[Vector3] = []
	var c: Vector3 = main.rig.target.global_position
	if main.ground.planet_w(c.x, c.z) > 0.0:
		if main.landed():
			var sa: Vector3 = main._ship_at
			l.append(Vector3(sa.x, sa.z, _reach(main.sk)))
		if main.fleet != null:
			for e in main.fleet.others:
				l.append(Vector3(e["at"].x, e["at"].z, _reach(e["kind"])))
		var cp = main.play.get("camp") if main.play != null else null
		if cp != null and cp.has_method("spots"):
			for q in cp.spots():
				l.append(Vector3(q.x, q.y, 9.0))
		if main.play != null and main.play.body != null and not main.play.body.camp.is_empty():
			var q2: Vector3 = main.play.body._camp_pos()
			l.append(Vector3(q2.x, q2.z, 5.0))
		var rv = main.get("rover")
		if rv != null and main._rover_hold == null and absf(rv.speed) < 0.2:            # (she packs a place where she stands)
			l.append(Vector3(rv.global_position.x, rv.global_position.z, 2.6))
	l = l.slice(0, 8)
	if l == _packed:
		return
	_packed = l
	main.ground.planet.packed = l
	var a := PackedVector4Array()
	for q in l:
		a.append(Vector4(q.x, q.y, q.z, 0.0))
	a.resize(8)
	main.ground.mat.set_shader_parameter("snow_packed", a)
	main.ground.mat.set_shader_parameter("snow_packed_n", l.size())


func _reach(kind) -> float:
	return 26.0 if kind != null and kind.id == "brask" else 11.0


func shift(_d: Vector2) -> void:
	_pack_t = 0.0
	for q in _puffs:
		q[2] = -100.0


func _flakes_off(delta: float) -> void:
	if _flakes.visible:
		var off: float = float(_flakes.get_meta("off", 0.0)) - delta
		_flakes.set_meta("off", off)
		if off <= 0.0:
			_flakes.emitting = false
		if off < -_flakes.lifetime - 0.1:
			_flakes.visible = false


# ------------------------------------------------------------------ breath
## small soft clouds from the mouth, every few seconds, quicker after a run
func _breathe() -> void:
	var air: float = surf._air()
	if air < BREATH and main.rig.camera.size < 60.0:
		for id in surf.st:
			var cs = instance_from_id(id)
			if cs == null or not cs.is_visible_in_tree() or cs.indoor or V3Surface.sealed(cs) or not surf._close(cs.global_position):
				continue
			if _now < float(_next.get(id, 0.0)):
				continue
			if bool(surf.st[id].get("room", false)):
				continue
			_next[id] = _now + randf_range(2.6, 3.6) * (0.55 if String(cs.move).begins_with("run") else 1.0)
			var f := Vector3(cs.facing.x, 0.0, cs.facing.y).normalized()
			var up := 1.60 - (0.75 if String(cs.move).begins_with("crouch") or String(cs.move).begins_with("kneel") else 0.0)
			for k in 2:
				_puffs.append([cs.global_position + Vector3(0, up, 0) + f * (0.16 + 0.10 * k), f * (0.32 - 0.1 * k) + Vector3(0.10, 0.10, 0.06), _now + 0.18 * k, 1.5 + 0.3 * k, 0.09 + 0.03 * k])
	while _puffs.size() > PUFFS:
		_puffs.pop_front()
	_puffs = _puffs.filter(func(q): return _now - float(q[2]) < float(q[3]))
	if _puffs.is_empty():
		if _mm != null:
			_mm.visible = false
		return
	if _mm == null:
		_make_breath()
	_mm.visible = true
	var mm := _mm.multimesh
	mm.visible_instance_count = _puffs.size()
	for i in _puffs.size():
		var q: Array = _puffs[i]
		var t := (_now - float(q[2])) / float(q[3])
		if t < 0.0:
			mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), q[0]))
			continue
		var at: Vector3 = q[0] + (q[1] as Vector3) * float(q[3]) * (1.0 - pow(1.0 - t, 2.0)) * 0.7
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * float(q[4]) * (0.7 + 2.0 * sqrt(t))), at))
		mm.set_instance_custom_data(i, Color(t, float(i % 7) / 7.0, 0, 0))


func _make_breath() -> void:
	_mm = MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	mm.mesh = q
	mm.instance_count = PUFFS
	_mm.multimesh = mm
	var m := ShaderMaterial.new()
	m.shader = load("res://pixel/fx/breath.gdshader")
	m.render_priority = 100
	_mm.material_override = m
	_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mm.extra_cull_margin = 16384.0
	add_child(_mm)
