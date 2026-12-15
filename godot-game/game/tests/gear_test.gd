extends SceneTree
## Batch 3 of the old-game port: pack weight and speed, gear lockers and sealed suits, suit air, tool jobs, marks,
## docking collar, aim-then-fire. Run: godot --headless --fixed-fps 30 -s res://tests/gear_test.gd
var main
var f := 0
var fails := 0
var hostile


func _initialize() -> void:
	main = load("res://halden.tscn").instantiate()
	root.add_child(main)


func ok(c: bool, msg: String) -> void:
	print(("PASS " if c else "FAIL ") + msg)
	if not c:
		fails += 1


func _process(_d: float) -> bool:
	f += 1
	var sy: GameSystems = main.systems
	if f == 5:
		ok(sy.pack != null and sy.gear != null and sy.jobs != null, "pack, gear, tool jobs exist")
		ok(sy.pack.speed_factor() < 1.0 and sy.pack.speed_factor() > 0.8, "day pack slows a little (%.3f)" % sy.pack.speed_factor())
		ok(Pack.new("frame").speed_factor() < Pack.new("sling").speed_factor(), "a big frame is slower than a hip sling")
		ok(not sy.pack.set_kind("sling"), "a full pack will not swap to a smaller one")
		ok(sy.pack.add("crate", 5) < 5, "crates overfill the pack (kg %.1f)" % sy.pack.kg())
		ok(not sy.pack.can_run() or sy.pack.kg() < Pack.HEAVY_KG, "heavy load cannot run")
		sy.pack.take("crate", 5)
		# gear
		ok(not sy.gear.sealed(), "clothes are not sealed")
		ok(sy.gear.wear_set("ps") == 5, "suit set put on")
		ok(sy.gear.sealed() and sy.gear.set_of() == "ps", "spacesuit sealed")
		sy.gear.wear("em_helmet")
		ok(not sy.gear.sealed(), "mixed families do not seal")
		sy.gear.wear("ps_helmet")
		ok(sy.gear.sealed(), "sealed again with the matching helmet")
		var a0 := sy.gear.suit_air
		sy.gear.breathe(54.0, false)
		ok(sy.gear.suit_air < a0 - 0.05, "suit air drains with no air outside (%.2f)" % sy.gear.suit_air)
		sy.gear.refill(1.0)
		ok(main.systems.toggle_suit().begins_with("Suit off") and not sy.gear.sealed(), "SUIT OFF returns the clothes")
		# tool jobs
		ok(sy.jobs.need("bolt")["from"] == "multitool", "bolt job done with the multitool")
		ok(sy.jobs.begin("bolt"), "bolt job begins")
		var done := false
		for i in 200:
			done = done or sy.jobs.work(0.05)
		ok(done, "hold-to-work finishes")
		sy.pack.take("multitool", 1)
		var n: Dictionary = sy.jobs.need("seal")
		ok(not n["ok"] and n["from"] == "ship", "sealant is aboard: '%s'" % n["says"])
		# marks
		var m := sy.marks.add("chalk", Vector2(5, 5), 0.0)
		ok(sy.marks.live(10.0).size() == 1 and sy.marks.live(30.0).size() == 0, "chalk fades after a day")
		sy.marks.visit(Vector2(5, 5), 3.0, 20.0)
		ok(sy.marks.live(30.0).size() == 1, "visiting renews it")
		sy.marks.add("beacon_s", Vector2(0, 0), 0.0)
		ok(sy.marks.live(500.0).size() == 1 and sy.marks.prune(500.0) == 1, "beacons stay, old chalk is pruned")
		# collar
		var c: DockingCollar = sy.collar
		ok(not c.try_dock(2.0, 0.2, 2.0) and not c.try_dock(0.2, 2.0, 2.0) and not c.try_dock(0.2, 0.2, 30.0), "collar refuses a bad approach")
		ok(c.try_dock(0.3, 0.2, 2.0), "collar extends on a good approach")
		for i in 100:
			c.tick(0.1)
		ok(c.state == "latched" and c.hatch_open(), "latched and pressure equal after 10 s")
		ok(c.release(), "release")
		for i in 40:
			c.tick(0.1)
		ok(c.state == "stowed", "collar stowed again")
		# aim then fire
		main.captain.place_world(Vector3(-24, 0.05, 50))
		main.combat.place_hostile(-24.0, 38.0)
		hostile = main.combat.hostiles[0]
	if f == 8:
		var af: AimFire = sy.aimfire
		af.enabled = true
		ok(not af.fire_visible(), "no FIRE button before aiming")
		ok(af.fire() == "", "cannot fire without aiming")
		ok(af.aim_at(Vector2(-24, 38)), "aim at the hostile")
		ok(af.fire_visible() and sy.actions().any(func(a): return a[1] == "aim_fire"), "FIRE button appears after aiming")
		var hp0: int = hostile.hp
		var hit := false
		for i in 6:
			af._cool = 0.0
			af.fire()
			if hostile.hp < hp0:
				hit = true
		ok(hit or af.rounds == 0, "shots fired, rounds left %d" % af.rounds)
		ok(af.rounds <= AimFire.MAG - 1, "rounds spent")
		print("RESULT ", "ALL PASS" if fails == 0 else "%d FAIL" % fails)
		quit(fails)
	return false
