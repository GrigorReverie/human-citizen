extends SceneTree
## The Brask from the inside (12-31): up her ramp by the stick, every room on both decks walked to, doors slide, stairs,
## three ladders, the lift at its three stops, the pilot's seat, then up and down again. Run with --fixed-fps 30.
## Shots with out=DIR (needs a display). part=walk | rooms | fly (all without it)
var main
var fails := 0
var out := ""
var part := ""
var zoom := "40"
var plan: Array = []
var i := 0
var t := 0.0
var step_n := 0


func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1


func _initialize():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
		if a.begins_with("part="):
			part = a.substr(5)
		if a.begins_with("zoom="):
			zoom = a.substr(5)
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"t": "11", "time_run": "0", "at": "-40,4", "zoom": zoom, "folk": "0", "save": "0", "ship": "brask", "steps": "1"})
	root.add_child(main)
	plan = [["wait", 0.6], ["do", _outside]]
	if part in ["", "walk"]:
		plan += [["do", func(): _put(Vector3(-36, 0, 0.5))], ["stick", Vector3(1, 0, 0), func(): return dk().level == "main" and rel().x > -18.0, 12.0, "walked up the ramp into the hold"],
			["shot", "hold"], ["do", func(): ok(absf(rel().y - 2.8) < 0.1, "on the hold floor (%.2f)" % rel().y)],
			["stick", Vector3(1, 0, 0), func(): return rel().x > -5.4, 9.0, "through the hold"],
			["wait", 1.2], ["do", func(): ok(rel().x < -4.0 and dk().room("main", rel().x, rel().z) > 0, "the hold's front wall holds him (%s)" % str(rel()))],
			["go", "main", Vector2(-4.0, -2.3)], ["shot", "corridor"], ["do", func(): ok(_open_doors() > 0, "a door slid open (%d)" % _open_doors())],
			["go", "up", Vector2(-12.4, 0.0)], ["do", func(): ok(dk().level == "up" and absf(rel().y - 5.8) < 0.1, "up the stairs (%s)" % str(rel()))], ["wait", 0.5], ["shot", "catwalk"],
			["ladder", "mid"], ["ladder", "mid"], ["ladder", "side"], ["ladder", "side"], ["ladder", "fore"], ["shot", "avionics"], ["ladder", "fore"],
			["go", "up", Vector2(16.5, 1.8)], ["shot", "lobby"], ["lift", "ground", 0.0], ["shot", "ground"], ["do", func(): ok(dk().level == "" and main._parked, "out under her nose")],
			["lift", "up", 5.8], ["lift", "main", 2.8], ["shot", "lift_main"], ["lift", "up", 5.8]]
	if part in ["", "rooms"]:
		plan += [["do", _rooms]]
	if part in ["", "fly"]:
		plan += [["do", func(): _put(Vector3(-36, 0, 0.5))], ["wait", 0.3], ["do", func(): main.board_ship()], ["until", func(): return main.aboard_parked, 60.0, "FLY: he walks aboard and sits down"],
			["wait", 1.2], ["shot", "cockpit"], ["do", func(): main.stand_up()], ["wait", 1.5], ["do", func(): ok(dk().level == "up" and dk().room_key("up", rel().x, rel().z) == "fd", "STAND UP: on the flight deck (%s)" % str(rel()))],
			["do", func(): main.board_ship()], ["until", func(): return main.aboard_parked, 10.0, "back in the seat"], ["do", func(): main.engines(true)], ["until", func(): return main.engines_on, 5.0, "engines"],
			["do", func(): main.lift_off()], ["wait", 1.5], ["shot", "ramp_up"], ["wait", 2.2], ["shot", "pods"], ["until", func(): return not main._parked, 12.0, "she lifts"], ["wait", 6.0], ["shot", "air"],
			["do", _land], ["until", func(): return main._parked, 60.0, "she lands"], ["wait", 3.5], ["shot", "landed"],
			["do", func(): ok(main.aboard_parked and dk().level == "up", "down: in his seat"); main.get_out()], ["until", func(): return not main.auto_busy() and dk().level == "", 60.0, "GET OUT: down her stairs and the ramp"], ["shot", "out"],
			["do", func(): ok(main.in_ship(main.captain.position) == "" and not main._trapped(main.captain.position), "on free ground (%s)" % str(rel()))]]


func dk() -> ShipDecks:
	return main.sk.decks


func rel() -> Vector3:
	return main.captain.position - main._ship_at


func _put(p: Vector3) -> void:
	dk().level = ""
	main.captain.position = main._ship_at + p
	main.captain.position.y = main.ground.height_at(main.captain.position.x, main.captain.position.z)


func _open_doors() -> int:
	return dk()._doors.filter(func(d): return float(d["k"]) > 0.5).size()


func shot(n: String) -> void:
	if out != "" and DisplayServer.get_name() != "headless":
		DirAccess.make_dir_recursive_absolute(out)
		root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, n])


