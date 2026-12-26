extends SceneTree
## Pixel valley: walk, take off (live 3D Brask + shadow card), climb, land back to the flat picture.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/pixel_valley_test.gd
var main
var f := 0
var fails := 0
var p0: Vector3
var phase := "walk"
var t0 := 0

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"t": "17", "time_run": "0", "at": "-6,40"})
	root.add_child(main)

func _process(_d):
	f += 1
	if f == 10:
		p0 = main.captain.position
		main._stick_id = 99            # scripted stick (the keyboard leaves it alone)
		main._stick = Vector2(0.5, 0.0)
	if f == 70:
		main._stick = Vector2.ZERO
		ok(main.captain.position.distance_to(p0) > 2.0, "captain walks (%.1f m)" % main.captain.position.distance_to(p0))
		ok(absf(main.captain.position.y - main.ground.height_at(main.captain.position.x, main.captain.position.z)) < 0.05, "feet on the land")
		ok(main.pieces.chunks.has("fixed"), "parked ship picture in the fixed set")
		main._take_off()
		t0 = f
		phase = "air"
	if phase == "air" and f == t0 + 5:
		ok(main.ship != null and main.ship.is_inside_tree(), "3D Brask live when flying")
		ok(not main.captain.visible, "captain aboard")
		main.hud.hold_rocker(1.0)
	if phase == "air" and f == t0 + 150:
		main.hud.hold_rocker(0.0)
		ok(main.flight.alt > 15.0, "climbs (alt %.1f m)" % main.flight.alt)
		ok(main.ss_strength > 0.0, "ship shadow map on while flying (%.2f)" % main.ss_strength)
		ok(main.core.vy_goal == null, "height handed to the stick after the climb-out")
		main._stick = Vector2(0.0, 0.8)
	if phase == "air" and f == t0 + 260:
		main._stick = Vector2.ZERO
		main._land()
		phase = "landing"
		t0 = f
	if phase == "landing" and main._parked:
		ok(main.ship == null, "3D ship freed on touch-down")
		ok(main.pieces.chunks.has("ship"), "landed picture placed where she touched down")
		ok(main.captain.visible, "captain steps off")
		ok(main.ss_strength == 0.0, "ship shadow map off when parked")
		print("landed after %d frames at %s" % [f - t0, str(main._ship_at)])
		# (12-25: LAND over the pad's square, or within 10 m of it, centres her on the pad: either is right)
		var dl := Vector2(main._ship_at.x, main._ship_at.z).length()
		ok(dl > 20.0 or dl < 0.6, "landed off the pad, or centred on it when LAND was pressed over it (%.1f m)" % dl)
		phase = "done"
	if phase == "landing" and not main._landing and not main._parked and main.core != null:
		# refused where she stopped (12-21: LAND on the move brakes first, then checks; this run stops over Halden's
		# north edge): fly to the open ground Ines names and land there
		if not has_meta("q"):
			set_meta("q", main.play.land_near(main.core.pos))
		var q = get_meta("q")
		if q != null:
			var d: Vector2 = q - main.core.pos
			var cam: Basis = main.rig.camera.global_basis
			var r := Vector2(cam.x.x, cam.x.z).normalized()
			var u := Vector2(-cam.z.x, -cam.z.z).normalized()
			var aim: Vector2 = d.normalized() * clampf(d.length() / 120.0, 0.0, 1.0) - main.core.vel / 60.0 * (1.0 - clampf(d.length() / 120.0, 0.0, 1.0))
			main._stick = Vector2(aim.dot(r), aim.dot(u)).limit_length(1.0) if aim.length() > 0.05 else Vector2.ZERO
			if d.length() < 6.0 and main.core.speed() < 2.0:
				main._stick = Vector2.ZERO
				main._land()
	if phase == "landing" and f > t0 + 1800:
		ok(false, "lands within 60 s (alt %.1f)" % main.flight.alt)
		phase = "done"
	if phase == "done":
		print("RESULT fails=%d" % fails)
		quit(fails)
	return false
