extends SceneTree
## The parked Brask (Grigor 12-20): bumping matches her hull (not a shadow beside it); he walks up her ramp into the
## hold; the rover drives up into the hold and rides along when she flies. Run with --fixed-fps 30. Shots with out=DIR.
var main
var rv
var f := 0
var fails := 0
var out := ""

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _initialize():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"t": "11", "time_run": "0", "at": "-40,4", "zoom": "40", "hud": "0", "folk": "0", "save": "0", "ship": "brask"})
	root.add_child(main)

func shot(n: String) -> void:
	if out != "":
		DirAccess.make_dir_recursive_absolute(out)
		root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, n])

## the stick that walks him along world direction d
func stick_for(d: Vector3) -> Vector2:
	var cb: Basis = main.rig.camera.global_basis
	var r := Vector3(cb.x.x, 0, cb.x.z).normalized()
	var u := Vector3(-cb.z.x, 0, -cb.z.z).normalized()
	return Vector2(r.dot(d), u.dot(d)) * 0.8

func _process(_d):
	f += 1
	var s: Vector3 = main._ship_at
	if f == 5:
		rv = main.rover
		# the hull blocks, the open ground where the old misplaced outline was does not
		ok(main._solid(s + Vector3(0, 0, 0)), "her middle is solid")
		ok(main._solid(s + Vector3(15, 0, 0)), "her bow is solid")
		ok(not main._solid(s + Vector3(-20, 0, 24)), "open pad south-west of her is free")
		ok(not main._solid(s + Vector3(-36, 0, 14)), "open ground off her stern quarter is free")
		ok(main.in_ship(s + Vector3(-30, 0, 4)) == "ramp" and main.in_ship(s + Vector3(-15, 0, 0)) == "hold", "ramp + hold zones")
		rv.position = s + Vector3(-60, 0, 30)          # out of the way for the walk
		main.captain.position = s + Vector3(-36.0, 0, 4.0)
		main.captain.position.y = main.ground.height_at(main.captain.position.x, main.captain.position.z)
	if f == 10:
		main._stick_id = 99
		main._stick = stick_for(Vector3(1, 0, 0))
	if f == 60:
		shot("hold_ramp_walk")
	if f == 300:
		main._stick = Vector2.ZERO
		var c: Vector3 = main.captain.position
		ok(c.x - s.x > -24.0, "walked up the ramp into the hold (x %.1f)" % (c.x - s.x))
		ok(absf(c.y - (s.y + main.sk.floor_y)) < 0.15, "standing on the hold floor (y %.2f)" % (c.y - s.y))
		shot("hold_inside")
		main._stick = stick_for(Vector3(0, 0, -1))
	if f == 480:
		main._stick = Vector2.ZERO
		var c2: Vector3 = main.captain.position
		ok(c2.z - s.z > -5.3 and c2.z - s.z < -4.0, "the hold's port wall stops him (z %.1f)" % (c2.z - s.z))
		main._stick = Vector2.ZERO
	if f > 480 and f < 800:
		var to: Vector3 = s + (Vector3(-24, 0, 4) if f < 640 else Vector3(-36, 0, 4))
		var dd: Vector3 = to - main.captain.position
		dd.y = 0
		main._stick = stick_for(dd.normalized()) if dd.length() > 0.5 else Vector2.ZERO
	if f == 800:
		main._stick = Vector2.ZERO
		var c3: Vector3 = main.captain.position
		ok(c3.x - s.x < -27.0 and c3.x - s.x > -40.0, "walked back down and off the ramp (x %.1f z %.1f)" % [c3.x - s.x, c3.z - s.z])
		# the rover: lined up behind the ramp, driven up into the hold
		rv.position = s + Vector3(-44.0, 0, 4.0)
		rv.heading = 0.0
		rv.position.y = main.ground.height_at(rv.position.x, rv.position.z)
		main.captain.position = rv.position + Vector3(0, 0, 3)
		rv.get_in(true)
		rv.directional = false
	if f == 810:
		main._stick_id = 99
		main._stick = Vector2(0, 0.55)
	if f == 860:
		shot("hold_rover_ramp")
	if f == 1040:
		main._stick = Vector2.ZERO
	if f == 1100:
		var p: Vector3 = rv.position
		ok(main.in_ship(p) == "hold", "the rover drove up into the hold (x %.1f)" % (p.x - s.x))
		ok(absf(p.y - (s.y + main.sk.floor_y)) < 0.3, "on the hold floor (y %.2f)" % (p.y - s.y))
		shot("hold_rover_in")
		main._stick_id = -1
		rv.get_out()
	if f == 1140:
		main._take_off(true)
		ok(not rv.visible and main._rover_hold != null, "she carries the rover")
	if f == 1170:
		main.core.pos = Vector2(-150.0, 100.0)
		main._touch_down(main.ground.height_at(-150.0, 100.0))
		var p2: Vector3 = rv.position
		ok(rv.visible and main.in_ship(p2) == "hold", "the rover is back in her hold where she landed")
	if f == 1240:
		print("DONE fails=%d" % fails)
		quit(1 if fails > 0 else 0)
	return false
