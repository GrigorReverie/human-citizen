extends SceneTree
## Version 3 slice: the rover run played on the aim stick and lever the way he would (no teleports): from a new game get in the
## Burro at the wheel, drive out of Halden along the road to the butte, pull up by the cave slot, get out; take Find
## Kesh, FOLLOW ME, get back in with her, drive her home to Rhea, get out, hand her over.
## Prints each leg's time and every place the rover is held up (speed gone while the stick is pushed).
## godot --headless --fixed-fps 30 --path . -s res://tests/play_rover_run_test.gd   (xvfb + shots=/tmp/r for stills)
var main
var rv
var f := 0
var fails := 0
var stage := "start"
var t_stage := 0
var path: Array = []
var shots := ""
var legs := {}
var held: Array = []
var held_t := 0
var side_t := 0
var _side_w := Vector2.RIGHT
var worst_tilt := 0.0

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
	main.set_meta("opts", {"save": "0", "t": "9.5", "lever": "1"})
	root.add_child(main)

func _shot(n: String) -> void:
	if shots == "":
		return
	root.get_viewport().get_texture().get_image().save_jpg(shots.path_join(n + ".jpg"), 0.85)

func _secs() -> float:
	return (f - t_stage) / 30.0

func _rv2() -> Vector2:
	return Vector2(rv.position.x, rv.position.z)

## 12-23 controls (900d8f0): the left stick only aims her and the right lever (it stays where he leaves it) is
## forward / stop / back. This run used to push the stick alone, the 12-20 push-to-go drive, so she never left the pad.
## Now it plays both thumbs: aim at the next point, lever up as far as the stick push; thumbs off = lever to STOP
func _lever(v: float) -> void:
	if main.hud != null and main.hud.has_method("lever_drive") and main.hud.lever_drive():
		main.hud.pedal = v
	elif rv != null:
		rv.lever = v

func _thumbs_off() -> void:
	main._stick = Vector2.ZERO
	_lever(0.0)

## push the stick toward the next path point (directional driving: she turns to it); step aside when held up
func _drive() -> bool:
	if path.is_empty():
		_thumbs_off()
		return true
	var to: Vector2 = path[0]
	var d := to - _rv2()
	if d.length() < (6.0 if path.size() > 1 else 3.0):
		path.pop_front()
		return path.is_empty()
	var w := d.normalized()
	if side_t > 0:
		side_t -= 1
		w = _side_w
	var cam: Basis = main.rig.camera.global_basis
	var r := Vector2(cam.x.x, cam.x.z).normalized()
	var u := Vector2(-cam.z.x, -cam.z.z).normalized()
	var mg := 1.0 if d.length() > 25.0 else clampf(d.length() / 25.0, 0.35, 1.0)
	main._stick = Vector2(w.dot(r), w.dot(u)).normalized() * mg
	if side_t > 80:
		main._stick = Vector2.ZERO           # backing off: thumb off the aim, wheels straight
	# held up with the lever drive, he pulls the lever back for a second (she backs off), then pushes it up again
	# while aiming to the side (the lever is his: she no longer backs off by herself, 900d8f0)
	_lever(-0.6 if side_t > 80 else (0.6 if side_t > 0 else mg))
	if absf(rv.speed) < 0.4:
		held_t += 1
		if held_t == 30:
			held.append(_rv2().round())
			print("  held up at %s (heading %.2f, steer %.2f)" % [str(_rv2().round()), rv.heading, rv.steer])
			if OS.get_environment("RV_DBG") != "":
				var fw := Vector3(cos(rv.heading), 0, -sin(rv.heading))
				var ah: Vector3 = rv.position + fw * 4.2
				rv._checking = true
				var why := "props" if main.play.props.blocks(ah, "drive") else ""
				rv._checking = false
				print("    ahead %s y %.2f solid %s %s cave %s" % [str(ah), rv.position.y, main._solid(ah), why, main.scatter.cave_walkable(ah.x, ah.z)])
			# like a player: back off 1.3 s, then 2.7 s aimed at the most open way that still heads roughly onward
			var base := atan2(-d.y, d.x)
			var best := 0.6
			var best_c := -1.0
			for o in [0.6, -0.6, 1.1, -1.1, 1.6, -1.6]:
				var c: float = rv._clear(base + o, 14.0)
				if c > best_c + 0.5:
					best_c = c
					best = o
			_side_w = Vector2(cos(base + best), -sin(base + best))
			side_t = 120
			held_t = 0
	else:
		held_t = 0
	worst_tilt = maxf(worst_tilt, rv.global_basis.y.angle_to(Vector3.UP))
	if f % 60 == 0 and OS.get_environment("RV_DBG") != "":
		print("  dbg at %s spd %.1f head %.2f back %s run %.1f swing %.0f unstick %.1f stick %s" % [str(_rv2().round()), rv.speed, rv.heading, rv.backing, rv._back_run, rv._swing, rv._unstick_t, str(main._stick)])
	return false

