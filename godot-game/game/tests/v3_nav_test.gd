extends SceneTree
## Grigor 12-20 19:59Z: tap-to-go (switch with the stick), the altimeter slider, hold the Brask = her systems, the
## way-arrow to the waypoint. Real touches through the HUD.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_nav_test.gd -- mode=foot|fly
var main
var hud
var f := 0
var fails := 0
var mark := {}
var mode := "foot"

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

func btn(id: String) -> Dictionary:
	for b in hud._buttons:
		if b["id"] == id:
			return b
	return {}

func sp(at: Vector3) -> Vector2:
	return main.rig.camera.unproject_position(at)

func _initialize():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("mode="):
			mode = a.substr(5)
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	if mode == "foot":
		main.set_meta("opts", {"t": "13", "time_run": "0", "save": "0", "at": "-40,40", "move": "stick", "alt": "buttons"})
	else:
		main.set_meta("opts", {"t": "13", "time_run": "0", "save": "0", "at": "-6,40", "fly": "1", "falt": "40", "move": "stick", "alt": "slider"})
	root.add_child(main)

func _process(_d):
	f += 1
	if hud == null and main.get("hud"):
		hud = main.hud
	if hud == null:
		return false
	var vs: Vector2 = hud.vsize()
	if mode == "foot":
		match f:
			40:
				ok(main.ctl != null and not main.ctl.tap_mode(), "stick is the default way to move")
				var rows: Array = main.ui_test_rows()
				ok(rows.any(func(r): return r["id"] == "c_move") and rows.any(func(r): return r["id"] == "c_alt"), "YOU settings: Moving + Flying height")
				main.ui_device_press("c_move")
				ok(main.ctl.tap_mode(), "the setting switches to tap to go")
				# tap a spot on the land ~8 m away on screen
				var cp: Vector3 = main.captain.position
				mark["goal"] = cp + Vector3(6, 0, -5)
				mark["goal"].y = main.ground.height_at(mark["goal"].x, mark["goal"].z)
				var p := sp(mark["goal"])
				touch(31, p, true)
			42:
				touch(31, sp(mark["goal"]), false)
			44:
				ok(main.ctl.goto != null, "a tap on the land sets where to go")
				ok(not hud.stick_on, "no stick in tap mode")
			190:
				var cp2: Vector3 = main.captain.position
				var dd := Vector2(cp2.x - mark["goal"].x, cp2.z - mark["goal"].z).length()
				ok(dd < 1.2 and main.ctl.goto == null, "he walks there and stops (%.2f m off)" % dd)
				ok(main._stick == Vector2.ZERO, "and stands still")
				# lead him: finger down and drag
				var o := Vector2(vs.x * 0.5, vs.y * 0.62)
				touch(32, o, true)
				mark["p"] = main.captain.position
			192:
				drag(32, Vector2(vs.x * 0.5, vs.y * 0.62) + Vector2(V3Style.pt(30), 0))
			196:
				drag(32, Vector2(vs.x * 0.5, vs.y * 0.62) + Vector2(V3Style.pt(70), 0))
			240:
				ok(hud.steer_hidden and main.captain.position.distance_to(mark["p"]) > 2.0, "on foot a dragged finger steers him (V2 Chill) (%.1f m)" % main.captain.position.distance_to(mark["p"]))
				touch(32, Vector2(vs.x * 0.5, vs.y * 0.62) + Vector2(V3Style.pt(70), 0), false)
			242:
				ok(not main.ctl.goto_lead, "lifting the finger lets him finish the walk")
				# the way-arrow
				if main.play and main.play.world:
					main.play.world.waypoint = Vector2(main.captain.position.x + 300, main.captain.position.z - 200)
				else:
					hud.device.waypoint = Vector2(main.captain.position.x + 300, main.captain.position.z - 200)
			246:
				var d = hud.nav_dir()
				ok(d != null and (d as Vector2).length() > 300.0, "the way-arrow points at the waypoint (%s)" % str(d))
				if main.play and main.play.world:
					main.play.world.waypoint = Vector2(main.captain.position.x + 10, main.captain.position.z)
			248:
				ok(hud.nav_dir() == null, "and hides once he is there")
				# hold the parked Brask: her systems
				var sp2 := sp(main._ship_at + Vector3(0, main.sk.mid, 0))
				touch(33, sp2, true)
			272:
				ok(hud.ring_open and hud.ring_target == "ship", "holding the Brask opens her ring")
				var ids: Array = hud.ring_items.map(func(it): return it["id"])
				ok(ids.has("ship_lights") and ids.has("ship_scan") and (ids.has("ship_status") or ids.has("p:sys:list")), "lights, scan, status on it (%s)" % str(ids))
				touch(33, sp2_last(), false)
				mark["lit"] = main.play.wear.lights() if main.play else true
				main.ui_press("ship_lights")
			276:
				if main.play:
					ok(main.play.wear.lights() != bool(mark["lit"]), "LIGHTS switches her lights")
				hud.close_ring()
				main.ui_device_press("c_move")
				ok(not main.ctl.tap_mode(), "and back to the stick")
				print("DONE fails=%d" % fails)
				quit(1 if fails > 0 else 0)
	else:
		match f:
			40:
				ok(main.ctl.slider() and not btn("alt").is_empty() and btn("rocker").is_empty(), "slider mode: the altimeter replaces CLIMB / DESCEND")
				var r: Rect2 = btn("alt")["rect"]
				var inner := r.grow_individual(0, -V3Style.pt(14), 0, -V3Style.pt(14))
				var y := inner.end.y - V3Controls.v_of(150.0) * inner.size.y
				touch(41, Vector2(r.get_center().x, y), true)
			42:
				touch(41, Vector2.ZERO, false)
				ok(absf(float(main.ctl.alt_set) - 150.0) < 6.0, "a touch on the altimeter sets the height (%.0f m)" % float(main.ctl.alt_set))
				mark["t0"] = f
			400:
				ok(absf(main.flight.alt - 150.0) < 8.0, "she climbs to it and holds (%.0f m)" % main.flight.alt)
				hud.set_alt(30.0)
			760:
				ok(absf(main.flight.alt - 30.0) < 6.0, "and sinks to a lower one (%.0f m)" % main.flight.alt)
				# hold the flying ship: her systems
				var p := sp(main._fly_focus.global_position)
				mark["sp"] = p
				touch(42, p, true)
			784:
				ok(hud.ring_open and hud.ring_target == "ship", "holding her in the air opens her ring")
				var ids: Array = hud.ring_items.map(func(it): return it["id"])
				ok(ids.has("land") and ids.has("ship_lights") and ids.has("ship_scan") and ids.any(func(x): return String(x).begins_with("alt_mode")), "land, lights, scan, height mode (%s)" % str(ids))
				touch(42, mark["sp"], false)
			786:
				hud.close_ring()
				main.ui_press("alt_mode")
				ok(not main.ctl.slider(), "switch back to the climb / descend buttons")
			788:
				ok(not btn("rocker").is_empty(), "the rocker is back")
				main.ui_press("move_mode")
				# tap-to-fly is a gear-down thing (Grigor 12-23 rule): with the flight steps on, as in the game, he
				# lowers the legs first (with steps off they go up on their own above 30 m and taps never fly her)
				main.steps = true
				if main._gear_up:
					main.gear_toggle()
				var fp: Vector3 = main._fly_focus.global_position
				mark["goal"] = Vector3(fp.x + 120, 0, fp.z + 40)
				mark["goal"].y = main.ground.height_at(mark["goal"].x, mark["goal"].z)
				mark["d0"] = Vector2(main.core.pos.x - mark["goal"].x, main.core.pos.y - mark["goal"].z).length()
				touch(43, sp(mark["goal"]), true)
			790:
				touch(43, sp(mark["goal"]), false)
			792:
				ok(main.ctl.goto != null, "tap mode in the air: a tap on the land sets where she flies")
			1150:
				var dn := Vector2(main.core.pos.x - mark["goal"].x, main.core.pos.y - mark["goal"].z).length()
				ok(dn < 25.0, "she flies there (%.0f -> %.0f m)" % [mark["d0"], dn])
				main.ui_press("move_mode")
				print("DONE fails=%d" % fails)
				quit(1 if fails > 0 else 0)
	return false

func sp2_last() -> Vector2:
	return sp(main._ship_at + Vector3(0, main.sk.mid, 0))
