extends SceneTree
## Version 3's sound (12-29): every file is there and small, buttons and the wrist device click, and each place of the
## slice sounds like itself: Halden, the river, the forest, the rover, the Brask, the cave.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_sound_test.gd
## Only the numbers are checked (what plays, how loud, which side); how it feels is Grigor's call.
var main
var f := 0
var fails := 0
var snd
var life
var stage := 0
var t0 := 0
var peak := {}
var n0 := 0


func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1


func _initialize() -> void:
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"t": "13", "at": "104,-10", "time_run": "0"})
	root.add_child(main)


func touch(p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.position = root.get_final_transform() * p
	e.pressed = down
	Input.parse_input_event(e)


func go(x: float, z: float) -> void:
	main.captain.position = Vector3(x, main.ground.height_at(x, z), z)


func n(k: String) -> int:
	return int(snd.heard.get(k, 0))


func bed(k: String) -> float:
	return float(life.loops[k]["v"]) / float(V3Sound.LOOPS[k])


func next() -> void:
	stage += 1
	t0 = f
	peak = {}
	snd.heard = {}


func _process(_d) -> bool:
	f += 1
	RenderingServer.render_loop_enabled = f < 40 or f % 15 == 0
	if f < 200:
		return false
	snd = main.play.sound
	life = snd.life
	var at := f - t0
	for k in life.loops:
		peak[k] = maxf(peak.get(k, 0.0), bed(k))
	match stage:
		0:
			var bytes := 0
			var lost := []
			for j in V3Sound.files() + V3Sound.files(true):
				var p := V3Sound.path_of(j[0], j[1])
				if not ResourceLoader.exists(p):
					lost.append(p)
					continue
				var s: AudioStreamWAV = load(p)
				bytes += s.data.size()
				if V3Sound.LOOPS.has(j[0]) and s.loop_mode != AudioStreamWAV.LOOP_FORWARD:
					lost.append(p + " does not loop")
			ok(lost.is_empty(), "every Version 3 sound has its file %s" % str(lost))
			ok(bytes < 2800 * 1024, "they are small (%d KB)" % (bytes / 1024))
			ok(life.rich, "the recordings are in")
			ok(snd._queue.is_empty(), "all sounds are in memory (%d left)" % snd._queue.size())
			ok(AudioServer.bus_count == 1 and AudioServer.get_bus_effect_count(0) == 0, "one plain bus: the web build stays audible")
			next()
		1:      # buttons
			var b: Dictionary = main.hud._buttons[0] if not main.hud._buttons.is_empty() else {}
			if at == 1:
				ok(not b.is_empty(), "a button to press")
				life.touch("btn", true)
			if at == 4:
				life.touch("btn", false, 0.0)
				life.touch("stick", true)
				life.touch("world", true)
			if at == 6:
				ok(n("ui_press") == 1 and n("ui_release") == 1, "a button clicks down and up; the ground does not click")
				touch(b["c"], true)
			if at == 9:
				touch(b["c"], false)
			if at == 14:
				ok(n("ui_press") + n("ui_tick") >= 2 and n("ui_release") >= 2, "a real finger on the screen's own button is heard (%s)" % str(snd.heard))
				main.hud.device.open("map")
			if at == 20:
				ok(n("ui_open") == 1, "the wrist device latches open")
				main.hud.device.tab = "kit"
			if at == 26:
				ok(n("ui_tab") == 1 and n("pack") == 1, "its tabs turn; KIT opens the pack")
				main.hud.device.close()
			if at == 32:
				ok(n("ui_close") == 1, "and it shuts")
				snd.muted = true
				life.touch("btn", true)
				var on: int = life.get_children().filter(func(p): return p.playing).size()
				ok(on == 0, "sound off means all of it (%d still playing)" % on)
				snd.muted = false
				next()
		2:      # Halden at midday
			if at == 1:
				ok(snd.surface_at(Vector3(35, 0, 13), Color(0, 0, 0, 0)) == &"hard" and snd.surface_at(Vector3(40, 0, 13), Color(0, 0, 0, 0)) == &"dust", "the pad's hard steps end at its concrete, sand beside it is sand")
				go(104, -10)
			if at == 30 * 40:
				ok(n("work") + n("hinge") + n("dishes") + n("crate") >= 3, "Halden lives: people at work, dishes, a sign (%s)" % str(snd.heard))
				ok(n("gust") >= 1, "gusts pass (%d)" % n("gust"))
				ok(peak["flap"] > 0.1, "the stalls' cloth moves (%.2f)" % peak["flap"])
				ok(peak["hum_box"] + peak["trickle"] + peak["genset"] > 0.2, "machines and the tap are heard from where they stand")
				ok(peak["murmur"] > 0.1, "people murmur (%.2f)" % peak["murmur"])
				ok(peak["leaves"] < 0.05, "no forest in town")
				next()
		3:      # the river, from its bank, to the right and to the left
			var zc := ValleyMap.creek_z(700.0)
			if at == 1:
				go(700, zc - 9)
			if at == 90:
				ok(ValleyMap.creek_on(700.0) and bed("river") > 0.5, "the river runs (%.2f)" % bed("river"))
				var cam: Camera3D = root.get_camera_3d()
				var q: Vector3 = main.captain.position + Vector3(12, 0, 0)
				if cam.unproject_position(q).x < cam.unproject_position(main.captain.position).x:
					q = main.captain.position - Vector3(12, 0, 0)
				var a: float = life.pan_of(q)                                  # drawn to the right of him
				var c: float = life.pan_of(main.captain.position * 2.0 - q)
				ok(a > 0.2 and c < -0.2, "left and right (%.2f / %.2f)" % [a, c])
				go(700, zc - 80)
			if at == 91:
				ok(bed("river_far") > 0.2 and life.loops["river_far"]["pos"] != life.loops["river"]["pos"], "its rush comes from further down (%.2f)" % bed("river_far"))
			if at == 260:
				ok(bed("river") < 0.02, "and is gone 80 m away (%.2f)" % bed("river"))
				var cs = main.cs
				snd.heard = {}
				life.step(cs, main.captain.position, true, false, Color(0, 0.1, 0, 0), {})
				life.step(cs, main.captain.position, true, false, Color(0, 0.4, 0, 0), {})
				life.step(cs, main.captain.position, true, false, Color(0, 0, 0, 0), {"depth": 0.0, "mud": 0.8, "wet": 0.0, "line": 0.0, "swim": false})
				life.step(cs, main.captain.position, true, false, Color(0, 0, 0, 0), {"depth": 1.4, "mud": 0.0, "wet": 1.0, "line": 1.0, "swim": true})
				ok(n("splash_step") == 1 and n("wade") == 1 and n("mud_step") == 1 and n("swim") == 1, "shallow, deep, mud and swimming each have their step (%s)" % str(snd.heard))
				next()
		4:      # the forest
			if at == 1:
				go(1500, 20)
			if at == 30 * 40:
				ok(peak["leaves"] > 0.25, "leaves move (%.2f)" % peak["leaves"])
				ok(n("timber") >= 1 and n("rustle") >= 2, "a trunk creaks and crowns rustle now and then (%s)" % str(snd.heard))
				var fr := ValleyScatter.camp_fire()
				go(fr.x + 3, fr.y + 3)
			if at == 30 * 43:
				ok(bed("fire") > 0.4, "the camp fire crackles (%.2f)" % bed("fire"))
				next()
		5:      # the rover
			var rv = main.rover
			if at == 1:
				go(rv.position.x + 4, rv.position.z + 4)
			if at == 40:
				ok(bed("rover_idle") < 0.02, "a parked rover is silent")
				rv.aboard = true
				rv.driving = true
				rv.seats[0] = "captain"
			if at > 40 and at < 130:
				rv.speed = 8.0
			if at == 129:
				ok(n("rover_on") == 1 and maxf(peak["rover_drive"], peak["rover_pull"]) > 0.3, "she starts and pulls (%.2f / %.2f)" % [peak["rover_drive"], peak["rover_pull"]])
				ok(maxf(peak["tyres_soft"], maxf(peak["tyres_hard"], peak["tyres_wet"])) > 0.3, "tyres roll on what is under them")
				main.ui_press("r_horn")
				ok(n("rover_horn") == 1, "the horn")
				rv.speed = 0.0
				rv.driving = false
				rv.aboard = false
				rv.seats[0] = ""
			if at == 230:
				ok(n("rover_off") >= 1 and bed("rover_idle") < 0.02, "and stops")
				next()
		6:      # the Brask
			if at == 1:
				go(main._ship_at.x + 22, main._ship_at.z + 12)
			if at == 20:
				main.ramp_toggle()
			if at == 25:
				ok(n("ramp_down") + n("ramp_up") == 1, "the ramp's motor (%s)" % str(snd.heard))
				ok(not snd.heard.has("engine_start") and float(snd._beds["engine"]["v"]) == 0.0, "her engine stays silent")
			if at == 130:
				main.torch_off = not main.torch_off
			if at == 133:
				ok(n("torch") == 1, "the torch switch")
				next()
		7:      # the cave
			var m := PixelPlay.cave_mouth()
			if at == 1:
				main.play.cave.inside = true
				snd._in_cave = true
				go(m.x, m.y)
			if at > 1:
				snd._in_cave = true
				life._bed("cave_deep", 1.0)
			if at == 120:
				ok(bed("cave_deep") > 0.5 and bed("leaves") < 0.05, "the cave breathes (%.2f)" % bed("cave_deep"))
				var us := Time.get_ticks_usec()
				for i in 60:
					life._slow = 0.0 if i % 12 == 0 else 1.0
					life.tick(0.0)
				us = (Time.get_ticks_usec() - us) / 60
				ok(us < 400, "cheap: %d microseconds a frame" % us)
				snd.heard = {}
				life.step(main.cs, main.captain.position, true, false, Color(0, 0, 0, 0), {})
				ok(n("step_cave") + n("step_deep") == 1, "steps ring in it")
				var busy: int = life.get_children().filter(func(p): return p.playing).size() + snd._pool.filter(func(p): return p.playing).size()
				var last := -1
				var twice := 0
				for i in 30:
					life.ground_step(main.cs, main.captain.position, &"gravel", false, false, true)
					twice += 1 if int(life._lastv["st_gravel"]) == last else 0
					last = int(life._lastv["st_gravel"])
				ok(n("st_gravel") == 30 and twice == 0, "thirty steps, never the same one twice in a row")
				ok(busy < 24, "few enough voices for a phone (%d)" % busy)
				print("v3 sound: ", "ALL OK" if fails == 0 else "%d FAILED" % fails)
				quit(1 if fails else 0)
	return false
