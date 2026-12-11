extends SceneTree
## Headless walk check (Pip): the captain walks from the pad, up the ramp, through the
## hold, the engineering and suit-room doors (2.2 m) and the galley to the bridge.
## Run from the game folder:  godot --headless -s res://tests/walk_test.gd

# waypoints in ship space (x along the ship, z across), metres
const ROUTE := [
	Vector2(-36, 0), Vector2(-28, 0), Vector2(-27.5, 2.4), Vector2(-13, 2.4), Vector2(-12.6, 0.6),
	Vector2(-7.5, 0.6), Vector2(-7, 2.0), Vector2(-1, 2.0), Vector2(1, 2.0), Vector2(7.9, 2.0),
	Vector2(7.9, 0.0), Vector2(15, 0.0),
]
var main: Node3D
var i := 0
var _elapsed := 0.0
var _since := 0.0
var _last := Vector3.ZERO
var _cut_seen := false


func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)


func _process(delta: float) -> bool:
	_elapsed += delta
	if main.captain == null:
		return false
	var c: Node3D = main.captain
	var l: Vector3 = main.ship.to_local(c.global_position)
	if main._inside:
		_cut_seen = true
	if i >= ROUTE.size():
		print("PASS  reached the bridge in %.1fs  at x %.2f y %.2f z %.2f, roof hidden inside: %s" % [_elapsed, l.x, l.y, l.z, _cut_seen])
		return true
	var to := Vector2(ROUTE[i].x - l.x, ROUTE[i].y - l.z)
	if to.length() < 0.35:
		print("  %5.1fs  waypoint %2d  x %6.2f  y %5.2f  z %5.2f" % [_elapsed, i, l.x, l.y, l.z])
		i += 1
		return false
	# world direction -> stick, relative to the fixed camera yaw
	var world := Vector3(to.x, 0, to.y).normalized()
	var s := world.rotated(Vector3.UP, -main.rig.yaw)
	main.captain.touch.stick = Vector2(s.x, s.z) * 0.8
	_since += delta
	if _since > 1.5:
		if c.global_position.distance_to(_last) < 0.2:
			print("FAIL  stuck before waypoint %d at x %.2f y %.2f z %.2f" % [i, l.x, l.y, l.z])
			return true
		_last = c.global_position
		_since = 0.0
	if _elapsed > 120.0:
		print("FAIL  timeout")
		return true
	return false
