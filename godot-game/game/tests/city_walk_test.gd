extends SceneTree
## The city street (12-31): in at the door by a tap, every floor by its stairs and back, the stick up a flight, what there
## is to do, the people, out again. xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30
##   --path . -s res://tests/city_walk_test.gd -- part=up|down|do|lanes      (all without part; out=DIR for stills)
var main
var fails := 0
var out := ""
var part := ""
var plan: Array = []
var i := 0
var t := 0.0
var step_n := 0
var worst := 0.0                    # most video memory seen, MB
var heap := 0.0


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
	seed(7)
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"go": "street", "welcome": "0", "save": "0", "time_run": "0"})
	root.add_child(main)
	plan = [["until", func(): return c()._stood and c()._met, 20.0, "the street stands and its people are there"], ["wait", 1.0], ["shot", "0_street"]]
	if part in ["", "up"]:
		plan += [["do", _ground], ["do", func(): _at("", Vector2(-9.5, 1.5))], ["wait", 1.2], ["tap", Vector3(-1.0, 4.5, 6.0)], ["until", func(): return lv() == "0" and not main.auto_busy(), 25.0, "a tap on the front walks him in"], ["wait", 0.6], ["shot", "1_bar"],
			["stair", "up1", "1"], ["wait", 0.6], ["shot", "2_clinic"], ["stair", "up2", "2"], ["wait", 0.6], ["shot", "3_rooms"], ["stair", "up2", "1"], ["stair", "up1", "0"], ["stair", "down", "c"], ["wait", 0.9], ["shot", "4_cellar"], ["stair", "down", "0"],
			["tapout", Vector2(-9.0, 0.0)], ["until", func(): return lv() == "" and main.captain.position.z > c().hp.z + 6.5, 40.0, "a tap on the street from inside walks him out"], ["wait", 1.0], ["shot", "5_out"]]
	if part == "lanes":
		plan += [["do", _ground]]
	if part in ["", "down"]:
		plan += [["do", func(): _at("0", Vector2(0.5, -5.0))], ["wait", 0.5], ["stick", Vector3(1, 0, 0), func(): return lv() == "1" and rel().y > 3.4, 12.0, "up a flight by the stick"],
			["do", func(): _at("0", c().nearest("0", -2.6, -3.6))], ["wait", 0.5], ["stick", Vector3(0, 0, -1), func(): return rel().z < -4.5 or lv() != "0", 3.0, "the rail of the cellar stairs holds him", true],
			["do", func(): _at("0", Vector2(c().js["door"][0], 3.0))], ["wait", 0.5], ["stick", Vector3(0, 0, 1), func(): return lv() == "", 12.0, "out at the door by the stick"], ["stick", Vector3(0, 0, -1), func(): return lv() == "0" and rel().z < 3.6, 12.0, "and in again"],
			["do", func(): _at("", Vector2(-24, 0))], ["stick", Vector3(1, 0, 0), func(): return main.captain.position.x > c().at.x + 12.0, 60.0, "the whole street by the stick", false],
			["do", func(): _at("", Vector2(23.7, 1.0))], ["stick", Vector3(0, 0, -1), func(): return main.captain.position.z < c().at.z - 17.0, 20.0, "from the street through the alley to the lane behind", false]]
	if part in ["", "do"]:
		plan += [["do", _things], ["do", _talk]]


func c() -> CityStreet:
	return main.city


func lv() -> String:
	return c().level


func rel() -> Vector3:
	return main.captain.position - c().hp


func _at(l: String, p: Vector2) -> void:
	c().level = l
	if l == "":
		main.captain.position = c().spot(p.x, p.y)
	else:
		var y := c().y_at(l, p.x, p.y)
		ok(not is_nan(y), "floor at %s %s" % [l, str(p)])
		main.captain.position = c().hp + Vector3(p.x, y, p.y)
		c()._last_y = y


func _ground() -> void:
	for p in [Vector2(-25, 0), Vector2(0, 0), Vector2(20, 0), Vector2(-9.5, 2.0)]:
		ok(not main._solid(c().spot(p.x, p.y)), "open street at %s" % str(p))
	for e in c().PLAN:
		if c().SOLID.has(e[0]):
			ok(main._solid(c().spot(e[1], e[2])), "solid: %s" % e[0])
	for l in c().LANES:
		ok(_through(l[0], l[1]), "a way through the alley %s to %s" % [str(l[0]), str(l[1])])
	var n: int = main.folk.folk.filter(func(q): return q.has("city")).size()
	ok(n == 12, "twelve people (%d)" % n)


