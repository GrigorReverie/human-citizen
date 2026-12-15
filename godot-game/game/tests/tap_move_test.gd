extends SceneTree
## Pip's playtest of tap to move (round 1), on Halden, with real touch events where it matters:
##   tap = walk there, double tap = run, a way round the T-20 and round rocks, hold + drag steers (and takes over a
##   walk), tap a far person = walk up and stop at talk range, tap the Brask's ramp foot then a deck spot = board and
##   walk the decks, tap back out, squad: tap sends (selection clears, captain stays), hold-drag sends them in a line
##   facing the drag, tap the captain = the finger is his again, the menu open = a tap does nothing, a swipe up from
##   the bottom edge opens the device and does not walk him, the pond: a tap across it arrives.
##   godot --headless --fixed-fps 30 --path . -s res://tests/tap_move_test.gd

var main
var steps := []
var si := 0
var t := 0.0
var fails := 0
var frames := 0
var mem := {}
var top_speed := 0.0


func ok(cond: bool, msg: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + msg)
	if not cond:
		fails += 1


func step(name: String, timeout: float, fn: Callable) -> void:
	steps.append({"name": name, "timeout": timeout, "fn": fn})


func cap():
	return main.captain


func cpos() -> Vector2:
	return Vector2(cap().global_position.x, cap().global_position.z)


func scr(w: Vector2) -> Vector2:
	return main.rig.camera.unproject_position(Vector3(w.x, main.ground_height(w.x, w.y), w.y))


## game (viewport) points -> window pixels: the events come in as the phone would send them
func win(p: Vector2) -> Vector2:
	return root.get_final_transform() * p


