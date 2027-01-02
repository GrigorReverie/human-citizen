class_name V3CaveDark
extends Node
## The dark in Lowhollow (cave round 9, 12-29). His cave rules: easy to get lost, no cave map. The cut picture showed
## every chamber near him through the rock, so nothing was left to find. Now only what he can see from where he stands
## is shown: rays run over the cave's floor plan and stop at the rock. What he leaves behind stays dim for a while
## (he knows where he just was) and then goes black. His squad's light counts too, so nobody is lost from the picture.
## Nothing is drawn or worked out outside the cave. Link cdark=0 = the cave as it was.

const CELL := 0.35
const RAYS := 200
const REACH := 26.0
const CREW_REACH := 7.0
const TICK := 0.12
const KEEP := 0.34                  # how bright a place he has just left stays ...
const KEEP_S := 22.0                # ... and how long until it is black
const RIM := 4                      # cells of rock shown behind the last floor he sees (the walls' foot and face)

var main: Node3D
var cave: Node
var on := true
var n: MeshInstance3D
var nx := 0
var ny := 0
var org := Vector2.ZERO              # world x z of the map's corner
var plan := PackedByteArray()        # 1 = open floor (tunnels, chambers, the slot outside)
var cells := PackedInt32Array()      # floor cells and the rock near them: the only ones that can ever show
var like := PackedInt32Array()       # ... and the floor cell each one shows with
var lit := PackedFloat32Array()      # shown now, 0..1
var _want := PackedByteArray()
var _img: PackedByteArray
var _tex: Array = []
var _t := 0.0
var _which := 0
var _his := PackedByteArray()        # what he sees himself
var _at := Vector2.INF
var _step := 3
var _dt := 0.0
var _mix := 1.0
var ray_ms := 0.0                    # the dearest frame lately (tests)


func setup(m: Node3D, c: Node) -> void:
	main = m
	cave = c
	name = "Dark"
	on = String(main.opts.get("cdark", "1")) != "0"


## another cave: forget the old one's plan (it is made again as he goes in)
func new_site() -> void:
	if n != null:
		n.queue_free()
		n = null
	plan.clear()
	cells.clear()
	like.clear()
	lit.clear()
	_tex.clear()
	nx = 0
	ny = 0
	_at = Vector2.INF


func _plan() -> void:
	var r: Rect2 = main.scatter.cave["rect"]
	r = r.grow(3.0)
	org = r.position
	nx = ceili(r.size.x / CELL)
	ny = ceili(r.size.y / CELL)
	plan.resize(nx * ny)
	plan.fill(0)
	var sp: Dictionary = cave.spec()
	var list: Array = sp["shapes"] + [sp["slot"]]
	if sp.has("flare"):
		list.append(sp["flare"])
	for sh in list:
		# only the cells round each shape are asked, so the whole plan costs a few ms once
		var a := Vector2(sh[1], sh[2])
		var b := a
		var g := 0.0
		match str(sh[0]):
			"s":
				b = Vector2(sh[3], sh[4])
				g = float(sh[5])
			"c":
				g = float(sh[3])
			_:
				g = maxf(float(sh[3]), float(sh[4]))
		var box := Rect2(V3Cave.pt(a.x, a.y), Vector2.ZERO).expand(V3Cave.pt(b.x, b.y)).grow(g + CELL)
		var i0 := maxi(0, floori((box.position.x - org.x) / CELL))
		var i1 := mini(nx - 1, ceili((box.end.x - org.x) / CELL))
		var j0 := maxi(0, floori((box.position.y - org.y) / CELL))
		var j1 := mini(ny - 1, ceili((box.end.y - org.y) / CELL))
		for j in range(j0, j1 + 1):
			for i in range(i0, i1 + 1):
				if plan[j * nx + i] == 0:
					var l := V3Cave.local(org + Vector2(i + 0.5, j + 0.5) * CELL)
					if ValleyScatter._shape_d(sh, l.x, l.y) < 0.0:
						plan[j * nx + i] = 1
	# the rock round the floor shows with the floor it stands on: each rock cell takes after the nearest floor cell
	var from := PackedInt32Array()
	from.resize(nx * ny)
	from.fill(-1)
	var edge := PackedInt32Array()
	for k in nx * ny:
		if plan[k] == 1:
			from[k] = k
			edge.append(k)
	for ring in RIM:
		var next := PackedInt32Array()
		for k in edge:
			for q in [k - 1, k + 1, k - nx, k + nx]:
				if q >= 0 and q < nx * ny and from[q] < 0:
					from[q] = from[k]
					next.append(q)
		edge = next
	for k in nx * ny:
		if from[k] >= 0:
			cells.append(k)
			like.append(from[k])
	lit.resize(nx * ny)
	lit.fill(0.0)
	_want.resize(nx * ny)
	_his.resize(nx * ny)
	_img.resize(nx * ny)
	_img.fill(0)
	for i in 2:
		_tex.append(ImageTexture.create_from_image(Image.create_from_data(nx, ny, false, Image.FORMAT_L8, _img)))


