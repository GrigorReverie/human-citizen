extends MultiMeshInstance3D
class_name PondDrift
## Small things floating on the pond (Grigor 2026-12-13): leaves, dry leaves, duckweed clumps, reed bits and seed
## fluff that drift slowly downwind and part round anyone wading or swimming through, then slowly settle.
## Made by HaldenPond._water(); the pond's movers (captain, people) push them; pond.fx gives the wind.

const SHADER := preload("res://places/halden/pond_drift.gdshader")
const KINDS := [   # count, length range (m), colours (sRGB)
	[60, Vector2(0.20, 0.34), [Color("7c8a3e"), Color("8f9a4a"), Color("6a7a34")]],      # green leaves
	[36, Vector2(0.18, 0.30), [Color("b08a3c"), Color("9c6f32"), Color("c4a052")]],       # dry leaves
	[26, Vector2(0.40, 0.70), [Color("6f9a3a"), Color("7fa846")]],                         # duckweed clumps
	[20, Vector2(0.35, 0.60), [Color("b7a06a"), Color("a08a58")]],                         # reed bits
	[24, Vector2(0.09, 0.15), [Color("e8e2cc"), Color("f0ead6")]],                         # seed fluff
]
const REACH := 1.1          # metres round a mover that the bits are pushed away
var pond: HaldenPond
var pos: PackedVector2Array = []
var vel: PackedVector2Array = []
var yaw: PackedFloat32Array = []
var spin: PackedFloat32Array = []
var size: PackedFloat32Array = []
var _prev := {}
var pushed := 0.0           # for tests: total push given out


func setup(p: HaldenPond) -> void:
	pond = p
	var rng := RandomNumberGenerator.new()
	rng.seed = 5531
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var qm := QuadMesh.new()
	qm.size = Vector2(1, 1)
	qm.orientation = PlaneMesh.FACE_Y
	mm.mesh = qm
	var total := 0
	for k in KINDS:
		total += k[0]
	mm.instance_count = total
	var cols: Array[Color] = []
	for ki in KINDS.size():
		var k: Array = KINDS[ki]
		for i in k[0]:
			var at := _spot(rng, ki)
			pos.append(at)
			vel.append(Vector2.ZERO)
			yaw.append(rng.randf() * TAU)
			spin.append(0.0)
			size.append(rng.randf_range(k[1].x, k[1].y))
			var c: Color = k[2][rng.randi() % k[2].size()]
			c = c.darkened(rng.randf_range(0.0, 0.12)).srgb_to_linear()
			c.a = (float(ki) + rng.randf_range(0.05, 0.95)) / 8.0
			cols.append(c)
	multimesh = mm
	for i in total:
		mm.set_instance_color(i, cols[i])
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.render_priority = 103          # after the water, before the plants (104)
	material_override = m
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_write(0.0)


## where a bit starts: anywhere on the water, more of them under the reeds (far bank, west end) and in calm water
func _spot(rng: RandomNumberGenerator, kind: int) -> Vector2:
	for t in 200:
		var l := Vector2(rng.randf_range(-1, 1) * HaldenPond.A, rng.randf_range(-1, 1) * HaldenPond.B)
		var q := pond.c + pond.u * l.x + pond.v * l.y
		var d := pond.depth_at(q.x, q.y)
		if d < 0.06:
			continue
		var reedy := 0.0
		if l.y < -HaldenPond.B * 0.3 or l.x < -HaldenPond.A * 0.5:
			reedy = 1.0
		var w := 0.12 + 0.88 * reedy
		w *= 1.0 - 0.6 * smoothstep(0.9, 1.6, d)      # fewer over the deep middle
		if kind == 2:
			w *= 1.0 - smoothstep(0.6, 1.4, d)      # duckweed keeps to the shallow calm edges
		if rng.randf() < w:
			return q
	return pond.c


func _physics_process(delta: float) -> void:
	if pond == null or not visible:
		return
	var wind := Vector2.ZERO
	if pond.fx and is_instance_valid(pond.fx):
		wind = pond.fx.wind
	# who is in the water, where, how fast
	var push: Array = []
	for m in pond.movers:
		if not is_instance_valid(m):
			continue
		var p3: Vector3 = m.global_position
		var p := Vector2(p3.x, p3.z)
		var prev: Vector2 = _prev.get(m, p)
		_prev[m] = p
		if pond.depth_at(p.x, p.y) < 0.05:
			continue
		var v := (p - prev) / maxf(delta, 1e-4)
		if v.length() > 20.0:
			v = Vector2.ZERO                    # a jump (go_to), not a swim
		push.append([p, v])
	var drag := exp(-1.4 * delta)
	for i in pos.size():
		var b := pos[i]
		var v := vel[i]
		for pv in push:
			var mp: Vector2 = pv[0]
			var mv: Vector2 = pv[1]
			var off := b - mp
			var dist := off.length()
			var reach := REACH + 0.25 * minf(mv.length(), 1.5)
			if dist < reach:
				var away := off / maxf(dist, 0.01)
				var k := 1.0 - dist / reach
				# a bow wave ahead of him and a gentle shove to the sides; standing still just jiggles them a little
				var s := (0.35 + 1.6 * mv.length()) * k * k
				v += (away * s + mv * 0.6 * k) * delta * 3.0
				spin[i] += (away.cross(mv)) * k * delta * 4.0
				pushed += s * delta
		v += wind * 0.004 * delta                # a breeze moves them a few cm a second
		v *= drag
		var nb := b + v * delta
		if pond.depth_at(nb.x, nb.y) < 0.03:
			v *= -0.2                           # they stop at the bank
			nb = b
		pos[i] = nb
		vel[i] = v
		spin[i] *= exp(-2.0 * delta)
		yaw[i] += spin[i] * delta
	_write(fmod(Time.get_ticks_msec() * 0.001, 1000.0))


func _write(t: float) -> void:
	var mm := multimesh
	for i in pos.size():
		var b := pos[i]
		var y := pond.level + 0.012 + 0.006 * sin(t * 1.7 + float(i) * 1.37)
		var s := size[i]
		var bs := Basis(Vector3.UP, yaw[i]).scaled(Vector3(s, 1.0, s))
		mm.set_instance_transform(i, Transform3D(bs, Vector3(b.x, y, b.y)))
