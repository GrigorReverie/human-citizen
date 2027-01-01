extends SceneTree
## The start link go=lava sets the ship, the squad and him down beside the lava, never on it (01-01: the Mule stood across a
## stream).
## godot --headless --path . --fixed-fps 30 -s res://tests/lava_start_test.gd [-- ship=brask]
var main
var bad := 0


func _initialize() -> void:
	var o := {"save": "0", "time_run": "0", "t": "12", "wx": "0", "welcome": "0", "traffic": "0", "go": "lava", "squad": "pick"}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		o[kv[0]] = kv[1]
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", o)
	root.add_child(main)
	_run()


func _ok(yes: bool, what: String) -> void:
	print("  ok   " if yes else "  FAIL ", what)
	bad += 0 if yes else 1


func _dry(p: Vector3, r: float) -> bool:
	return not main.ground.lava_near(p.x, p.z, r)


func _run() -> void:
	RenderingServer.render_loop_enabled = false
	for i in 90:
		await process_frame
	var s: Vector3 = main._ship_at
	var pl: Planet = main.ground.planet
	_ok(pl.feel(s.x, s.z).z > 0.5, "she stands in the lava land (%s)" % s.round())
	var wet := 0
	for e in main.play._land_outline():
		wet += 0 if _dry(s + Vector3(e[0].x, 0, e[0].y), 1.0) else 1
	_ok(main.play._land_outline().size() > 10 and wet == 0, "no lava under her (%d of %d places)" % [wet, main.play._land_outline().size()])
	_ok(_dry(s + Vector3(main.sk.foot.x, 0, main.sk.foot.z), 2.0), "none at her ramp's foot")
	_ok(_dry(main.captain.position, 2.0), "none under him")
	_ok(main.rover == null or not main.rover.visible or _dry(main.rover.position, 1.5), "none under the rover")
	var on := []
	for n in main.play.crew.members():
		if not _dry(main.play.crew.node_of(n).global_position, 0.3):
			on.append(n)
	_ok(on.is_empty(), "none under the squad %s" % [on])
	var near := false
	for k in 200:
		var q := Vector2(s.x, s.z) + Vector2(sqrt(float(k)) * 20.0, 0).rotated(k * 2.4)
		near = near or main.ground.lava_near(q.x, q.y, 1.0)
	_ok(near, "and lava is close by")
	print("DONE ", bad, " wrong")
	quit(1 if bad else 0)
