extends MultiMeshInstance3D
class_name WaterDrift
## Small things floating on any WaterBody (Grigor 2026-12-13, first on the Halden pond): leaves, dry leaves,
## duckweed clumps, reed bits and seed fluff that drift slowly downwind (and downstream in a river) and part round
## anyone wading or swimming through, then slowly settle. Rooted floaters (lily pads, duckweed rafts, weed mats)
## are pushed aside, turn, squash and ease back home.
## Made by WaterBody.build_water(); the body's movers (captain, walkers, NPCs) push them; body.fx gives the wind,
## body.flow_at the current, body.drift_spot / drift_counts where and how many.

const SHADER := preload("res://mechanics/water/water_drift.gdshader")
const LILY := preload("res://mechanics/water/water_lily.gdshader")
const KINDS := [   # count, length range (m), colours (sRGB)
	[60, Vector2(0.20, 0.34), [Color("7c8a3e"), Color("8f9a4a"), Color("6a7a34")]],      # green leaves
	[36, Vector2(0.18, 0.30), [Color("b08a3c"), Color("9c6f32"), Color("c4a052")]],       # dry leaves
	[26, Vector2(0.40, 0.70), [Color("6f9a3a"), Color("7fa846")]],                         # duckweed clumps
	[20, Vector2(0.35, 0.60), [Color("b7a06a"), Color("a08a58")]],                         # reed bits
	[24, Vector2(0.09, 0.15), [Color("e8e2cc"), Color("f0ead6")]],                         # seed fluff
]
const REACH := 1.1          # metres round a mover that the bits are pushed away
var body: WaterBody
var pos: PackedVector2Array = []
var vel: PackedVector2Array = []
var yaw: PackedFloat32Array = []
var spin: PackedFloat32Array = []
var size: PackedFloat32Array = []
var _prev := {}
var _rng := RandomNumberGenerator.new()
# floating weed mats and algae slicks (kit meshes): rooted, pushed aside, turned and squashed, then ease back
var floaters: Array = []    # {mi, idx, home: Vector2, off, vel, yaw, spin, scl, rad, y, squish, sq_dir}
var _float_mm := {}         # mesh -> MultiMeshInstance3D
var floater_moved := 0.0    # for tests: largest push-off so far (m)
var pushed := 0.0           # for tests: total push given out


func setup(b: WaterBody) -> void:
	body = b
	var counts: Array = b.drift_counts()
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
	for ki in KINDS.size():
		total += int(counts[ki])
	mm.instance_count = total
	var cols: Array[Color] = []
	for ki in KINDS.size():
		var k: Array = KINDS[ki]
		for i in int(counts[ki]):
			var at := body.drift_spot(rng, ki)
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


var _lily_mesh: QuadMesh
var _lily_mat: ShaderMaterial


## a water-lily clump (painted pads + flowers), diameter about 2 x rad
func add_lily(at: Vector3, yaw0: float, rad: float, seed: float) -> void:
	if _lily_mesh == null:
		_lily_mesh = QuadMesh.new()
		_lily_mesh.size = Vector2(1, 1)
		_lily_mesh.orientation = PlaneMesh.FACE_Y
		_lily_mat = ShaderMaterial.new()
		_lily_mat.shader = LILY
		_lily_mat.render_priority = 103
	add_floater(_lily_mesh, _lily_mat, at, yaw0, rad * 2.2, rad, Color(seed, 0, 0, 1))


## a duckweed raft lying along the waterline (yaw along the shore), about 2 x rad long
func add_duckweed(at: Vector3, yaw0: float, rad: float, seed: float) -> void:
	add_lily(at, yaw0, rad, seed)
	floaters[-1]["col"] = Color(seed, 1.0, 0.0, 1.0)
	var mi: MultiMeshInstance3D = floaters[-1]["mi"]
	mi.multimesh.set_instance_color(floaters[-1]["idx"], floaters[-1]["col"])


func add_floater(mesh: Mesh, mat: Material, at: Vector3, yaw0: float, scl: float, rad: float, col := Color(-1, 0, 0)) -> void:
	var mi: MultiMeshInstance3D = _float_mm.get(mesh)
	if mi == null:
		mi = MultiMeshInstance3D.new()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = col.r >= 0.0
		mm.mesh = mesh
		mi.multimesh = mm
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_float_mm[mesh] = mi
	var n := 0
	for f in floaters:
		if f["mi"] == mi:
			n += 1
	floaters.append({"mi": mi, "idx": n, "home": Vector2(at.x, at.z), "off": Vector2.ZERO, "vel": Vector2.ZERO, "yaw": yaw0,
			"spin": 0.0, "scl": scl, "rad": rad, "y": at.y, "squish": 0.0, "sq_dir": 0.0})
	floaters[-1]["col"] = col
	mi.multimesh.instance_count = n + 1
	for f in floaters:
		if f["mi"] == mi:
			_place_floater(f)
			if mi.multimesh.use_colors:
				mi.multimesh.set_instance_color(f["idx"], f["col"])


