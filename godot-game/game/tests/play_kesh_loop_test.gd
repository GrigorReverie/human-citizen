extends SceneTree
## Version 3 slice (Grigor 12-21: one finished slice, Halden + the Brask + one job + the cave): the Halden job loop played
## end to end the way he would, on foot with the stick (no teleports): from a new game to the job board, take "Find
## Kesh", ask around town, follow the cairns out to the butte, find her, bring her back to Rhea, get paid.
## Prints how long each leg takes and anything that stops him; shots= saves stills of each step (phone size).
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/play_kesh_loop_test.gd [-- shots=/tmp/k]
var main
var f := 0
var fails := 0
var stage := "start"
var t_stage := 0
var goal := Vector3.ZERO
var path: Array = []
var stuck_t := 0
var last_p := Vector3.ZERO
var stuck_n := 0
var side_t := 0
var shots := ""
var legs := {}
var asked := 0
var ask_list: Array = []

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _initialize():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			shots = a.substr(6)
			DirAccess.make_dir_recursive_absolute(shots)
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "t": "9.5"})
	if DisplayServer.get_name() == "headless":
		print("(headless: logic only, no on-screen checks)")
	root.add_child(main)

func _shot(n: String) -> void:
	if shots == "":
		return
	var img := root.get_viewport().get_texture().get_image()
	img.save_jpg(shots.path_join(n + ".jpg"), 0.85)

func _cap() -> Vector3:
	return main.captain.global_position

## steer the stick toward the next path point, sliding round anything that holds him
func _steer() -> bool:
	if path.is_empty():
		main._stick = Vector2.ZERO
		return true
	var to: Vector3 = path[0]
	var d := Vector2(to.x - _cap().x, to.z - _cap().z)
	if d.length() < 1.2:
		path.pop_front()
		return path.is_empty()
	var cam: Basis = main.rig.camera.global_basis
	var r := Vector2(cam.x.x, cam.x.z).normalized()
	var u := Vector2(-cam.z.x, -cam.z.z).normalized()
	var w := d.normalized()
	if side_t > 0:
		side_t -= 1
		w = w.rotated(1.4 if (stuck_n % 2) == 1 else -1.4)        # blocked: step round it for a moment
	var v := Vector2(w.dot(r), w.dot(u)).normalized() * (0.95 if d.length() > 6.0 else 0.6)
	main._stick = v
	if _cap().distance_to(last_p) < 0.03:
		stuck_t += 1
		if stuck_t == 12:
			stuck_n += 1
			print("  held up at (%.1f, %.1f)" % [_cap().x, _cap().z])
			side_t = 36
			stuck_t = 0
	else:
		stuck_t = 0
	last_p = _cap()
	return false

func _go(pts: Array, next: String) -> void:
	path = pts.duplicate()
	stage = next
	t_stage = f
	stuck_n = 0

func _p(x: float, z: float) -> Vector3:
	return Vector3(x, 0, z)

func _person(id: String) -> Dictionary:
	return main.play.people.by_id.get(id, {})

func _items_on(node: Node) -> Array:
	return main.play.person_items(node)

func _secs() -> float:
	return float(f - t_stage) / 30.0

