class_name Ghost
extends Node3D
## Knows when something solid stands between the camera and the captain (`hidden`). The see-through itself is the
## captain sprite's own faint ghost (shaders/sprite_ghost.gdshader); Grigor 2026-12-18: no ring and no dot, ever.
## Also the crawl-only shafts: rectangles on the
## ground (x, z) where he can only crawl; standing and kneeling are refused inside them.

const SHAFTS_NONE := []

var main: Node3D
var hidden := false
var shafts: Array = []            # Rect2 in world x z
var _t := 0.0
var _told := false


func setup(m: Node3D) -> void:
	main = m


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
