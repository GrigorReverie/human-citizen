extends SceneTree
## The crew demo's controls (staged order panel, then-actions, formation, teams, pair orders, pin).
##   xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/order_test.gd
var main
var f := 0
var fails := 0
var t := 0.0
var rook: Person
var kaia: Person
var mira: Person
var target := Vector2.ZERO


func _initialize():
	main = load("res://halden.tscn").instantiate()
	root.add_child(main)


func ok(cond: bool, what: String) -> void:
	print(("PASS " if cond else "FAIL ") + what)
	if not cond:
		fails += 1


func _process(d) -> bool:
	f += 1
	t += d
	match f:
		10:
			rook = main.people.by_id["rook"]
			kaia = main.people.by_id["kaia"]
			mira = main.people.by_id["mira"]
			for p in [rook, kaia, mira]:
				main.people.join_squad(p)
			var c: Vector3 = main.captain.global_position
			rook.place("world", Vector2(c.x + 3, c.z + 2))
			kaia.place("world", Vector2(c.x + 3, c.z - 2))
			mira.place("world", Vector2(c.x + 4, c.z))
			# tap a squad member with none selected selects him
			main.hud._tap_person_crew(rook)
			ok(main.people.selected() == [rook], "tap a squad member selects him")
			main.hud._tap_person_crew(kaia)
			ok(main.people.selected().size() == 1 and main.hud.ring_menu.visible, "tap another with one selected: pair orders ring")
			main.hud.close_ring()
			# teams: 3 in the squad -> A = rook, kaia ; B = mira
			ok(main.hud._team("A").size() == 2 and main.hud._team("B").size() == 1 and main.hud._team("ALL").size() == 3, "ALL / A / B split 3 -> 2 + 1")
			main.hud._team_tap("A", main.hud._squad)
			ok(main.people.selected().size() == 2, "team A tap selects its two")
			main.hud._team_tap("A", main.hud._squad)
			ok(main.people.selected().is_empty(), "tap team A again lets them go")
			main.hud._team_hold("A", main.hud._squad)
			ok(main.hud.side_list.visible and main.hud.side_list.labels().has("HOLD"), "hold team A: its orders list beside the bar")
			main.hud.side_list.close()
			main.hud._team_tap("A", main.hud._squad)          # select them again for the staged order below
			# staged order: nothing moves until GO
			target = Vector2(c.x + 12, c.z + 6)
			main.hud.order_panel.open("world", target, Vector2(0, 1), 2.0)
			ok(main.hud.order_panel.visible and main.hud.order_panel.P["sel"].size() == 2, "staged order panel is up for the 2 selected")
			ok(rook.order == "follow" and kaia.order == "follow", "nothing moves before GO")
			main.hud.order_panel.P["act"] = "guard"
			main.hud.order_panel.P["stance"] = "sneak"
			main.hud.order_panel.P["roe"] = "will"
			OrderPanel.form = "wedge"
			OrderPanel.careful = true
			main.hud.order_panel._go()
			ok(not main.hud.order_panel.visible and main.people.selected().is_empty(), "GO closes the panel and clears the selection")
			ok(rook.order == "goto" and rook.get_meta("then") == "guard" and rook.status == "sneak" and rook.roe == "will" and rook.get_meta("careful"), "GO sets order, then, stance, fire rule, careful")
			ok(mira.order == "follow", "the unselected one is untouched")
			t = 0.0
		_:
			if f > 10 and f < 1200 and t > 0.0:
				if rook.order == "goto" and t < 40.0:
					return false
				if f > 11 and not has_meta("done"):
					set_meta("done", true)
					ok(rook.order == "hold" and rook.act.contains("guard"), "on arrival: guard (%s / %s)" % [rook.order, rook.act])
					ok(rook.lp.distance_to(target) < 6.0, "they got near the spot (%.1f m)" % rook.lp.distance_to(target))
					# cancel by tap
					main.people.clear_selection()
					main.people.join_squad(rook)
					rook.set_meta("sel", true)
					main.hud.order_panel.open("world", target, Vector2.ZERO, 1.2)
					main.hud.world_tap(Vector2(100, 400))
					ok(not main.hud.order_panel.visible and rook.get_meta("sel", false), "a world tap cancels the staged order, selection kept")
					# pin
					main.combat.place_hostile(rook.world_pos().x + 12, rook.world_pos().z)
					main.hud._pin(main.combat.hostiles[0])
					ok(rook.status == "combat" and rook.roe == "will" and rook.order == "hold" and main.people.selected().is_empty(), "pin: face it, hold, fire at will, selection cleared")
					print("ORDER TEST: %d failed" % fails)
					quit(1 if fails > 0 else 0)
	return false
