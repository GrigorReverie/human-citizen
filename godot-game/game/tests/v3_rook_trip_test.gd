extends SceneTree
## Rook's long trip (Grigor 12-22): mark a spot on the map, "Rook: to marker" in the rover ring, he plans a way on
## open ground (no tight gaps) and drives the long haul.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_rook_trip_test.gd [-- shot]
var main
var f := 0
var fails := 0
var rv
var t0 := 0
var goal := Vector2(820, -160)
var start := Vector2.ZERO

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func snap(n: String) -> void:
	if OS.get_cmdline_user_args().has("shot"):
		root.get_texture().get_image().save_png("/tmp/trip_%s.png" % n)

func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "t": "11", "time_run": "0", "at": "-12,38"})
	root.add_child(main)

func _process(_d):
	f += 1
	if main.get("hud") == null or main.get("play") == null:
		return false
	rv = main.rover
	if f == 40:
		rv.position.z += 6.0
		rv.mount_up()
	if f == 420:
		ok(rv.crew_aboard() == 5, "squad aboard (%d)" % rv.crew_aboard())
		rv.get_in(true)
		ok(main.map_marker() == null, "no marker yet: no trip item")
		main.play.world.waypoint = goal
		main.play.world.waypoint_name = "the marker"
		# at the wheel Rook's button sits by his thumb (hold-button rule: the ring leaves out what is on screen)
		var all: Array = main.ring_items("rover") + main.ui_actions()
		var ids := []
		for it in all:
			ids.append(it["id"])
		var lab := ""
		for it in all:
			if it["id"] == "r_rook":
				lab = String(it.get("label", ""))
		ok(lab == "Rook: marker", "marker set: Rook's button reads ROOK: MARKER (%s)" % str(ids))
		start = Vector2(rv.position.x, rv.position.z)
		var t := Time.get_ticks_msec()
		main.ui_press("r_rook")
		t0 = Time.get_ticks_msec() - t
		ok(rv.seats[0] == "Rook" and rv.auto_to != null and (rv.long_trip or rv.by_road()), "Rook takes the wheel for the long haul")
		ok(rv._path.size() >= 1, "a way planned (%d legs, %d ms)" % [rv._path.size(), t0])
		ok(t0 < 1500, "planned quickly enough (%d ms)" % t0)
		# the way keeps off tight ground: every leg's points have open cells round them
		var tight := 0
		for p in rv._path:
			for o in [Vector2(6, 0), Vector2(-6, 0), Vector2(0, 6), Vector2(0, -6)]:
				var q: Vector2 = p + o
				if rv._hits(Vector3(q.x, main.ground.height_at(q.x, q.y) + 0.5, q.y)):
					tight += 1
		ok(tight <= 1, "the way keeps a berth from solid things (%d tight)" % tight)
		Engine.time_scale = 4.0
		snap("start")
	if f > 420 and f % 300 == 0:
		print("  at %.0f,%.0f  speed %.1f  left %.0f m  tries %d" % [rv.position.x, rv.position.z, rv.speed, Vector2(rv.position.x, rv.position.z).distance_to(goal), rv._tries])
	if f > 420 and (rv.auto_to == null or f > 420 + 30 * 260):
		Engine.time_scale = 1.0
		var left: float = Vector2(rv.position.x, rv.position.z).distance_to(goal)
		ok(left < 12.0, "he got there (%.0f m left, %.0f s game)" % [left, (f - 420) / 30.0 * 4.0])
		snap("end")
		print("DONE fails=%d" % fails)
		quit(1 if fails > 0 else 0)
	return false
