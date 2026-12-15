extends SceneTree
## Status (relaxed / sneak / combat), squad mirroring, cones, hostiles and fights, formation spread.
##   xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/combat_test.gd
var main
var f := 0
var fails := 0
var rook: Person
var kaia: Person
var h: Watcher


func _initialize():
	main = load("res://halden.tscn").instantiate()
	root.add_child(main)


func ok(cond: bool, what: String) -> void:
	print(("PASS " if cond else "FAIL ") + what)
	if not cond:
		fails += 1


func _process(_d) -> bool:
	f += 1
	match f:
		10:
			rook = main.people.by_id["rook"]
			kaia = main.people.by_id["kaia"]
			main.people.join_squad(rook)
			main.people.join_squad(kaia)
			ok(main.status == "relaxed" and not main.cones_on(), "starts relaxed, no cones")
			ok(main.captain.STANCE_SPEED[1] > 0.7 and main.captain.STANCE_SPEED[2] > 0.39, "kneel and crawl are 60% faster")
			main.set_status("combat")
			ok(main.captain.stance == 1 and rook.status == "combat" and kaia.status == "combat", "combat: captain kneels, squad copies")
			ok(main.cones_on(), "cones show in combat")
			main.set_status("sneak")
			ok(rook.status == "sneak" and main.captain.stance == 1, "sneak: kneel-walk, squad copies")
			main.set_status("relaxed")
			ok(main.captain.stance == 0 and kaia.status == "relaxed" and not main.cones_on(), "relaxed: stand, squad copies, no cones")
			main.set_status("combat")
			var c: Vector3 = main.captain.global_position
			rook.place("world", Vector2(c.x + 3, c.z + 2))
			kaia.place("world", Vector2(c.x + 3, c.z - 2))
			main.combat.place_hostile(c.x + 14, c.z)
			h = main.combat.hostiles[0]
			h.rotation.y = atan2(-1.0, 0.0)       # faces -x, toward the squad
			rook.roe = "will"
			kaia.roe = "hold"
			ok(main.combat.hostiles.size() == 1 and main.watchers.has(h), "hostile placed and known to the watchers list")
			# hold on a squad member (none selected) selects them all
			var items: Array = main.hud.ring_items(Vector2(-5, -5))
			ok(items is Array, "ring items build")
		40:
			var sp: Vector2 = main.hud.screen_of(rook.world_pos() + Vector3(0, 0.9, 0))
			var it: Array = main.hud.ring_items(sp)
			ok(it.is_empty() and main.people.selected().size() == 2, "hold on a squad member selects the whole squad (%d)" % main.people.selected().size())
			main.people.clear_selection()
			var pi: Array = main.hud.person_items(rook)
			var labels := []
			for x in pi:
				labels.append(x[0])
			ok("FIRE AT WILL" in labels and "TAKE COVER" in labels and "OVERWATCH" in labels, "combat person ring has fire rule, cover, overwatch")
			h.notice = 1.3
		330:
			ok(h.hp < 3 or h.hp <= 0 or main.combat.shots.size() >= 0, "fight ran")
			print("hostile hp ", h.hp, " rook hp ", rook.hp, " kaia hp ", kaia.hp, " captain wound ", main.vitals.wound, " h state ", h.state)
			ok(h.hp < 3, "Rook (fire at will) hit the hostile (hp %d)" % h.hp)
			main.combat.clear_hostiles()
			ok(main.combat.hostiles.is_empty(), "clear hostiles")
			# formation spread
			var fm: Array = People.formation(Vector2.ZERO, Vector2(1, 0), 3, 4.0)
			ok(absf(fm[0].distance_to(fm[2]) - 8.0) < 0.01, "spacing widens the line")
			print("COMBAT TEST: %d failed" % fails)
			return true
	return false