func _make() -> void:
	_plan()
	n = MeshInstance3D.new()
	n.name = "CaveDark"
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	n.mesh = q
	var m := ShaderMaterial.new()
	m.shader = load("res://pixel/fx/cave_dark.gdshader")
	m.render_priority = 108            # over the picture, his ghost (107) too; under the storm (109)
	m.set_shader_parameter("area", Vector4(org.x, org.y, nx * CELL, ny * CELL))
	_picture(m)
	n.material_override = m
	n.extra_cull_margin = 16384.0
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.visible = false
	main.rig.camera.add_child(n)
	n.position = Vector3(0, 0, -2)


## the cave's own picture tells the pass how high each art pixel lies (the iPhone gives it no depth picture)
func _picture(m: ShaderMaterial) -> void:
	var c: Dictionary = main.scatter.cave
	var d: Dictionary = main.pieces.piece(str(c["cut"]))
	var at: Dictionary = main.pieces.lib["atlases"][d["atlas"]]
	var r: Array = d["rect"]
	m.set_shader_parameter("cut_col", load(at["col"]))
	m.set_shader_parameter("cut_nh", load(at["nh"]))
	m.set_shader_parameter("cut_rect", Vector4(r[0] / at["size"][0], r[1] / at["size"][1], r[2] / at["size"][0], r[3] / at["size"][1]))
	m.set_shader_parameter("cut_at", (c["p"] as Vector3) + Vector3(0, float(cave.spec().get("cut_dy", 0.0)), 0))
	var k: float = d["m_per_px"]
	m.set_shader_parameter("cut_size", Vector4(r[2] * k, r[3] * k, float(d["anchor"][0]) / r[2], 1.0 - float(d["anchor"][1]) / r[3]))
	m.set_shader_parameter("cut_hgt", float(d["height_m"]))


func open_at(w: Vector2) -> bool:
	var i := floori((w.x - org.x) / CELL)
	var j := floori((w.y - org.y) / CELL)
	return i >= 0 and j >= 0 and i < nx and j < ny and plan[j * nx + i] == 1


## how much a place shows now, 0..1 (1 everywhere while the dark is off)
func seen(w: Vector2) -> float:
	if not on or n == null or not n.visible:
		return 1.0
	var i := floori((w.x - org.x) / CELL)
	var j := floori((w.y - org.y) / CELL)
	if i < 0 or j < 0 or i >= nx or j >= ny:
		return 0.0
	return lit[j * nx + i]


## can he see from a to b over the floor plan (no rock between)?
func sees(a: Vector2, b: Vector2) -> bool:
	if nx == 0:
		return true
	var d := b - a
	var m := ceili(d.length() / (CELL * 0.6))
	for k in range(1, m):
		if not open_at(a + d * (float(k) / m)):
			return false
	return true


