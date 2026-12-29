extends "res://tests/play_cave_walk_test.gd"
## Version 3 slice, 12-29: the whole job in one go, the way he would play it, no teleports: board -> ask round -> rover
## out to the butte -> Kesh asks for the 2209 case -> Lowhollow and back -> drive her home -> Rhea pays -> Ivo buys the
## case -> fly Kesh to her camp -> back on the pad. Prints each leg's time, every note and every line said on the way.
## Planner, stick and step list come from play_cave_walk_test. In between, Kesh's states go through save + load.
## godot --headless --fixed-fps 30 --path . -s res://tests/play_job_run_test.gd   (xvfb + shots=/tmp/j for stills)
var rv
var log_seen := 0
var held_t := 0
var legs := []
var t_all := 0
var quiet_t := 0
var quiet_max := 0.0
var quiet_at := ""

func _initialize():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			shots = a.substr(6)
			DirAccess.make_dir_recursive_absolute(shots)
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "t": "9.5", "steps": "1", "move": "stick"})
	if OS.get_cmdline_user_args().has("part=2"):
		main.get_meta("opts")["at"] = "-38,10"
	root.add_child(main)

func _c2() -> Vector2:
	return Vector2(_cap().x, _cap().z)

func _v(x: float, y: float) -> Vector3:
	return Vector3(x, 0, y)

func _jobs():
	return main.play.jobs

func _who(id: String) -> Dictionary:
	return main.play.people.by_id[id]

func _chip(who: String, chip: String) -> bool:
	for c in main.play.people.replies(_who(who)):
		if c[0] == chip:
			main.play.press(c[1])
			return true
	print("  chips on %s: %s" % [who, str(main.play.people.replies(_who(who)).map(func(c): return c[0]))])
	return false

## the directional stick (his default); backs off to the open side when held up
func _drive() -> bool:
	if path.is_empty():
		main._stick = Vector2.ZERO
		return true
	var d := Vector2(path[0].x - rv.position.x, path[0].z - rv.position.z)
	if d.length() < (6.0 if path.size() > 1 else 3.5):
		path.pop_front()
		return path.is_empty()
	var w := d.normalized()
	if side_t > 0:
		side_t -= 1
		w = w.rotated((1.2 if stuck_n % 2 == 1 else -1.2) + (PI if side_t > 50 else 0.0))
	var cam: Basis = main.rig.camera.global_basis
	var r := Vector2(cam.x.x, cam.x.z).normalized()
	var u := Vector2(-cam.z.x, -cam.z.z).normalized()
	main._stick = Vector2(w.dot(r), w.dot(u)).normalized() * (1.0 if d.length() > 25.0 else clampf(d.length() / 25.0, 0.35, 1.0))
	held_t = held_t + 1 if absf(rv.speed) < 0.4 else 0
	if held_t == 30:
		stuck_n += 1
		held.append(Vector2(rv.position.x, rv.position.z).round())
		side_t = 90
		held_t = 0
	return false

func _roundtrip(what: String) -> void:
	var d = JSON.parse_string(JSON.stringify(_jobs().save_state()))
	var st: String = _jobs().kesh["state"]
	var at: Vector3 = _jobs().kesh["node"].position
	_jobs().load_state(d)
	set_meta("rt", [what, st, at])

func _roundtrip_ok() -> void:
	var m: Array = get_meta("rt")
	var k: Dictionary = _jobs().kesh
	ok(k.get("state", "") == m[1] and (k["node"].position as Vector3).distance_to(m[2]) < 4.0, "save + load while she is '%s' (%s)" % [m[1], m[0]])