func _place_floater(f: Dictionary) -> void:
	var p: Vector2 = f["home"] + f["off"]
	var s: float = f["scl"]
	var q: float = f["squish"]
	var d := Basis(Vector3.UP, f["sq_dir"])
	var squash := d * Basis.from_scale(Vector3(1.0 + 0.35 * q, 1.0, 1.0 - 0.45 * q)) * d.inverse()
	var b := squash * Basis(Vector3.UP, f["yaw"]).scaled(Vector3(s, s, s))
	f["mi"].multimesh.set_instance_transform(f["idx"], Transform3D(b, Vector3(p.x, f["y"] - 0.035 * q, p.y)))


func _floaters_step(delta: float, push: Array, wind: Vector2, blowing := false) -> void:
	for f in floaters:
		var p: Vector2 = f["home"] + f["off"]
		var v: Vector2 = f["vel"]
		var r: float = f["rad"] * 0.8
		for pv in push:
			var mp: Vector2 = pv[0]
			var mv: Vector2 = pv[1]
			var off := p - mp
			var dist := off.length()
			var reach := r + 0.5
			if dist < reach:
				var away := off / maxf(dist, 0.01)
				var k := 1.0 - dist / reach
				v += (away * (0.3 + 1.3 * mv.length()) * k + mv * 0.45 * k) * delta * 1.4
				f["spin"] += away.cross(mv) * k * delta * 1.6
				var sq := minf(1.0, k * (0.6 + 0.8 * mv.length()))
				if sq > f["squish"]:
					f["squish"] = move_toward(f["squish"], sq, delta * 4.0)
					f["sq_dir"] = atan2(-away.y, away.x)
		v += -f["off"] * 0.25 * delta            # rooted: eases back home
		v += wind * 0.002 * delta
		if blowing:
			var bw: Vector2 = body.fx.blast_wind(Vector3(p.x, 0.0, p.y))
			v += bw * 0.03 * delta                # rooted pads strain out from under the jet
			f["squish"] = maxf(f["squish"], minf(bw.length() / 40.0, 0.6))
		v *= exp(-1.1 * delta)
		var o: Vector2 = f["off"] + v * delta
		if o.length() > 1.2:
			o = o.normalized() * 1.2
			v *= 0.3
		f["off"] = o
		f["vel"] = v
		f["spin"] *= exp(-1.5 * delta)
		f["yaw"] += f["spin"] * delta
		f["squish"] = move_toward(f["squish"], 0.0, delta * 0.9)
		floater_moved = maxf(floater_moved, o.length())
		_place_floater(f)


func _physics_process(delta: float) -> void:
	if body == null or not visible:
		return
	var wind := Vector2.ZERO
	var blowing := false                       # an engine's downwash on the water: bits are blown out from under it
	if body.fx and is_instance_valid(body.fx):
		wind = body.fx.wind
		for w: Vector4 in body.fx.wash_slots:
			blowing = blowing or w.z > 0.01
	# who is in the water, where, how fast
	var push: Array = []
	for m in body.movers:
		if not is_instance_valid(m):
			continue
		var p3: Vector3 = m.global_position
		var p := Vector2(p3.x, p3.z)
		var prev: Vector2 = _prev.get(m, p)
		_prev[m] = p
		if body.depth_at(p.x, p.y) < 0.05:
			continue
		var v := (p - prev) / maxf(delta, 1e-4)
		if v.length() > 20.0:
			v = Vector2.ZERO                    # a jump (go_to), not a swim
		push.append([p, v])
	_floaters_step(delta, push, wind, blowing)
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
		if blowing:
			v += body.fx.blast_wind(Vector3(b.x, 0.0, b.y)) * 0.09 * delta
		var fl := body.flow_at(b.x, b.y)
		v += (fl - v) * (1.0 - drag) * 1.5 if fl.length_squared() > 1e-4 else Vector2.ZERO   # the current carries them
		v *= drag
		var nb := b + v * delta
		if body.depth_at(nb.x, nb.y) < 0.03:
			v *= -0.2                           # they stop at the bank
			nb = b
			if fl.length_squared() > 0.01 and _rng.randf() < delta * 0.5:
				nb = body.drift_spot(_rng, 0)    # running water: a stranded bit is gone; another comes down
				v = Vector2.ZERO
		pos[i] = nb
		vel[i] = v
		spin[i] *= exp(-2.0 * delta)
		yaw[i] += spin[i] * delta
	_write(fmod(Time.get_ticks_msec() * 0.001, 1000.0))


func _write(t: float) -> void:
	var mm := multimesh
	for i in pos.size():
		var b := pos[i]
		var y := body.surface_y(b.x, b.y) + 0.012 + 0.006 * sin(t * 1.7 + float(i) * 1.37)
		var s := size[i]
		var bs := Basis(Vector3.UP, yaw[i]).scaled(Vector3(s, 1.0, s))
		mm.set_instance_transform(i, Transform3D(bs, Vector3(b.x, y, b.y)))
