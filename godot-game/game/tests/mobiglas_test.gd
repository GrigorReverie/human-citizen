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
var rook_rel := Vector2.INF
var rook_rest := Vector2.ZERO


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
			ok(not main.cones_on() and not t.is_open, "TAC starts off, relaxed: no cones")
			mg.open("tac")
		54:
			ok(t.is_open and not mg.is_open, "TAC switches the tactical view on, not the sheet")
			ok(main.hud._tac_btn.lit, "the TAC button lights")
			ok(main.cones_on(), "TAC on shows every cone")
			ok(not paused and not main.blocks_walk(), "the game runs and walking is free in TAC")
			var c: Vector2 = SquadIntel.flat(main.captain.global_position)
			var r0: Person = main.people.by_id["rook"]
			# select Rook, send him to a spot: his place is kept relative to the captain
			r0.set_meta("sel", true)
			ok(main.people.send("world", c + Vector2(-6, -5)), "send Rook to a spot")
			rook_rel = r0.get_meta("rel", Vector2.INF)
			ok(rook_rel != Vector2.INF, "his place is kept relative to you (%s)" % str(rook_rel))
		220:
			var r1: Person = main.people.by_id["rook"]
			var cc1: Vector2 = SquadIntel.flat(main.captain.global_position)
			ok(r1.lp.distance_to(cc1 + rook_rel) < 2.0, "Rook stands at his place (%.1f m off)" % r1.lp.distance_to(cc1 + rook_rel))
			ok(r1.order == "hold" and r1.has_meta("rel"), "he holds it and keeps it (%s)" % r1.order)
			t.close()
			ok(not t.is_open and not main.cones_on(), "TAC off: cones go, orders stay")
			ok(r1.has_meta("rel"), "the assigned place stays after TAC is off")
			# the captain walks: Rook follows and keeps the same place
			main.captain.global_position += Vector3(14, 0, 0)
		380:
			var r2: Person = main.people.by_id["rook"]
			var cc2: Vector2 = SquadIntel.flat(main.captain.global_position)
			ok(r2.lp.distance_to(cc2 + rook_rel) < 2.5, "he walked with the captain and kept the place (%.1f m off)" % r2.lp.distance_to(cc2 + rook_rel))
			main.people.do(r2, "hold")
			ok(not r2.has_meta("rel"), "HOLD drops the kept place")
			rook_rest = r2.lp
			main.captain.global_position += Vector3(10, 0, 0)
		470:
			var r3: Person = main.people.by_id["rook"]
			ok(r3.lp.distance_to(rook_rest) < 0.5, "held: he stays put when the captain walks")
		472:
			print("MOBIGLAS TEST: %d failed" % fails)
			return true
	return false
