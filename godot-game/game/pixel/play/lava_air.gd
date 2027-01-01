class_name LavaAir
extends Node3D
## What the lava near him does to the air and to what stands by it (01-01, Grigor: "The lava should be glowing. I want more
## heat to distortion to come where it is there"): the heat that makes the picture swim (fx/lava_air.gdshader), embers and
## thin smoke that rise from it, and lamps lying in it, so people, rocks and the rover are lit from its side.
## All of it reads one small map of the land round the view, filled a square at a time and only while lava is near
## (V3Lava.near): how hot the air is, how high the ground lies, where the melt stands open.
const CELL := 2.0                # metres
const N := 128                   # cells a side: 256 m, goes evenly into the planet's jumps
const SQ := 8                    # cells a side of a square
const T := N / SQ
const FAR := 9.0                 # metres beside a wide one where its air is cool again
const WIDEST := 190.0            # metres of picture height from which nothing of it shows

var main: Node3D
var lava: V3Lava
var _data := PackedFloat32Array()
var _img: Image
var _tex: ImageTexture
var _key := PackedInt32Array()           # which square of the land each part of the map holds
var _open := {}                          # part of the map -> [points on open lava, middle, how much of it, wide?]
var _pass: MeshInstance3D
var _mat: ShaderMaterial
var _embers: CPUParticles3D
var _smoke: CPUParticles3D
var _spit: CPUParticles3D
var _singe: CPUParticles3D
var _burns := {}                         # who burns -> [where, until]
var _clock := 0.0
var _t := 0.0
var _might := 0.0
var _jumps := -1
var _lamps := []
var _nearest := Vector3.INF               # the open lava closest to him, and where the lamp there is by now
var _close := Vector3.INF
var _beside: Lamp
var _order := []


func setup(m: Node3D, l: V3Lava) -> void:
	main = m
	lava = l
	_data.resize(N * N * 4)
	_key.resize(T * T)
	_key.fill(-1)
	for j in range(-T / 2, T / 2):
		for i in range(-T / 2, T / 2):
			_order.append(Vector2i(i, j))
	_order.sort_custom(func(a: Vector2i, b: Vector2i): return a.length_squared() < b.length_squared())


func _build() -> void:
	_img = Image.create_from_data(N, N, false, Image.FORMAT_RGBAF, _data.to_byte_array())
	_img.convert(Image.FORMAT_RGBAH)
	_tex = ImageTexture.create_from_image(_img)
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://pixel/fx/lava_air.gdshader")
	_mat.render_priority = -20                     # before every other see-through thing: they stay sharp
	_mat.set_shader_parameter("field", _tex)
	_mat.set_shader_parameter("across", CELL * N)
	_pass = MeshInstance3D.new()
	_pass.mesh = q
	_pass.material_override = _mat
	_pass.extra_cull_margin = 16000.0
	_pass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	main.rig.camera.add_child(_pass)
	_pass.position = Vector3(0, 0, -20)
	_embers = _rising(110, 2.8, Color(1.0, 0.93, 0.55), Color(1.0, 0.48, 0.10), Color(0.62, 0.08, 0.03, 0.0))
	_embers.gravity = Vector3(0.9, 0.30, -0.6)
	_embers.initial_velocity_min = 0.7
	_embers.initial_velocity_max = 2.6
	_embers.spread = 28.0
	_embers.damping_min = 0.1
	_embers.damping_max = 0.5
	var dot := StandardMaterial3D.new()
	dot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dot.vertex_color_use_as_albedo = true
	dot.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dot.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	dot.render_priority = 97
	(_embers.mesh as QuadMesh).material = dot
	_smoke = _rising(16, 6.5, Color(0.50, 0.26, 0.17, 0.0), Color(0.36, 0.30, 0.29, 0.32), Color(0.46, 0.42, 0.42, 0.0))
	_smoke.gravity = Vector3(0.30, 0.10, -0.22)
	_smoke.initial_velocity_min = 0.8
	_smoke.initial_velocity_max = 1.7
	_smoke.spread = 12.0
	_smoke.angle_max = 360.0
	_smoke.scale_amount_min = 0.7
	_smoke.scale_amount_max = 1.5
	var c := Curve.new()
	c.add_point(Vector2(0.0, 0.35))
	c.add_point(Vector2(1.0, 1.0))
	_smoke.scale_amount_curve = c
	var wisp := dot.duplicate() as StandardMaterial3D
	wisp.albedo_texture = SightsAir._cloud()
	wisp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	wisp.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	wisp.billboard_keep_scale = true
	wisp.render_priority = 96
	(_smoke.mesh as QuadMesh).material = wisp
	(_smoke.mesh as QuadMesh).size = Vector2.ONE * 4.2
	# what flies up where a boot or a tyre stands in it
	_spit = _rising(26, 0.7, Color(1.0, 0.95, 0.6), Color(1.0, 0.5, 0.1), Color(0.7, 0.1, 0.03, 0.0))
	_spit.gravity = Vector3(0.0, -6.0, 0.0)
	_spit.initial_velocity_min = 1.0
	_spit.initial_velocity_max = 3.0
	_spit.spread = 55.0
	(_spit.mesh as QuadMesh).material = dot
	(_spit.mesh as QuadMesh).size = Vector2.ONE * 0.06
	_beside = Lamp.new()
	_beside.name = "LavaLight"
	_beside.color = Color(1.0, 0.40, 0.12)
	_beside.reach = 13.0
	_beside.cone_deg = 180.0
	_beside.shadows = false
	_beside.on = false
	add_child(_beside)
	_singe = _rising(14, 1.5, Color(0.42, 0.36, 0.34, 0.0), Color(0.30, 0.27, 0.27, 0.50), Color(0.45, 0.42, 0.42, 0.0))
	_singe.gravity = Vector3(0.4, 0.3, -0.3)
	_singe.initial_velocity_min = 0.6
	_singe.initial_velocity_max = 1.4
	_singe.angle_max = 360.0
	_singe.scale_amount_curve = c
	(_singe.mesh as QuadMesh).material = wisp
	(_singe.mesh as QuadMesh).size = Vector2.ONE * 0.9


