extends SceneTree
## Crew roles (Grigor 12-21 23:21-23:26Z): seven crew, primary + backup roles, away team of five, military specialists.
## Small things happen on their own (Sefu or Mira patch him up, Sefu revives the downed, Kaia reads tracks / Scour
## ground / the cave's way on, Odile rigs a rope with him); big ones wait for his order (Odile carries the hurt to the
## ship, Rook brings the rover). Outfits by situation.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/play_crew_roles_test.gd
var main
var pl
var f := 0
var fails := 0
var stage := ""
var t0 := 0
var heard := 0

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "t": "10", "time_run": "0", "at": "-60,60"})
	root.add_child(main)

func _go(s: String) -> void:
	stage = s
	t0 = f
	heard = pl.people.log.size()
	print("-- " + s)

func _lines(who := "") -> Array:
	var out := []
	for l in pl.people.log.slice(heard):
		if who == "" or l[0] == who:
			out.append(l[1])
	return out

func _put(n: String, p: Vector2) -> void:
	var nd: Node3D = pl.crew.node_of(n)
	nd.global_position = Vector3(p.x, main.ground.height_at(p.x, p.y), p.y)

func _cap2() -> Vector2:
	return Vector2(main.captain.global_position.x, main.captain.global_position.z)

func _move_all(p: Vector2) -> void:
	main.captain.global_position = Vector3(p.x, main.ground.height_at(p.x, p.y), p.y)
	var i := 0
	for n in V3Roles.AWAY:
		if pl.crew.orders.get(n, "") == "follow":
			_put(n, p + Vector2(-2.5, -3.0 + 1.5 * i))
		i += 1

