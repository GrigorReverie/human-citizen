extends SceneTree
## Grigor 12-20 controls: the rover and the ship are both directional (push the way she should go on screen). Real touches through the HUD.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_controls_test.gd -- mode=drive|fly
var main
var hud
var f := 0
var fails := 0
var mark := {}
var mode := "drive"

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

func _screen_dir(sd: Vector2) -> Vector2:
	# stick (x right, y up) -> ground direction (x, z), the same way the rover reads it
	var cam: Camera3D = main.rig.camera
	var r := Vector3(cam.global_basis.x.x, 0, cam.global_basis.x.z).normalized()
	var u := Vector3(-cam.global_basis.z.x, 0, -cam.global_basis.z.z).normalized()
	var w := r * sd.x + u * sd.y
	return Vector2(w.x, w.z).normalized()

func _nose() -> Vector2:
	var h: float = main.rover.heading
	return Vector2(cos(h), -sin(h))

func btn(id: String) -> Dictionary:
	for b in hud._buttons:
		if b["id"] == id:
			return b
	return {}

func _initialize():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("mode="):
			mode = a.substr(5)
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	if mode == "drive":
		main.set_meta("opts", {"t": "13", "time_run": "0", "save": "0", "drive": "1", "rover_at": "-60,60", "at": "-60,64"})
	else:
		main.set_meta("opts", {"t": "13", "time_run": "0", "save": "0", "at": "-6,40", "fly": "1", "falt": "40"})
	root.add_child(main)

