extends SceneTree
## Version 3 slice: flying and landing played on the twin sticks the way he would: from a new game walk up the ramp,
## lift off, climb on the right thumb, fly the left stick out to the flats south of the butte, LAND, walk down the
## ramp; then up again, try to set down on Halden's roofs (Ines says no and where open ground is), fly there, land.
## Prints each leg's time. xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . \
##   -s res://tests/play_fly_land_test.gd [-- shots=/tmp/fl]
var main
var hud
var f := 0
var fails := 0
var stage := "start"
var t_stage := 0
var shots := ""
var legs := {}
var target := Vector2.ZERO
var said: Array = []
var hold_up := false
var worst_alt_drop := 0.0

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _initialize():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			shots = a.substr(6)
			DirAccess.make_dir_recursive_absolute(shots)
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "t": "9.5"})
	root.add_child(main)

func _shot(n: String) -> void:
	if shots != "":
		root.get_viewport().get_texture().get_image().save_jpg(shots.path_join(n + ".jpg"), 0.85)

func _secs() -> float:
	return (f - t_stage) / 30.0

func _go(next: String) -> void:
	stage = next
	t_stage = f

func win(p: Vector2) -> Vector2:
	return root.get_final_transform() * p

## the right thumb (height stick in HOVER): down at 80 % across, 70 % down, dragged up by `k` of its reach
func _rthumb(k: float) -> void:
	var vs: Vector2 = hud.vsize()
	var o := Vector2(vs.x * 0.8, vs.y * 0.7)
	if k == 0.0:
		if hold_up:
			var e := InputEventScreenTouch.new()
			e.index = 31
			e.position = win(o)
			e.pressed = false
			Input.parse_input_event(e)
			hold_up = false
		return
	if not hold_up:
		var e := InputEventScreenTouch.new()
		e.index = 31
		e.position = win(o)
		e.pressed = true
		Input.parse_input_event(e)
		hold_up = true
	var d := InputEventScreenDrag.new()
	d.index = 31
	d.position = win(o + Vector2(0, -V3Style.pt(55) * k))
	Input.parse_input_event(d)

## the left stick toward a point on the land (DIR: the stick points the way on screen), easing off near it
func _fly_to(to: Vector2) -> float:
	var core: FlightCore = main.core
	var d := to - core.pos
	var cam: Basis = main.rig.camera.global_basis
	var r := Vector2(cam.x.x, cam.x.z).normalized()
	var u := Vector2(-cam.z.x, -cam.z.z).normalized()
	var w := d.normalized()
	var vel := core.vel if core.get("vel") is Vector2 else Vector2.ZERO
	# a pilot eases off well before the spot and leans back against the drift
	var mg := clampf(d.length() / 120.0, 0.0, 1.0)
	var aim := w * mg - vel / 60.0 * (1.0 - mg)
	if aim.length() < 0.05:
		main._stick = Vector2.ZERO
	else:
		main._stick = Vector2(aim.dot(r), aim.dot(u)).limit_length(1.0)
	return d.length()

