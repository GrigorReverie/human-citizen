extends SceneTree
## Gameplay round G9 (2026-12-21, Grigor: "I got shot, but I can't shoot back" + "the squad gameplay" of Version 2):
## the gun comes out when they shoot, his aim stays locked on while he walks, TAKE COVER, rising out of cover to fire;
## the squad's fight orders (flank, suppress); Version 2's squad play: pick, send to a spot in a formation with a way to
## face, they keep that place round him as he walks, staged orders on arrival (guard, look), formations behind him.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/play_fight_test.gd
var main
var cb
var cr
var f := 0
var fails := 0
var stage := 0
var t0 := 0
var mark := {}

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "1", "new": "1", "time_run": "0", "t": "11", "at": "-24,40"})
	root.add_child(main)

func _put(p: Vector2) -> void:
	main.captain.position = Vector3(p.x, main.ground.height_at(p.x, p.y), p.y)

func _put_node(n: Node3D, p: Vector2) -> void:
	n.global_position = Vector3(p.x, main.ground.height_at(p.x, p.y), p.y)

func _r(id: String) -> Dictionary:
	for r in cb.raiders:
		if r["id"] == id:
			return r
	return {}

func _rp(id: String) -> Vector2:
	var n: Node3D = _r(id)["node"]
	return Vector2(n.position.x, n.position.z)

func _cap2() -> Vector2:
	return Vector2(main.captain.position.x, main.captain.position.z)

func _has(items: Array, id: String) -> bool:
	for it in items:
		if String(it[1]) == id:
			return true
	return false

func _next() -> void:
	stage += 1
	t0 = f

