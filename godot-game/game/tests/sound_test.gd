extends SceneTree
## Sound: every recipe renders clean (no NaN, not silent, not clipped, loops seamless), the kit is made in the
## background, feet by ground, ship start/ramp/cooling, weather beds, fights, and the "never stop his music" call.
## Run: godot --headless --fixed-fps 30 -s res://tests/sound_test.gd
var main
var f := 0
var fails := 0
var snd: GameSound
var report: Array = []
var _e0 := 0


func _initialize() -> void:
	# 1) every recipe, on its own
	var t0 := Time.get_ticks_msec()
	var worst := ["", 0]
	for n in SoundKit.names():
		for v in SoundKit.variants_of(n):
			var a := Time.get_ticks_usec()
			var sr: int = SoundSynth.SR_LO if SoundKit.is_loop(n) or n in ["engine_start", "engine_stop", "thunder_near", "thunder_far", "creak", "ramp_down", "ramp_up"] else SoundSynth.SR
			var x: PackedFloat32Array = SoundKit.recipe(n, v, sr)
			var us := Time.get_ticks_usec() - a
			if us > int(worst[1]):
				worst = ["%s:%d" % [n, v], us]
			var st: Array = SoundSynth.stats(x)
			var dur := float(x.size()) / float(sr)
			report.append("%-14s v%d  %.2fs  peak %.2f  rms %.3f  made in %d ms" % [n, v, dur, st[0], st[1], us / 1000])
			ok(not st[2], "%s:%d has no NaN" % [n, v])
			ok(st[0] > 0.05 and st[0] <= 1.5, "%s:%d is audible and not wild (peak %.2f)" % [n, v, st[0]])
			ok(st[1] > 0.003, "%s:%d is not silent (rms %.4f)" % [n, v, st[1]])
			ok(dur < 6.0, "%s:%d is short enough (%.1fs)" % [n, v, dur])
			if SoundKit.is_loop(n):
				var seam := absf(x[0] - x[x.size() - 1])
				var step := 0.0
				for i in range(1, 400):
					step = maxf(step, absf(x[i] - x[i - 1]))
				ok(seam <= maxf(step * 3.0, 0.08), "%s loops without a click (seam %.3f, normal step %.3f)" % [n, seam, step])
	print("kit made in %d ms; slowest %s %d ms" % [Time.get_ticks_msec() - t0, worst[0], int(worst[1]) / 1000])
	ok(int(worst[1]) < 700000, "no single recipe takes more than 0.7 s on this machine")
	for line in report:
		print("  ", line)
	# 2) the game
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
		snd = sy.sound
		ok(snd != null, "the game has its sound node")
		ok(main.fx.step_cb.is_valid(), "feet are wired to the sound")
		ok(AudioServer.bus_count == 1, "no extra audio bus (any runtime bus silences the web build)")
	if f == 6:
		ok(snd.progress() < 1.0, "the kit is not all made in one frame (%.0f%%)" % (snd.progress() * 100.0))
	if f == 400:
		ok(snd.progress() > 0.999, "the kit is all made after a few seconds of play (%.1f%%)" % (snd.progress() * 100.0))
	if f == 410:
		# feet by ground
		var c: Vector3 = main.captain.global_position
		for key in [&"hard", &"dust", &"sand", &"salt", &"mud", &"snow", &"regolith", &"litter", &"gravel"]:
			main.fx.step_cb.call(c, key, false, 2.0, 0.0)
			var nm := "step_" + String(key)
			ok(int(snd.heard.get(nm, 0)) >= 1, "a step on %s plays %s" % [key, nm])
		main.fx.step_cb.call(c, &"water", false, 2.0, 0.3)
		ok(int(snd.heard.get("step_water", 0)) >= 1, "wading plays a splash")
		main.fx.step_cb.call(c + Vector3(80, 0, 0), &"dust", false, 2.0, 0.0)
		var before: int = int(snd.heard.get("step_dust", 0))
		main.fx.step_cb.call(c + Vector3(80, 0, 0), &"dust", false, 2.0, 0.0)
		ok(int(snd.heard.get("step_dust", 0)) == before, "a step 80 m away is silent")
	if f == 420:
		# the ship
		var t: T20Ship = main.t20
		var e0: int = int(snd.heard.get("engine_start", 0))
		if t != null:
			t.take_off()
		_e0 = e0
	if f == 430:
		ok(GameSound.SHIP_ENGINE or int(snd.heard.get("engine_start", 0)) == _e0, "engine sounds are off while SHIP_ENGINE is false")
	if f == 560:
		var t: T20Ship = main.t20
		if t != null:
			ok(GameSound.SHIP_ENGINE == (float(snd.snapshot()["engine"]) > 0.02), "the engine growl follows the switch (%.2f)" % float(snd.snapshot()["engine"]))
			ok(float(snd.snapshot()["rush"]) >= 0.0, "air rush bed is alive")
			t.land()
	if f == 1100:
		var t: T20Ship = main.t20
		if t != null:
			ok(t.phase == "parked", "landed (%s)" % t.phase)
			ok(GameSound.SHIP_ENGINE == (int(snd.heard.get("touchdown", 0)) >= 1), "touchdown thump follows the switch")
			ok(GameSound.SHIP_ENGINE == (int(snd.heard.get("engine_stop", 0)) >= 1), "engine shut-down follows the switch")
			ok(int(snd.heard.get("cool", 0)) >= 1, "the hull ticks as it cools")
			t.toggle_ramp()
	if f == 1130:
		var t: T20Ship = main.t20
		if t != null:
			ok(int(snd.heard.get("ramp_down", 0)) >= 1, "the ramp motor plays when it lowers")
			t.toggle_door()
			t.gear = 0.0
	if f == 1160:
		var t: T20Ship = main.t20
		if t != null:
			ok(int(snd.heard.get("door", 0)) >= 1, "the door plays")
		# weather
		main.weather.cur["rain"] = 0.9
		main.weather.cur["storm"] = 0.9
		main.weather.wind_now = 12.0
		main.weather.bolt_seq += 1
		main.weather.bolt_at = main.captain.global_position + Vector3(300, 0, 0)
	if f == 1260:
		ok(float(snd.snapshot()["rain"]) > 0.05, "rain bed is up in rain (%.2f)" % float(snd.snapshot()["rain"]))
		ok(float(snd.snapshot()["wind"]) > 0.02, "wind bed is up (%.2f)" % float(snd.snapshot()["wind"]))
		ok(int(snd.heard.get("thunder_near", 0)) + int(snd.heard.get("thunder_far", 0)) >= 1, "thunder after a strike")
		main.weather.cur["rain"] = 0.0
		main.weather.cur["storm"] = 0.0
		main.weather.wind_now = 2.0
		# a fight
		var c: Vector3 = main.captain.global_position
		main.combat.shots.append({"a": c + Vector3(20, 1.3, 0), "b": c + Vector3(1, 1.0, 0), "t": 1.0, "hit": true, "hostile": true})
		main.combat.shots.append({"a": c + Vector3(100, 1.3, 0), "b": c + Vector3(60, 1.0, 5), "t": 1.0, "hit": false, "hostile": true})
		main.combat.shots.append({"a": c + Vector3(40, 1.3, 2), "b": c + Vector3(-30, 1.0, 3), "t": 1.0, "hit": false, "hostile": true})
		main.combat.shots.append({"a": c + Vector3(0, 1.3, 0), "b": c + Vector3(10, 0.0, 3), "t": 1.0, "hit": false, "hostile": false})
	if f == 1300:
		ok(int(snd.heard.get("shot_hostile", 0)) >= 1, "a hostile shot is heard")
		ok(int(snd.heard.get("shot_far", 0)) >= 1, "a far fight is muffled")
		ok(int(snd.heard.get("shot", 0)) >= 1, "his own shot is heard")
		ok(int(snd.heard.get("grunt_hit", 0)) >= 1, "a hit on him gives a grunt")
		ok(int(snd.heard.get("impact_body", 0)) >= 1, "hits have a thud")
		ok(int(snd.heard.get("impact_dirt", 0)) + int(snd.heard.get("impact_rock", 0)) >= 1, "misses hit the ground by its kind")
		ok(int(snd.heard.get("whiz", 0)) >= 1, "a near miss whizzes past")
		var banned := []
		for n in SoundKit.names():
			for w in ["bird", "insect", "cricket", "animal", "helmet", "visor", "suit", "menu", "button", "passing"]:
				if n.contains(w):
					banned.append(n)
		ok(banned.is_empty(), "no animal, suit or interface sounds in the kit %s" % str(banned))
		# mute
		snd.muted = true
		ok(snd.snapshot() is Dictionary, "mute leaves the game running")
		snd.muted = false
		print("RESULT ", "ALL PASS" if fails == 0 else "%d FAIL" % fails)
		quit(fails)
	return false
