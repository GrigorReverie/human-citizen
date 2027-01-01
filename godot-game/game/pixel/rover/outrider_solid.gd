extends OutriderSprite
class_name OutriderSolid
## The Outrider as one real model instead of pictures put together (a trial, Grigor 2027-01-01: "when it rotates, the wheels
## are moving around, the ramp is not attached ... if you are redoing it, maybe it's worth doing it 3D"). The same design,
## taken from the same mock-up (blender/outrider-solid), drawn into the same coarse art pixels with the same light.
## It stands in for OutriderSprite: same numbers in, same answers out (body_xf, muzzle(), lift ...).
## One mesh, one draw; every corner knows its part, and each part hangs on the one before it: body, arm, wheel. So nothing
## can come loose whatever way she turns, and she turns smoothly instead of in 32 steps.

const MESH := "res://pixel/rover/outrider_solid.res"
const LITE := "res://pixel/rover/outrider_solid_lite.res"          # each part in a plain skin: her shadow and faint outline
const PARTS := 33                    # body ramp drill dome mast_a mast_b, arms 6.., rams 12.., wheels 18.., turrets 24.., hubs 27..
const TOOLS := ["gun", "scan", "light"]
const RAM_TOP := Vector3(0.3, 1.3, 1.64)            # where an arm's spring is hung, from the arm's own pin

var aside := Vector3.ZERO            # stands this far from where she is (the trial's "side by side")
var _rows := PackedVector4Array()
var _solid: MeshInstance3D
var _shade: MeshInstance3D
var _faint: MeshInstance3D
var _smat: ShaderMaterial


func _ready() -> void:
	top_level = true
	_rows.resize(PARTS * 3)
	_mat.shader = preload("res://pixel/rover/solid_body.gdshader")
	var up := get_parent()
	var gain_on := true
	while up != null:
		if up.get("opts") is Dictionary:
			gain_on = str(up.opts.get("shipgain", "1")) != "0"
			break
		up = up.get_parent()
	if gain_on:
		_mat.set_shader_parameter("gain", BraskSprite.ROVER_GAIN)
	if pieces:
		pieces.mats[key] = _mat            # (night, glow lamps, wind and grading reach it like every picture's)
	_solid = _node(_mat, MESH)
	_smat = ShaderMaterial.new()
	_smat.shader = preload("res://pixel/rover/solid_shade.gdshader")
	_smat.render_priority = -10
	_shade = _node(_smat)
	if ghost:
		_gmat = ShaderMaterial.new()
		_gmat.shader = preload("res://pixel/rover/solid_ghost.gdshader")
		_gmat.render_priority = 107
		_faint = _node(_gmat)


func _node(mat: ShaderMaterial, mesh := LITE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = load(mesh)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-22, -6, -22), Vector3(44, 16, 44))      # (the corners are placed in the shader)
	add_child(mi)
	return mi


func _pick_set() -> void:
	pass


func _row(i: int, t: Transform3D) -> void:
	var b := t.basis
	_rows[i * 3] = Vector4(b.x.x, b.y.x, b.z.x, t.origin.x)
	_rows[i * 3 + 1] = Vector4(b.x.y, b.y.y, b.z.y, t.origin.y)
	_rows[i * 3 + 2] = Vector4(b.x.z, b.y.z, b.z.z, t.origin.z)


func _hide(i: int) -> void:
	for k in 3:
		_rows[i * 3 + k] = Vector4(0, 0, 0, -1.0e5 if k == 1 else 0.0)


