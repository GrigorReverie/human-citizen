class_name Wake
extends Node3D
## What a hull leaves on the water: the wake behind it and the rings round it while it bobs (pixel/fx/wake.gdshader). For a
## rover that swims, a boat, a barge: start(main, length, beam), then step(...) every frame. Two draws while there is
## anything to see, none when not.

const LIFE := 6.5                     # s until the last of it is gone
const STEP := 0.55                    # m between two cuts of it
const MOST := 44

var main
var half := Vector2(3.5, 2.0)         # half the hull's length and width
var _cuts: Array = []                 # newest last: [x, z, side x, side z, born, how hard, metres along, then water 0..1 and height: left, right close by, left, right further out]
var _im := ImmediateMesh.new()
var _tail: MeshInstance3D
var _ring: MeshInstance3D
var _mt := ShaderMaterial.new()
var _mr := ShaderMaterial.new()
var _t := 0.0
var _run := 0.0
var _stir := 0.0
var _lit := false


func start(m, length: float, beam: float) -> void:
	main = m
	half = Vector2(length, beam) * 0.5
	top_level = true
	global_transform = Transform3D.IDENTITY
	for mt in [_mt, _mr]:
		mt.shader = preload("res://pixel/fx/wake.gdshader")
	_mr.set_shader_parameter("rings", 1.0)
	_mr.set_shader_parameter("half_hull", half)
	_tail = _mesh(_im, _mt)
	var q := ArrayMesh.new()
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	var e := half + Vector2(3.4, 3.4)
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-e.x, 0, -e.y), Vector3(e.x, 0, -e.y), Vector3(e.x, 0, e.y), Vector3(-e.x, 0, e.y)])
	a[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(-e.x, -e.y), Vector2(e.x, -e.y), e, Vector2(-e.x, e.y)])
	a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	q.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	_ring = _mesh(q, _mr)


func _mesh(m: Mesh, mt: ShaderMaterial) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mt
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 8.0
	mi.visible = false
	mi.top_level = true
	add_child(mi)
	return mi


func _light(on: bool) -> void:
	if on == _lit or main == null or not is_instance_valid(main):
		return
	_lit = on
	for m in [_mt, _mr]:
		if on:
			main._pieces_mats.append(m)
		else:
			main._pieces_mats.erase(m)


func _exit_tree() -> void:
	_light(false)


func shown() -> int:
	return _cuts.size()


## at = her middle on the water, heading, v = how fast she goes through the water (m/s), hard = how white she makes it 0..1,
## stir = how much she bobs 0..1, flow = the current, in_water = false: she is out of it, what is left just fades
func step(delta: float, at: Vector3, heading: float, v: float, hard: float, stir: float, flow: Vector2, in_water: bool) -> void:
	_t += delta
	while not _cuts.is_empty() and _t - float(_cuts[0][4]) > LIFE:
		_cuts.pop_front()
	_stir = move_toward(_stir, clampf(stir, 0.0, 1.0) if in_water else 0.0, delta * 0.8)
	_ring.visible = _stir > 0.02
	if _ring.visible:
		_ring.global_transform = Transform3D(Basis(Vector3.UP, heading), at + Vector3(0, 0.04, 0))
		_mr.set_shader_parameter("stir", _stir)
	for c in _cuts:                      # it goes down the river with the water
		c[0] += flow.x * delta
		c[1] += flow.y * delta
	if in_water and absf(v) > 0.35:
		var f := Vector2(cos(heading), -sin(heading)) * signf(v)
		# (the arms leave her at the shoulder of her bow, and open from there)
		var p := Vector2(at.x, at.z) + f * half.x * 0.45
		var far := p.distance_to(Vector2(_cuts[-1][0], _cuts[-1][1])) if not _cuts.is_empty() else INF
		if far > STEP:
			if far > 6.0:
				_cuts.clear()
			else:
				_run += far
			var h := clampf(hard, 0.0, 1.0)
			var cut := [p.x, p.y, -f.y, f.x, _t, h, _run]
			for w in [half.y + 0.5, half.y + 3.5]:        # (asked once, when it is made: asking costs)
				for s in [-1.0, 1.0]:
					var q: Vector2 = p + Vector2(-f.y, f.x) * (w * s)
					cut.append(_on_water(q.x, q.y))
					cut.append(at.y if main == null else clampf(main.ground.height_at(q.x, q.y), at.y - 1.0, at.y + 1.0))
			_cuts.append(cut)
			if _cuts.size() > MOST:
				_cuts.pop_front()
	_draw()
	_light(_tail.visible or _ring.visible)


func _draw() -> void:
	_im.clear_surfaces()
	_tail.visible = _cuts.size() > 1
	if not _tail.visible:
		return
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for c in _cuts:
		var age: float = clampf((_t - float(c[4])) / LIFE, 0.0, 1.0)
		var hm: float = half.y * 0.96 + (1.0 - exp(-age * 2.2)) * (1.6 + 2.2 * float(c[5]))
		var w := hm + 0.5
		for k in 2:
			var s := k * 2.0 - 1.0
			var x: float = c[0] + c[2] * w * s
			var z: float = c[1] + c[3] * w * s
			var far := clampf((w - half.y - 0.5) / 3.0, 0.0, 1.0)
			_im.surface_set_color(Color(age, c[5], clampf(half.y * 0.8 / hm, 0.0, 1.0), lerpf(c[7 + k * 2], c[11 + k * 2], far)))
			_im.surface_set_uv(Vector2(s, c[6]))
			_im.surface_set_uv2(Vector2(w * s, hm))
			_im.surface_add_vertex(Vector3(x, lerpf(c[8 + k * 2], c[12 + k * 2], far) + 0.05, z))
	_im.surface_end()


## none of it climbs the bank
func _on_water(x: float, z: float) -> float:
	if main == null:
		return 1.0
	return smoothstep(0.02, 0.16, main.ground.kinds_at(x, z).g * 2.0)
