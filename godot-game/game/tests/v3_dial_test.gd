extends SceneTree
## The dial (Grigor 12-31): folded light glass top right, a tap opens it across the top, a tap on it or the land folds it.
## On foot a small map (land, buildings and what they are, cover, no people, no radar); radar in the rover and ships.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_dial_test.gd [-- shot]
## (sideways: --resolution 852x393). Drawing is off while it waits (needs --fixed-fps).
var main
var hud
var f := 0
var fails := 0
var steps: Array = []
var wait := 60
var shot := false
var tag := ""

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func tap(p: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventScreenTouch.new()
		e.index = 6
		e.position = root.get_final_transform() * p
		e.pressed = down
		Input.parse_input_event(e)

func check(what: String) -> void:
	var fp: Array = hud.footprints(true)
	var vs: Vector2 = hud.vsize()
	var bad := []
	for i in fp.size():
		var a: Rect2 = (fp[i][1] as Rect2).grow(-1.0)
		if a.position.x < 0 or a.position.y < 0 or a.end.x > vs.x or a.end.y > vs.y:
			bad.append("%s off screen" % fp[i][0])
		for j in range(i + 1, fp.size()):
			var b: Rect2 = (fp[j][1] as Rect2).grow(-1.0)
			if String(fp[j][0]) == String(fp[i][0]) + "_read" or String(fp[i][0]) == String(fp[j][0]) + "_read":
				continue
			if a.intersects(b):
				bad.append("%s on %s" % [fp[i][0], fp[j][0]])
	ok(bad.is_empty(), "%s: nothing on anything %s" % [what, bad])

func snap(n: String) -> void:
	if shot:
		RenderingServer.render_loop_enabled = true
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/dial_%s%s.png" % [tag, n])
		RenderingServer.render_loop_enabled = false

func frames(n: int) -> void:
	for i in n:
		await process_frame

func _initialize():
	shot = OS.get_cmdline_user_args().has("shot")
	RenderingServer.render_loop_enabled = false
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	var big := mini(DisplayServer.window_get_size().x, DisplayServer.window_get_size().y) > 1000       # a phone's own pixels, for stills
	main.set_meta("opts", {"save": "0", "t": "11", "time_run": "0", "at": "100,-10", "move": "tap", "steps": "1", "dpr": "3" if big else "1"})
	root.add_child(main)
	run()

func run() -> void:
	await frames(60)
	hud = main.hud
	var d = hud.dial
	var w = main.play.world
	tag = "wide_" if hud.vsize().x > hud.vsize().y else ""
	# folded, no way set
	ok(d.shown and not d.open, "folded in the corner")
	ok(not d.reading()["wp"], "no way set: a plain compass")
	check("folded")
	# a way set: distance and turn agree with the land
	w.waypoint = d.here + ValleyMap.EAST * 420.0
	w.waypoint_name = "Crashed hauler"
	main.captain.facing = ValleyMap.NORTH
	var n: Dictionary = d.reading()
	ok(absf(n["d"] - 420.0) < 1.0 and absf(rad_to_deg(n["off"]) - 90.0) < 1.0 and not n["ok"], "east while he faces north = 90 to the right (%.0f)" % rad_to_deg(n["off"]))
	main.captain.facing = ValleyMap.EAST
	ok(d.reading()["ok"], "facing it = on course")
	ok(d.turn_line(deg_to_rad(-46.0), false) == "Turn 46° left" and d.far(107300.0) == "107 km" and d.far(424.0) == "420 m", "the words")
	main.captain.facing = (ValleyMap.EAST + ValleyMap.NORTH).normalized()
	await frames(4)
	await snap("foot_folded")
	# a tap opens it, on foot: a map, no radar
	tap(d.c)
	await frames(6)
	ok(d.open and hud.dial_open, "a tap opens it")
	ok(d.mode == "foot" and d._map.visible and d.contacts.is_empty(), "on foot: the land, no radar")
	ok(d.builds.any(func(e): return e["named"]), "buildings by what they are: %s" % str(d.builds.map(func(e): return e["word"] if e["named"] else "?")))
	print("cover marks %d, rows %s" % [d.cover.size(), d.rows().map(func(q): return q[1])])
	check("open on foot")
	hud.toast("The market opens at six. Tarrow has water, and more of it than last week.")
	hud.toast("Second line")
	await snap("foot_open")
	if shot:
		for e in hud._toasts:
			ok(not (e[2] as Rect2).intersects(d.rect()), "a message keeps off it")
	# a tap on the land folds it and sends him nowhere
	var was: Vector3 = main.captain.global_position
	tap(hud.vsize() * Vector2(0.4, 0.6))
	await frames(30)
	ok(not d.open and main.captain.global_position.distance_to(was) < 0.3, "a tap on the land folds it, he stays put")
	tap(d.c)
	await frames(3)
	tap(d.panel.get_center())
	await frames(3)
	ok(not d.open, "a tap on it folds it")
	# the wrist device and the hold ring take the screen
	tap(d.c)
	await frames(3)
	hud.device.open("map")
	await frames(3)
	ok(not d.open and not d.shown, "the device opens: the dial makes room")
	hud.device.close()
	await frames(20)
	ok(d.shown and not d.open, "and comes back folded")
	var t0 := Time.get_ticks_usec()
	d.mode = "foot"
	d._gather_foot()
	print("looking round on foot took %d us" % (Time.get_ticks_usec() - t0))
	# rover: radar
	main.rover.position = main.captain.position + Vector3(3, 0, 3)
	main.rover.position.y = main.ground.height_at(main.rover.position.x, main.rover.position.z)
	main.rover.get_in(true)
	await frames(160)
	ok(main.rover.aboard and d.mode == "rover", "in the rover")
	check("rover folded")
	tap(d.c)
	await frames(20)
	ok(d.open and not d._map.visible and d.contacts.size() > 0, "rover: radar with %d marks" % d.contacts.size())
	check("rover open")
	await snap("rover_open")
	d.close()
	for i in 20:
		if main.rover.aboard:
			main.ui_press("r_out")
		await frames(30)
	ok(not main.rover.aboard and d.mode == "foot", "out of the rover")
	# under the rock
	var cv = main.play.cave
	if cv != null:
		print("signal here: ", d.signal_ok())
	# a ship
	var rp: Vector3 = main.play.kit.ramp()
	main.captain.position = Vector3(rp.x, main.ground.height_at(rp.x, rp.z + 3.0), rp.z + 3.0)
	await frames(60)
	for i in 60 * 40:
		await process_frame
		if i % 30 == 0 and main.flight.phase == "ground":
			var ids: Array = main.ui_actions().map(func(e): return e["id"])
			for id in ["step_lift", "step_engines", "fly"]:
				if id in ids:
					main.ui_press(id)
					break
		if main.flight.phase == "air" and main.flight.alt > 25.0:
			break
	ok(main.flight.phase == "air" and d.mode == "ship", "in the air")
	if w.cities.size() > 0:
		w.waypoint = w.cities[0]["at"]
		w.waypoint_name = w.cities[0]["name"]
	await frames(30)
	check("flying folded")
	await snap("fly_folded")
	tap(d.c)
	await frames(20)
	ok(d.open and not d._map.visible, "flying: radar, %d marks, %s" % [d.contacts.size(), d.rows().map(func(q): return q[1])])
	check("flying open")
	await snap("fly_open")
	tap(hud.vsize() * Vector2(0.3, 0.55))
	await frames(5)
	ok(not d.open, "a tap on the land folds it in the air")
	print("DONE fails=%d" % fails)
	quit(1 if fails > 0 else 0)
