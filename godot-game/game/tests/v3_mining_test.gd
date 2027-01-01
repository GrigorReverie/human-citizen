extends SceneTree
## Mining (Grigor 2027-01-01): ore lies in the land and shows itself to a scan; he cuts it by hand, one piece at a time, or
## with the rover's laser, ten at a time, and she never moves for it; off the seam the rock cracks and blows up and hurts who
## is near; the crash gives scrap; his ship turns it all into spares; it is in the save.
## godot --headless --fixed-fps 30 --path . -s tests/v3_mining_test.gd [-- part=land|hand|blast|rover|wreck|ship|touch] [shots=<dir> drawn dpr=2 with --resolution 786x1704]
var main
var ore
var mine
var parts := ["land", "hand", "blast", "rover", "rblast", "wreck", "ship", "touch"]
var part := ""
var shots := ""
var drawn := false
var dpr := "1"
var fails := 0
var f := 0
var step := 0
var t0 := 0
var was := {}
var d := {}

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + part + ": " + what)
	if not c:
		fails += 1

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("part="):
			parts = Array(a.trim_prefix("part=").split("+"))
		if a.begins_with("dpr="):
			dpr = a.trim_prefix("dpr=")
		if a == "drawn":
			drawn = true                       # everything drawn from the first press on: shadows and lights as in play
		if a.begins_with("shots="):
			shots = a.trim_prefix("shots=")
	next()

func next() -> void:
	part = parts.pop_front()
	step = 0
	f = 0
	if main != null:
		main.free()
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	var at: String = {"wreck": "1108,-262", "ship": "-20,10"}.get(part, "-58,32")
	main.set_meta("opts", {"save": "0", "time_run": "0", "folk": "0", "wx": "0", "steps": "1", "welcome": "0", "t": "21" if shots.ends_with("night") else "13", "at": at, "squad": "pick", "dpr": dpr})
	root.add_child(main)
	RenderingServer.render_loop_enabled = false

var _still := ""
var _still_n := 0
func shot(nm: String) -> void:
	if shots != "" and _still == "":
		_still = nm
		_still_n = 0
		RenderingServer.render_loop_enabled = true

func go(n: int) -> void:
	step = n
	t0 = f

func s() -> float:
	return (f - t0) / 30.0

func stuck(what: String, lim := 40.0) -> bool:
	if s() > lim:
		ok(false, "%s (step %d, phase %s, i %d, off %s, got %.2f)" % [what, step, mine.phase, mine.at_i, mine.off_line, mine.got])
		end()
		return true
	return false

func end() -> void:
	part = ""
	if parts.is_empty():
		print("DONE fails=%d" % fails)
		quit(1 if fails else 0)
	else:
		next.call_deferred()

func find(id: String) -> Dictionary:
	return ore._up.get(id, {})

func stand(q: Dictionary, side := 1.0) -> void:
	var r: Vector3 = main.rig.camera.global_basis.x
	var p: Vector3 = ore.pos3(q) + Vector3(r.x, 0, r.z).normalized() * side * (ore.width(q) * 0.5 + 1.2)
	p.y = main.ground.height_at(p.x, p.z)
	main.captain.position = p
	main.rig.snap()

## a good pair of thumbs: along the seam, the power on the spot. skill 1 = steady
func thumbs(aim := 1.0) -> void:
	if mine.phase != "cut" or mine.wait > 0.0 or mine.over > 0.0 or not mine.on:
		mine.stick = Vector2.ZERO
		return
	var p: Vector2 = mine.S(mine.cur)
	var to: Vector2 = mine.S(mine.seam[mini(mine.N, mine.at_i + 4)])
	mine.stick = (to - p).normalized() * 0.8 * aim
	mine.power = lerpf(mine.power, mine.spot, 0.2)

func drive_to(q: Dictionary) -> void:
	var rv = main.rover
	var r: Vector3 = main.rig.camera.global_basis.x
	for a in 12:
		var v: Vector3 = Vector3(r.x, 0, r.z).normalized().rotated(Vector3.UP, a * TAU / 12.0) * (ore.width(q) * 0.42 + 5.0)
		var p: Vector3 = ore.pos3(q) + v
		if main._solid(p) or main._solid(p + Vector3(2, 0, 2)) or main._solid(p - Vector3(2, 0, 2)):
			continue
		p.y = main.ground.height_at(p.x, p.z)
		rv.position = p
		rv.speed = 0.0
		break
	main.captain.position = rv.position + Vector3(0, 0, 3)
	rv.get_in(true)

