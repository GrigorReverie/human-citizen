extends SceneTree
## Rover controls (Grigor 12-23): the left stick aims where she goes, the right lever is forward / stop / back and stays
## where he leaves it. Real touches through the HUD.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_drive_lever_test.gd [-- shot]
var main
var hud
var rv
var f := 0
var fails := 0
var mark := {}

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func win(p: Vector2) -> Vector2:
	return root.get_final_transform() * p

func touch(i: int, p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = win(p)
	e.pressed = down
	Input.parse_input_event(e)

func drag(i: int, p: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = win(p)
	Input.parse_input_event(e)

func pedal_rect() -> Rect2:
	for b in hud._buttons:
		if b["id"] == "pedal":
			return b["rect"]
	return Rect2()

func lever_at(v: float) -> Vector2:
	var r := pedal_rect()
	return Vector2(r.get_center().x, r.get_center().y - v * (r.size.y * 0.5 - V3Style.pt(10)))

func snap(n: String) -> void:
	if OS.get_cmdline_user_args().has("shot"):
		root.get_texture().get_image().save_png("/tmp/lever_%s.png" % n)

func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "t": "11", "time_run": "0", "at": "-12,38", "move": "tap", "drive": "lever"})
	root.add_child(main)

func _process(_d):
	f += 1
	if main.get("hud") == null or main.get("play") == null:
		return false
	hud = main.hud
	rv = main.rover
	match f:
		40:
			rv.position.z += 6.0
			rv.get_in(true)
		70:
			ok(rv.aboard and rv.driving and hud.lever_drive(), "at the wheel: aim stick + lever")
			ok(pedal_rect().size.y > 0.0, "the lever is on the right")
			ok(not main.ctl.taps_go(), "a tap on the land doesn't drive her")
			mark["h0"] = rv.heading
			mark["p0"] = rv.position
			touch(5, lever_at(0.8), true)
			touch(5, lever_at(0.8), false)
		72:
			ok(hud.pedal > 0.5, "lever pushed up and let go: it stays (%.2f)" % hud.pedal)
		130:
			ok(rv.speed > 3.0, "forward with no aim (%.1f m/s)" % rv.speed)
			ok(absf(angle_difference(rv.heading, mark["h0"])) < 0.15, "... straight ahead")
			# aim right on screen with the left thumb
			mark["s"] = Vector2(V3Style.pt(90), hud.vsize().y * 0.7)
			touch(6, mark["s"], true)
		132:
			drag(6, mark["s"] + Vector2(V3Style.pt(60), 0))
		170:
			snap("aim")
		200:
			var cam: Camera3D = main.rig.camera
			var rgt := Vector2(cam.global_basis.x.x, cam.global_basis.x.z).normalized()
			var fw := Vector2(cos(rv.heading), -sin(rv.heading))
			ok(fw.dot(rgt) > 0.6, "aim right: she turns to head right on screen (dot %.2f)" % fw.dot(rgt))
			touch(6, mark["s"] + Vector2(V3Style.pt(60), 0), false)
			touch(7, lever_at(0.0), true)
			touch(7, lever_at(0.0), false)
		280:
			ok(absf(hud.pedal) < 0.01 and absf(rv.speed) < 0.3, "lever to the middle: STOP (%.2f m/s)" % rv.speed)
			touch(8, lever_at(-0.7), true)
			touch(8, lever_at(-0.7), false)
			mark["p1"] = rv.position
		340:
			var back := Vector3(cos(rv.heading), 0, -sin(rv.heading)) * -1.0
			ok(rv.speed < -1.0 and (rv.position - mark["p1"]).normalized().dot(back) > 0.8, "lever down: she backs up (%.1f m/s)" % rv.speed)
			snap("back")
			touch(9, lever_at(0.0), true)
			touch(9, lever_at(0.0), false)
			print("DONE fails=%d" % fails)
			quit(1 if fails > 0 else 0)
	return false
