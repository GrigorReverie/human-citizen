extends SceneTree
## Both ships by hand, with the crew (12-31): from his first spot he boards the Brask with FLY, his crew walk up after him,
## up and round and LAND on the pad, out; over to the Mule, the same with her, LAND over the taken pad = beside it.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_two_ships_fly_test.gd [-- shots=<folder>]
var main
var f := 0
var t0 := 40
var stage := "walk"
var fails := 0
var id := "brask"
var shots := ""
var clip := 0
var _snap := ""
var _snap_n := 0
var berth := ShipFleet.beside(ShipKind.mule())

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func snap(n: String) -> void:
	if shots != "":                       # nothing is drawn between the pictures (needs --fixed-fps)
		_snap = "%s/%s_%s.png" % [shots, id, n]
		_snap_n = 90
		RenderingServer.render_loop_enabled = true

func acts() -> Array:
	return main.ui_actions().map(func(a): return String(a["id"]))

func _go(s: String) -> void:
	stage = s
	t0 = f

func _late(s: int, what: String) -> void:
	if f - t0 > 30 * s:
		ok(false, "%s (%s, phase %s, acts %s)" % [what, str(main.captain.position), main.flight.phase, str(acts())])
		_end()

func _end() -> void:
	print("DONE fails=%d" % fails)
	quit(1 if fails > 0 else 0)

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			shots = a.substr(6)
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "time_run": "0", "t": "10", "steps": "1", "move": "tap", "fleet": "1", "at": "34.5,10.5", "rover_at": "41,18", "folk": "0"})
	root.add_child(main)

func _process(_d: float) -> bool:
	f += 1
	if f < 40:
		return false
	if f == 40 and shots != "":
		RenderingServer.render_loop_enabled = false
	if _snap_n > 0:
		_snap_n -= 1
		if _snap_n == 0:
			root.get_texture().get_image().save_png(_snap)
			RenderingServer.render_loop_enabled = false
	if f == 40:
		main.play.press("crew_all:follow")
	match stage:
		"walk":
			var want: Vector2 = Vector2(-36, 6) if id == "brask" else berth + Vector2(-14, 3)
			if f - t0 == 1:
				main.ctl.goto = Vector3(want.x, main.ground.height_at(want.x, want.y), want.y)
				main.ctl.goto_run = true
			# he never walks through either of them
			var c: Vector3 = main.captain.position
			if main.in_ship(c) == "" and main._solid_shapes(c):
				clip += 1
			if Vector2(c.x, c.z).distance_to(want) < 1.5 and f - t0 > 150:
				ok(main.sk.id == id and acts().has("fly"), "round to the %s: FLY is hers" % id)
				ok(clip == 0, "round their hulls, not through them")
				snap("a_near")
				main.ui_press("fly")
				_go("board")
			_late(90, "walks to the " + id)
		"board":
			if main.aboard_parked:
				snap("b_seat")
				main.ui_press("step_engines")
				_go("lift")
			_late(120, "boards")
		"lift":
			if main.engines_on and acts().has("step_lift"):
				main.ui_press("step_lift")
			if main.flight.phase == "air" and main.flight.alt > 14.0:
				ok(main.sk.id == id and main.fleet.standing().size() == 1, "the %s is up, the other stands" % id)
				ok(main.play.crew.flown.size() >= 3, "%d of the crew came along" % main.play.crew.flown.size())
				snap("c_up")
				_go("off")
			_late(60, "lifts")
		"off":
			if f - t0 == 1:
				main.core.pos += Vector2(16, 14) if id == "brask" else -main.core.pos + Vector2(6, 4)
			if f - t0 == 30:
				main.ui_press("land")
			if f - t0 == 60:
				snap("d_lining")
			if main._parked:
				var to: Vector2 = Vector2.ZERO if id == "brask" else berth
				ok(Vector2(main._ship_at.x, main._ship_at.z).distance_to(to) < 0.6, "the %s sets down in her place" % id)
				main.ui_press("step_out")
				_go("out")
			_late(90, "lands")
		"out":
			if f - t0 == 60 and main.play.crew.flown.size() > 0:
				main.play.crew.disembark()
			if main.captain.visible and not main.aboard_parked and main._auto.is_empty() and main.in_ship(main.captain.position) == "" and f - t0 > 300:
				ok(main.sk.id == id, "out of the %s, on the ground" % id)
				snap("e_out")
				if id == "mule":
					_end()
					return false
				main.play.press("crew_all:follow")
				id = "mule"
				_go("walk")
			_late(60, "gets out")
	return false