## from one end of an alley to the other without leaving it, with a step's width to spare
func _through(a: Vector2, b: Vector2) -> bool:
	var g := 0.25
	var free := func(q: Vector2) -> bool:
		return [Vector2.ZERO, Vector2(0.2, 0), Vector2(-0.2, 0), Vector2(0, 0.2), Vector2(0, -0.2)].all(func(o): return not main._solid(c().spot(q.x + o.x, q.y + o.y)) and not main.play.props.blocks(c().spot(q.x + o.x, q.y + o.y)))
	var box := Rect2(a, Vector2.ZERO).expand(b).grow(2.4)
	var todo: Array = []
	var been := {}
	for i in range(-8, 9):
		var s := a + (Vector2(i * g, 0) if a.x == b.x else Vector2(0, i * g))
		if free.call(s):
			todo.append(s)
			been[Vector2i((s / g).round())] = true
	while not todo.is_empty():
		var q: Vector2 = todo.pop_back()
		if absf(q.y - b.y) < 0.4 if a.x == b.x else absf(q.x - b.x) < 0.4:
			return true
		for d in [Vector2(g, 0), Vector2(-g, 0), Vector2(0, g), Vector2(0, -g)]:
			var k := Vector2i(((q + d) / g).round())
			if not been.has(k) and box.has_point(q + d):
				been[k] = true
				if free.call(q + d):
					todo.append(q + d)
	# (where it stops: # = blocked, o = reached from a; north and east up and right)
	var y := box.end.y
	while y > box.position.y:
		var row := ""
		var x := box.position.x
		while x < box.end.x:
			row += "#" if not free.call(Vector2(x, y)) else "o" if been.has(Vector2i((Vector2(x, y) / g).round())) else "."
			x += g
		print("  %6.2f %s" % [y, row])
		y -= g
	return false


func _things() -> void:
	var body: V3Body = main.play.body
	main.play.jobs.credits = 100
	_at("0", Vector2(1.5, 1.2))
	c()._level_tick()
	ok(c().markers().any(func(m): return m["key"] == "city_bowl"), "the bar has its mark")
	body.food = 0.2
	main.play.press("city:bowl")
	ok(body.food > 0.7 and main.play.jobs.credits == 94, "a bowl: fed %.2f, %d cr left" % [body.food, main.play.jobs.credits])
	body.hp = 0.5
	main.play.press("city:patch")
	ok(body.hp == 1.0 and main.play.jobs.credits == 79, "patched up")
	main.play.jobs.credits = 3
	body.hp = 0.5
	ok(main.play.press("city:patch") != "" or body.hp == 0.5, "no money, no stitches")
	ok(body.hp == 0.5 and main.play.jobs.credits == 3, "and nothing taken")
	body.hp = 1.0
	main.play.jobs.credits = 20
	main.play.press("city:bed")
	ok(main.play.jobs.credits == 10, "the room is paid for")


func _talk() -> void:
	for k in CityPeople.KITS:
		ok(main.folk.folk.any(func(f): return f.has("city") and f["city"] == k["lv"] and str(f["who"]) == k["id"]), "%s is on storey '%s'" % [k["name"], k["lv"]])


func shot(n: String) -> void:
	worst = maxf(worst, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0)
	heap = maxf(heap, Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0)
	if out != "" and DisplayServer.get_name() != "headless":
		DirAccess.make_dir_recursive_absolute(out)
		root.get_texture().get_image().save_png("%s/%s.png" % [out, n])


func stick_for(d: Vector3) -> Vector2:
	var cb: Basis = main.rig.camera.global_basis
	var r := Vector3(cb.x.x, 0, cb.x.z).normalized()
	var u := Vector3(-cb.z.x, 0, -cb.z.z).normalized()
	return Vector2(r.dot(d), u.dot(d)) * 0.8


func _process(d):
	if i >= plan.size():
		print("MEMORY video %.0f MB, static %.0f MB" % [worst, heap])
		print("DONE %d failed" % fails)
		quit(1 if fails else 0)
		return true
	var s: Array = plan[i]
	var next := false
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
			if step_n > (70 if out != "" else 3):
				shot(s[1])
				next = true
		"until":
			if s[1].call() or t > s[2]:
				ok(s[1].call(), "%s (%.1f s, %s '%s')" % [s[3], t, str(rel()), lv()])
				next = true
		"tap":
			ok(c().tap(main.rig.camera.unproject_position(c().hp + s[1])), "the tap is taken")
			next = true
		"tapout":
			ok(c().tap(main.rig.camera.unproject_position(c().spot(s[1].x, s[1].y))), "the tap is taken")
			next = true
		"stick":
			main._stick_id = 99
			main._stick = stick_for(s[1])
			if s[2].call() or t > s[3]:
				ok(s[2].call() != (s.size() > 5 and s[5]), "%s (%.1f s, %s '%s')" % [s[4], t, str(rel()), lv()])
				main._stick = Vector2.ZERO
				main._stick_id = -1
				next = true
		"stair":
			if step_n == 1:
				main.play.press("city:stair:" + s[1])
			if step_n > 2 and not main.auto_busy() or t > 40.0:
				ok(lv() == s[2] and absf(rel().y - float(c()._y[s[2]])) < 0.2, "stairs %s to '%s' (%.1f s, %s)" % [s[1], s[2], t, str(rel())])
				next = true
	if next:
		i += 1
		step_n = 0
	return false