func _rising(n: int, life: float, a: Color, b: Color, c: Color) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = n
	p.lifetime = life
	p.lifetime_randomness = 0.5
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS
	p.direction = Vector3.UP
	p.mesh = QuadMesh.new()
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.emitting = false
	p.visibility_aabb = AABB(Vector3.ONE * -150.0, Vector3.ONE * 300.0)
	var g := Gradient.new()
	g.set_color(0, a)
	g.add_point(0.25, b)
	g.set_color(g.get_point_count() - 1, c)
	p.color_ramp = g
	add_child(p)
	return p


func _process(delta: float) -> void:
	if main == null or lava == null or main.rig.target == null:
		return
	var view: float = main.rig.camera.size
	var on: bool = lava.near and view < WIDEST and not main.aloft.on
	_might = move_toward(_might, 1.0 if on else 0.0, delta * 1.5)
	if not on and _might <= 0.0:
		if _pass != null and _pass.visible:
			_pass.visible = false
			_embers.emitting = false
			_smoke.emitting = false
			_lamps = []
			_nearest = Vector3.INF
			_close = Vector3.INF
			_beside.on = false
		return
	if _pass == null:
		_build()
	_pass.visible = true
	_clock = fmod(_clock + delta, 628.318)
	var f: Vector3 = main.rig.target.global_position
	if on:
		_fill(f, view)
	var h: Vector3 = main.captain.global_position if main.captain.visible else f
	_mat.set_shader_parameter("him", h)
	_mat.set_shader_parameter("pin", (Vector2(f.x, f.z) / 256.0).round() * 256.0)
	_mat.set_shader_parameter("clock", _clock)
	_mat.set_shader_parameter("night", main.night)
	_mat.set_shader_parameter("might", _might * (1.0 - smoothstep(WIDEST * 0.6, WIDEST, view)))
	_smoke.color = Color(1, 1, 1, lerpf(0.9, 0.55, main.night) * smoothstep(8.0, 40.0, view))
	_burning(f)
	_close = _nearest if _close == Vector3.INF or _nearest == Vector3.INF or _close.distance_to(_nearest) > 12.0 else _close.lerp(_nearest, 1.0 - exp(-delta * 5.0))
	# the lava right beside him lights him, his people and the rover from below (MovingLights: everybody is lit by those)
	_beside.on = _close != Vector3.INF
	if _beside.on:
		_beside.global_position = _close + Vector3(0, 0.7, 0)
		_beside.power = (1.0 - smoothstep(4.0, 15.0, f.distance_to(_close))) * _might * (0.94 + 0.06 * sin(_clock * 2.9)) * lerpf(0.45, 2.4, main.night)
	_t -= delta
	if _t <= 0.0 or _jumps != main.jumps:
		if _jumps != main.jumps:
			_jumps = main.jumps
			for p in [_embers, _smoke, _spit, _singe]:
				p.restart()
		_t = 0.6
		_rise(f, view)


## one square of the map a picture, the nearest first
func _fill(f: Vector3, view: float) -> void:
	var c := Vector2i(floori(f.x / (CELL * SQ)), floori(f.z / (CELL * SQ)))
	var reach := minf(view * 0.78 + 14.0, CELL * N * 0.5 - 16.0) / (CELL * SQ)
	var left := 1
	for o: Vector2i in _order:
		if Vector2(o).length() > reach:
			break
		var q := c + o
		var at := posmod(q.x, T) + posmod(q.y, T) * T
		var id := (q.x & 4095) | ((q.y & 4095) << 12)
		if _key[at] == id:
			continue
		_key[at] = id
		_square(q, at)
		left -= 1
		if left == 0:
			break
	if left < 1:
		_img = Image.create_from_data(N, N, false, Image.FORMAT_RGBAF, _data.to_byte_array())
		_img.convert(Image.FORMAT_RGBAH)
		_tex.update(_img)