func _plan_run() -> void:
	var mouth := PixelPlay.cave_mouth()
	var j = _jobs()
	var fire := ValleyScatter.camp_fire()
	var road := [_v(8, 19), _v(30, 28), _v(42, -15), _v(110, -15.5), _v(175, -16), _v(300, -30), _v(mouth.x, mouth.y + 14)]
	var home := road.duplicate()
	home.reverse()
	home = home.slice(1, 4) + [_v(72, -15.5)]
	steps = [
		["path", "the job board", [_v(30, 10), _v(j.BOARD.x - 1.2, j.BOARD.y + 1.2)]],
		["do", func():
			var fi := -1
			for i in j.offers.size():
				if j.offers[i]["kind"] == "find":
					fi = i
			ok(fi >= 0, "Find Kesh is on the first board")
			print("  BRIEF: %s" % main.play.press("job_take:%d" % fi))
			ok(j.active.get("kind", "") == "find", "job taken")
			print("  JOURNAL: %s" % j.status_line())],
		["person", "rhea"],
		["do", func(): ok(_chip("rhea", "Seen Kesh?"), "Rhea: SEEN KESH? is the first thing he can say")],
		["shot", "j1_ask"],
		["do", func():
			ok(j.heard and main.play.world.rough.has("kesh"), "now the wrist map has a rough ring for her")
			print("  JOURNAL: %s" % j.status_line())],
		["path", "back to the rover", [_v(30, 10)]],
		["do", func(): main.board_rover(true)],
		["until", "at the wheel", func(): return rv.driving and not main.auto_busy(), 60.0],
		["drive", "the butte", road],
		["until", "she rolls to a stop", func(): return absf(rv.speed) < 0.3, 10.0],
		["do", func(): main.leave_rover()],
		["until", "out of the rover", func(): return not main.auto_busy() and main.captain.visible and not rv.aboard, 20.0],
		["kesh", 3.0],
		["do", func():
			ok(main.play.people.log.any(func(l): return l[0] == "Kesh" and "case" in l[1]), "Kesh calls out and asks for the case")
			print("  KESH RING: %s" % str(_kesh_ring()))],
		["shot", "j2_kesh"],
		["do", func():
			ok(_kesh_ring().has("I'LL GET THE CASE") and _kesh_ring().has("COME WITH ME"), "his choice: the case, or straight home")
			main.play.press("job_case")
			ok(j.kesh["state"] == "wait", "she waits outside")
			print("  JOURNAL: %s" % j.status_line())
			_roundtrip("by the slot")],
		["wait", 0.3],
		["do", func(): _roundtrip_ok()],
		["walk", "cache", mouth + Vector2(-5.0, 16.5)],
		["ring", "find_cave_cache"],
		["walk", "slot", W(-3.0, 3.0)],
		["walk", "scree foot", W(20.5, 27.0)],
		["self", "status:sneak"],
		["walk", "ledge top", main.play.cave.deep.top_spot()],
		["self", "status:relaxed"],
		["ring", "cave_ledge"],
		["wait", 6.0],
		["ring", "cave_ledge"],
		["wait_auto", 14.0],
		["walk", "camp", W(20.0, 41.4)],
		["do", func():                      # a full pack, as the pit leaves it: the case still has to come
			var n := 0
			while main.play.kit.pack.add("rock", 1) > 0 and n < 40:
				n += 1
			print("  pack filled with %d rocks" % n)],
		["ring", "find_cave_camp"],
		["ring", "find_cave_survey"],
		["wait", 1.0],
		["shot", "j3_case"],
		["do", func():
			ok(main.play.kit.pack.count("survey") == 1, "the case comes with him, pack full or not")
			print("  JOURNAL: %s" % j.status_line())],
		["walk", "rope foot", main.play.cave.deep.bottom_spot()],
		["ring", "cave_ledge"],
		["wait_auto", 14.0],
		["ring", "cave_ledge", 1],
		["walk", "scree foot again", W(20.5, 27.0)],
		["walk", "out", W(-3.0, 3.0)],
		["walk", "outside", mouth + Vector2(2, 8)],
		["kesh", 2.5],
		["do", func():
			ok(_kesh_ring() == ["GOT THE CASE. COME ON"], "one thing to say now (%s)" % str(_kesh_ring()))
			main.play.press("job_follow")],
		["shot", "j4_case_kesh"],
		["wait", 1.5],
		["do", func(): main.board_rover(true)],
		["until", "at the wheel, Kesh in with him", func(): return rv.driving and j.kesh["state"] == "aboard", 40.0],
		["do", func(): _roundtrip("in the rover")],
		["wait", 0.3],
		["do", func(): ok(j.kesh["state"] == "aboard", "save + load on the drive: still aboard (%s)" % j.kesh["state"])],
		["drive", "Halden", home],
		["until", "she rolls to a stop", func(): return absf(rv.speed) < 0.3, 10.0],
		["do", func(): ok(main.play.people.log.filter(func(l): return l[0] == "Kesh" and "read their log" in l[1]).size() == 1, "she talked on the drive")],
		["do", func(): main.leave_rover()],
		["until", "out, and Kesh beside him", func(): return not main.auto_busy() and j.kesh["state"] == "follow", 20.0],
		["person", "rhea"],
		["until", "Kesh limps up", func(): return j._kesh_by(_who("rhea")), 40.0],
		["do", func():
			var cr: int = j.credits
			ok(_chip("rhea", "Kesh is here."), "a plain talk with Rhea hands her over")
			ok(j.credits > cr and j.active.is_empty(), "paid %d cr" % (j.credits - cr))
			ok(j.kesh["state"] == "town", "Kesh stays by Rhea")],
		["shot", "j5_paid"],
		["until", "Kesh asks for a lift", func(): return main.play.people.log.any(func(l): return l[0] == "Kesh" and "fly me" in l[1]), 15.0],
		["do", func():
			ok("job_lift" in str(_kesh_marker()), "the lift is on her ring (%s)" % str(_kesh_ring()))
			_roundtrip("with Rhea")],
		["wait", 0.3],
		["do", func():
			_roundtrip_ok()
			var cr: int = j.credits
			ok(_chip("ivo", "The 2209 case."), "Ivo has a line for the case")
			ok(j.credits >= cr + 450, "Ivo paid %d cr" % (j.credits - cr))
			main.play.press("job_lift")
			ok(j.active.get("kind", "") == "lift" and main.play.world.known.has("clearing"), "the lift is a job, the clearing is on the map")
			print("  JOURNAL: %s" % j.status_line())],
		["path", "the ship", [_v(30, 10), _v(8, 22), _v(-30, 20), main.play.kit.ramp() + Vector3(-4, 0, 3)], 8.0],
		["do", func(): main.ui_press("fly")],
		["until", "aboard", func(): return main.aboard_parked, 40.0],
		["until", "Kesh up the ramp", func(): return j.kesh["state"] == "aboard", 60.0],
		["fly", ValleyMap.CLEARING],
		["until", "out, and Kesh beside him", func(): return main.captain.visible and not main.auto_busy() and j.kesh["state"] != "aboard", 30.0],
		["shot", "j6_clearing"],
		["path", "her fire", [_v(1864, 153), _v(1890, 153.5), _v(fire.x - 2, fire.y - 3)], 8.0],
		["until", "Kesh sits down at her fire", func(): return j.kesh["state"] == "fire", 90.0],
		["wait", 2.0],
		["shot", "j7_fire"],
		["do", func():
			ok(j.active.is_empty() and j.run.get("home", false), "the lift is paid (%d cr on him)" % j.credits)
			_roundtrip("at her fire")],
		["wait", 0.3],
		["do", func(): _roundtrip_ok()],
		["path", "the ship", [_v(1890, 153.5), _v(1864, 153), Vector3.INF], 10.0],
		["do", func(): main.ui_press("fly")],
		["until", "aboard", func(): return main.aboard_parked, 60.0],
		["fly", ValleyMap.PAD],
		["do", func(): ok(main.play.notes.any(func(n): return "Kesh is home. You made" in str(n)), "the day is summed up on the pad")],
		["shot", "j8_home"],
		["end"],
	]
	if OS.get_cmdline_user_args().has("part=2"):          # only the flight home
		j._make_kesh(Vector2(-36, 12))
		j._kesh_safe()
		main.play.press("job_lift")
		while str(steps[1][1]) != "aboard":
			steps.pop_front()
		steps.push_front(["path", "the ship", [main.play.kit.ramp() + Vector3(-4, 0, 3)]])

