class_name Ghost
extends Node3D
## Your own ship's view: when walls or the hull hide the captain from the camera, a ghost outline (a ring at his feet
## and a small marker above) shows where he is, drawn over everything. Also the crawl-only shafts: rectangles on the
## ground (x, z) where he can only crawl; standing and kneeling are refused inside them.

const SHAFTS_NONE := []

var main: Node3D
var ring: MeshInstance3D
var dot: MeshInstance3D
var hidden := false
var shafts: Array = []            # Rect2 in world x z
var _t := 0.0
var _told := false


func setup(m: Node3D) -> void:
	main = m
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.no_depth_test = true
	mat.albedo_color = Color(0.94, 0.9, 0.83, 0.75)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.render_priority = 100
	ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.42
	tm.outer_radius = 0.5
	ring.mesh = tm
	ring.material_override = mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.visible = false
	add_child(ring)
	dot = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.12
	sm.height = 0.24
	dot.mesh = sm
	dot.material_override = mat
	dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dot.visible = false
	add_child(dot)


func in_shaft(p: Vector2) -> bool:
	for r in shafts:
		if (r as Rect2).has_point(p):
			return true
	return false


## is something solid between the camera and the captain?
func blocked() -> bool:
	var cam: Camera3D = main.rig.camera if main.rig else null
	if cam == null:
		return false
	var cap: Node3D = main.captain
	var from := cam.global_position
	var to: Vector3 = cap.global_position + Vector3(0, 1.0, 0)
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [cap.get_rid()]
	var hit := main.get_world_3d().direct_space_state.intersect_ray(q)
	return not hit.is_empty()


func _process(dt: float) -> void:
	_t += dt
	var cap = main.captain
	var c: Vector3 = cap.global_position
	if in_shaft(Vector2(c.x, c.z)) and cap.mode == "world":
		if cap.stance < 2:
			cap.stance = 2
			if not _told and main.get("ui") != null:
				_told = true
				main.ui.toast("A crawl-only shaft: you can only crawl in here.")
	if _t >= 0.2:
		_t = 0.0
		hidden = cap.visible and cap.mode == "world" and blocked()
	ring.visible = hidden
	dot.visible = hidden
	if hidden:
		ring.global_position = c + Vector3(0, 0.08, 0)
		dot.global_position = c + Vector3(0, 1.0, 0)