func _process(_d) -> bool:
	f += 1
	if f < 20:
		return false
	var pl = main.play
	var jobs = pl.jobs
	match stage:
		"start":
			main._stick_id = 99
			print("START captain at %s, ship at %s, hour %.1f" % [str(_cap().round()), str(main._ship_at.round()), main.hour])
			_shot("01_start")
			_go([_p(30, 10), _p(jobs.BOARD.x - 1.2, jobs.BOARD.y + 1.2)], "to_board")      # the walk stops 1.2 m short of its point: aim well inside the 4 m reach
		"to_board":
			if _steer() or _secs() > 120:
				legs["pad -> board"] = _secs()
				main._stick = Vector2.ZERO
				ok(jobs.near_board(), "reached the job board on foot (%.0f s, %d times held up)" % [_secs(), stuck_n])
				var mk := {}
				for m in pl.markers():
					if m["key"] == "job_board":
						mk = m
				ok(not mk.is_empty(), "board ring shows")
				var fi := -1
				for i in jobs.offers.size():
					print("  BOARD %d: %s · %d cr (%s)" % [i, jobs.offers[i]["title"], jobs.offers[i]["pay"], jobs.offers[i]["kind"]])
					if jobs.offers[i]["kind"] == "find":
						fi = i
				ok(fi >= 0, "Find Kesh is on the board")
				if fi < 0:
					jobs.offers.append({"id": "t_find", "kind": "find", "sub": "", "title": "Find Kesh the surveyor", "pay": 500, "giver": "rhea", "text": jobs.TEXT["find"]})
					fi = jobs.offers.size() - 1
				_shot("02_board")
				print("  NOTE: %s" % pl.press("job_take:%d" % fi))
				ok(jobs.active.get("kind", "") == "find", "job taken")
				# ask around: who has a word about Kesh, nearest first
				ask_list = jobs.RUMOURS.keys()
				stage = "ask"
				t_stage = f
		"ask":
			if ask_list.is_empty() or asked >= 2:
				legs["asking round town"] = _secs()
				ok(asked >= 1, "someone in town had a word about Kesh (%d asked)" % asked)
				# out along the cairns to the butte (the trail he is told about)
				var pts: Array = [_p(186, -17)]
				for i in 8:
					var t := float(i) / 7.0
					var q := _p(lerpf(186.0, ValleyMap.CAVE.x - 11.0, t), lerpf(-17.0, ValleyMap.CAVE.y + 8.0, t))
					# a point on a cairn itself (they are solid): aim 2.5 m south of it, as a player walks past them
					for k in 4:
						if not (main._solid(q) or main._solid(q + Vector3(0, 0, -1.2)) or main._solid(q + Vector3(0, 0, 1.2))):
							break
						q.z += 2.5
					pts.append(q)
				pts.append(jobs.kesh["node"].global_position + Vector3(-3, 0, 2))
				_go(pts, "to_kesh")
				return false
			if path.is_empty():
				var best := ""
				var bd := 1e9
				for id in ask_list:
					var pr := _person(id)
					if pr.is_empty() or not pl.people.shown(pr):
						continue
					var dd: float = pl.people.pos_of(pr).distance_to(_cap())
					if dd < bd:
						bd = dd
						best = id
				if best == "":
					print("  nobody with a rumour is about")
					ask_list.clear()
					return false
				ask_list.erase(best)
				path = [pl.people.pos_of(_person(best))]
				set_meta("asking", best)
				t_stage = f
				return false
			var who: Dictionary = _person(get_meta("asking"))
			var wp: Vector3 = pl.people.pos_of(who)
			path[0] = wp
			var arrived: bool = Vector2(wp.x - _cap().x, wp.z - _cap().z).length() < 2.6
			if not arrived:
				_steer()
			if arrived or _secs() > 200:
				main._stick = Vector2.ZERO
				var id: String = get_meta("asking")
				var pr := _person(id)
				var before: int = pl.people.log.size()
				var items: Array = _items_on(pl.people.node_of(pr))
				var ids: Array = items.map(func(it): return it[1])
				print("  %s (%s) ring: %s" % [pr.get("name", id), pr.get("role", ""), str(items.map(func(it): return it[0]))])
				var askid := ""
				for x in ids:
					if String(x).begins_with("ask:"):
						askid = x
				if askid == "" and not ids.is_empty():
					askid = ids[0]
				if askid != "":
					pl.press(askid)
				var said: Array = pl.people.log.slice(before)
				print("  said: %s" % str(said))
				for s in said:
					if "Kesh" in str(s[1]) or "butte" in str(s[1]):
						asked += 1
						break
				if asked == 1:
					_shot("03_ask")
				path = []
		"to_kesh":
			var kp: Vector3 = jobs.kesh["node"].global_position
			if _cap().distance_to(kp) < 15.0 and not has_meta("seen"):
				set_meta("seen", true)
				var sp: Vector2 = main.rig.camera.unproject_position(kp)
				var vs: Vector2 = root.get_viewport().get_visible_rect().size
				if DisplayServer.get_name() != "headless":
					ok(Rect2(Vector2.ZERO, vs).has_point(sp), "Kesh on screen from 15 m (%s)" % str(sp.round()))
				_shot("04_kesh_seen")
			if _steer() or _secs() > 400:
				legs["town -> Kesh"] = _secs()
				main._stick = Vector2.ZERO
				ok(_cap().distance_to(kp) < 8.0, "reached Kesh on foot (%.0f s, held up %d times, at %s)" % [_secs(), stuck_n, str(_cap().round())])
				var km := {}
				for m in pl.markers():
					if m["key"] == "job_kesh":
						km = m
				ok(not km.is_empty(), "FOLLOW ME on Kesh")
				_shot("05_kesh")
				print("  NOTE: %s" % pl.press("job_follow"))
				var rh := _person("rhea")
				var back: Array = []
				for i in range(7, -1, -1):
					var t := float(i) / 7.0
					back.append(_p(lerpf(186.0, ValleyMap.CAVE.x - 11.0, t), lerpf(-17.0, ValleyMap.CAVE.y + 8.0, t)))
				back.append(pl.people.pos_of(rh) + Vector3(1.5, 0, 1.5))
				_go(back, "home")
				set_meta("lag", 0.0)
		"home":
			var kn: Node3D = jobs.kesh["node"]
			set_meta("lag", maxf(float(get_meta("lag")), kn.global_position.distance_to(_cap())))
			# Rhea may have moved: aim at where she is now on the last leg
			if path.size() == 1:
				path[0] = pl.people.pos_of(_person("rhea")) + Vector3(1.5, 0, 1.5)
			if f % 300 == 0:
				_shot("06_home_%d" % (f / 300))
			var done := _steer()
			if kn.global_position.distance_to(_cap()) > 10.0:
				main._stick = main._stick.normalized() * 0.6      # she called out: he slows to a walk
			if not done and _secs() <= 500:
				return false
			if not has_meta("arrived"):
				set_meta("arrived", f)
				legs["Kesh -> Rhea"] = _secs()
			main._stick = Vector2.ZERO
			if kn.global_position.distance_to(_cap()) > 5.0 and f - int(get_meta("arrived")) < 450:
				return false                                       # wait for her
			if true:
				ok(float(get_meta("lag")) < 20.0, "Kesh kept up (worst %.0f m behind; she called out %d times)" % [float(get_meta("lag")), pl.people.log.filter(func(l): return l[0] == "Kesh" and ("Slow" in l[1] or "Wait" in l[1] or "fast" in l[1])).size()])
				var rh := _person("rhea")
				var items: Array = _items_on(pl.people.node_of(rh))
				print("  Rhea ring: %s" % str(items.map(func(it): return it[0])))
				var hid := ""
				for it in items:
					if String(it[1]).begins_with("job_hand"):
						hid = it[1]
				ok(hid != "", "KESH IS HERE on Rhea")
				var cr0: int = jobs.credits
				print("  NOTE: %s" % pl.press(hid))
				ok(jobs.credits > cr0 and jobs.active.is_empty(), "paid %d cr" % (jobs.credits - cr0))
				_shot("07_paid")
				stage = "end"
				t_stage = f
		"end":
			if f - t_stage == 30:
				_shot("08_after")
				for k in legs:
					print("LEG %-18s %4.0f s" % [k, legs[k]])
				print("END hour %.1f, needs %s" % [main.hour, str(pl.body.status().get("water", "?"))])
				print("DONE fails=%d" % fails)
				quit(1 if fails > 0 else 0)
	return false