func stick_for(d: Vector3) -> Vector2:
	var cb: Basis = main.rig.camera.global_basis
	var r := Vector3(cb.x.x, 0, cb.x.z).normalized()
	var u := Vector3(-cb.z.x, 0, -cb.z.z).normalized()
	return Vector2(r.dot(d), u.dot(d)) * 0.8


func _outside() -> void:
	var s: Vector3 = main._ship_at
	ok(main.sk.id == "brask" and dk() != null, "the Brask stands on the pad, with decks")
	ok(main._pose.split("+").size() == 6 and Array(main._pose.split("+")).all(func(n): return main.pieces.has(n)), "her parked picture: %s" % main._pose)
	for p in [Vector3(0, 0, 0), Vector3(-12, 0, 7), Vector3(8, 0, 1)]:
		ok(main._solid(s + p), "solid under her at %s" % str(p))
	for p in [Vector3(16.5, 0, 0), Vector3(16.5, 0, 2.2), Vector3(-34, 0, 0), Vector3(-20, 0, 26)]:
		ok(not main._solid(s + p), "open ground at %s" % str(p))
	ok(main.in_ship(s + Vector3(-26, 0, 1)) == "ramp" and main.in_ship(s + Vector3(-15, 0, 0)) == "hold" and main.in_ship(s + Vector3(0, 0, 0)) == "", "ramp and hold, no cabin from outside")
	shot("outside")


## every room of both decks, from the hold, one after the other
func _rooms() -> void:
	var at := Vector2(-20, 0)
	var lv := "main"
	var bad := 0
	var n := 0
	var worst := 0
	for r in dk().js["rooms"]:
		if r[0] in ["stairs", "lift"]:
			continue
		var c := Vector2.ZERO
		var k := 0
		var pts := []
		for z in dk()._h:
			for x in dk()._w:
				var p: Vector2 = dk()._o + Vector2(x + 0.5, z + 0.5) * dk()._res
				if dk().room_key(r[3], p.x, p.y) == r[0]:
					pts.append(p)
		c = pts[pts.size() / 2]
		var us := Time.get_ticks_usec()
		var st: Array = dk().route(lv, at, r[3], c)
		worst = maxi(worst, Time.get_ticks_usec() - us)
		n += 1
		if st.is_empty():
			bad += 1
			print("  no way to ", r[0])
			continue
		at = c
		lv = r[3]
	ok(bad == 0, "a way to every room (%d rooms, slowest search %.1f ms)" % [n, worst / 1000.0])


func _land() -> void:
	if main._parked:
		return
	for f in ["_land"]:
		if main.has_method(f):
			main.call(f)
			return
	print("LAND? ", main.ui_actions().map(func(a): return a["id"]))


func _process(d):
	if i >= plan.size():
		print("DONE %d failed" % fails)
		quit(1 if fails else 0)
		return true
	var s: Array = plan[i]
	var next := false
	if out != "":
		RenderingServer.render_loop_enabled = s[0] == "shot" or i < 2
	if step_n == 0:
		t = 0.0
	step_n += 1
	t += d
	match s[0]:
		"wait": next = t >= s[1]
		"do":
			s[1].call()
			next = true
		"shot":
			# drawing is off between the pictures (no GPU here: needs --fixed-fps)
			if out == "" or step_n > 6:
				shot(s[1])
				next = true
		"until":
			if s[1].call():
				ok(true, "%s (%.1f s)" % [s[3], t])
				next = true
			elif t > s[2]:
				ok(false, "%s: not in %.0f s (%s, %s)" % [s[3], s[2], str(rel()), main._auto_what])
				next = true
		"stick":
			main._stick_id = 99
			main._stick = stick_for(s[1])
			if s[2].call() or t > s[3]:
				ok(s[2].call(), "%s (%.1f s, %s)" % [s[4], t, str(rel())])
				main._stick = Vector2.ZERO
				next = true
		"go":
			if step_n == 1:
				main.walk_steps(dk().route(dk().level, Vector2(rel().x, rel().z), s[1], s[2]), "test")
			if step_n > 2 and not main.auto_busy() or t > 40.0:
				ok(Vector2(rel().x, rel().z).distance_to(s[2]) < 0.8 and dk().level == s[1], "walked to %s %s (%.1f s)" % [s[1], str(s[2]), t])
				next = true
		"ladder":
			if step_n == 1:
				s.append(dk().level)
				main.play.press("deck:ladder_" + s[1])
			if step_n > 2 and not main.auto_busy() or t > 40.0:
				ok(dk().level != s[2] and dk().room(dk().level, rel().x, rel().z) > 0, "ladder %s: %s to %s (%.1f s, %s)" % [s[1], s[2], dk().level, t, str(rel())])
				next = true
		"lift":
			if step_n == 1:
				main.play.press("deck:lift:" + s[1])
			if step_n > 2 and not main.auto_busy() or t > 40.0:
				ok(absf(rel().y - s[2]) < 0.15 and dk().here() == s[1], "lift to %s (%.1f s, y %.2f)" % [s[1], t, rel().y])
				next = true
	if next:
		i += 1
		step_n = 0
	return false
