extends SceneTree
## Version 3 gameplay round G1: saving (continue where he left off, parked ship moved, a flight in progress), the day
## count, photo mode, and the valley's sound (steps by ground, creek lap, town hum, cave air, wind, cooling ticks).
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/play_save_test.gd
var main
var f := 0
var fails := 0
var stage := 0
var t0 := 0
var mark := {}

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _start(opts: Dictionary) -> void:
	if main != null:
		main.queue_free()
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", opts)
	root.add_child(main)
	t0 = f

func _initialize():
	# a test run with at= never touches the save
	var s := PlaySave.new()
	s.pre_load({"at": "1,2"}, false)
	ok(not s.on, "a link that places the captain does not load or save")
	s = PlaySave.new()
	s.pre_load({}, true)
	ok(not s.on, "test runs do not save")
	_start({"save": "1", "new": "1", "time_run": "0"})

func _process(_d) -> bool:
	f += 1
	var k := f - t0
	match stage:
		0:
			if k == 5:
				ok(main.play != null and main.play.save.on, "saving on (save=1)")
				ok(not main.play.continued, "new=1 starts a fresh game")
				main._stick_id = 99
				main._stick = Vector2(0.7, 0.0)
			if k == 60:
				main._stick = Vector2.ZERO
				mark["at"] = main.captain.position
				main.hour = 21.5
				main.play.day = 3
				ok(main.play.save_now(), "save written")
				ok(FileAccess.file_exists(PlaySave.PATH), "save file on disk")
				_start({"save": "1", "time_run": "0"})
				stage = 1
		1:
			if k == 5:
				ok(main.play.continued, "next start continues the save")
				ok(main.captain.position.distance_to(mark["at"]) < 0.5, "captain where he was (%.2f m off)" % main.captain.position.distance_to(mark["at"]))
				ok(absf(main.hour - 21.5) < 0.01, "same hour (%.2f)" % main.hour)
				ok(main.play.day == 3, "same day (%d)" % main.play.day)
				ok(main.play.clock_text() == "Day 3 · 21:30", "clock line '%s'" % main.play.clock_text())
				# the day rolls over at midnight
				main.hour = 23.99
			if k == 7:
				main.hour = 0.05
			if k == 9:
				ok(main.play.day == 4, "midnight adds a day (%d)" % main.play.day)
				# park the ship somewhere else and fly: take off, then save mid-flight
				main._take_off(true)
			if k == 40:
				ok(not main._parked and main.core != null, "flying")
				mark["spot"] = Vector2(300, 120)
				main.core.pos = mark["spot"]
				main.core.h = 1.0
				mark["fy"] = main.core.y
				ok(main.play.save_now(), "saved in flight")
				_start({"save": "1", "time_run": "0"})
				stage = 2
		2:
			if k == 10:
				ok(not main._parked and main.core != null, "continues in the air")
				if main.core != null:
					ok(main.core.pos.distance_to(mark["spot"]) < 3.0, "same spot in the air (%s)" % str(main.core.pos))
					ok(absf(main.core.y - mark["fy"]) < 3.0, "same height")
			if k == 60 and main.core != null:
				# a clear spot out in the valley, looked for once the land round her is in (the world grows: rocks
				# came to 300,120 on 12-24)
				for ring in 12:
					var found := false
					for i in 12:
						var q: Vector2 = mark["spot"] + Vector2.from_angle(TAU * i / 12.0) * ring * 15.0
						if main.land_blocked(q) == "":
							main.core.pos = q
							mark["spot"] = q
							found = true
							break
					if found:
						break
				print("  landing at %s" % str(mark["spot"]))
			if k == 90:
				main._land()
			if main._parked and k > 92 and not mark.has("landed"):
				mark["landed"] = k
				mark["ship"] = main._ship_at
				ok(Vector2(main._ship_at.x, main._ship_at.z).distance_to(mark["spot"]) < 40.0, "landed out in the valley")
			if mark.has("landed") and k == int(mark["landed"]) + 200:
				ok(main.play.sound.heard.has("cool"), "hull cooling ticks after landing")
				main.play.save_now()
				_start({"save": "1", "time_run": "0"})
				stage = 3
			if k > 2400:
				ok(false, "landing took too long")
				_end()
		3:
			if k == 5:
				ok(main._ship_at.distance_to(mark["ship"]) < 0.5, "parked ship stays where it landed")
				ok(main.pieces.chunks.has("ship"), "parked picture drawn there")
				main.play.press("photo")
				ok(main.play.photo and not main.hud.visible and not main.time_run, "photo mode hides the HUD and holds the hour")
				main.play.press("photo")
				ok(main.hud.visible, "photo mode off brings the HUD back")
				main.play.press("mute")
				ok(main.play.sound.muted, "mute")
				main.play.press("unmute")
				# sound: walk on the pad, then stand by the creek, the town, the cave mouth
				main.captain.position = Vector3(-6, main.ground.height_at(-6, 20), 20)
				main._stick_id = 99
				main._stick = Vector2(0.0, 0.7)
			if k == 400:
				main._stick = Vector2.ZERO
				var steps := 0
				for n in main.play.sound.heard:
					if String(n).begins_with("step_") or String(n).begins_with("st_"):      # st_ = the sound pack's own steps
						steps += int(main.play.sound.heard[n])
				ok(steps >= 4, "footsteps heard (%d: %s)" % [steps, str(main.play.sound.heard)])
				ok(main.play.sound.heard.has("step_hard") or main.play.sound.heard.has("st_hard"), "hard steps on the pad")
				ok(main.play.sound.snapshot()["wind"] > 0.01, "valley wind (%.3f)" % main.play.sound.snapshot()["wind"])
				var cx := 200.0
				var cz := ValleyMap.creek_z(cx)
				main.captain.position = Vector3(cx, main.ground.height_at(cx, cz - 4.0), cz - 4.0)
			if k == 520:
				ok(main.play.sound.snapshot()["lap"] > 0.05, "creek laps (%.3f)" % main.play.sound.snapshot()["lap"])
				# (the town's hum comes from its generators and boxes since the sound pack, not from one bed)
				main.captain.position = Vector3(124, main.ground.height_at(124, 5), 5)
			if k == 640:
				var hum := 0.0
				for n in ["genset", "hum_box"]:
					hum = maxf(hum, float(main.play.sound.life.loops[n]["v"]))
				ok(hum > 0.02, "town hums (%.3f)" % hum)
				var c := PixelPlay.cave_mouth() + Vector2(0, 8)
				main.captain.position = Vector3(c.x, main.ground.height_at(c.x, c.y), c.y)
			if k == 760:
				ok(main.play.sound.snapshot()["cave_air"] > 0.05, "cave mouth breathes (%.3f)" % main.play.sound.snapshot()["cave_air"])
				_end()
	return false

func _end() -> void:
	main.play.save.wipe()
	print("play_save_test: %d failed" % fails)
	quit(1 if fails > 0 else 0)