func touch(i: int, pos: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = win(pos)
	e.pressed = down
	Input.parse_input_event(e)


func drag(i: int, pos: Vector2, rel: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = win(pos)
	e.relative = rel
	Input.parse_input_event(e)


## a real tap (press + release on the same spot)
func tap_at(sp: Vector2) -> void:
	touch(0, sp, true)
	touch(0, sp, false)


func _initialize() -> void:
	main = load("res://halden.tscn").instantiate()
	root.add_child(main)
	var hold := func(s: float) -> Callable:
		return func(_d): return t > s
	step("settle", 5.0, hold.call(1.0))
	step("tap = walk there", 40.0, func(_d):
		if not mem.has("a"):
			mem["a"] = cpos() + Vector2(9.0, -6.0)
			top_speed = 0.0
			tap_at(scr(mem["a"]))
			return false
		top_speed = maxf(top_speed, cap().moving_speed)
		if cap().routing() or t < 0.4:
			return false
		ok(cpos().distance_to(mem["a"]) < 0.6, "arrived %.2f m from the tapped spot" % cpos().distance_to(mem["a"]))
		ok(top_speed > 1.3 and top_speed < 2.0, "walked (top speed %.2f m/s)" % top_speed)
		return true)
	step("double tap = run", 40.0, func(_d):
		if not mem.has("b"):
			mem["b"] = cpos() + Vector2(-12.0, 4.0)
			top_speed = 0.0
			var sp := scr(mem["b"])
			tap_at(sp)
			tap_at(sp + Vector2(4, 2))
			return false
		top_speed = maxf(top_speed, cap().moving_speed)
		if cap().routing() or t < 0.4:
			return false
		ok(cpos().distance_to(mem["b"]) < 0.8, "arrived %.2f m from the double-tapped spot" % cpos().distance_to(mem["b"]))
		ok(top_speed > 3.0, "ran (top speed %.2f m/s)" % top_speed)
		return true)
	step("a way round the T-20", 90.0, func(_d):
		var spot: Vector2 = main.T20_SPOT
		if not mem.has("c0"):
			mem["c0"] = true
			cap().place_world(Vector3(spot.x - 12.0, main.ground_height(spot.x - 12.0, spot.y) + 0.05, spot.y))
			main.rig.snap()
			mem["c"] = spot + Vector2(12.0, 0.0)
			cap().go_to("world", mem["c"])
			mem["min_d"] = INF
			return false
		var hx: float = T20Ship.HALF.x
		var hz: float = T20Ship.HALF.z
		var l := cpos() - spot
		mem["min_d"] = minf(mem["min_d"], maxf(absf(l.x) - hx, absf(l.y) - hz))
		if cap().routing():
			return false
		ok(cpos().distance_to(mem["c"]) < 0.8, "went round the T-20 and arrived (%.2f m off)" % cpos().distance_to(mem["c"]))
		ok(mem["min_d"] > 0.0, "never inside the T-20's footprint (closest %.2f m outside)" % mem["min_d"])
		return true)
	step("hold + drag steers and takes over a walk", 20.0, func(_d):
		if not mem.has("d"):
			mem["d"] = cpos()
			cap().go_to("world", cpos() + Vector2(0, 15))
			return false
		if not mem.has("d1"):
			if t < 1.0:
				return false
			mem["d1"] = cpos()
			var vs: Vector2 = main.get_viewport().get_visible_rect().size
			mem["o"] = vs * Vector2(0.5, 0.45)
			touch(0, mem["o"], true)
			drag(0, mem["o"] + Vector2(10, 0), Vector2(10, 0))
			drag(0, mem["o"] + Vector2(40, 0), Vector2(30, 0))
			return false
		if t < 3.0:
			if t > 1.5 and not mem.has("d2"):
				mem["d2"] = true
				ok(not cap().routing(), "the drag stopped the tapped walk (stick %s)" % main.touch.stick)
			return false
		if not mem.has("d3"):
			mem["d3"] = true
			mem["moved"] = cpos() - mem["d1"]
			touch(0, mem["o"] + Vector2(40, 0), false)
			return false
		if t < 3.3:
			return false
		var moved: Vector2 = mem["moved"]
		var right: Vector3 = main.rig.camera.global_transform.basis.x
		ok(moved.dot(Vector2(right.x, right.z).normalized()) > 1.5, "the drag steered him screen-right (%.1f m)" % moved.dot(Vector2(right.x, right.z).normalized()))
		ok(main.touch.stick == Vector2.ZERO, "letting go stops him")
		return true)
	step("tap a far person = walk up to talk range", 90.0, func(_d):
		var who: Person = main.people.by_id["halvar"]
		if not mem.has("e"):
			mem["e"] = true
			cap().place_world(Vector3(who.lp.x - 14.0, 0.05, who.lp.y + 6.0))
			main.rig.snap()
			main.hud.tap_person(who)
			ok(not main.hud.card_open, "no card from far away")
			return false
		if cap().routing():
			return false
		var d: float = who.world_pos().distance_to(cap().global_position)
		ok(d < 2.4 and d > 1.0, "stopped %.2f m from %s" % [d, who.first])
		ok(main.people._can_talk(who), "TALK in reach")
		main.hud.tap_person(who)
		ok(not main.hud.card_open and main.hud.speech.heard[-1]["who"] == who.first, "a tap now talks to %s (no card)" % who.first)
		return true)
	step("tap the decks = board by the ramp and walk the decks", 120.0, func(_d):
		if not main.flight.parked_ready():
			return false
		if not mem.has("f"):
			mem["f"] = true
			var foot: Vector2 = main.nav.foot_world()
			cap().place_world(Vector3(foot.x - 10.0, 0.05, foot.y + 8.0))
			main.rig.snap()
			cap().go_to("ship", Interior.spot("hold_mid"))
			return false
		if cap().routing():
			return false
		ok(cap().mode == "ship", "aboard")
		ok(cap().lp.distance_to(Interior.spot("hold_mid")) < 0.6, "at the spot in the hold (%.2f m)" % cap().lp.distance_to(Interior.spot("hold_mid")))
		return true)
	step("tap back out onto the pad", 120.0, func(_d):
		if not mem.has("g"):
			var foot: Vector2 = main.nav.foot_world()
			mem["g"] = foot + Vector2(-8.0, 6.0)
			cap().go_to("world", mem["g"])
			return false
		if OS.get_environment("TAP_TRACE") != "" and Engine.get_process_frames() % 10 == 0:
			print("      trace ", cap().mode, " ", cpos(), " lp ", cap().lp, " route ", cap().route.slice(0, 2), " n ", cap().route.size(), " plan ", cap().planning())
		if cap().routing():
			return false
		ok(cap().mode == "world", "back on the ground")
		var tol := 1.8 if cap().walker.blocked(WalkRoute.cell(mem["g"])) else 0.8     # a tap on something solid = beside it
		ok(cpos().distance_to(mem["g"]) < tol, "at the pad spot (%.2f m, wanted %s, at %s, blocked %s, fail '%s')" % [cpos().distance_to(mem["g"]), mem["g"], cpos(), cap().walker.blocked(WalkRoute.cell(mem["g"])), cap().route_fail])
		return true)
	step("squad: tap sends them, he stays, selection clears", 60.0, func(_d):
		var rook: Person = main.people.by_id["rook"]
		if not mem.has("h"):
			mem["h"] = true
			cap().place_world(Vector3(-22.0, main.ground_height(-22.0, 42.0) + 0.05, 42.0))
			main.rig.snap()
			rook.place("world", cpos() + Vector2(2, 0))
			main.people.join_squad(rook)
			rook.set_meta("sel", true)
			return false
		if not mem.has("h1"):
			if t < 0.3:
				return false          # the camera moves to him first
			mem["h1"] = true
			mem["hc"] = cpos()
			mem["hs"] = cpos() + Vector2(-6.0, -5.0)
			tap_at(scr(mem["hs"]))
			return false
		if rook.order != "hold" or t < 0.5:
			return false

		ok(cpos().distance_to(mem["hc"]) < 0.3, "the captain stayed put")
		ok(rook.lp.distance_to(mem["hs"]) < 1.0, "Rook holds at the tapped spot")
		ok(main.people.selected().is_empty(), "Rook is deselected once he is on his way (07:43Z rule)")
		return true)
	step("squad: hold + drag = there, facing the drag", 60.0, func(_d):
		var rook: Person = main.people.by_id["rook"]
		if not mem.has("i"):
			mem["i"] = true
			rook.set_meta("sel", true)
			main.hud.refresh_squad()
			mem["is"] = cpos() + Vector2(5.0, 3.0)
			var a := scr(mem["is"])
			var b := scr(mem["is"] + Vector2(0, 3.0))     # face +z
			touch(0, a, true)
			drag(0, a.lerp(b, 0.5), (b - a) * 0.5)
			drag(0, b, (b - a) * 0.5)
			mem["ib"] = b
			return false
		if not mem.has("i2"):
			if t < 0.3:
				return false
			mem["i2"] = true
			ok(main.touch._arc, "the drag became a squad order, not a walk")
			touch(0, mem["ib"], false)
			return false
		if not mem.has("i3"):
			if t < 0.5:
				return false
			mem["i3"] = true
			ok(main.hud.order_panel.visible and rook.order != "goto", "the drag staged an order: the panel is up, nobody moves yet")
			main.hud.order_panel._go()          # the demo's GO
			return false
		if rook.order != "hold" or t < 0.8:
			return false
		ok(rook.lp.distance_to(mem["is"]) < 1.0, "Rook went to where the drag started (%.2f m off, gp %s)" % [rook.lp.distance_to(mem["is"]), main.touch._arc_gp])
		var fw := Vector2(-sin(rook.yaw), -cos(rook.yaw))
		ok(fw.dot(Vector2(0, 1)) > 0.9, "Rook faces the drag (%.2f)" % fw.dot(Vector2(0, 1)))
		ok(main.people.selected().is_empty(), "and deselected after the drag order")
		return true)
	step("tap the captain = the finger is his again", 10.0, func(_d):
		if not mem.has("l"):
			mem["l"] = true
			main.people.by_id["rook"].set_meta("sel", true)
			main.hud.refresh_squad()
			tap_at(main.rig.camera.unproject_position(cap().global_position + Vector3(0, 0.9, 0)))
			return false
		if not mem.has("l2"):
			if t < 0.3:
				return false
			mem["l2"] = true
			ok(main.people.selected().is_empty(), "selection cleared")
			tap_at(scr(cpos() + Vector2(3.0, 0.0)))
			return false
		if t < 0.6:
			return false
		ok(cap().routing() or cap().moving_speed > 0.2, "the next tap walks him")
		cap().stop_route()
		main.people.leave_squad(main.people.by_id["rook"])
		return true)
	step("menu open: a tap outside only closes it", 10.0, func(_d):
		if not mem.has("m"):
			mem["m"] = true
			main.ui.show_panel(true)
			tap_at(scr(cpos() + Vector2(-4.0, 2.0)))
			return false
		if t < 0.5:
			return false
		ok(not cap().routing() and cap().moving_speed < 0.05, "no walk from a tap while the menu is up")
		main.ui.show_panel(false)
		return true)
	step("a person's ring open: a tap outside only closes it (no walk; the talk card is gone)", 10.0, func(_d):
		if not mem.has("tc"):
			mem["tc"] = true
			var who: Person = main.people.by_id["halvar"]
			mem["hl"] = who.lp
			who.place("world", cpos() + Vector2(1.5, 0.0))
			main.hud.open_ring_with(main.hud.person_items(who), main.rig.camera.unproject_position(who.world_pos() + Vector3(0, 0.9, 0)))
			return false
		if not mem.has("tc1"):
			if t < 0.3:
				return false
			mem["tc1"] = true
			ok(main.hud.ring_menu.visible, "ring up")
			mem["tcp"] = cpos()
			tap_at(scr(cpos() + Vector2(-5.0, 4.0)))
			return false
		if t < 1.2:
			return false
		ok(not main.hud.ring_menu.visible, "the tap outside closed the ring")
		main.people.by_id["halvar"].place("world", mem["hl"])
		ok(not cap().routing() and cpos().distance_to(mem["tcp"]) < 0.2, "and did not walk him (%.2f m)" % cpos().distance_to(mem["tcp"]))
		return true)
	step("swipe up from the bottom edge = device, no walk", 10.0, func(_d):
		if not mem.has("j"):
			mem["j"] = cpos()
			var vs: Vector2 = main.get_viewport().get_visible_rect().size
			var a := Vector2(vs.x * 0.5, vs.y - 20.0 - main.safe.z)
			touch(0, a, true)
			for k in 6:
				drag(0, a + Vector2(0, -15.0 * (k + 1)), Vector2(0, -15))
			touch(0, a + Vector2(0, -90), false)
			return false
		if t < 1.0:
			return false
		ok(main.mobiglas.is_open, "the device came up")
		ok(cpos().distance_to(mem["j"]) < 0.2, "he did not walk (%.2f m)" % cpos().distance_to(mem["j"]))
		main.mobiglas.close()
		return true)
	step("hold still = the action menu; it stays open; WALK HERE walks", 30.0, func(_d):
		if not mem.has("r"):
			mem["r"] = true
			cap().place_world(Vector3(-22.0, main.ground_height(-22.0, 42.0) + 0.05, 42.0))
			main.rig.snap()
			return false
		if not mem.has("r1"):
			if t < 0.3 or main.just_closed():      # the mobiGlas just closed: a press now only closes things
				return false
			mem["r1"] = true
			mem["rt"] = cpos() + Vector2(4.0, -6.0)
			mem["rs"] = scr(mem["rt"])
			mem["rc"] = cpos()
			touch(0, mem["rs"], true)
			return false
		if not mem.has("r2"):
			if t < 0.9:
				return false
			mem["r2"] = true
			ok(main.hud.ring_menu.visible, "held still: the menu is up")
			touch(0, mem["rs"], false)
			return false
		if not mem.has("r3"):
			if t < 1.2:
				return false
			mem["r3"] = true
			ok(main.hud.ring_menu.visible, "let go: still up (a button to press, not a let-go)")
			ok(cpos().distance_to(mem["rc"]) < 0.1 and not cap().routing(), "the hold did not walk him")
			var labels := []
			for b in main.hud.ring_menu.buttons:
				labels.append(b.text.replace("\n", " "))
			ok(labels.has("WALK HERE") and labels.has("RUN HERE") and labels.has("SNEAK HERE"), "ground actions: %s" % ", ".join(labels))
			var vs: Vector2 = main.get_viewport().get_visible_rect().size
			var all_in := true
			for b in main.hud.ring_menu.buttons:
				if not Rect2(Vector2.ZERO, vs).encloses(Rect2(b.global_position, b.size)):
					all_in = false
			ok(all_in, "every option on screen")
			var b0: Control = main.hud.ring_menu.buttons[0]
			var c0: Vector2 = b0.global_position + b0.size * 0.5
			touch(0, c0, true)
			touch(0, c0, false)
			return false
		if cap().routing() or t < 1.6:
			return false
		ok(not main.hud.ring_menu.visible, "the menu closed after the pick")
		ok(cpos().distance_to(mem["rt"]) < 0.8, "WALK HERE took him there (%.2f m)" % cpos().distance_to(mem["rt"]))
		return true)
	step("menu: a tap outside closes it and does not walk", 10.0, func(_d):
		if not mem.has("s"):
			mem["s"] = true
			mem["sc"] = cpos()
			main.hud.open_ring(scr(cpos() + Vector2(-3.0, 3.0)))
			ok(main.hud.ring_menu.visible, "menu up")
			var vs: Vector2 = main.get_viewport().get_visible_rect().size
			tap_at(Vector2(vs.x * 0.5, vs.y * 0.3))
			return false
		if t < 0.6:
			return false
		ok(not main.hud.ring_menu.visible, "closed")
		ok(cpos().distance_to(mem["sc"]) < 0.1 and not cap().routing(), "no walk")
		return true)
	step("the corner switch: stick mode and back", 10.0, func(_d):
		var sw: Control = main.hud._switch
		if not mem.has("w"):
			mem["w"] = true
			ok(sw.is_visible_in_tree(), "switch shows on foot")
			var c: Vector2 = sw.global_position + sw.size * 0.5
			tap_at(c)
			return false
		if not mem.has("w2"):
			if t < 0.3:
				return false
			mem["w2"] = true
			ok(main.touch.scheme == "stick", "one tap: the stick")
			mem["wc"] = cpos()
			tap_at(scr(cpos() + Vector2(3.0, 3.0)))
			return false
		if not mem.has("w3"):
			if t < 0.8:
				return false
			mem["w3"] = true
			ok(not cap().routing(), "stick mode: a tap on the ground does not walk")
			var c2: Vector2 = sw.global_position + sw.size * 0.5
			tap_at(c2)
			return false
		if t < 1.1:
			return false
		ok(main.touch.scheme == "tap", "tap again: back to tap mode")
		ok(StickFeel.foot == "tap", "remembered")
		return true)
	step("squad selected: hold = their orders", 60.0, func(_d):
		var rook: Person = main.people.by_id["rook"]
		if not mem.has("q"):
			mem["q"] = true
			rook.place("world", cpos() + Vector2(2, 0))
			main.people.join_squad(rook)
			rook.set_meta("sel", true)
			main.hud.refresh_squad()
			mem["qt"] = cpos() + Vector2(-5.0, 4.0)
			main.hud.open_ring(scr(mem["qt"]))
			var labels := []
			for b in main.hud.ring_menu.buttons:
				labels.append(b.text.replace("\n", " "))
			ok(labels.has("GO HERE") and labels.has("COVER HERE") and labels.has("COME BACK"), "squad orders: %s" % ", ".join(labels))
			main.hud._ring_pick(0)
			return false
		if rook.order != "hold" or t < 0.5:
			return false
		ok(rook.lp.distance_to(mem["qt"]) < 1.0, "GO HERE sent Rook")
		main.people.clear_selection()
		main.people.leave_squad(rook)
		return true)
	step("the pond: a tap across it arrives", 120.0, func(_d):
		if not mem.has("k"):
			mem["k"] = true
			main.go_to_pond()
			var pd = main.place.pond
			mem["kt"] = pd.c + pd.u * 1.2 + pd.v * (pd.B + 2.4)
			cap().go_to("world", mem["kt"])
			mem["wet"] = 0.0
			return false
		mem["wet"] = maxf(mem["wet"], cap().water_depth)
		if cap().routing():
			return false
		ok(cpos().distance_to(mem["kt"]) < 1.0, "across the pond (%.2f m off, deepest water %.2f m)" % [cpos().distance_to(mem["kt"]), mem["wet"]])
		return true)
	# ---- round 3: people on the captain's pathfinder, stepping round each other, sneak routes, sliced searches
	step("people walk round rocks (the captain's pathfinder)", 90.0, func(_d):
		var who: Person = main.people.by_id["juno"]
		if not mem.has("r3r"):
			var best = null
			for r in main.foliage.blockers:
				if r["r"] > 1.2 and (best == null or Vector2(r["pos"].x, r["pos"].z).length() < Vector2(best["pos"].x, best["pos"].z).length()):
					best = r
			mem["r3rock"] = best
			var rc := Vector2(best["pos"].x, best["pos"].z)
			var off := Vector2(best["r"] + 6.0, 0.4)
			pin(who)
			main.nav.world_path(rc, rc)          # (sets up the people's pathfinder)
			who.place("world", WalkRoute.centre(main.nav.walk.nearest_free(rc - off, 8)))
			mem["r3r"] = WalkRoute.centre(main.nav.walk.nearest_free(rc + off, 8))
			mem["r3inside"] = 0
			mem["r3rmin"] = INF
			ok(who.go_to("world", mem["r3r"]), "%s found a way past the rock (r %.1f m)" % [who.first, best["r"]])
			return false
		pin(who, false)
		var rc2 := Vector2(mem["r3rock"]["pos"].x, mem["r3rock"]["pos"].z)
		mem["r3rmin"] = minf(mem["r3rmin"], who.lp.distance_to(rc2))
		if main.nav.walk.blocked(WalkRoute.cell(who.lp)):
			mem["r3inside"] += 1
		if not who.arrived():
			return false
		ok(who.lp.distance_to(mem["r3r"]) < 1.0, "%s arrived on the far side (%.2f m off)" % [who.first, who.lp.distance_to(mem["r3r"])])
		ok(mem["r3inside"] == 0, "never in a solid cell on the way (%d frames)" % mem["r3inside"])
		ok(mem["r3rmin"] > mem["r3rock"]["r"] * 0.9, "kept off the rock (closest %.2f m to its centre, rock %.2f m)" % [mem["r3rmin"], mem["r3rock"]["r"]])
		return true)
	step("the captain swings round someone in his way", 40.0, func(_d):
		var who: Person = main.people.by_id["juno"]
		if not mem.has("r3s"):
			mem["r3s"] = true
			var a := Vector2(-20.0, 46.0)
			cap().place_world(Vector3(a.x, main.ground_height(a.x, a.y) + 0.05, a.y))
			main.rig.snap()
			pin(who)
			who.set_meta("room_cd", 999.0)          # this one does not make room: he has to go round
			who.place("world", a + Vector2(5.0, 0.0))
			mem["r3st"] = a + Vector2(10.0, 0.0)
			mem["r3smin"] = INF
			return false
		if not mem.has("r3s1"):
			if t < 0.3:
				return false
			mem["r3s1"] = true
			cap().go_to("world", mem["r3st"])
			return false
		pin(who, false)
		mem["r3smin"] = minf(mem["r3smin"], cpos().distance_to(who.lp))
		if cap().routing():
			return false
		who.set_meta("room_cd", 0.0)
		ok(cpos().distance_to(mem["r3st"]) < 0.8, "arrived past them (%.2f m off)" % cpos().distance_to(mem["r3st"]))
		ok(mem["r3smin"] > 0.45, "never walked through them (closest %.2f m)" % mem["r3smin"])
		return true)
	step("someone standing in his way makes room, then steps back", 40.0, func(_d):
		var who: Person = main.people.by_id["juno"]
		if not mem.has("r3m"):
			mem["r3m"] = true
			var a := Vector2(-20.0, 52.0)
			cap().place_world(Vector3(a.x, main.ground_height(a.x, a.y) + 0.05, a.y))
			main.rig.snap()
			pin(who)
			who.set_meta("room_cd", 0.0)
			who.place("world", a + Vector2(4.0, 0.0))
			who.yaw = 1.0
			mem["r3home"] = who.lp
			mem["r3mt"] = a + Vector2(9.0, 0.0)
			mem["r3moved"] = 0.0
			return false
		if not mem.has("r3m1"):
			if t < 0.3:
				return false
			mem["r3m1"] = true
			cap().go_to("world", mem["r3mt"])
			return false
		pin(who, false)
		mem["r3moved"] = maxf(mem["r3moved"], who.lp.distance_to(mem["r3home"]))
		if cap().routing() or not who.arrived() or who.has_meta("room_back") or t < 3.0:
			return false
		ok(mem["r3moved"] > 0.7, "%s stepped aside (%.2f m)" % [who.first, mem["r3moved"]])
		ok(who.lp.distance_to(mem["r3home"]) < 0.3, "and went back to the spot (%.2f m off)" % who.lp.distance_to(mem["r3home"]))
		ok(absf(angle_difference(who.yaw, 1.0)) < 0.1, "facing the way they did")
		return true)
	step("kneeling, a route keeps to the bushes", 30.0, func(_d):
		var a := Vector2(-80.0, 90.0)
		var b := Vector2(-20.0, 92.0)
		if not mem.has("r3k3"):
			mem["r3k3"] = true
			cap().place_world(Vector3(a.x, main.ground_height(a.x, a.y) + 0.05, a.y))
			main.rig.snap()
			cap().stance = 1
			cap().go_to("world", b)
			return false
		if cap().planning() or cap().route.is_empty():
			return false
		var pts := PackedVector2Array([a])
		for q in cap().route:
			pts.append(q["p"])
		var direct := PackedVector2Array([a, b])
		var sh_r := shelter_along(pts)
		var sh_d := shelter_along(direct)
		var ln := 0.0
		for i in range(1, pts.size()):
			ln += pts[i - 1].distance_to(pts[i])
		print("      sneak route: %d corners, %.0f m (straight %.0f m), cover %.2f vs %.2f straight" % [pts.size() - 2, ln, a.distance_to(b), sh_r, sh_d])
		ok(sh_r > sh_d + 0.05, "the sneak way is in more cover (%.2f vs %.2f)" % [sh_r, sh_d])
		ok(ln < a.distance_to(b) * 1.3, "and not much longer (%.0f%% more)" % ((ln / a.distance_to(b) - 1.0) * 100.0))
		cap().stop_route()
		cap().stance = 0
		return true)
	step("a long search is spread over frames and he sets off early", 30.0, func(_d):
		if not mem.has("r3l"):
			mem["r3l"] = true
			mem["r3early"] = false
			var a := Vector2(-20.0, 46.0)
			cap().place_world(Vector3(a.x, main.ground_height(a.x, a.y) + 0.05, a.y))
			main.rig.snap()
			cap().walker.clear()
			cap().go_to("world", a + Vector2(-150.0, 160.0))
			return false
		if cap().planning():
			if not cap().route.is_empty():
				mem["r3early"] = true
			return false
		ok(cap().plan_frames > 1, "the search took %d frames" % cap().plan_frames)
		ok(cap().plan_peak_usec < cap().PLAN_USEC + 3000, "no slice over budget (longest %.1f ms)" % (cap().plan_peak_usec / 1000.0))
		ok(mem["r3early"] or cap().plan_frames < cap().EARLY, "set off before the search was done")
		ok(not cap().route.is_empty(), "with a way to walk (%d corners)" % cap().route.size())
		cap().stop_route()
		return true)


## keep a pad person still for a test (their own day would walk them off); first=true also clears their errands
func pin(p: Person, first := true) -> void:
	p.dwell = 999.0
	p.chat_with = null
	p.order = ""
	if first:
		p.path.clear()
		p.remove_meta("room_back")


func shelter_along(pts: PackedVector2Array) -> float:
	var tot := 0.0
	var n := 0
	for i in range(1, pts.size()):
		var k := int(ceil(pts[i - 1].distance_to(pts[i]) / 0.5))
		for j in k:
			var m := pts[i - 1].lerp(pts[i], float(j) / k)
			tot += main.shelter_at(m.x, m.y)
			n += 1
	return tot / maxf(n, 1)


func _process(d: float) -> bool:
	frames += 1
	if frames > 30 * 900:
		print("FAIL  whole test timed out")
		quit(1)
		return true
	if main.flight == null or frames < 5:
		return false
	if si >= steps.size():
		print("\n%s  tap to move playtest: %d failed" % ["OK" if fails == 0 else "FAILED", fails])
		quit(1 if fails > 0 else 0)
		return true
	t += d
	var s: Dictionary = steps[si]
	if s["fn"].call(d):
		print("----  %s (%.1f s)" % [s["name"], t])
		si += 1
		t = 0.0
		mem.erase("_")
	elif t > s["timeout"]:
		ok(false, "TIMEOUT: " + s["name"])
		print("      captain ", cap().mode, " at ", cap().global_position, " lp ", cap().lp, " route ", cap().route.size(), " fail '", cap().route_fail, "'")
		cap().stop_route()
		si += 1
		t = 0.0
	return false
