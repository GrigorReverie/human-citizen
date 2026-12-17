class_name FarSleep
extends Node
## Performance round A (2026-12-15): things too small to see are not drawn. From high up the parked ship, the crew and the
## pad are a few pixels, but they still cost hundreds of draw calls. A watched node sleeps (hidden) while its projected
## size is under SLEEP_PX and it is well away from the camera focus; it wakes at WAKE_PX (hysteresis, so no flicker).
## The ship being flown sits at the focus, so it never sleeps. Costs nothing visible: at 3 px a 15 m ship is a dot.

const SLEEP_PX := 3.0
const WAKE_PX := 4.5
const EVERY := 0.4

var cam: Camera3D
var focus: Node3D
var watched: Array = []        # {node, extent (m), asleep}
var _t := 0.0
var asleep_count := 0


func watch(n: Node3D, extent_m: float) -> void:
	watched.append({"node": n, "extent": extent_m, "asleep": false})


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0 or cam == null:
		return
	_t = EVERY
	# counted in the pixels the world is really drawn in (art pixels when the pixel look is on)
	var px_per_m := float(cam.get_viewport().get_visible_rect().size.y) * cam.get_viewport().scaling_3d_scale / maxf(cam.size, 1.0)
	var f: Vector3 = focus.global_position if focus != null else cam.global_position
	asleep_count = 0
	for w in watched:
		var n: Node3D = w["node"]
		if not is_instance_valid(n):
			continue
		var px: float = w["extent"] * px_per_m
		var far: bool = Vector2(n.global_position.x - f.x, n.global_position.z - f.z).length() > w["extent"] * 3.0
		if not w["asleep"] and px < SLEEP_PX and far:
			w["asleep"] = true
			n.visible = false
		elif w["asleep"] and (px > WAKE_PX or not far):
			w["asleep"] = false
			n.visible = true
		if w["asleep"]:
			asleep_count += 1