func _cast(into: PackedByteArray, at: Vector2, reach: float, rays: int) -> void:
	var o := (at - org) / CELL
	var steps := int(reach / CELL / 0.8)
	for r in rays:
		var a := TAU * r / rays
		var dx := cos(a) * 0.8
		var dy := sin(a) * 0.8
		var x := o.x
		var y := o.y
		for s in steps:
			var i := int(x)
			var j := int(y)
			if i < 1 or j < 1 or i >= nx - 1 or j >= ny - 1:
				break
			var k := j * nx + i
			if plan[k] == 0:
				break
			into[k] = 255
			into[k + 1] = 255              # (a neighbour too: far off the rays stand a cell or two apart)
			into[k + nx] = 255
			x += dx
			y += dy


func _process(delta: float) -> void:
	if main == null or not on or main.walk_in == null or main.rig == null:
		return
	var fade: float = main.walk_in.cave_fade()
	if fade <= 0.0 or cave.spec().is_empty():
		if n != null and n.visible:
			n.visible = false
			lit.fill(0.0)
			_img.fill(0)
			_at = Vector2.INF
		return
	if n == null:
		_make()
	var fresh := not n.visible
	n.visible = true
	_t += delta
	var mat: ShaderMaterial = n.material_override
	if fresh:
		_step = 3
		_look_him()
		_look_crew()
		_blend(1.0)
		_send(mat)
		_send(mat)                     # both maps: nothing fades in from an old visit
	elif _t >= TICK or _step < 3:
		# one look is spread over three frames (his rays, the squad's, the fade), so no single frame carries it all
		var t0 := Time.get_ticks_usec()
		if _t >= TICK and _step >= 3:
			_dt = _t
			_t = 0.0
			_step = 0
		match _step:
			0: _look_him()
			1: _look_crew()
			2:
				_blend(_dt)
				_send(mat)
		_step += 1
		ray_ms = maxf(ray_ms * 0.98, (Time.get_ticks_usec() - t0) / 1000.0)
	_mix = minf(1.0, _mix + delta / TICK)
	mat.set_shader_parameter("mixk", _mix)
	mat.set_shader_parameter("him_at", main.captain.global_position)
	if main.get("storm") != null:
		main.storm.phone_view(mat)             # the phone has no depth picture (fx/scene_point.gdshaderinc)
	mat.set_shader_parameter("amt", smoothstep(0.35, 1.0, fade))


## the two maps take turns: the shader slides from the last to the new, so light never jumps
func _send(mat: ShaderMaterial) -> void:
	_which = 1 - _which
	(_tex[_which] as ImageTexture).update(Image.create_from_data(nx, ny, false, Image.FORMAT_L8, _img))
	mat.set_shader_parameter("sight_a", _tex[1 - _which])
	mat.set_shader_parameter("sight_b", _tex[_which])
	_mix = 0.0


func _look_him() -> void:
	var c: Vector3 = main.captain.global_position
	var at := Vector2(c.x, c.z)
	if at.distance_to(_at) < 0.12:
		return                         # he stands still: what he sees has not changed
	_at = at
	_his.fill(0)
	_cast(_his, at, REACH, RAYS)


## the squad, each in a small circle of their own torch, so nobody is lost from the picture
func _look_crew() -> void:
	_want = _his.duplicate()
	var at := _at
	var rv = main.get("rover")
	if rv != null and rv.get("crew") != null:
		for nm in rv.crew:
			var nd = rv.crew[nm].get("node")
			if nd != null and is_instance_valid(nd) and nd.visible:
				var w := Vector2(nd.global_position.x, nd.global_position.z)
				if w.distance_to(at) > 1.5 and open_at(w):
					_cast(_want, w, CREW_REACH, 40)


func _blend(dt: float) -> void:
	var up := dt / 0.18
	var hold := dt / 0.35
	var fall := dt * KEEP / KEEP_S
	for c in cells.size():
		var k := cells[c]
		var v := lit[k]
		var w := _want[like[c]] / 255.0
		if w == 0.0 and v == 0.0:
			continue
		if w > v:
			v = minf(w, v + up)
		elif v > KEEP + 0.001:            # (the list holds 32-bit numbers: .34 comes back a hair over .34)
			v = maxf(maxf(w, KEEP), v - hold)
		elif v > w:
			v = maxf(w, v - fall)
		lit[k] = v
		_img[k] = int(v * 255.0)