func _kesh_marker() -> Dictionary:
	for m in main.play.markers():
		if m["key"] == "job_kesh":
			return m
	return {}

func _kesh_ring() -> Array:
	return (_kesh_marker().get("items", []) as Array).map(func(i): return i[0])

func _leg(n: String, secs: float) -> void:
	legs.append([n, secs])

func _process(_d) -> bool:
	f += 1
	if f < 20:
		return false
	rv = main.rover
	if f == 20:
		if shots != "":
			RenderingServer.render_loop_enabled = false
		o = main.scatter.cave["o"]
		main._stick_id = 99
		_plan_run()
		t_step = f
		t_all = f
		quiet_t = f
	_listen()
	var s: Array = steps[si]
	var secs := float(f - t_step) / 30.0
	match s[0]:
		"do":
			s[1].call()
			_next()
		"until":
			var done: bool = s[2].call()
			if done or secs > float(s[3]):
				ok(done, "%s (%.0f s)%s" % [s[1], secs, "" if done else " she is at %s, %s" % [str(_jobs().kesh["node"].position.round()), _jobs().kesh["state"]]])
				_leg(s[1], secs)
				_next()
		"path":
			if secs < 0.05:
				path = s[2].duplicate()
				if path.back() == Vector3.INF:       # where the ship stands now
					path = [main.play.kit.ramp() + Vector3(-4, 0, 3)]
				held.clear()
			if _steer() or secs > 150.0:
				main._stick = Vector2.ZERO
				ok(secs <= 150.0, "walked to %s (%.0f s%s)" % [s[1], secs, ", held up at %s" % str(held) if not held.is_empty() else ""])
				_leg("walk to " + s[1], secs)
				path = []
				_next()
		"person":
			var p: Vector3 = main.play.people.pos_of(_who(s[1]))
			path = [p]
			if _c2().distance_to(Vector2(p.x, p.z)) < 2.4 or secs > 120.0:
				main._stick = Vector2.ZERO
				ok(secs <= 120.0, "walked up to %s (%.0f s)" % [s[1], secs])
				_leg("walk to " + s[1], secs)
				path = []
				_next()
			else:
				_steer()
		"kesh":
			var p: Vector3 = _jobs().kesh["node"].position
			path = [p]
			if _c2().distance_to(Vector2(p.x, p.z)) < float(s[1]) or secs > 60.0:
				main._stick = Vector2.ZERO
				ok(secs <= 60.0, "walked over to Kesh (%.0f s)" % secs)
				_leg("walk to Kesh", secs)
				path = []
				_next()
			else:
				_steer()
		"drive":
			if secs < 0.05:
				path = s[2].duplicate()
				held.clear()
				stuck_n = 0
				side_t = 0
			if _drive() or secs > 200.0:
				main._stick = Vector2.ZERO
				ok(secs <= 200.0, "drove to %s (%.0f s, held up at %s)" % [s[1], secs, str(held)])
				_leg("drive to " + s[1], secs)
				path = []
				_next()
		"fly":
			_fly(s[1], secs)
		"shot":                     # only the last frames before a still are drawn (needs --fixed-fps): the run is 16 minutes long
			RenderingServer.render_loop_enabled = shots != ""
			if shots == "" or f - t_step > 20:
				_shot(s[1])
				RenderingServer.render_loop_enabled = shots == "" and DisplayServer.get_name() != "headless"
				_next()
		"end":
			print("--- LEGS")
			for l in legs:
				if l[1] > 4.0:
					print("LEG %-34s %4.0f s" % [l[0], l[1]])
			print("WHOLE RUN %.0f s played; longest quiet stretch %.0f s (%s)" % [(f - t_all) / 30.0, quiet_max, quiet_at])
			print("DONE fails=%d" % fails)
			quit(1 if fails > 0 else 0)
		_:
			return _cave_step(s, secs)
	return false