func _process(_d) -> bool:
	f += 1
	if f < 20:
		return false
	rv = main.rover
	var pl = main.play
	var jobs = pl.jobs
	var mouth := PixelPlay.cave_mouth()
	match stage:
		"start":
			ok(rv != null, "the Burro is in the valley")
			print("  captain %s, rover %s" % [str(Vector2(main.captain.position.x, main.captain.position.z).round()), str(_rv2().round())])
			main._stick_id = 99
			main.board_rover(true)
			ok(main.auto_busy(), "GET IN starts the walk over to her")
			stage = "board"
			t_stage = f
		"board":
			if not rv.driving and _secs() < 60:
				return false
			legs["get in"] = _secs()
			ok(rv.driving and not main.auto_busy(), "at the wheel (%.0f s)" % _secs())
			_shot("01_wheel")
			# out of Halden by the road, then across the flats to the butte; pull up south of the slot (first wide of the
			# pad's ground power unit at 13,26: the straight line from her parking spot ran into it)
			path = [Vector2(8, 19), Vector2(30, 28), Vector2(42, -15), Vector2(110, -15.5), Vector2(175, -16), Vector2(300, -30), mouth + Vector2(0, 12)]
			held.clear()
			stage = "out"
			t_stage = f
		"out":
			if f % 450 == 0:
				_shot("02_drive_%d" % (f / 450))
			if not _drive() and _secs() < 240:
				return false
			legs["Halden -> butte"] = _secs()
			ok(_rv2().distance_to(mouth + Vector2(0, 12)) < 8.0, "drove to the butte (%.0f s, %.0f m off, held up %d times)" % [_secs(), _rv2().distance_to(mouth + Vector2(0, 12)), held.size()])
			ok(held.size() <= 2, "the drive mostly flows (held up at %s)" % str(held))
			ok(worst_tilt < 0.6, "she stays upright (worst tilt %.0f deg)" % rad_to_deg(worst_tilt))
			_thumbs_off()
			stage = "stop"
			t_stage = f
		"stop":
			if absf(rv.speed) > 0.3 and _secs() < 10:
				return false
			ok(absf(rv.speed) <= 0.3, "she rolls to a stop with the thumb off (%.1f s)" % _secs())
			_shot("03_parked")
			main.leave_rover()
			stage = "leave"
			t_stage = f
		"leave":
			if (main.auto_busy() or rv.aboard) and _secs() < 20:
				return false
			legs["get out"] = _secs()
			var cp: Vector3 = main.captain.position
			ok(not rv.aboard and main.captain.visible, "out of the rover (%.1f s)" % _secs())
			ok(not main._solid(cp), "standing on open ground, not in rock or the rover (%s)" % str(Vector2(cp.x, cp.z).round()))
			ok(Vector2(cp.x, cp.z).distance_to(mouth) < 20.0, "a short walk to the slot (%.0f m)" % Vector2(cp.x, cp.z).distance_to(mouth))
			_shot("04_out")
			# Find Kesh: take it (the board is far behind; this leg is about the ride home with her)
			var fi := -1
			for i in jobs.offers.size():
				if jobs.offers[i]["kind"] == "find":
					fi = i
			if fi < 0:
				jobs.offers.append({"id": "t_find", "kind": "find", "sub": "", "title": "Find Kesh the surveyor", "pay": 500, "giver": "rhea", "text": jobs.TEXT["find"]})
				fi = jobs.offers.size() - 1
			pl.press("job_take:%d" % fi)
			stage = "to_kesh"
			t_stage = f
		"to_kesh":
			if jobs.kesh.is_empty():
				if _secs() > 3:
					ok(false, "Kesh is out by the butte")
					stage = "end"
				return false
			var kp: Vector3 = jobs.kesh["node"].global_position
			var d := Vector2(kp.x - main.captain.position.x, kp.z - main.captain.position.z)
			if d.length() > 2.5 and _secs() < 40:
				var cam: Basis = main.rig.camera.global_basis
				var r := Vector2(cam.x.x, cam.x.z).normalized()
				var u := Vector2(-cam.z.x, -cam.z.z).normalized()
				var w := d.normalized()
				main._stick = Vector2(w.dot(r), w.dot(u)).normalized() * 0.7
				return false
			_thumbs_off()
			ok(d.length() <= 2.5, "walked over to Kesh (%.0f s)" % _secs())
			print("  NOTE: %s" % pl.press("job_follow"))
			_shot("05_kesh")
			main.board_rover(true)
			stage = "board2"
			t_stage = f
		"board2":
			if not rv.driving and _secs() < 40:
				return false
			legs["back in with Kesh"] = _secs()
			ok(rv.driving, "back at the wheel (%.0f s)" % _secs())
			ok(jobs.kesh["state"] == "aboard", "Kesh climbed in with him (state %s)" % jobs.kesh["state"])
			var rp: Vector3 = pl.people.pos_of(pl.people.by_id["rhea"])
			print("  Rhea at %s" % str(Vector2(rp.x, rp.z).round()))
			path = [Vector2(300, -30), Vector2(175, -16), Vector2(rp.x, -15.5), Vector2(rp.x, rp.z + 5.0)]
			held.clear()
			stage = "home"
			t_stage = f
		"home":
			if f % 450 == 0:
				_shot("06_home_%d" % (f / 450))
			if not _drive() and _secs() < 240:
				return false
			legs["butte -> Rhea"] = _secs()
			ok(path.is_empty(), "drove her back to Rhea (%.0f s, held up %d times at %s)" % [_secs(), held.size(), str(held)])
			_thumbs_off()
			stage = "stop2"
			t_stage = f
		"stop2":
			if absf(rv.speed) > 0.3 and _secs() < 10:
				return false
			main.leave_rover()
			stage = "leave2"
			t_stage = f
		"leave2":
			if (main.auto_busy() or rv.aboard) and _secs() < 20:
				return false
			if _secs() < 3.0:
				return false                       # she climbs down after him
			var kn: Node3D = jobs.kesh["node"]
			var kp := kn.global_position
			if not has_meta("k_out"):
				set_meta("k_out", true)
				ok(kn.visible and jobs.kesh["state"] == "follow", "Kesh got out with him (%s)" % jobs.kesh["state"])
				ok(not main._solid(kp), "Kesh stands on open ground (%s)" % str(Vector2(kp.x, kp.z).round()))
			var rh: Dictionary = pl.people.by_id["rhea"]
			var rp: Vector3 = pl.people.pos_of(rh)
			# walk over to Rhea
			var d := Vector2(rp.x - main.captain.position.x, rp.z - main.captain.position.z)
			if d.length() > 2.5 and _secs() < 40:
				var cam: Basis = main.rig.camera.global_basis
				var r := Vector2(cam.x.x, cam.x.z).normalized()
				var u := Vector2(-cam.z.x, -cam.z.z).normalized()
				var w := d.normalized()
				main._stick = Vector2(w.dot(r), w.dot(u)).normalized() * 0.6
				return false
			_thumbs_off()
			var items: Array = main.play.person_items(pl.people.node_of(rh))
			var hid := ""
			for it in items:
				if String(it[1]).begins_with("job_hand"):
					hid = it[1]
			ok(hid != "", "KESH IS HERE on Rhea (ring %s)" % str(items.map(func(it): return it[0])))
			if hid != "":
				var cr0: int = jobs.credits
				print("  NOTE: %s" % pl.press(hid))
				ok(jobs.credits > cr0, "paid %d cr" % (jobs.credits - cr0))
			_shot("07_paid")
			stage = "end"
			t_stage = f
		"end":
			for k in legs:
				print("LEG %-20s %4.0f s" % [k, legs[k]])
			print("DONE fails=%d" % fails)
			quit(1 if fails > 0 else 0)
	return false
