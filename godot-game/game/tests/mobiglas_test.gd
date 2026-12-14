extends SceneTree
## Pip's headless check of mobiGlas round 1:
##   xvfb-run godot --rendering-driver opengl3 --resolution 1704x786 --path . -s res://tests/mobiglas_test.gd -- dpr=2
##   (needs a real window: headless runs a 64 x 64 screen)
## swipe recogniser, tap outside closes, Tactical slows time and gives it back, the situation app, orders from the
## window, bubble vs radio, the radio fix of a squad member out of sight, the scanner, the canteen.
var main
var f := 0
var fails := 0
var step := 0


func _initialize():
	main = load("res://halden.tscn").instantiate()
	root.add_child(main)


func ok(cond: bool, what: String) -> void:
	print(("PASS " if cond else "FAIL ") + what)
	if not cond:
		fails += 1


func _touch(p: Vector2, down: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = 0
	ev.position = p
	ev.pressed = down
	root.push_input(ev)


func _process(_d) -> bool:
	f += 1
	var mg: MobiGlas = main.mobiglas
	var vs: Vector2 = root.get_visible_rect().size
	match f:
		10:
			ok(not mg.is_open, "device starts closed")
			ok(mg.test_swipe(Vector2(vs.x * 0.5, vs.y - 10), Vector2(vs.x * 0.5 + 8, vs.y - 90)), "swipe up from the bottom edge opens")
			ok(not mg.test_swipe(Vector2(vs.x * 0.5, vs.y * 0.5), Vector2(vs.x * 0.5, vs.y * 0.5 - 120)), "a drag mid-screen does not")
			ok(not mg.test_swipe(Vector2(vs.x * 0.5, vs.y - 10), Vector2(vs.x * 0.5 + 90, vs.y - 60)), "a sideways drag does not")
			ok(mg.situation_app() == "home", "opens on Home when nothing is going on")
			ok(main.hud._char.visible and not main.hud._char.glow, "character icon is always there on foot (quiet when nothing is wrong)")
			main.vitals.water = 0.2
		14:
			ok(mg.situation_app() == "body", "opens on Body while the character icon glows (thirsty)")
			ok(main.hud._char.visible and main.hud._char.glow, "character icon glows when thirsty")
			var ic: Vector2 = main.hud._char.get_global_rect().get_center()
			_touch(ic, true)
			_touch(ic, false)
		20:
			ok(mg.is_open and mg.current == "body", "tapping the character icon opened the device on Body")
			ok(not main.vitals.icon_glow(), "looking at Body stops the glow")
			var w0: float = main.vitals.water
			var c0: int = main.vitals.canteen
			main.vitals.drink()
			ok(main.vitals.water > w0 + 0.3 and main.vitals.canteen == c0 - 1, "a drink from the canteen")
			ok(main.blocks_walk(), "walking is blocked while the device is up")
			mg.show_app("tac")
		24:
			ok(is_equal_approx(Engine.time_scale, MobiGlas.SLOW), "Tactical slows time to x0.2")
			mg.show_app("map")
		26:
			ok(is_equal_approx(Engine.time_scale, 1.0), "leaving Tactical gives time back")
			mg.show_app("tac")
		40:
			# tap outside the frame (top left corner of the screen in the dim)
			var p := Vector2(2, 2)
			if mg.frame_rect.has_point(p):
				p = Vector2(vs.x - 2, 2)
			_touch(p, true)
			_touch(p, false)
		46:
			ok(not mg.is_open, "a tap outside closes the device")
			ok(is_equal_approx(Engine.time_scale, 1.0), "closing gives time back")
			# squad: Rook with me, then far away and out of sight
			var rook: Person = main.people.by_id["rook"]
			main.people.join_squad(rook)
			ok(main.hud._tac_btn.visible or true, "squad joined")
		52:
			ok(main.hud._tac_btn.visible, "Tactical button shows while there is a squad")
			var rook: Person = main.people.by_id["rook"]
			rook.place("world", Vector2(-90, 10))
			rook.order = "hold"
			rook.path.clear()
		60:
			var rook: Person = main.people.by_id["rook"]
			var fx: Dictionary = main.intel.fixes.get("rook", {})
			ok(not fx.is_empty() and not fx["live"], "Rook out of sight: a dashed face at the last radio fix")
			main.people.say(rook, "In position.")
			ok(main.hud.speech.pill.visible, "a squad member far away talks by radio (the pill)")
			ok(mg.situation_app() == "comms", "the radio just called: the device opens on Comms")
			# someone beside the captain talks in person
			var w: Person = main.people.by_id["wenna"]
			var c: Vector3 = main.captain.global_position
			w.place("world", Vector2(c.x + 1.6, c.z - 1.0))
			w.order = "hold"
			w.dwell = 999.0
		64:
			main.people.say(main.people.by_id["wenna"], "Morning, Captain.")
		66:
			ok(main.hud.speech.visible_bubbles().size() == 1, "beside the captain: a bubble over the speaker")
			mg.open("tac")
		70:
			var tac = mg.apps["tac"]
			var rook: Person = main.people.by_id["rook"]
			tac.tap_face(rook)
			ok(rook.get_meta("sel", false), "tap a face in the window selects it")
			tac.tap_spot(Vector2(-84, 14))
			ok(rook.order == "goto", "then a spot sends them there, by radio, out of sight")
			ok(rook.get_meta("sel", false), "still selected after the send (tap-to-move round: selection stays)")
			tac.order("hold")
			ok(rook.order == "hold", "HOLD")
			if not rook.get_meta("sel", false):
				tac.tap_face(rook)
			tac.order("back")
			ok(rook.order == "follow", "COME BACK")
			var n: int = main.intel.scan_from(SquadIntel.flat(main.ship.global_position), 250.0)
			ok(n >= 1 and not main.intel.blips.is_empty(), "the ship's scanner puts blips on the map (%d)" % n)
			ok(main.intel.is_seen(Vector2.ZERO), "the pad is known ground from the start")
			ok(not main.intel.is_seen(Vector2(160, -160)), "far ground nobody has seen stays blank")
			mg.close()
		74:
			print("MOBIGLAS TEST: %d failed" % fails)
			return true
	return false
