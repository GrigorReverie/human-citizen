class_name PropCards
extends RefCounted
## Painted props (res://props/<id>.png, cut from the interior kit by tools/make_props.py) standing in the world.
## Each is a card facing the fixed camera and sized so the picture is exactly as rendered; the object's floor centre sits on the
## given ground point. Cards are pushed towards the camera just enough that the floor never cuts the picture's front legs
## and shadow (the floor is 1.43 m nearer than the card for every metre the picture reaches below its floor point).

const SHADER := preload("res://shaders/prop_card.gdshader")
const Rig := preload("res://scripts/camera_rig.gd")
static var _meta: Dictionary = {}
static var _mats: Dictionary = {}


static func meta() -> Dictionary:
	if _meta.is_empty():
		var f := FileAccess.open("res://props/props.json", FileAccess.READ)
		if f != null:
			_meta = JSON.parse_string(f.get_as_text())
	return _meta


static func has(id: String) -> bool:
	return meta().has(id)


static func _mat(id: String, flip: bool) -> ShaderMaterial:
	var key := id + ("_f" if flip else "")
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("col", load("res://props/%s.png" % id))
	m.set_shader_parameter("flip", 1.0 if flip else 0.0)
	_mats[key] = m
	return m


## the camera's own axes on the ground-plane view: right, up (in the picture plane) and back (towards the camera)
static func axes() -> Basis:
	var yaw := deg_to_rad(Rig.YAW_DEG)
	var pitch := deg_to_rad(Rig.PITCH_DEG)
	var r := Vector3(1, 0, 0).rotated(Vector3.UP, yaw)
	var u := Vector3(0, cos(pitch), -sin(pitch)).rotated(Vector3.UP, yaw)
	var b := Vector3(0, sin(pitch), cos(pitch)).rotated(Vector3.UP, yaw)
	return Basis(r, u, b)


## put prop `id` on `parent` with its floor centre at `foot` (world). flip mirrors it (a piece built against the other wall).
## solid = Vector3(w, h, d) footprint of an invisible blocking box (the captain and people cannot walk through it); zero = none.
static func place(parent: Node, id: String, foot: Vector3, flip := false, solid := Vector3.ZERO) -> MeshInstance3D:
	var m: Dictionary = meta().get(id, {})
	if m.is_empty():
		return null
	var ppm: float = m["ppm"]
	var pw: float = m["w"]
	var ph: float = m["h"]
	var wm := pw / ppm
	var hm := ph / ppm
	var ox: float = (pw - float(m["ox"])) if flip else float(m["ox"])
	var oy: float = m["oy"]
	var bs := axes()
	var push := clampf(1.43 * float(m["low"]) + 0.15, 0.2, 2.2)
	var centre: Vector3 = foot + bs.z * push - bs.x * ((ox - pw * 0.5) / ppm) + bs.y * ((oy - ph * 0.5) / ppm)
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(wm, hm)
	mi.mesh = q
	mi.material_override = _mat(id, flip)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.global_transform = Transform3D(bs, centre)
	if solid != Vector3.ZERO:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = solid
		cs.shape = sh
		body.add_child(cs)
		parent.add_child(body)
		body.global_position = foot + Vector3(0, solid.y * 0.5, 0)
		CoverProps.add(body, foot, solid)
	return mi
