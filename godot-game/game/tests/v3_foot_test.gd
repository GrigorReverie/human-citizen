extends SceneTree
## V2's on-foot controls on the V3 screen (Grigor 12-21 22:53Z): the corner switch, CHILL (tap = walk, double tap = run,
## drag = steer, hold still = the ring at that spot) and ACTION (left stick walks, right stick looks, the bottom bar).
## Real touches through the HUD.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_foot_test.gd [-- shot]
var main
var hud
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

func tap(i: int, p: Vector2) -> void:
	touch(i, p, true)
	touch(i, p, false)

func snap(n: String) -> void:
	if OS.get_cmdline_user_args().has("shot"):
		root.get_texture().get_image().save_png("/tmp/foot_%s.png" % n)

func cap_sp() -> Vector2:
	return main.rig.camera.unproject_position(main.captain.global_position + Vector3(0, 0.9, 0))

func cap2() -> Vector2:
	return Vector2(main.captain.position.x, main.captain.position.z)

func bar(k: String) -> Vector2:
	for b in hud.foot.bar:
		if b[0] == k:
			return (b[3] as Rect2).get_center()
	return Vector2(-99, -99)

func rowc(id: String) -> Vector2:
	for r in hud.foot.row:
		if r[0] == id:
			return (r[3] as Rect2).get_center()
	return Vector2(-99, -99)

func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "time_run": "0", "t": "11", "at": "-24,40", "move": "tap"})
	root.add_child(main)

func _process(_d):
	f += 1
	if hud == null and main.get("hud"):
		hud = main.hud
	if hud == null or main.get("play") == null:
		return false
	var ctl = main.ctl
	match f:
		40:
			ok(ctl.tap_mode() and hud.foot.sw_r > 0.0, "on foot: Chill, the corner switch shows")
			ok(hud.foot.sw_c.x < hud.vsize().x * 0.2 and hud.foot.sw_c.y > hud.vsize().y * 0.85, "the switch sits bottom left")
			mark["p0"] = cap2()
			mark["sp"] = cap_sp() + Vector2(V3Style.pt(60), V3Style.pt(120))
			tap(1, mark["sp"])
		42:
			ok(ctl.goto != null and not ctl.goto_run, "tap the land: he walks there")
			ok(not hud.foot._ping.is_empty(), "a faint ring where the tap landed")
			snap("chill_tap")
		60:
			var d: float = cap2().distance_to(mark["p0"])
			ok(d > 0.3 and d < 2.4, "walking pace, not a run (%.2f m in 0.6 s)" % d)
			# a double tap runs
			mark["sp"] = cap_sp() + Vector2(V3Style.pt(-70), V3Style.pt(100))
			tap(2, mark["sp"])
		64:
			tap(3, mark["sp"])
		66:
			ok(ctl.goto != null and ctl.goto_run, "double tap: he runs there")
			ctl.clear_goto()
			main._stick = Vector2.ZERO
			mark["p0"] = cap2()
			mark["d0"] = cap_sp() + Vector2(V3Style.pt(-40), V3Style.pt(120))
			touch(4, mark["d0"], true)
		68:
			drag(4, mark["d0"] + Vector2(V3Style.pt(40), 0))
		70:
			ok(hud.stick_on and hud.steer_hidden, "drag: he is steered directly by an unseen stick")
			snap("chill_steer")
		90:
			ok(cap2().distance_to(mark["p0"]) > 0.5, "and he walks the way of the drag")
			touch(4, mark["d0"] + Vector2(V3Style.pt(40), 0), false)
			mark["h"] = cap_sp() + Vector2(V3Style.pt(50), V3Style.pt(-110))
			touch(5, mark["h"], true)
		110:
			ok(hud.ring_open and String(hud.ring_target).begins_with("spot:"), "press and hold still: the ring at that spot")
			var ids: Array = hud.ring_items.map(func(it): return it["id"])
			ok(ids.size() == 4 and String(ids[0]).begins_with("spot:walk") and String(ids[1]).begins_with("spot:run"), "walk / run / sneak here, look")
			snap("chill_ring")
			touch(5, mark["h"], false)
		112:
			hud.close_ring()
			main.ui_press(String(hud.ring_items[1]["id"]))
			ok(ctl.goto != null and ctl.goto_run, "Run here: he runs there")
			ctl.clear_goto()
			main._stick = Vector2.ZERO
			tap(6, hud.foot.sw_c)
		114:
			ok(not ctl.tap_mode() and hud.foot.action(), "the switch: Action")
			ok(hud.foot.bar.size() == 3, "the bar: orders, pack, map (stance + items moved to the hold buttons)")
			hud.holds.open("mode")
		116:
			ok(hud.holds.fan.size() == 4, "MODE hold: relaxed, sneak, combat, crouch (%d)" % hud.holds.fan.size())
			snap("action_stance")
			hud.holds.release(hud.holds._spot(hud.holds.fan[3]))
		118:
			ok(main.stance_pick == 1 and main.play.stance() >= 1, "CROUCH: he crouches")
			hud.holds.open("mode")
			hud.holds.release(hud.holds._spot(hud.holds.fan[3]))
		120:
			ok(main.stance_pick == 0, "STAND")
			# the right thumb looks: push it left and he faces screen-left
			mark["l0"] = Vector2(hud.vsize().x * 0.75, hud.vsize().y * 0.6)
			touch(10, mark["l0"], true)
		122:
			drag(10, mark["l0"] + Vector2(V3Style.pt(-45), 0))
		126:
			var ld: Vector2 = hud.foot.look_dir()
			var cam: Camera3D = main.rig.camera
			var r := Vector2(cam.global_basis.x.x, cam.global_basis.x.z).normalized()
			ok(hud.foot.look_on and ld.dot(-r) > 0.9, "the right stick looks (screen left)")
			ok((main.cs.facing as Vector2).dot(-r) > 0.9, "and he turns to face it")
			snap("action_look")
			touch(10, mark["l0"] + Vector2(V3Style.pt(-45), 0), false)
		128:
			ok(not hud.foot.look_on, "let go: the look stick goes")
			tap(11, bar("map"))
		130:
			ok(hud.device.is_open() and hud.device.tab == "map", "MAP opens the device map")
			hud.device.close()
		131:
			tap(12, bar("orders"))
		133:
			ok(hud.foot.row.size() == 4, "ORDERS: follow, hold, attack, retreat")
			tap(13, hud.foot.sw_c)
		135:
			ok(ctl.tap_mode() and hud.foot.bar.is_empty(), "the switch again: Chill, no bar")
		137:
			print("DONE fails=%d" % fails)
			quit(1 if fails > 0 else 0)
	return false