func pose() -> void:
	if not is_visible_in_tree() or _solid == null:
		return
	var at := global_position
	var rd := ride()
	var yaw := Basis(Vector3.UP, heading)
	var bb := yaw * Basis(Vector3(0, 0, 1), pitch + rd.y) * Basis(Vector3(1, 0, 0), -roll)
	body_xf = Transform3D(bb, at + Vector3(0, rd.x + bob, 0))
	_row(0, body_xf)
	_row(1, body_xf * Transform3D(Basis(Vector3(0, 0, 1), ramp_angle()), HINGE))
	_row(2, body_xf * Transform3D(Basis.IDENTITY, Vector3(-3.46, 0, -1.24)))
	var ma := smooth(mast * 2.0) * MAST_A
	var mb := smooth(mast * 2.0 - 1.0) * MAST_B
	_row(3, body_xf * Transform3D(Basis.IDENTITY, MAST + Vector3(0, 0.28 + ma + mb, 0)))
	if mast > 0.0:
		_row(4, body_xf * Transform3D(Basis.IDENTITY, MAST + Vector3(0, ma - MAST_A, 0)))
		_row(5, body_xf * Transform3D(Basis.IDENTITY, MAST + Vector3(0, ma - MAST_A + mb, 0)))
	else:
		_hide(4)
		_hide(5)
	for k in 6:
		var a: Array = ARMS[k]
		var side: float = a[1]
		var way: float = a[2]
		var l: float = a[3]
		# the arm turns on its pin in the body until its wheel stands on the ground under it
		var pin := body_xf * Vector3(a[0], ARM_Y, ARM_Z * side)
		var dy := clampf(at.y + wheel_y[k] + HUB - pin.y, -l * 0.98, l * 0.98)
		var reach := yaw.x * sqrt(l * l - dy * dy) * way + Vector3(0, dy, 0)
		_row(6 + k, Transform3D(yaw * Basis(Vector3(0, 0, 1), atan2(dy, sqrt(l * l - dy * dy) * way)), pin))
		var hub := pin + reach + yaw.z * (WHEEL_Z - ARM_Z) * side
		var turn := Basis(Vector3.UP, heading + (steer if k < 2 else 0.0))
		_row(18 + k, Transform3D(turn * Basis(Vector3(0, 0, 1), -spin), hub))
		_row(27 + k, Transform3D(turn, hub))
		# its spring, from the body to the arm's middle
		var top := body_xf * Vector3(float(a[0]) + RAM_TOP.x * way, RAM_TOP.y, RAM_TOP.z * side)
		var d := pin + reach * 0.5 + Vector3(0, 0.06, 0) - top
		var x := d.normalized()
		var z := (yaw.z - x * yaw.z.dot(x)).normalized()
		_row(12 + k, Transform3D(Basis(x * maxf(d.length(), 0.2), z.cross(x), z), top + d * 0.5))
	var tq := bb * yaw.inverse() * Basis(Vector3.UP, turret)
	for i in 3:
		if TOOLS[i] == tool:
			_row(24 + i, Transform3D(tq, body_xf * TURRET - tq.x * kick * 0.12 + Vector3(0, lift, 0)))
		else:
			_hide(24 + i)
	if aside != Vector3.ZERO:
		for i in PARTS * 3:
			_rows[i].w += [aside.x, aside.y, aside.z][i % 3]
	var there := at + aside
	for m in [_mat, _smat, _gmat]:
		if m != null:
			m.set_shader_parameter("part", _rows)
			m.set_shader_parameter("rig_at", there)
	_mat.set_shader_parameter("lamp_k", lamps)
	_mat.set_shader_parameter("in_room", hold)
	var mid := body_xf * Vector3(0.1, 1.72, 0) + aside
	_mat.set_shader_parameter("hull_x", Vector4(mid.x, mid.y, mid.z, 0))
	_mat.set_shader_parameter("hull_b", bb)
	for mi in [_solid, _shade, _faint]:
		if mi != null:
			mi.global_transform = Transform3D(Basis.IDENTITY, there)
	_sun(there)


## her shadow: the heights of the land it can fall on, 7 x 7 points round where it lies
func _sun(there: Vector3) -> void:
	var L: Vector3 = CaptainSprite.sun
	var k: float = CaptainSprite.sun_k
	var main = pieces.get_parent() if pieces else null
	_shade.visible = L.y >= 0.06 and k >= 0.03 and hold < 1.5 and main != null and main.get("ground") != null
	if not _shade.visible:
		return
	var flat := Vector2(L.x, L.z) / maxf(L.y, 0.12)
	if flat.length() > 4.2:                      # (as BodyShadow: 14 m from her roof at most)
		flat = flat.normalized() * 4.2
	var reach := flat.length() * 3.3 + 10.5
	var x0 := there.x - flat.x * 1.65 - reach * 0.5
	var z0 := there.z - flat.y * 1.65 - reach * 0.5
	var ys := PackedFloat32Array()
	for j in 7:
		for i in 7:
			ys.append(main.ground.height_at(x0 + reach / 6.0 * i, z0 + reach / 6.0 * j))
	_smat.set_shader_parameter("land_y", ys)
	_smat.set_shader_parameter("land", Vector4(x0, z0, reach / 6.0, 0))
	_smat.set_shader_parameter("run", Vector3(flat.x, 1.0, flat.y))
	_smat.set_shader_parameter("k", k)
