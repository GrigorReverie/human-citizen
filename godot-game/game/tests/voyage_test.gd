extends SceneTree
## Batch 8: climb through the clouds, orbit, cruise to Pell, the station and docking, landing from orbit.
## Run: godot --headless --fixed-fps 30 -s res://tests/voyage_test.gd
var main
var f := 0
var fails := 0


func _initialize() -> void:
	main = load("res://halden.tscn").instantiate()
	root.add_child(main)


func ok(c: bool, msg: String) -> void:
	print(("PASS " if c else "FAIL ") + msg)
	if not c:
		fails += 1


func run(v: Voyage, secs: float) -> void:
	var n := int(secs / 0.5)
	for i in n:
		v._process(0.5)


func _process(_d: float) -> bool:
	f += 1
	var sy: GameSystems = main.systems
	var v: Voyage = sy.voyage
	var t2: T20Ship = main.t20
	if f == 5:
		ok(v != null and v.phase == "ground", "voyage exists on the ground")
		ok(Voyage.band_of(0.0) == "ground" and Voyage.band_of(3.0) == "cloud deck" and Voyage.band_of(75.0) == "space", "altitude bands")
		ok(v.ascend().begins_with("Climb above"), "cannot launch from the ground")
		t2.phase = "air"
		t2.alt = 120.0
		ok(sy.flight_actions(t2).any(func(a): return a[1] == "voy_up"), "TO ORBIT offered in the air above 80 m")
		sy.life.state.fuel = 0.05
		ok(v.ascend().begins_with("Not enough fuel"), "no fuel, no climb")
		sy.life.state.fuel = 0.8
		sy.wear.state.parts["engines"] = 0.1
		ok(v.ascend().contains("too worn"), "worn engines refuse the climb")
		sy.wear.state.parts["engines"] = 1.0
		ok(v.ascend().begins_with("Climbing"), "the climb starts")
		run(v, 20.0)
		ok(v.band() in ["cloud deck", "high air", "low air", "thin air"] and v.alt_km > 0.0 and v.alt_km < 70.0, "mid-climb in the %s (%.0f km)" % [v.band(), v.alt_km])
		ok(v.sky_k() >= 0.0 and v.sky_k() < 1.0, "sky darkening %.2f" % v.sky_k())
		var maxc := 0.0
		v.t = 0.0
		for i in 140:
			v._process(0.5)
			maxc = maxf(maxc, v.cloud_k())
			if v.phase == "orbit":
				break
		ok(maxc > 0.8, "he passes through full cloud (%.2f)" % maxc)
		ok(v.phase == "orbit" and v.at == "tessaly" and v.band() == "space", "in orbit over Tessaly")
		ok(not sy.flight_actions(t2).any(func(a): return a[1] == "voy_pell") and sy.flight_actions(t2).any(func(a): return a[1] == "voy_down"), "orbit offers DESCEND, no Pell button (moon parked)")
		# cruise to Pell
		var fuel0 := sy.life.state.fuel
		var hour0 := sy.clock.abs_hours()
		ok(v.depart("pell").begins_with("Cruise to Pell"), "cruise to Pell begins")
		ok(sy.life.state.fuel < fuel0, "fuel is spent (%.2f -> %.2f)" % [fuel0, sy.life.state.fuel])
		run(v, 40.0)
		ok(v.phase == "orbit" and v.at == "pell", "arrived at Pell")
		ok(sy.clock.abs_hours() - hour0 >= 2.9, "three game hours passed (%.1f)" % (sy.clock.abs_hours() - hour0))
		# land on Pell
		ok(v.descend().begins_with("Descending"), "descent begins")
		run(v, 45.0)
		ok(v.phase == "ground" and v.at == "pell" and main.env_key == "space", "landed on Pell: no air outside")
		ok(float(Voyage.WORLDS["pell"]["gravity"]) < 2.0, "Pell has low gravity")
		# back to Tessaly via orbit
		v.phase = "orbit"
		ok(v.depart("tessaly").begins_with("Cruise"), "cruise home")
		run(v, 40.0)
		ok(v.descend().begins_with("Descending"), "descent to Tessaly")
		run(v, 45.0)
		ok(v.phase == "ground" and main.env_key == "ground", "landed on Tessaly: air")
		# the station
		v.phase = "orbit"
		v.at = "tessaly"
		ok(v.depart("station").begins_with("Cruise to Corrie Station"), "cruise to the station")
		run(v, 20.0)
		ok(v.phase == "approach", "approach: ready to dock")
		sy.wear.state.parts["engines"] = 0.1
		var bad := v.dock()
		ok(v.phase == "approach" and bad != "", "worn engines fail the docking: " + bad)
		sy.wear.state.parts["engines"] = 1.0
		ok(v.dock().begins_with("Docked") and v.phase == "docked", "good engines dock")
		for i in 100:
			sy.collar.tick(0.1)
		ok(sy.collar.hatch_open(), "hatch opens once the pressure matches")
		ok(v.undock().begins_with("Collar released") and v.phase == "orbit", "undock")
		ok(v.status_line().begins_with("In orbit"), "status line")
		print("RESULT ", "ALL PASS" if fails == 0 else "%d FAIL" % fails)
		quit(fails)
	return false