func _process(_d) -> bool:
	f += 1
	if f == 30:
		pl = main.play
		var rv = main.rover
		rv.position = Vector3(-52, rv.position.y, 66)
		ok(rv.crew.size() == 5, "the away team rides in the rover: %s" % str(rv.crew.keys()))
		var ro: Array = pl.crew.roster()
		ok(ro.size() == 7, "the roster lists all seven (%d)" % ro.size())
		var good := true
		for e in ro:
			good = good and e.get("backup", "") != "" and e.get("item", "") != "" and e.get("does", "") != ""
			print("  %s, %s (%s) / backup %s, carries the %s%s" % [e.get("full", e["name"]), e["role"], e["doing"], e.get("backup", "?"), e.get("item", "?"),
				", military" if e.get("military", false) else (", combat medic" if e.get("combat_medic", false) else "")])
		ok(good, "everyone has a role, what it does, a backup role and its item")
		ok(pl.roles.skill("Sefu", "medic") == 1.0 and pl.roles.skill("Mira", "medic") == 0.5 and pl.roles.skill("Rook", "medic") == 0.0, "Sefu medic 1, Mira first aid 0.5, Rook none")
		pl.roles.has_item["Mira"] = false
		ok(pl.roles.skill("Mira", "medic") == 0.0, "lose the med pouch, lose the backup")
		pl.roles.has_item.erase("Mira")
		ok(pl.roles.military("Rook") and pl.roles.military("Kaia") and not pl.roles.military("Mira"), "Rook and Kaia are military")
		ok(pl.roles.aim_k("Kaia") > pl.roles.aim_k("Mira") and pl.roles.fire_k("Rook") < pl.roles.fire_k("Odile") and pl.roles.hit_k("Rook") < 1.0, "military shoot straighter, quicker, and are harder to hit")
		# mount up: five crew + the captain fill the six seats
		rv.mount_up()
		var seated := 0
		for n in rv.crew:
			seated += 1 if rv.crew[n]["seat"] >= 0 else 0
		ok(seated == 5, "MOUNT UP finds all five a seat (%d)" % seated)
		rv.dismount()
		# (12-29: DISMOUNT stops someone still walking to the rover where they are; this test wants them by him)
		var k := 0
		for n in rv.crew:
			_put(n, _cap2() + Vector2(-2.5, -3.0 + 1.5 * k))
			k += 1
		pl.press("crew_all:follow")
		main._stick_id = 99
		ok(pl.crew.squad().size() == 5, "the squad faces show five")
	if f == 120:
		pl.body.damage(0.2, "test", &"leg")
		ok(pl.body.injury == &"leg", "sprained ankle")
		_go("treat")
	if stage == "treat":
		if pl.body.injury == &"" and pl.body.wound < 0.01:
			ok(true, "Sefu came over on his own and strapped the ankle in %.1f s" % ((f - t0) / 30.0))
			print("  SEFU: %s" % " / ".join(_lines("Sefu")))
			ok(not _lines("Sefu").is_empty(), "Sefu says what he's doing")
			# Sefu sent back to the ship: Mira's first aid (half strength: slower, half the healing)
			pl.press("crew:ship:Sefu")
			_put("Sefu", _cap2() + Vector2(80, 0))
			pl.body.damage(0.2, "test", &"leg")
			_go("first_aid")
		elif f - t0 > 30 * 25:
			ok(false, "Sefu treats the sprain (injury %s wound %.2f, task %s)" % [pl.body.injury, pl.body.wound, str(pl.roles.task)])
			_go("first_aid")
	if stage == "first_aid":
		if pl.body.injury == &"":
			ok(pl.body.wound > 0.01, "Mira's first aid: the ankle bound, half the wound left (%.2f)" % pl.body.wound)
			ok((f - t0) / 30.0 > pl.roles.TREAT_S * 1.5, "first aid takes longer (%.1f s)" % ((f - t0) / 30.0))
			print("  MIRA: %s" % " / ".join(_lines("Mira")))
			pl.press("crew:follow:Sefu")
			_put("Sefu", _cap2() + Vector2(-3, 2))
			pl.body.wound = 0.0
			_go("revive")
			pl.combat._crew_goes_down("Kaia")
		elif f - t0 > 30 * 35:
			ok(false, "Mira gives first aid (task %s)" % str(pl.roles.task))
			_go("revive")
	if stage == "revive":
		if not pl.combat.crew_down.has("Kaia"):
			ok(true, "Sefu got Kaia back up in %.1f s" % ((f - t0) / 30.0))
			ok(pl.crew.orders.get("Kaia", "") == "follow", "Kaia follows again")
			# Odile carries: Sefu away, Mira down
			pl.press("crew:hold:Sefu")
			_put("Sefu", _cap2() + Vector2(150, 0))
			pl.crew._hold_at["Sefu"] = pl.crew.node_of("Sefu").global_position
			_go("carry")
			pl.combat._crew_goes_down("Mira")
		elif f - t0 > 30 * 20:
			ok(false, "Sefu revives Kaia")
			_go("carry")
	if stage == "carry":
		if f - t0 == 10:
			var its: Array = pl.roles.items_for("Odile")
			ok(its.size() > 0 and String(its[0][1]) == "role_carry:Mira", "Odile's ring: CARRY MIRA TO THE SHIP")
			ok(pl.roles.task.get("Odile", {}).is_empty(), "she waits for his order")
			pl.press("role_carry:Mira")
		if f - t0 == 300:
			ok(pl.roles.task.get("Odile", {}).get("stage", "") == "carry", "Odile has Mira over her shoulders")
			ok(pl.crew.members()["Odile"]["cs"].get_meta("carrying", "") == "Mira", "the carry shows on her sprite (meta)")
		if not pl.combat.crew_down.has("Mira") and f - t0 > 20:
			var at: Vector3 = pl.crew.node_of("Mira").global_position
			ok(at.distance_to(pl.crew._ramp("Mira")) < 3.0, "Mira set down at the Brask's ramp after %.0f s" % ((f - t0) / 30.0))
			ok(pl.crew.orders.get("Mira", "") == "ship", "Mira rests by the ship")
			print("  ODILE: %s" % " / ".join(_lines("Odile")))
			# everyone back on him, the rover parked 40 m off
			_move_all(Vector2(-60, 60))
			for n in V3Roles.AWAY:
				pl.press("crew:follow:" + n)
				_put(n, Vector2(-62, 57 + V3Roles.AWAY.find(n)))
			main.rover.position = Vector3(-60, main.rover.position.y, 100)
			_go("rover")
		elif f - t0 > 30 * 120:
			ok(false, "Odile carries Mira to the ship (task %s)" % str(pl.roles.task))
			_go("rover")
	if stage == "rover":
		if (f - t0) % 150 == 0 and OS.get_cmdline_user_args().has("dbg"):
			var rn: Node3D = pl.crew.node_of("Rook")
			print("  dbg rook %s rv %s auto %s cap %s spd %s" % [rn.global_position, main.rover.position, main.rover.auto_to, main.captain.position, main.rover.get("speed")])
		if f - t0 == 15:
			ok(pl.roles.items_for("Rook").size() > 0, "Rook's ring: BRING THE ROVER")
			pl.press("role_rover")
		if f - t0 > 30 and pl.roles.task.get("Rook", {}).is_empty() and f - t0 < 30 * 90:
			var rv = main.rover
			var d := Vector2(rv.position.x, rv.position.z).distance_to(_cap2())
			ok(d < 14.0, "Rook drove the rover over to him (%.0f m off after %.0f s)" % [d, (f - t0) / 30.0])
			ok(rv.seats[0] == "Rook", "Rook is at the wheel")
			print("  ROOK: %s" % " / ".join(_lines("Rook")))
			# Rook out again for the scout checks
			rv.dismount()
			for n in ["Rook", "Kaia", "Odile", "Sefu"]:
				pl.press("crew:follow:" + n)
			_move_all(V3Combat.CAMP + Vector2(-150, 0))
			_go("scour")
		elif f - t0 >= 30 * 90:
			ok(false, "Rook brings the rover (task %s)" % str(pl.roles.task))
			main.rover.dismount()
			for n in ["Rook", "Kaia", "Odile", "Sefu"]:
				pl.press("crew:follow:" + n)
			_move_all(V3Combat.CAMP + Vector2(-150, 0))
			_go("scour")
	if stage == "scour":
		if (f - t0) % 150 == 0 and OS.get_cmdline_user_args().has("dbg"):
			print("  dbg cap %s vis %s aboard %s" % [main.captain.global_position, main.captain.visible, main.rover.aboard])
		if f - t0 > 5 and f - t0 < 30 * 30:
			# walk toward the camp, 3 m/s, crew kept with him
			var to := (V3Combat.CAMP - _cap2()).normalized()
			_move_all(_cap2() + to * 0.1)
			if _cap2().distance_to(V3Combat.CAMP) < 95.0 and _lines("Kaia").size() > 0:
				print("  KAIA: %s" % " / ".join(_lines("Kaia")))
				ok(_cap2().distance_to(V3Combat.CAMP) > 60.0, "Kaia spots Scour ground before they're on him (%.0f m out)" % _cap2().distance_to(V3Combat.CAMP))
				ok(not pl.combat.in_fight(), "no fight yet")
				_go("cave")
		elif f - t0 >= 30 * 30:
			ok(false, "Kaia warns of the Scour camp (%.0f m off)" % _cap2().distance_to(V3Combat.CAMP))
			_go("cave")
	if stage == "cave":
		if f - t0 == 1:
			var m := PixelPlay.cave_mouth()
			var inside := V3Cave.pt(0.0, 12.0)
			for k in 40:
				if main.scatter.over_cave(inside.x, inside.y):
					break
				inside = V3Cave.pt(randf_range(-6, 6), randf_range(6, 20))
			_move_all(inside)
			pl.roles.said.erase("cave_way")
			main._stick = Vector2.ZERO
		if f - t0 > 30 * 8 or _lines("Kaia").size() > 0:
			ok(pl.cave.inside, "in Lowhollow")
			var ls := _lines("Kaia")
			print("  KAIA: %s" % " / ".join(ls))
			ok(ls.size() > 0 and "draught" in ls[0], "Kaia reads the draught for the way on when he stops to look about")
			_go("rope")
	if stage == "rope":
		if f - t0 == 1:
			while pl.kit.pack.count("rope") > 0:
				pl.kit.pack.take("rope", 1)
			_put("Odile", _cap2() + Vector2(2, 0))
			ok(pl.roles.odile_near(), "Odile is with him at the pit")
			var r: String = pl.cave.rig()
			print("  RIG: %s" % r)
			ok(pl.cave.doing == "rig", "no rope of his own, but Odile rigs her line")
		if f - t0 == 1 + int(V3Cave.RIG_S * 0.5 * 30.0) + 6:
			ok(pl.cave.rigged, "rigged in half the time")
			ok(pl.roles.rope_by.get("pit", "") == "Odile", "it's her line")
			var r2: String = pl.cave.take_rope()
			ok("Odile" in r2 and pl.kit.pack.count("rope") == 0, "taking it down, Odile coils her own line (%s)" % r2)
			_go("outfit")
	if stage == "outfit":
		if f - t0 == 1:
			_put("Kaia", ValleyMap.WRECK + Vector2(10, 10))
		if f - t0 == 20:
			ok(pl.roles.outfit_of("Kaia") == "hazmat", "Kaia at the leaking wreck: hazmat (%s)" % pl.roles.outfit_of("Kaia"))
			ok(pl.roles.outfit_of("Rook") == "clothes", "Rook in the cave mouth: work clothes")
			# fight steadiness: Sefu near steadies them; with Sefu away, a man down shakes the others
			pl.roles.on_crew_down("Rook")
			ok(pl.roles.shaken.is_empty(), "Sefu close by steadies the others")
			_put("Sefu", _cap2() + Vector2(300, 0))
			pl.roles.on_crew_down("Rook")
			ok(pl.roles.shaken.has("Odile") and not pl.roles.shaken.has("Kaia"), "no Sefu: Odile is shaken, Kaia (military) isn't")
			_go("kesh")
	if stage == "kesh":
		if f - t0 == 1:
			var jobs = pl.jobs
			jobs.offers.append({"id": "t_find", "kind": "find", "sub": "", "title": "Find Kesh the surveyor", "pay": 500, "giver": "rhea", "text": jobs.TEXT["find"]})
			pl.press("job_take:%d" % (jobs.offers.size() - 1))
			ok(jobs.active.get("kind", "") == "find" and not jobs.kesh.is_empty(), "Find Kesh taken")
		if f - t0 == 10:
			var kp: Vector3 = pl.jobs.kesh["node"].global_position
			_put("Kaia", Vector2(kp.x, kp.z) + Vector2(0, 100))
			pl.press("crew:follow:Kaia")
			_move_all(Vector2(kp.x, kp.z) + Vector2(0, 100))
			_put("Kaia", _cap2() + Vector2(-2, 1))
			heard = pl.people.log.size()
		if f - t0 > 12 and _lines("Kaia").any(func(l): return "boot prints" in l):
			var ls := _lines("Kaia")
			print("  KAIA: %s" % " / ".join(ls))
			ok(ls.any(func(l): return "boot prints" in l), "Kaia reads Kesh's prints and says which way")
			print("DONE fails=%d" % fails)
			quit(1 if fails > 0 else 0)
		elif f - t0 > 30 * 6:
			ok(false, "Kaia reads Kesh's prints")
			print("DONE fails=%d" % fails)
			quit(1 if fails > 0 else 0)
	if f > 30 * 600:
		print("TIMEOUT at %s" % stage)
		quit(1)
	return false