func _square(q: Vector2i, at: int) -> void:
	var si := lava.sights()
	var gr = main.ground
	var mid: float = gr.height_at((q.x + 0.5) * CELL * SQ, (q.y + 0.5) * CELL * SQ)
	var pts := PackedVector3Array()
	var sum := Vector3.ZERO
	var wide := 0
	for j in SQ:
		for i in SQ:
			var x := (q.x * SQ + i + 0.5) * CELL
			var z := (q.y * SQ + j + 0.5) * CELL
			var v := si.lava(x, z)
			var k := 0.0
			var y := mid
			if v.y > 0.0 and v.x > -FAR:
				y = gr.height_at(x, z)
				k = 1.0 - smoothstep(0.0, FAR, -v.x) if v.y > PlanetSights.THIN else (1.0 - smoothstep(0.0, 3.6, -v.x)) * 0.6
				if v.x > -0.3:
					var p := Vector3(x, y + 0.1, z)
					pts.append(p)
					sum += p
					wide += 1 if v.y > PlanetSights.THIN else 0
			var o := (posmod(q.x * SQ + i, N) + posmod(q.y * SQ + j, N) * N) * 4
			_data[o] = k
			_data[o + 1] = y
			_data[o + 2] = clampf(v.x, 0.0, 4.0)
			_data[o + 3] = 1.0
	if pts.is_empty():
		_open.erase(at)
	else:
		_open[at] = [pts, sum / pts.size(), pts.size(), wide * 2 > pts.size()]


func _rise(f: Vector3, view: float) -> void:
	var pts := PackedVector3Array()
	var big := PackedVector3Array()
	var near := []
	for a: Array in _open.values():
		var d := f.distance_to(a[1])
		if d > view * 0.8 + 14.0:
			continue
		near.append([d, a])
		for k in mini(a[2], 10 if a[3] else 2):
			pts.append(a[0][randi() % int(a[2])])
		if a[3]:
			big.append(a[0][randi() % int(a[2])])
	# (they are left out of the picture by where their node stands, so it goes along with the view)
	_embers.position = f
	_smoke.position = f
	for i in pts.size():
		pts[i] -= f
	for i in big.size():
		big[i] -= f
	_embers.emitting = not pts.is_empty() and view < 130.0
	if not pts.is_empty():
		_embers.emission_points = pts
		(_embers.mesh as QuadMesh).size = Vector2.ONE * clampf(view / 270.0, 0.05, 0.5)
	_smoke.emitting = not big.is_empty() and view < 130.0
	if not big.is_empty():
		_smoke.emission_points = big
	_nearest = Vector3.INF
	for e in near:
		for p: Vector3 in e[1][0]:
			if p.distance_squared_to(f) < _nearest.distance_squared_to(f):
				_nearest = p
	# its light on what stands beside it: a few lamps lying in the nearest lava
	near.sort_custom(func(p, q): return p[0] < q[0])
	_lamps = near.slice(0, 4).map(func(e): return e[1])


## somebody's boots, or a tyre, stand in lava: sparks and smoke there for as long as this is called
func burn(id: int, at: Vector3) -> void:
	_burns[id] = [at, _clock + 0.18]


func _burning(f: Vector3) -> void:
	var pts := PackedVector3Array()
	for id in _burns.keys():
		if _burns[id][1] < _clock or _burns[id][1] > _clock + 1.0:
			_burns.erase(id)
			continue
		for i in 4:
			pts.append(_burns[id][0] - f + Vector3(randf_range(-0.2, 0.2), 0.06, randf_range(-0.2, 0.2)))
	for p in [_spit, _singe]:
		p.emitting = not pts.is_empty()
		if p.emitting:
			p.position = f
			p.emission_points = pts


## for PixelPlay.lamps: [where, colour, reach, flicker (under 0: no lamp to see), by day too]
func lamps() -> Array:
	var out := []
	var f: Vector3 = main.rig.target.global_position
	for i in _lamps.size():
		var a: Array = _lamps[i]
		var d := f.distance_to(a[1])
		var k := (1.0 - smoothstep(24.0, 46.0, d)) * _might * (clampf(a[2] / 16.0, 0.5, 1.0) if a[3] else clampf(a[2] / 8.0, 0.2, 0.5))
		if k > 0.02:
			var fl := 0.94 + 0.06 * sin(_clock * 2.3 + i * 2.0) * sin(_clock * 0.9 + i)
			out.append([a[1] + Vector3(0, 1.1, 0), Color(1.0, 0.36, 0.09) * k * fl * lerpf(0.22, 1.7, main.night), 15.0 if a[3] else 8.0, -0.1, true])
	return out


func _exit_tree() -> void:
	if is_instance_valid(_pass):
		_pass.queue_free()
