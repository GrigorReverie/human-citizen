extends SceneTree
## The testing menu's jump: on foot, in the ship's seat, in the rover and flying; out into the lands, over the numbers' own
## steps, into the sea, and home. godot ... -s res://tests/planet_jump_test.gd -- [out=/tmp/j]
var main
var bad := 0
var o := {"save": "0", "time_run": "0", "t": "10", "wx": "0", "welcome": "0", "fleet": "1", "squad": "all"}
func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		if kv.size() == 2:
			o[kv[0]] = kv[1]
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", o)
	root.add_child(main)
	run()
func ok(c: bool, t: String) -> void:
	print("  ok   " if c else "  FAIL ", t)
	bad += 0 if c else 1
func wait(n: int) -> void:
	for i in n:
		await process_frame
var no := 0
func shot(t: String) -> void:
	no += 1
	if o.has("out"):
		RenderingServer.render_loop_enabled = true
		await wait(20)
		root.get_texture().get_image().save_png("%s%d_%s.png" % [o["out"], no, t])
	RenderingServer.render_loop_enabled = false
func go(ll: Vector2, t: String) -> void:
	var t0 := Time.get_ticks_msec()
	var r: String = main.jump_to(ll)
	ok(r == "", "%s: he goes (%s)" % [t, r])
	for i in 400:
		await process_frame
		if not main.jumper.busy:
			break
	await wait(10)
	var h: Vector2 = main.jumper.here()
	var got: Vector2 = main.ground.planet.lat_lon(h.x, h.y)
	print("%s -> %s, origin %s, xz %s, %d ms" % [t, got, main.ground.planet.origin, h.round(), Time.get_ticks_msec() - t0])
	ok(absf(got.x - ll.x) < 3.5 and absf(wrapf(got.y - ll.y, -180, 180)) < 5.0, "%s: he is there" % t)
	ok(main.ground.kinds_at(h.x, h.y).g < 0.05 or not main._parked, "%s: on dry ground" % t)
	if main._parked:
		var c: Vector3 = main.captain.position
		if main.captain.visible:
			ok(absf(c.y - main.ground.height_at(c.x, c.z)) < 0.3 or main.in_ship(c) != "" or main.aboard_parked, "%s: feet on the ground (%.2f)" % [t, c.y - main.ground.height_at(c.x, c.z)])
			ok(main.aboard_parked or not main._trapped(c), "%s: he can walk" % t)
		ok(Vector2(main._ship_at.x, main._ship_at.z).distance_to(h) < 480.0, "%s: his ship is near (%.0f m)" % [t, Vector2(main._ship_at.x, main._ship_at.z).distance_to(h)])
		ok(Vector2(main.rover.position.x, main.rover.position.z).distance_to(h) < 480.0, "%s: the rover is near" % t)
		for n in main.play.crew.members():
			var p: Vector3 = main.play.crew.node_of(n).global_position
			if Vector2(p.x, p.z).distance_to(h) > 480.0:
				ok(false, "%s: %s left behind" % [t, n])
	await shot(t)
func run() -> void:
	RenderingServer.render_loop_enabled = false
	await wait(60)
	var t0 := Time.get_ticks_msec()
	var sp: Array = main.jump_spots()
	print("spots ", sp.size(), " in ", Time.get_ticks_msec() - t0, " ms")
	var by := {}
	for s in sp:
		by[s["id"]] = s["ll"]
		if s["group"] == "Lands":
			print("  ", s["id"], " ", s["ll"])
	for id in ["snow", "redstair", "coast", "forest", "pad", "ringwold", "scour", "halden"]:
		await go(by[id], "foot_" + id)
	# at the wheel
	main.rover.get_in(true)
	await wait(5)
	await go(by["dunes"], "rover_dunes")
	ok(main.rover.aboard, "still at the wheel")
	main.rover.get_out()
	await wait(5)
	await go(by["halden"], "home")
	# in his seat, engines cold: he goes with her
	main.captain.position = main._ship_at
	main.aboard_parked = true
	main._sit()
	await wait(5)
	var rel: Vector3 = main.captain.position - main._ship_at
	await go(by["canyon"], "seat_canyon")
	ok((main.captain.position - main._ship_at).distance_to(rel) < 0.2 and main.aboard_parked, "still in his seat")
	# in the air
	main._take_off(true)
	await wait(40)
	var up: float = main.flight.alt
	await go(by["jungle"], "fly_jungle")
	ok(absf(main.flight.alt - up) < 12.0, "same height (%.0f, %.0f)" % [up, main.flight.alt])
	await go(Vector2(0.0, 175.0), "fly_far")
	await go(by["pad"], "fly_home")
	ok(main.ground.planet.origin == Vector2i.ZERO, "home's own numbers")
	print("DONE ", bad, " bad")
	quit(1 if bad else 0)
