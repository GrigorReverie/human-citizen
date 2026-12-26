extends SceneTree
## Grigor NOTE 12-24 03:54Z: "When I tell Rook to drive, he should automatically start driving to my waypoint. If I don't
## have one, I should be able to place one on the chart in mobiGlas and he should start driving there."
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_rook_wp_test.gd
var main
var rv
var f := 0
var fails := 0

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "t": "11", "time_run": "0", "at": "-12,38", "move": "tap"})
	root.add_child(main)

func _process(_d):
	f += 1
	if main.get("hud") == null or main.get("play") == null:
		return false
	rv = main.rover
	match f:
		40:
			rv.position.z += 6.0
			rv.mount_up()
		300:
			rv.get_in(true)
		310:
			ok(main.map_marker() == null, "no waypoint yet")
			main.ui_press("r_rook")
		312:
			ok(rv.seats[0] == "Rook", "ROOK DRIVES: Rook at the wheel")
			ok(main.hud.device.is_open(), "no waypoint: the map opens to place one")
			ok(rv.auto_to == null, "... and he waits for it")
			main.hud.device._set_waypoint(Vector2(-12, 120), "")      # what a tap on the map does
		314:
			ok(rv.auto_to != null and (Vector2(rv.auto_to.x, rv.auto_to.y) if rv.auto_to is Vector2 else Vector2(rv.auto_to.x, rv.auto_to.z)).distance_to(Vector2(-12, 120)) < 3.0, "waypoint placed: he drives there (%s)" % str(rv.auto_to))
			ok(not main.hud.device.is_open(), "... the map closes so he sees them set off")
		400:
			ok(rv.speed > 1.0, "on the move (%.1f m/s)" % rv.speed)
			main.play.world.waypoint = Vector2(40, 90)               # he moves the marker
		402:
			var a: Vector2 = rv.auto_to if rv.auto_to is Vector2 else Vector2(rv.auto_to.x, rv.auto_to.z)
			ok(a.distance_to(Vector2(40, 90)) < 3.0, "marker moved: Rook turns for the new spot (%s)" % str(a))
		420:
			rv.take_wheel()
		425:
			main.play.world.waypoint = Vector2(-60, 60)
		428:
			var b = rv.auto_to
			ok(b == null or (b is Vector2 and (b as Vector2).distance_to(Vector2(-60, 60)) > 3.0), "he took the wheel back: a new marker no longer sends Rook")
			# a marker already set: ROOK DRIVES goes straight there
			main.ui_press("r_rook")
		430:
			var c: Vector2 = rv.auto_to if rv.auto_to is Vector2 else Vector2.INF
			ok(c.distance_to(Vector2(-60, 60)) < 3.0 and not main.hud.device.is_open(), "waypoint set: ROOK DRIVES heads straight there, no map")
			print("DONE fails=%d" % fails)
			quit(1 if fails > 0 else 0)
	return false
