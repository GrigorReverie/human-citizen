extends SceneTree
## Batch 2 of the old-game port: day and night, health and death, waking in the bunk, sound mix call.
## Run: godot --headless --fixed-fps 30 -s res://tests/basics_test.gd
var main
var f := 0
var fails := 0
var h0 := 0.0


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
		ok(sy.clock != null and sy.lifeline != null, "clock and lifeline exist")
		ok(absf(sy.clock.hour - 8.5) < 0.1, "game starts at 08:30 (%s)" % sy.clock.clock_text())
		h0 = sy.clock.hour
	if f == 65:
		ok(sy.clock.hour > h0, "the clock runs (%s)" % sy.clock.clock_text())
		sy.clock.set_hour(12.0)
	if f == 70:
		ok(main.night < 0.05 and sy.clock.word() == "Day", "noon is day (%s)" % sy.clock.word())
		sy.clock.set_hour(23.5)
	if f == 75:
		ok(main.night > 0.95 and sy.clock.word() == "Night", "23:30 is night (night %.2f)" % main.night)
		sy.clock.set_hour(18.0)
	if f == 80:
		ok(sy.clock.gold > 0.2 and sy.clock.word() == "Dusk", "18:00 is dusk (gold %.2f)" % sy.clock.gold)
		sy.clock.set_hour(9.0)
		# sleep in the bunk moves the clock by 8 hours
		var t2: T20Ship = main.t20
		main.captain.place_world(t2.global_transform * Vector3(0.35, T20Ship.FLOOR_H + 0.05, 0.0))
	if f == 90:
		main.vitals.rest = 0.2
		main.hud.press("life_sleep")
		ok(absf(sy.clock.hour - 17.0) < 0.2, "sleeping moved the clock 8 h (%s)" % sy.clock.clock_text())
		main.captain.place_world(Vector3(-24, 0.05, 50))
		main.vitals.water = 0.0
	if f == 100:
		var hp0 := sy.lifeline.hp
		ok(hp0 < 1.0 and main.vitals.health <= hp0 + 0.001, "thirst drains health (hp %.3f)" % hp0)
		sy.lifeline.damage(5.0, "test blow")
	if f == 102:
		ok(sy.lifeline.dead or sy.lifeline.deaths == 1, "death registered (%s)" % sy.lifeline.last_cause)
	if f == 160:
		ok(not sy.lifeline.dead and sy.lifeline.deaths == 1, "alive again")
		var l: Vector3 = main.t20.to_local(main.captain.global_position)
		ok(main.t20.inside and absf(l.x - 0.8) < 1.2, "woke in the T-20 bunk area (x %.2f)" % l.x)
		ok(main.vitals.water >= 0.55, "water back to about 0.6")
		var ts := SoundMix.apply()
		ok(ts == false, "sound mix is a no-op off the web")
		# a preset pick in TEST stops the cycle
		main.set_sun_preset(1)
	if f == 170:
		ok(not sy.clock.enabled, "choosing a sun preset stops the day cycle")
		print("RESULT ", "ALL PASS" if fails == 0 else "%d FAIL" % fails)
		quit(fails)
	return false