func _process(_d):
	f += 1
	if hud == null and main.get("hud"):
		hud = main.hud
	if hud == null:
		return false
	var vs: Vector2 = hud.vsize()
	if mode == "drive":
		match f:
			40:
				main.rover.lever_mode = false          # the 12-20 push-to-go stick (12-23 aim + lever: v3_drive_lever_test)
				ok(hud.driving() == false, "no split gas lever: driving is directional (same as the ship)")
				ok(main.rover.directional and main.rover.driving, "at the wheel, directional")
				mark["p"] = main.rover.position
				var o := Vector2(vs.x * 0.3, vs.y * 0.75)
				touch(22, o, true)
				drag(22, o + Vector2(V3Style.pt(60), 0))                         # push right on screen
			190:
				var mv: Vector3 = main.rover.position - mark["p"]
				var want := _screen_dir(Vector2(1, 0))
				var d2 := Vector2(mv.x, mv.z)
				ok(d2.length() > 8.0, "she drives (%.1f m)" % d2.length())
				ok(d2.normalized().dot(want) > 0.7, "pushing right takes her right on screen, nose or tail first (dot %.2f)" % d2.normalized().dot(want))
				var o := Vector2(vs.x * 0.3, vs.y * 0.75)
				drag(22, o + Vector2(0, V3Style.pt(60)))                         # pull straight down
				mark["p"] = main.rover.position
			400:
				var want := _screen_dir(Vector2(0, -1))
				ok(_nose().dot(want) > 0.8, "pulling down turns her round to go down the screen (dot %.2f)" % _nose().dot(want))
				touch(22, Vector2.ZERO, false)
				mark["v"] = absf(main.rover.speed)
			470:
				ok(absf(main.rover.speed) < float(mark["v"]) * 0.6 + 0.3, "let go = she rolls to a stop (%.1f -> %.1f m/s)" % [mark["v"], main.rover.speed])
				# tap to go in the rover (Grigor 12-20 19:59Z)
				main.ctl.set_move_mode("tap")
				var rp: Vector3 = main.rover.position
				var gp := Vector3(rp.x + 45, 0, rp.z + 20)
				gp.y = main.ground.height_at(gp.x, gp.z)
				mark["goal"] = gp
				mark["d0"] = Vector2(rp.x - gp.x, rp.z - gp.z).length()
				var spg: Vector2 = main.rig.camera.unproject_position(gp)
				touch(25, spg, true)
				touch(25, spg, false)
			760:
				var rp2: Vector3 = main.rover.position
				var dn := Vector2(rp2.x - mark["goal"].x, rp2.z - mark["goal"].z).length()
				ok(dn > float(mark["d0"]) - 8.0, "a tap on the land no longer drives her (Grigor 12-23: stick + lever) (%.0f -> %.0f m)" % [mark["d0"], dn])
				main.ctl.set_move_mode("stick")
			800:
				# Grigor 12-20 21:32Z: standing, push the opposite way to her nose: she backs up
				mark["h"] = main.rover.heading
				mark["p"] = main.rover.position
				var back := Vector2(-cos(main.rover.heading), sin(main.rover.heading))    # ground dir behind her (x, z)
				var cam: Camera3D = main.rig.camera
				var r := Vector2(cam.global_basis.x.x, cam.global_basis.x.z).normalized()
				var u := Vector2(-cam.global_basis.z.x, -cam.global_basis.z.z).normalized()
				var sd := Vector2(back.dot(r), back.dot(u))                               # stick (x right, y up)
				var o := Vector2(vs.x * 0.3, vs.y * 0.75)
				touch(26, o, true)
				drag(26, o + Vector2(sd.x, -sd.y) * V3Style.pt(60))
			880:
				var mv: Vector3 = main.rover.position - mark["p"]
				var back2 := Vector2(-cos(float(mark["h"])), sin(float(mark["h"])))
				ok(main.rover.speed < -1.0 and main.rover.backing, "pushing against her nose: she reverses (%.1f m/s)" % main.rover.speed)
				ok(Vector2(mv.x, mv.z).length() > 2.0 and Vector2(mv.x, mv.z).normalized().dot(back2) > 0.8, "tail first, the way he pushed (%.1f m)" % Vector2(mv.x, mv.z).length())
				ok(absf(angle_difference(float(mark["h"]), main.rover.heading)) < 0.5, "without swinging round (%.2f rad)" % angle_difference(float(mark["h"]), main.rover.heading))
				touch(26, Vector2.ZERO, false)
			930:
				ok(absf(main.rover.speed) < 0.6, "let go: she stops (%.2f m/s)" % main.rover.speed)
				print("DONE fails=%d" % fails)
				quit(1 if fails > 0 else 0)
	else:
		match f:
			60:
				ok(main.core.directional, "flight is directional by default")
				mark["p"] = main.core.pos
				var o := Vector2(vs.x * 0.3, vs.y * 0.75)
				touch(24, o, true)
				drag(24, o + Vector2(V3Style.pt(60), 0))                         # push right on screen
			240:
				var mv: Vector2 = main.core.pos - mark["p"]
				var want: Vector2 = (main.core.s2g.call(Vector2(1, 0)) as Vector2).normalized()
				ok(mv.length() > 15.0 and mv.normalized().dot(want) > 0.7, "pushing right flies her right on screen (%.1f m, dot %.2f)" % [mv.length(), mv.normalized().dot(want) if mv.length() > 0.1 else 0.0])
				touch(24, Vector2.ZERO, false)
				mark["b"] = main.rig.boost
			250:
				# pinch in flight (Grigor 12-20 21:35Z): two fingers apart = closer, together = further
				touch(27, Vector2(vs.x * 0.42, vs.y * 0.5), true)
				touch(28, Vector2(vs.x * 0.58, vs.y * 0.5), true)
			252:
				drag(27, Vector2(vs.x * 0.25, vs.y * 0.5))
				drag(28, Vector2(vs.x * 0.75, vs.y * 0.5))
			254:
				ok(main.fly_zoom < 0.6, "pinch apart in flight zooms in (x%.2f)" % main.fly_zoom)
				drag(27, Vector2(vs.x * 0.47, vs.y * 0.5))
				drag(28, Vector2(vs.x * 0.53, vs.y * 0.5))
			256:
				ok(main.fly_zoom > 1.2, "pinch together zooms out past the usual flight view (x%.2f)" % main.fly_zoom)
				touch(27, Vector2.ZERO, false)
				touch(28, Vector2.ZERO, false)
			280:
				ok(main.rig.boost > float(mark["b"]) * 1.1, "the view really widens (boost %.1f -> %.1f)" % [mark["b"], main.rig.boost])
				print("DONE fails=%d" % fails)
				quit(1 if fails > 0 else 0)
	return false