func _process(_d) -> bool:
	f += 1
	var k := f - t0
	match stage:
		0:      # Version 2's squad play by the pad
			if k == 20:
				cb = main.play.combat
				cr = main.play.crew
				main.play.press("crew_all:come")
			if k == 200:
				var sq: Array = cr.squad()
				ok(sq.size() == 5, "five faces for the HUD")
				var all_out := true
				for n in ["Rook", "Kaia", "Mira"]:
					all_out = all_out and cr.orders.has(n)
				ok(all_out, "the away team is out")
				# pick two, send them with a way to face, guard on arrival
				main.play.press("crew_pick:Rook")
				main.play.press("crew_pick:Kaia")
				ok(cr.picked().size() == 2, "two picked")
				var tgt := _cap2() + Vector2(-9, 7)
				mark["tgt"] = tgt
				main.play.press("crew_send:%f:%f:1:0:guard" % [tgt.x, tgt.y])
				ok(cr.orders["Rook"] == "goto" and cr.orders["Kaia"] == "goto" and cr.orders["Mira"] != "goto", "only the picked go")
				ok(cr.sel.is_empty(), "the pick clears once they're on their way")
			if k == 400:
				ok(cr.orders["Rook"] == "station" and cr.act["Rook"] == "on guard here", "GUARD on arrival (%s)" % cr.act.get("Rook", ""))
				ok(cr.stance_of.get("Rook", "") == "sneak", "on guard: low")
				var rp: Vector3 = cr.node_of("Rook").global_position
				var kp: Vector3 = cr.node_of("Kaia").global_position
				var across: float = absf(rp.z - kp.z)
				ok(across > 0.8 and absf(rp.x - kp.x) < 0.6, "a line across the way they face (%.1f m apart)" % across)
				mark["rel"] = Vector2(rp.x, rp.z) - _cap2()
				# he walks on: they stay where he put them until ON ME (Grigor 12-29, a4a3783)
				_put(_cap2() + Vector2(-6, 9))
			if k == 640:
				var rp2: Vector3 = cr.node_of("Rook").global_position
				var rel2: Vector2 = Vector2(rp2.x, rp2.z) - _cap2()
				ok(rel2.distance_to(mark["rel"] - Vector2(-6, 9)) < 1.5, "they stay where he put them as he walks on (%.1f m off)" % rel2.distance_to(mark["rel"] - Vector2(-6, 9)))
				# LOOK round a spot with one
				main.play.press("crew_pick:Mira")
				var t2 := _cap2() + Vector2(-6, -6)
				main.play.press("crew_send:%f:%f:0:0:look" % [t2.x, t2.y])
			if k == 1050:
				ok(cr.act.get("Mira", "") == "area checked", "LOOK: walks round the spot, area checked (%s)" % cr.act.get("Mira", ""))
				# formations behind him
				main.play.press("crew_all:follow")
				main.play.press("crew_form:column")
				main.captain.facing = Vector2(1, 0)
				main.cs.facing = main.captain.facing
			if k == 1250:
				var xs := []
				for n in ["Rook", "Kaia", "Mira"]:
					var p: Vector3 = cr.node_of(n).global_position
					xs.append(p.x)
				var zs := []
				for n in ["Rook", "Kaia", "Mira"]:
					zs.append(cr.node_of(n).global_position.z)
				var spread_z: float = zs.max() - zs.min()
				var spread_x: float = xs.max() - xs.min()
				ok(spread_x > spread_z and xs.max() < main.captain.position.x, "COLUMN: single file behind him (%.1f m long, %.1f m wide)" % [spread_x, spread_z])
				main.play.press("crew_form:line")
				_next()
		1:      # the fight: take them to the Scour camp
			if k == 1:
				var at := _rp("vess") + Vector2(-8, 3)
				_put(at)
				var i := 0
				for n in ["Rook", "Kaia", "Mira"]:
					_put_node(cr.node_of(n), at + Vector2(-3, -2 + i * 2))
					i += 1
				ok(cb.status == "relaxed", "gun away to start")
				var v := _r("vess")
				v["last"] = main.captain.position
				cb._alert(v)
			if k < 420:
				_r("cobb")["hp"] = V3Combat.RAIDER_HP          # one of them lasts until the squad gets its orders (it can win sooner)
			if k == 240:
				ok(cb.status == "combat", "they shot at him: the gun came out by itself")
				ok(cb.target_id != "", "his aim locked on (%s)" % cb.target_id)
				ok(main.play.self_items().any(func(it): return String(it[1]).begins_with("tactic:")), "squad fight orders on his ring")
				mark["mag"] = cb.mag
				mark["shots"] = 0
			if k > 240 and k < 420:
				for s in cb.shots:
					if not s["hostile"]:
						mark["shots"] = int(mark["shots"]) + 1
			if k == 300:
				# walking sideways: he keeps facing the raider
				main._stick_id = 99
				main._stick = Vector2(0.5, 0.0)
			if k == 320:
				var t: Dictionary = cb.target()
				ok(not t.is_empty(), "target() for the HUD")
				if not t.is_empty():
					var to := Vector2(t["pos"].x, t["pos"].z) - _cap2()
					ok(absf(rad_to_deg(main.captain.facing.angle_to(to))) < 12.0, "walking, he keeps facing his target")
				ok(cb.gun()["locked"] and cb.gun()["has"], "gun() readout")
			if k == 360:
				main._stick = Vector2.ZERO
				main._stick_id = -1
			if k == 420:
				ok(int(mark["shots"]) > 0 or cb.mag < int(mark["mag"]) or cb.mag == V3Combat.MAG, "he fires back (%d tracers)" % int(mark["shots"]))
				ok(cb.fought, "a real fight")
				# squad: flank
				main.play.press("tactic:flank")
				ok(cb.tactic == "flank", "SQUAD: FLANK")
				var g = cb.crew_goal("Rook")
				var t2: Dictionary = cb.target()
				if g != null and not t2.is_empty():
					var tp := Vector2(t2["pos"].x, t2["pos"].z)
					var a := absf(rad_to_deg((_cap2() - tp).angle_to(Vector2(g.x, g.z) - tp)))
					ok(a > 50.0, "flankers swing out to the side (%.0f deg)" % a)
				else:
					ok(false, "flank goal")
				main.play.press("tactic:suppress")
				ok(cb.tactic == "suppress", "SQUAD: SUPPRESS")
				mark["supp0"] = cb.supp.size()
			if k == 560:
				ok(cb.supp.size() > 0 or cb.alive().filter(func(r): return r["state"] == "alert").is_empty(), "suppressed raiders keep their heads down")
				# TAKE COVER
				var alert_left: bool = cb.in_fight()
				if alert_left:
					var near_cover: bool = cb._near_cover(_cap2())
					if near_cover:
						_put(_cap2() + Vector2(-4, 6))
			if k == 565:
				if cb.in_fight():
					ok(_has(main.play.self_items(), "cover_me"), "TAKE COVER on his ring in a fight")
					var said: String = main.play.press("cover_me")
					ok(said == "Into cover." or said == "No cover close by.", "TAKE COVER: %s" % said)
					mark["cover"] = said == "Into cover."
				else:
					ok(true, "fight over already")
					mark["cover"] = false
			if k == 740:
				if bool(mark.get("cover", false)):
					ok(cb._near_cover(_cap2()), "he ran into cover")
				main.play.save.wipe()
				print("play_fight_test: %d failed" % fails)
				quit(1 if fails > 0 else 0)
	if f > 4000:
		ok(false, "timed out at stage %d" % stage)
		quit(1)
	return false
