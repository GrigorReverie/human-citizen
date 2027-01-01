class_name SightsAir
extends Node3D
## What rises from the sights of the land (PlanetSights): mist under falls, steam off hot water, smoke and sparks over lava.
## Where and what is data: "fx" in pixel/sights/sights.json, [kind, x, z as shares of its size, metres over its foot, metres
## across]. Only the nearest few are alive, and how many puffs they have goes by how close the view is.
const MOST := 10
const LOOK := {      # puffs, life s, climb m/s, puff against its width, colours at the start / a fifth in / the end
	"mist": [30, 3.6, 2.4, 0.42, Color(0.90, 0.95, 1.0, 0.0), Color(0.90, 0.95, 1.0, 0.50), Color(0.92, 0.96, 1.0, 0.0)],
	"steam": [18, 4.2, 1.5, 0.70, Color(0.93, 0.95, 0.96, 0.0), Color(0.93, 0.95, 0.96, 0.26), Color(0.95, 0.96, 0.97, 0.0)],
	"smoke": [20, 7.5, 3.0, 0.85, Color(0.40, 0.30, 0.27, 0.0), Color(0.34, 0.28, 0.27, 0.30), Color(0.46, 0.42, 0.42, 0.0)],
	"plume": [64, 15.0, 11.0, 1.35, Color(0.62, 0.30, 0.18, 0.0), Color(0.33, 0.27, 0.26, 0.55), Color(0.50, 0.46, 0.46, 0.0)],
	"sparks": [30, 2.2, 8.0, 0.0, Color(1.0, 0.86, 0.45, 1.0), Color(1.0, 0.55, 0.16, 1.0), Color(0.75, 0.16, 0.04, 0.0)]}

var main
var _live := {}                        # "kind x z" in true numbers -> its puffs
var _t := 0.0
var _jumps := -1
var _dot: StandardMaterial3D
var _wisp: StandardMaterial3D


func setup(m) -> void:
	main = m
	_dot = StandardMaterial3D.new()
	_dot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_dot.vertex_color_use_as_albedo = true
	_dot.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_dot.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_wisp = _dot.duplicate()
	_wisp.albedo_texture = _cloud()
	_wisp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_wisp.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	_wisp.billboard_keep_scale = true


## a ragged ball of vapour in three steps of thickness, in whole pixels like everything else
static func _cloud() -> ImageTexture:
	var n := FastNoiseLite.new()
	n.seed = 7
	n.frequency = 0.085
	n.fractal_octaves = 3
	var im := Image.create(40, 40, false, Image.FORMAT_RGBA8)
	for y in 40:
		for x in 40:
			var r := Vector2(x - 19.5, y - 19.5).length() / 19.5
			var v := 1.0 - r * r + n.get_noise_2d(x, y) * 0.9 - 0.12
			im.set_pixel(x, y, Color(1.0, 1.0, 1.0, 0.0 if v < 0.12 or r > 0.98 else 0.30 if v < 0.36 else 0.62 if v < 0.66 else 0.92))
	return ImageTexture.create_from_image(im)


func _process(dt: float) -> void:
	_t -= dt
	if _t > 0.0 and main.jumps == _jumps:
		return
	_t = 0.5
	if main.jumps != _jumps:
		_jumps = main.jumps
		for n in _live.values():
			n.queue_free()
		_live.clear()
	var view: float = main.rig.camera.size
	var f: Vector3 = main.rig.target.global_position if main.rig.target != null else Vector3.ZERO
	var near := []
	for e in main.ground.planet.sights.airs(Vector2(f.x, f.z), view * 0.9 + 60.0):
		var d := Vector2(e[1] - f.x, e[2] - f.z).length()
		# (too small to see from up here: left out)
		if d < view * 0.9 + 60.0 + e[3] and view < (160.0 if e[0] == "sparks" else 90.0) * maxf(e[3], 2.0) ** 0.75:
			near.append([d - e[3] * 2.0, e])
	near.sort_custom(func(a, b): return a[0] < b[0])
	var want := {}
	for q in near.slice(0, MOST):
		want["%s %d %d" % [q[1][0], q[1][1], q[1][2]]] = q[1]
	for k in _live.keys():
		if not want.has(k):
			_live[k].queue_free()
			_live.erase(k)
	for k in want:
		if not _live.has(k):
			var e: Array = want[k]
			var n := _puff(e[0], e[3], view)
			# (drawn nearer to the eye than it is, which a flat view doesn't show: no puff is cut off by the ground under it)
			n.position = Vector3(e[1], main.ground.height_at(e[1], e[2]) + 0.6, e[2]) + main.rig.camera.global_basis.z * clampf(e[3] * 0.5, 2.0, 30.0)
			n.preprocess = n.lifetime
			add_child(n)
			_live[k] = n


func _puff(kind: String, wide: float, view: float) -> CPUParticles3D:
	var l: Array = LOOK[kind]
	var big := pow(maxf(wide, 1.0) / 8.0, 0.5)
	var pf := CPUParticles3D.new()
	pf.amount = int(l[0] * clampf(wide / 16.0, 1.0, 2.2)) if kind == "mist" else l[0]
	pf.lifetime = l[1] * (1.0 if kind == "sparks" else clampf(big, 0.7, 2.0))
	pf.direction = Vector3(0.15, 1.0, 0.0)
	pf.spread = 34.0 if kind == "sparks" else 16.0
	pf.gravity = Vector3(0.0, -6.5, 0.0) if kind == "sparks" else Vector3(0.35, 0.10, -0.25) * big
	pf.initial_velocity_min = l[2] * 0.6 * big
	pf.initial_velocity_max = l[2] * 1.25 * big
	pf.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	pf.emission_box_extents = Vector3(wide * 0.5, 0.4, wide * 0.5) * (0.85 if kind in ["mist", "sparks"] else 0.35)
	var q := QuadMesh.new()
	if kind == "sparks":
		q.size = Vector2.ONE * clampf(view / 420.0, 0.16, 1.2)
		q.material = _dot
	else:
		q.size = Vector2.ONE * minf(maxf(wide * l[3], 1.2), 15.0 if kind == "mist" else 400.0)
		q.material = _wisp
		var c := Curve.new()
		c.add_point(Vector2(0.0, 0.45))
		c.add_point(Vector2(1.0, 1.0))
		pf.scale_amount_curve = c
		pf.angle_min = 0.0
		pf.angle_max = 360.0
		pf.scale_amount_min = 0.7
		pf.scale_amount_max = 1.25
	pf.mesh = q
	var g := Gradient.new()
	g.set_color(0, l[4])
	g.add_point(0.2, l[5])
	g.set_color(g.get_point_count() - 1, l[6])
	pf.color_ramp = g
	pf.visibility_aabb = AABB(Vector3.ONE * -wide * 4.0, Vector3(wide * 8.0, 400.0, wide * 8.0))
	return pf