func _process(_d: float) -> bool:
	f += 1
	if part == "" or f < 60 or main.play == null:
		return false
	ore = main.play.ore
	mine = main.play.mine
	if _still != "":
		_still_n += 1
		if not drawn:
			t0 += 1
		if _still_n >= (2 if drawn else 24):
			root.get_texture().get_image().save_png("%s/%s_%s.png" % [shots, part, _still])
			print("STILL %s %s %.0f MB" % [part, _still, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
			_still = ""
			RenderingServer.render_loop_enabled = drawn
		if not drawn:
			return false
	if drawn and step >= 1:
		RenderingServer.render_loop_enabled = true
	call("_" + part)
	return false

# ------------------------------------------------------------------
func _land() -> void:
	match step:
		0:
			if s() > 12.0 or ore._up.size() >= 4:
				ok(ore._up.size() >= 4, "%d rocks stand near the pad" % ore._up.size())
				var inside := 0
				for q in ore._up.values():
					var p: Vector2 = ore.at_of(q)
					for e in main.play.props.near(p, 6.0):
						if e["cls"] != "brush" and (e["pos"] as Vector2).distance_to(p) > 0.6 and (e["pos"] as Vector2).distance_to(p) < float(e["r"]) + 0.8:
							inside += 1
							print("   ", q["id"], " in ", e["id"])
					print("   %s %s%d at %s known %s land %s" % [q["id"], q["ore"] + "_" + q["size"], q["grade"], str(p.round()), q["known"], ore.land_of(p.x, p.y)])
				ok(inside == 0, "none stands inside something else (%d)" % inside)
				var c := Vector2(main.captain.position.x, main.captain.position.z)
				var l: Array = ore.near(c, 150.0)
				ok(l.size() >= 4 and l[0].has_all(["id", "at", "ore", "left", "grade", "big", "known"]), "near() lists them (%d)" % l.size())
				var big: Array = l.filter(func(e): return e["big"])
				ok(big.size() >= 1, "a big one within 150 m (%d)" % big.size())
				shot("before")
				go(1)
		1:
			main.play.scan.choose("ore")
			var t := String(main.play.press("scan"))
			print("   ", t)
			var c := Vector2(main.captain.position.x, main.captain.position.z)
			ok(ore.near(c, 19.0).all(func(e): return e["known"]), "his own scan shows what is close")
			go(2)
		2:
			var c := Vector2(main.captain.position.x, main.captain.position.z)
			var said: Array = main.play.scan.ping("rover", c, 250.0, "ore", "Kaia")["lines"]
			main.play.scan.ping("rover", c + Vector2(70, 40), 250.0, "ore", "Kaia")      # a second spot makes them sharp
			main.play.scan.ping("rover", c + Vector2(-60, 90), 250.0, "ore", "Kaia")
			print("   rover: ", said)
			var l: Array = ore.near(c, 240.0).filter(func(e): return e["big"])
			ok(l.size() > 0 and l.all(func(e): return e["known"]), "the rover's scan finds the big ones (%d)" % l.size())
			var n := 0
			var kinds := {}
			var grades := {}
			for i in 40:
				for e in ore.near(Vector2(600 + i * 300, -900 - i * 220), 200.0):
					n += 1
					kinds[e["ore"]] = int(kinds.get(e["ore"], 0)) + 1
					grades[e["grade"]] = int(grades.get(e["grade"], 0)) + 1
			ok(n > 60, "ore all over the land: %d round 40 spots, %s, grades %s" % [n, str(kinds), str(grades)])
			var a: Dictionary = ore.save_state()
			var j = JSON.parse_string(JSON.stringify(a))
			ore.pack = ["iron2"]
			ore.load_state(j)
			ok(ore.pack.is_empty() and ore.touched.size() == a["touched"].size(), "saved and read back (%d touched)" % ore.touched.size())
			go(3)
		3:
			if s() > 2.0:
				shot("after")
				go(4)
		4:
			end()

func _hand() -> void:
	match step:
		0:
			d = find("first_0")
			if d.is_empty():
				stuck("the first rock never stood", 15.0)
				return
			stand(d)
			go(1)
		1:
			if s() > 1.0:
				var a: Array = main.ui_actions()
				ok(a.any(func(e): return e["id"] == "p:ore_cut"), "MINE is under his thumb: %s" % str(a.map(func(e): return e["label"])))
				shot("near")
				go(2)
		2:
			main.ui_press("p:ore_cut")
			ok(mine.on, "it begins (%s)" % mine.phase)
			was = {"at": main.captain.position, "left": d["left"]}
			go(3)
		3:
			if mine.phase == "cut" and s() > 2.0:
				ok(main.hud._buttons.is_empty(), "no other buttons on the glass")
				var w: float = ore.width(d)
				ok(absf(main.captain.position.distance_to(ore.pos3(d)) - w * 0.5) < 1.6, "he stands at its side (%.1f m)" % main.captain.position.distance_to(ore.pos3(d)))
				var c: Vector2 = mine.S(Vector2(0.5, 0.55)) / mine.screen()
				ok(absf(c.x - 0.5) < 0.2 and absf(c.y - 0.46) < 0.08, "the rock is in the middle of the picture (%.2f, %.2f)" % [c.x, c.y])
				go(4)
			elif stuck("he never got to its side", 9.0):
				return
		4:
			thumbs()
			if mine.at_i > 30 and not was.has("pic"):
				was["pic"] = 1
				shot("cut")
			if int(d["left"]) < int(was["left"]):
				ok(ore.pack.size() + ore.bed.size() == 1 and mine.got >= mine.CLEAN and mine.bad_cuts == 0, "a clean cut gives one piece (%.2f) in %.1f s: %s" % [mine.got, s(), str(ore.pack)])
				print("   ", mine.msg)
				go(5)
			elif stuck("the cut never ended", 30.0):
				return
		5:
			thumbs()
			if not mine.on:
				ok(int(d["left"]) == 0 and ore.pack.size() >= 5, "the rock is used up: %d in the pack" % ore.pack.size())
				ok(ore.speed_factor() < 0.8 and main.play.speed_factor() < 0.8, "a full pack slows him (%.2f)" % ore.speed_factor())
				ok(main._stick_id == -1, "his feet are his again")
				go(6)
			elif stuck("the rock never ended", 90.0):
				return
		6:
			if s() > 2.5:
				ok(main.rig.view_mix < 0.01, "the view is back")
				ok(ore.touched["first_0"].has("gone"), "it is noted as spent")
				shot("spent")
				go(7)
		7:
			end()

func _blast() -> void:
	match step:
		0:
			d = find("first_0")
			if d.is_empty():
				stuck("the first rock never stood", 15.0)
				return
			stand(d, -1.0)
			go(1)
		1:
			if s() > 1.0:
				main.ui_press("p:ore_cut")
				was = {"hp": main.play.body.hp, "hit": -1.0, "off": 0.0}
				go(2)
		2:
			if mine.phase != "cut":
				stuck("no cut", 9.0)
				return
			if int(d["left"]) > 0:
				var p: Vector2 = mine.S(mine.cur)
				thumbs()
				if mine.at_i > 15:
					if not was.has("way"):
						was["way"] = Vector2(0, 1) if p.y < mine.S(Vector2(0.5, 0.56)).y else Vector2(0, -1)
					mine.stick = was["way"]
					if mine.off_line:
						was["off"] = float(was["off"]) + 1.0 / 30.0
					if float(was["off"]) > 0.7 and not was.has("pic"):
						was["pic"] = 1
						shot("cracks")
				if stuck("it never blew", 25.0):
					return
			else:
				ok(float(was["off"]) > 0.6 and float(was["off"]) < 2.4, "a small rock blows after %.1f s off the seam" % float(was["off"]))
				ok(main.play.body.hp < float(was["hp"]) - 0.2, "it hurts him: %.2f to %.2f" % [float(was["hp"]), main.play.body.hp])
				go(3)
		3:
			if s() > 0.12 and not was.has("pic2"):
				was["pic2"] = 1
				shot("boom")
			if s() > 4.0:
				ok(not mine.on and not main.play.body.dead, "over, and he lives")
				shot("scorch")
				go(4)
		4:
			end()

func _rover() -> void:
	match step:
		0:
			d = find("first_4")
			if d.is_empty():
				main.captain.position = Vector3(-112, main.ground.height_at(-112, -22), -22)
				stuck("the big rock never stood", 15.0)
				return
			drive_to(d)
			go(1)
		1:
			if main.rover.aboard and s() > 1.0:
				var a: Array = main.ui_actions()
				ok(a.any(func(e): return e["id"] == "p:ore_cut"), "MINE beside the wheel: %s" % str(a.map(func(e): return e["label"])))
				was = {"at": main.rover.position, "h": main.rover.heading, "tool": main.rover.tool, "left": d["left"]}
				main.ui_press("p:ore_cut")
				go(2)
			else:
				stuck("never got in", 25.0)
		2:
			if mine.phase == "out" and mine.arm > 0.55 and not was.has("p1"):
				was["p1"] = 1
				shot("arm")
			if mine.phase == "cut":
				ok(mine.arm >= 1.0 and mine.muzzle.distance_to(main.rover.position) < 7.0, "the arm is out of the turret in %.1f s" % mine.t)
				go(3)
			else:
				stuck("the arm never came", 9.0)
		3:
			thumbs()
			main._stick = Vector2(0, 1)
			if mine.at_i > 30 and not was.has("pic"):
				was["pic"] = 1
				shot("laser")
			if int(d["left"]) < int(was["left"]):
				ok(ore.bed.size() >= 8, "one good pass: %d pieces in her bed (%.2f) after %.1f s" % [ore.bed.size(), mine.got, s()])
				ok(main.rover.position.distance_to(was["at"]) < 0.02 and absf(main.rover.heading - float(was["h"])) < 0.01, "she never moved (%.3f m)" % main.rover.position.distance_to(was["at"]))
				go(4)
			else:
				stuck("no pass", 40.0)
		4:
			if s() > 0.3:
				main._stick = Vector2.ZERO
				mine.finish()
				go(5)
		5:
			if not mine.on:
				ok(mine.arm <= 0.0 and main.rover.tool == was["tool"] and main.rover.sprite.lift == 0.0, "the arm is stowed, her %s is back" % main.rover.tool)
				ok(main.rover.position.distance_to(was["at"]) < 0.05, "and she still stands there")
				end()
			else:
				stuck("never stowed", 5.0)

func _rblast() -> void:
	match step:
		0:
			d = find("first_4")
			if d.is_empty():
				main.captain.position = Vector3(-112, main.ground.height_at(-112, -22), -22)
				stuck("the big rock never stood", 15.0)
				return
			drive_to(d)
			go(1)
		1:
			if main.rover.aboard and s() > 1.0:
				main.ui_press("p:ore_cut")
				was = {"off": 0.0}
				go(2)
			else:
				stuck("never got in", 25.0)
		2:
			if int(d["left"]) > 0:
				thumbs()
				if mine.phase == "cut":
					mine.stick = Vector2(0, 1) if not mine.off_line else Vector2(0.2, 0)
					if mine.off_line:
						was["off"] = float(was["off"]) + 1.0 / 30.0
				stuck("never blew", 30.0)
			else:
				ok(float(was["off"]) > 2.4 and float(was["off"]) < 6.0, "a big one takes longer: %.1f s" % float(was["off"]))
				ok(ore.rover_hp < 0.95, "the rover is hurt (%.2f)" % ore.rover_hp)
				go(3)
		3:
			if s() > 0.1 and not was.has("p"):
				was["p"] = 1
				shot("boom")
			if s() > 5.0:
				ok(not mine.on and ore.rover_factor() < 1.0, "over, and she limps (%.2f)" % ore.rover_factor())
				end()

func _wreck() -> void:
	match step:
		0:
			if s() < 3.0:
				return
			var l: Array = ore._firsts().filter(func(e): return e.get("name", "") == "Engine pod")
			d = l[0]
			stand(d, -1.0)
			go(1)
		1:
			if s() > 1.5:
				var a: Array = main.ui_actions()
				ok(a.any(func(e): return e["id"] == "p:ore_cut" and e["label"] == "Salvage"), "SALVAGE at the pod: %s" % str(a.map(func(e): return e["label"])))
				main.ui_press("p:ore_cut")
				go(2)
		2:
			if s() > 2.0:
				if not was.has("pic"):
					was = {"pic": 1}
					shot("joints")
					return
				for j in mine.joints:
					if int(j["ok"]) == 0 and not mine.live(j) and mine.on:
						mine.tap(mine.S(j["uv"]))
						break
				if not mine.on:
					ok(ore.pack.count("scrap0") == 4 and ore.pack.count("part0") == 1, "four scrap and a part: %s" % str(ore.pack))
					ok(ore.in_reach().get("id", "") != d["id"], "stripped: nothing more there")
					end()
				else:
					stuck("never done", 15.0)

func _ship() -> void:
	match step:
		0:
			if s() < 2.0:
				return
			var r: Vector3 = main.play.kit.ramp()
			main.captain.position = r
			ore.pack = ["iron2", "iron2", "iron3", "iron3", "iron3", "iron3", "crystal3", "crystal3"]
			for i in 12:
				ore.bed.append("copper1")
			main.rover.position = r + Vector3(6, 0, 8)
			go(1)
		1:
			if s() > 0.5:
				var a: Array = main.ui_actions()
				ok(a.any(func(e): return e["id"] == "p:ore_unload"), "UNLOAD at the ramp: %s" % str(a.map(func(e): return e["label"])))
				var sh = main.play.kit.brask.supplies
				was = {"clamp": sh.count("clamp"), "coil": sh.count("coil"), "fuse": sh.count("fuse"), "used": sh.used() if sh.has_method("used") else 0}
				var t: String = ore.press("ore_unload")
				print("   ", t, " ", was)
				ok(ore.pack.is_empty() and ore.bed.is_empty(), "pack and bed are empty")
				ok(sh.count("clamp") > int(was["clamp"]) or t.contains("full"), "iron became a clamp (%d to %d)" % [was["clamp"], sh.count("clamp")])
				ok(ore.count("copper") in [2, 12, 7], "what was left over stays as ore (%s)" % ore.stock_line())
				end()

func touch(i: int, p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = p
	e.pressed = down
	main.hud._input(e)

func drag(i: int, p: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = p
	main.hud._input(e)

func _touch() -> void:
	var k := V3Style.unit
	match step:
		0:
			d = find("first_0")
			if d.is_empty():
				stuck("the first rock never stood", 15.0)
				return
			stand(d)
			go(1)
		1:
			if s() > 1.0:
				main.ui_press("p:ore_cut")
				go(2)
		2:
			if mine.phase == "cut" and s() > 3.0:
				var v = mine.view
				var rs: Array = main.hud.footprints()
				var hit := ""
				for a in rs.size():
					for b in range(a + 1, rs.size()):
						if (rs[a][1] as Rect2).intersects(rs[b][1]):
							hit += "%s on %s; " % [rs[a][0], rs[b][0]]
				ok(hit == "", "nothing lies on anything else on the glass %s" % hit)
				var scr := Rect2(Vector2.ZERO, main.hud.vsize())
				ok(rs.all(func(r): return scr.encloses(r[1])), "and all of it is on the screen")
				var z: Vector3 = v.slider()
				touch(1, v.rest() * k, true)
				touch(2, Vector2(z.x, z.y - mine.power * z.z) * k, true)
				drag(2, Vector2(z.x, z.y - 0.5 * z.z) * k)
				ok(absf(mine.power - 0.5) < 0.03, "the right thumb sets the power (%.2f)" % mine.power)
				was = {"o": v.rest(), "at": main.captain.position}
				go(3)
			else:
				stuck("no cut", 9.0)
		3:
			var v = mine.view
			if mine.at_i < 40 and mine.on:
				var p: Vector2 = mine.S(mine.cur)
				var to: Vector2 = mine.S(mine.seam[mini(mine.N, mine.at_i + 4)])
				drag(1, (v._o + (to - p).normalized() * 50.0) * k)
				var z: Vector3 = v.slider()
				drag(2, Vector2(z.x, z.y - mine.spot * z.z) * k)
				stuck("the thumbs did not cut", 20.0)
			else:
				ok(mine.at_i >= 40 and not mine.off_line, "both thumbs at once cut it (%.2f so far)" % mine.got)
				ok(main.captain.position.distance_to(was["at"]) < 0.1, "he does not walk off meanwhile")
				touch(1, v._o * k, false)
				ok(mine.stick == Vector2.ZERO, "lifting the thumb stops the beam")
				touch(2, Vector2(300, 500) * k, false)
				var r: Rect2 = v.done_rect()
				touch(3, r.get_center() * k, true)
				touch(3, r.get_center() * k, false)
				go(4)
		4:
			ok(not mine.on, "DONE ends it")
			if s() > 0.3 or true:
				end()
