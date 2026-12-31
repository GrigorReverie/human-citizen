extends SceneTree
## Out on the planet the rover's driver still finds a way, and a marker no wheels can reach is no trap (12-31).
var main
var f := 0
var fails := 0
func ok(c: bool, s: String) -> void:
	print(("PASS " if c else "FAIL ") + s)
	if not c:
		fails += 1
func _initialize() -> void:
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "time_run": "0", "t": "11", "wx": "0", "welcome": "0", "go": "grass"})
	root.add_child(main)
func _process(_d) -> bool:
	f += 1
	RenderingServer.render_loop_enabled = f < 4         # (nothing is looked at; needs --fixed-fps)
	if f < 40:
		return false
	var a := Vector2(main.captain.position.x, main.captain.position.z)
	var t9 := Time.get_ticks_msec()
	main.rover.drive_to(a + Vector2(200000, 500))
	ok(Time.get_ticks_msec() - t9 < 300 and main.rover.auto_to == null, "200 km away: Rook says at once that it is too far")
	for q in [["300 m", Vector2(300, 60)], ["3 km", Vector2(2900, 700)]]:
		var t := Time.get_ticks_msec()
		var p: Array = main.rover._plan_long(a, a + q[1])
		var ms := Time.get_ticks_msec() - t
		print("  %s: %d legs, %d ms" % [q[0], p.size(), ms])
		ok(ms < 1500, "%s away is answered soon" % q[0])
		ok(not p.is_empty() and (p[-1] as Vector2).distance_to(a + q[1]) < 40.0, "and there is a way (%s)" % [p.slice(0, 3)])
	print("DONE fails=%d" % fails)
	quit()
	return true