func _process(_d) -> bool:
	f += 1
	# (drawn now and then only: the whole flight then fits in a couple of minutes; it needs --fixed-fps)
	RenderingServer.render_loop_enabled = shots != "" or f < 8 or f % 30 == 0
	if hud == null and main.get("hud"):
		hud = main.hud
	if f < 20 or hud == null:
		return false
	match stage:
		"start":
			main._stick_id = 99
			ok(main._parked, "the Brask stands on the pad")
			_go("walk")
		"walk":
			# a few steps toward her ramp until FLY shows on the main button
			if not main._near_ship() and _secs() < 20:
				var d := Vector2(main._ship_at.x + main.sk.foot.x - main.captain.position.x, main._ship_at.z + main.sk.foot.z - main.captain.position.z)
				var cam: Basis = main.rig.camera.global_basis
				var r := Vector2(cam.x.x, cam.x.z).normalized()
				var u := Vector2(-cam.z.x, -cam.z.z).normalized()
				main._stick = Vector2(d.normalized().dot(r), d.normalized().dot(u)) * 0.6
				return false
			main._stick = Vector2.ZERO
			ok(main.ui_actions().map(func(a): return a["id"]).has("fly"), "FLY on the main button by the Brask (%.0f s)" % _secs())
			main.ui_press("fly")
			ok(main.auto_busy(), "FLY: he walks to her ramp")
			_go("board")
		"board":
			if main.flight.phase != "air" and _secs() < 60:
				return false
			legs["walk aboard + lift off"] = _secs()
			ok(main.flight.phase == "air", "she lifts off (%.0f s from the tap)" % _secs())
			if main.core == null:
				_go("end")
				return false
			_go("climb")
		"climb":
			if main.core.vy_goal != null and _secs() < 10:
				return false                   # the lift-off climb to 12 m runs on its own
			_rthumb(1.0)
			if main.flight.alt < 45.0 and _secs() < 30:
				return false
			_rthumb(0.0)
			legs["climb to 45 m"] = _secs()
			ok(main.flight.alt >= 45.0, "the right thumb climbs her (%.0f m in %.0f s)" % [main.flight.alt, _secs()])
			_shot("01_up")
			target = Vector2(400, -20)
			_go("cross")
		"cross":
			var dd := _fly_to(target)
			if f % 300 == 0:
				_shot("02_cross_%d" % (f / 300))
			var core: FlightCore = main.core
			if (dd > 6.0 or core.speed() > 2.0) and _secs() < 120:
				return false
			main._stick = Vector2.ZERO
			legs["pad -> butte flats" if not has_meta("refused") else "to Ines's open ground"] = _secs()
			ok(dd <= 6.0 and core.speed() <= 2.0, "flew out to the flats by the butte and held over the spot (%.0f s, %.0f m off, %.1f m/s)" % [_secs(), dd, core.speed()])
			main.ui_press("land")
			if not main._landing:
				# refused (the cairn trail crosses these flats): Ines says where open ground is; he flies there
				var chk: Dictionary = main.play.land_check(main.core.pos)
				print("  refused: %s. Ines: %s" % [chk["why"], main.play.land_refusal(main.core.pos, chk["why"])])
				var q = main.play.land_near(main.core.pos)
				ok(q != null and not has_meta("refused"), "refused once, Ines points to open ground (%s)" % str(q))
				set_meta("refused", true)
				if q != null:
					target = q
					_go("cross")
					return false
			ok(main._landing, "LAND here: she starts down (%s at %s)" % [str(main.play.land_check(main.core.pos)), str(main.core.pos.round())])
			_go("land")
		"land":
			if not main._parked and _secs() < 60:
				return false
			legs["LAND -> on the ground"] = _secs()
			ok(main._parked, "she sets down (%.0f s)" % _secs())
			ok(Vector2(main._ship_at.x, main._ship_at.z).distance_to(target) < 10.0, "where he held her (%.1f m off)" % Vector2(main._ship_at.x, main._ship_at.z).distance_to(target))
			_go("ramp")
		"ramp":
			if main.auto_busy() and _secs() < 20:
				return false
			legs["down the ramp"] = _secs()
			var cp: Vector3 = main.captain.position
			ok(main.captain.visible and not main.auto_busy(), "he walks down the ramp (%.0f s)" % _secs())
			ok(not main._solid(cp) and not main._trapped(cp), "and stands on open ground (%s)" % str(Vector2(cp.x, cp.z).round()))
			ok(Vector2(cp.x, cp.z).distance_to(PixelPlay.cave_mouth()) < 80.0, "a short walk to the cave slot (%.0f m)" % Vector2(cp.x, cp.z).distance_to(PixelPlay.cave_mouth()))
			_shot("03_landed")
			main.ui_press("fly")
			_go("board2")
		"board2":
			if main.flight.phase != "air" and _secs() < 60:
				return false
			ok(main.flight.phase == "air", "up again (%.0f s)" % _secs())
			_go("climb2")
		"climb2":
			if main.core.vy_goal != null and _secs() < 10:
				return false
			_rthumb(1.0)
			if main.flight.alt < 35.0 and _secs() < 30:
				return false
			_rthumb(0.0)
			target = Vector2(110, -30)            # over Halden's shops
			_go("town")
		"town":
			var dd := _fly_to(target)
			if (dd > 6.0 or main.core.speed() > 2.5) and _secs() < 120:
				return false
			main._stick = Vector2.ZERO
			legs["butte -> over Halden"] = _secs()
			var before: int = said.size()
			main.ui_press("land")
			ok(not main._landing, "LAND over Halden's roofs: she does not come down")
			var chk: Dictionary = main.play.land_check(main.core.pos)
			print("  check: %s" % str(chk))
			print("  Ines: %s" % main.play.land_refusal(main.core.pos, chk.get("why", "")))
			var q = main.play.land_near(main.core.pos)
			ok(q != null, "there is open ground near Halden (%s)" % str(q))
			if q != null:
				target = q
			_shot("04_refused")
			_go("move")
		"move":
			var dd := _fly_to(target)
			if (dd > 6.0 or main.core.speed() > 2.0) and _secs() < 90:
				return false
			main._stick = Vector2.ZERO
			legs["to the open ground"] = _secs()
			main.ui_press("land")
			ok(main._landing, "LAND on the open ground Ines pointed to (%s at %s)" % [str(main.play.land_check(main.core.pos)), str(main.core.pos.round())])
			_go("land2")
		"land2":
			if not main._parked and _secs() < 60:
				return false
			ok(main._parked, "she sets down by Halden (%.0f s)" % _secs())
			_go("ramp2")
		"ramp2":
			if main.auto_busy() and _secs() < 20:
				return false
			var cp: Vector3 = main.captain.position
			ok(not main._solid(cp) and not main._trapped(cp), "he walks down onto open ground (%s)" % str(Vector2(cp.x, cp.z).round()))
			_shot("05_town_landed")
			_go("end")
		"end":
			for k in legs:
				print("LEG %-24s %4.0f s" % [k, legs[k]])
			print("DONE fails=%d" % fails)
			quit(1 if fails > 0 else 0)
	return false
