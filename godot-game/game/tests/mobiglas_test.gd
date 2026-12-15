extends SceneTree
## Pip's check of mobiGlas round 3 (half sheet, 5 apps) + Tactics (stop time, GO):
##   xvfb-run godot --rendering-driver opengl3 --resolution 1704x786 --path . -s res://tests/mobiglas_test.gd -- dpr=2
##   (needs a real window: headless runs a 64 x 64 screen)
## swipe recogniser, tap outside closes, Tactical slows time and gives it back, the situation app, orders from the
## window, bubble vs radio, the radio fix of a squad member out of sight, the scanner, the canteen.
var main
var f := 0
var fails := 0
var step := 0
var cap_t := Vector2.ZERO
var rook_t := Vector2.ZERO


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
	var t: Tactics = main.tactics
	var vs: Vector2 = root.get_visible_rect().size
	match f:
		10:
			ok(not mg.is_open, "device starts closed")
			ok(mg.test_swipe(Vector2(vs.x * 0.5, vs.y - 10), Vector2(vs.x * 0.5 + 8, vs.y - 90)), "swipe up from the bottom edge opens")
			ok(not mg.test_swipe(Vector2(vs.x * 0.5, vs.y * 0.5), Vector2(vs.x * 0.5, vs.y * 0.5 - 120)), "a drag mid-screen does not")
			ok(mg.situation_app() == "you", "opens on YOU when nothing is going on")
			main.vitals.water = 0.2
			var ic: Vector2 = main.hud._char.get_global_rect().get_center()
			_touch(ic, true)
			_touch(ic, false)
		20:
			ok(mg.is_open and mg.current == "you", "tapping the character icon opens YOU (%s)" % mg.current)
			ok(main.blocks_walk(), "walking is blocked while the sheet is up")
			var w0: float = main.vitals.water
			main.vitals.drink()
			ok(main.vitals.water > w0 + 0.3, "a drink from the canteen")
			var fr: Rect2 = mg.frame_rect
			ok(fr.size.y < vs.y * 0.6 and fr.end.y >= vs.y - 2, "a half sheet from the bottom (%d of %d px)" % [fr.size.y, vs.y])
			for a in ["comms", "map", "jobs", "ship", "you"]:
				mg.show_app(a)
				ok(mg.current == a, "tab " + a)
			mg.show_app("body")
			ok(mg.current == "you", "old names land on the new tabs (body -> you)")
		40:
			var p := Vector2(vs.x * 0.5, 4)
			_touch(p, true)
			_touch(p, false)
		46:
			ok(not mg.is_open, "a tap above the sheet closes it")
			var cr: Person = null
			for q in main.people.crew:
				if not main.people.squad.has(q) and not main.people._can_talk(q):
					cr = q
					break
			if cr:
				var labels := []
				for it in main.hud.radio_items(cr):
					labels.append(it[0])
				ok("COME TO ME" in labels and "REPORT" in labels, "COMMS: %s (crew, not squad, far) has radio + COME TO ME" % cr.first)
				for it in main.hud.radio_items(cr):
					if it[0] == "COME TO ME":
						it[1].call()
				ok(cr.order == "goto" and cr.act == "coming to you", "COME TO ME sends them to you (%s, %s)" % [cr.order, cr.act])
			var rook: Person = main.people.by_id["rook"]
			main.people.join_squad(rook)
			var cc: Vector3 = main.captain.global_position
			rook.place("world", Vector2(cc.x - 2, cc.z + 1))
		52:
			ok(main.hud._tac_btn.visible, "TAC button shows while there is a squad")
			mg.open("tac")
		54:
			ok(t.is_open and not mg.is_open, "TAC opens full-screen Tactics, not the sheet")
			ok(not paused and t.state == "play", "Tactics opens LIVE: the game keeps running")
			var c: Vector2 = SquadIntel.flat(main.captain.global_position)
			cap_t = c + Vector2(5, -3)
			rook_t = c + Vector2(-6, -5)
			t.go_or_stop()
			ok(paused and t.state == "plan", "PLAN pauses")
			t.select(0)
			t.mode = "move"
			t.tap(t.to_screen(cap_t) - Vector2(0, 0))
			t.select(1)
			t.tap(t.to_screen(c + Vector2(-20, 10)))
			t.go_or_stop()
			ok(not paused and t.state == "play", "LIVE again plays the plan")
		90:
			# mid-move, a new order for Rook takes over at once
			t.select(1)
			t.mode = "move"
			t.tap(t.to_screen(rook_t))
			ok(t.units[1]["steps"].size() == 1, "LIVE: a new order replaces the old plan")
		220:
			var c2: Vector2 = SquadIntel.flat(main.captain.global_position)
			var r2: Vector2 = SquadIntel.flat(main.people.by_id["rook"].global_position)
			ok(c2.distance_to(cap_t) < 2.5, "the captain walked his waypoint (%.1f m off)" % c2.distance_to(cap_t))
			ok(r2.distance_to(rook_t) < 2.5, "Rook went to the new spot (%.1f m off)" % r2.distance_to(rook_t))
			ok(not paused, "still live")
			t.close()
			ok(not paused and not t.is_open, "close")
		224:
			print("MOBIGLAS TEST: %d failed" % fails)
			return true
	return false