func _cave_step(_s: Array, _secs: float) -> bool:
	f -= 1                      # the cave test's own step list does walk / ring / self / wait / shot
	return super._process(0.0)

## his seat: engines, lift off, the ship to `to` on Ines's hands, down, out
func _fly(to: Vector2, secs: float) -> void:
	if secs < 0.05:
		set_meta("fly", "spool")
		main.ui_press("step_engines")
		main.play.world.waypoint = to
	var core = main.core
	match get_meta("fly"):
		"spool":
			if main.engines_on and int(secs * 30) % 30 == 0:
				main.ui_press("step_lift")
			if main.flight.phase == "air" and main.flight.alt > 11.0:
				main.pilot_on()
				set_meta("fly", "cross")
		"cross":
			if core.arrived or Vector2(core.pos).distance_to(to) < 40.0 and core.speed() < 1.0:
				main.ui_press("land")
				if main._landing or main._land_pending:
					set_meta("fly", "down")
		"down":
			if main._parked:
				set_meta("fly", "out")
				if to != ValleyMap.PAD:
					main.ui_press("step_out")
				ok(true, "flew to %s and landed (%.0f s, %.0f m off)" % [str(to.round()), secs, Vector2(main._ship_at.x, main._ship_at.z).distance_to(to)])
				_leg("flight", secs)
				_next()
				return
	if secs > 240.0:
		ok(false, "the flight to %s (%s, alt %.0f, at %s, landing %s)" % [str(to), get_meta("fly"), main.flight.alt, str(core.pos) if core else "-", str(main._landing)])
		steps = [["end"]]
		si = 0

## every note and line said, with the second it came; and the longest time with neither
func _listen() -> void:
	var lg: Array = main.play.people.log
	var notes: Array = main.play.notes
	var t := (f - t_all) / 30.0
	if lg.size() > log_seen or notes.size() > notes_seen:
		quiet_t = f
	elif (f - quiet_t) / 30.0 > quiet_max:
		quiet_max = (f - quiet_t) / 30.0
		quiet_at = "step %d %s" % [si, str(steps[si].slice(0, 2)) if si < steps.size() else ""]
	while log_seen < lg.size():
		print("  %4.0f s  %s: %s" % [t, lg[log_seen][0], lg[log_seen][1]])
		log_seen += 1
	while notes_seen < notes.size():
		print("  %4.0f s  [%s]" % [t, notes[notes_seen]])
		notes_seen += 1
