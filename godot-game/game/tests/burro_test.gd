extends SceneTree
## Burro rover in the pixel valley: drive, wheels on the land, get out, squad mounts up, Rook drives to a spot, scan.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/burro_test.gd
var main
var rv
var f := 0
var fails := 0
var p0: Vector3

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"t": "17", "time_run": "0", "at": "-12,38"})
	root.add_child(main)

func grounded() -> float:
	var worst := 0.0
	for w in rv.WHEELS:
		var mi: MeshInstance3D = rv.parts[w]
		var c := mi.global_position
		var g: float = main.ground.height_at(c.x, c.z)
		worst = maxf(worst, absf(c.y - rv.WR - g))
	return worst

func _process(_d):
	f += 1
	if f == 5:
		rv = main.rover
		ok(rv != null, "rover spawned")
		ok(rv.parts.has("wheel_FL") and rv.parts.has("turret") and rv.parts.has("scanner"), "moving parts found")
		ok(grounded() < 0.35, "wheels on the land parked (worst %.2f m)" % grounded())
		ok(rv.near_captain(), "captain near the rover")
	if f == 10:
		rv.get_in(true)
		ok(rv.driving and not main.captain.visible, "captain at the wheel")
		rv.directional = false         # drive physics with the old up-gas / sides-steer stick; directional = v3_controls_test
		rv.position.z += 6.0          # a lane south of the pad crates, the fuel bowser (solid since 12-21) and the water tank (12-25)
		main._stick_id = 99
		main._stick = Vector2(0, 1)
		p0 = rv.position
	if f == 100:
		ok(rv.position.distance_to(p0) > 10.0, "drives forward (%.1f m, %.1f m/s)" % [rv.position.distance_to(p0), rv.speed])
		ok(grounded() < 0.35, "wheels on the land while driving (worst %.2f m)" % grounded())
		ok(rv._spray.flying > 0, "the tyres throw something up")
		main._stick = Vector2(-0.8, 0.6)      # 12-25: loops south into open ground (the pad's water tank and crates are solid now)
	if f == 160:
		ok(absf(wrapf(rv.heading - PI, -PI, PI)) > 0.3, "steers (heading %.2f)" % rv.heading)
		if main.get("trail") != null:
			ok(main.trail.stamps > 40, "wheel tracks pressed into the ground (%d stamps)" % main.trail.stamps)
		else:
			ok(rv._tracks.multimesh.visible_instance_count > 20, "tracks laid (%d)" % rv._tracks.multimesh.visible_instance_count)
		main._stick = Vector2(0, -1)
	if f == 220:
		main._stick = Vector2.ZERO
		main._stick_id = -1
	if f == 258:
		# the loop ran south of the lane (mirror of the old one): put her back where the old loop stopped, near the
		# pad, so the crew's walk to her and Rook's drive are the same as before
		rv.position.z = 2.0 * p0.z - rv.position.z
		rv.position.y = main.ground.height_at(rv.position.x, rv.position.z)
		rv.heading = -rv.heading
	if f == 260:
		ok(absf(rv.speed) < 0.6, "brakes to a stop (%.2f)" % rv.speed)
		rv.get_out()
		ok(main.captain.visible and not rv.aboard, "captain steps out")
		ok(absf(main.captain.position.y - main.ground.height_at(main.captain.position.x, main.captain.position.z)) < 0.1, "captain's feet on the land")
		ok(rv.blocks(rv.position + Vector3(0, 0.5, 0)), "parked rover is solid to walk into")
		rv.mount_up()
	if f == 520:
		ok(rv.crew_aboard() == 5, "squad mounted up (%d aboard)" % rv.crew_aboard())
		rv.get_in(true)
		ok(rv.seats[0] == "captain" and rv.seats.has("Rook"), "captain drives, Rook rides (%s)" % str(rv.seats))
		rv.rook_drives()
		ok(rv.seats[0] == "Rook" and rv.picking, "Rook takes the wheel, waits for a spot")
		rv.picking = false
		rv.drive_to(Vector2(rv.position.x, rv.position.z) + Vector2(rv.position.x, rv.position.z).normalized().rotated(0.5) * 40.0)
		p0 = rv.position
	if f == 1150:
		if rv.position.distance_to(p0) <= 25.0:
			print("  stopped at ", rv.position, " from ", p0)
			for e in main.play.props.near(Vector2(rv.position.x, rv.position.z), 10.0):
				if e["cls"] != "brush" and e["pos"].distance_to(Vector2(rv.position.x, rv.position.z)) < 7.0:
					print("    near ", e["id"], " ", e["pos"], " r ", e["r"])
		ok(rv.auto_to == null and rv.position.distance_to(p0) > 25.0, "Rook drove there (%.1f m)" % rv.position.distance_to(p0))
	if f == 1250:
		ok(rv._mast > 0.95, "mast up when stopped")
		rv.scan()
		ok(rv._ping_t >= 0.0, "scan ping starts")
	if f == 1390:
		ok(rv._ping_t < 0.0, "ping finished, crew reports")
		rv.dismount()
		ok(rv.crew_aboard() == 0, "everyone out")
		rv.get_out()
		rv.set_camp(true)
		main.play.camp.finish_now()        # the crew's half minute of work is v3_camp_test's
		ok(rv.camp and rv.ping_range() == V3World.MAST_R, "camp set, its mast is up: the far ping (%d m)" % int(rv.ping_range()))
	if f == 1860:                           # 15 s: time to walk over, and to get past the captain beside the rover
		var settled := 0
		for n in rv.crew:
			var c: Dictionary = rv.crew[n]
			if c["state"] == "camp" and Vector2(c["node"].global_position.x - c["camp_at"].x, c["node"].global_position.z - c["camp_at"].z).length() < 0.4:
				settled += 1
			elif c["state"] == "camp":
				print("   ", n, " ", c["node"].global_position, " to ", c["camp_at"], main.play.camp._seat.get(n))
		ok(settled >= 4, "crew settled round the camp (%d)" % settled)
		rv._effects(0.016, Color(0.8, 0, 0, 0), 0.5)
		# (12-29: tyre paint only exists on the solid rover, link rover3d=1; the drawn rover keeps the wetness for its tracks)
		var dark := true
		for m in rv._tyre_mats:
			dark = dark and (m.get_shader_parameter("albedo") as Color).v < (m.get_meta("base") as Color).v
		ok(rv._wet > 0.99 and dark, "tyres wet and darker in the creek")
		rv._effects(45.0, Color(0, 0, 0, 0), 0.0)
		ok(rv._wet < 0.6 and rv._wet > 0.0, "tyres drying (%.2f)" % rv._wet)
		rv.mount_up()
		ok(not rv.camp, "mount up breaks camp")
		print("RESULT fails=%d" % fails)
		quit(1 if fails > 0 else 0)
	return false
