extends SceneTree
## Climbing the Brask's ladders and sitting down in her pilot's seat (Grigor 12-31: "an animation of the character climbing
## the ladders ... getting to the top", "an animation of when I sit on the chair"). Run with --fixed-fps 30.
## out=DIR = a strip of stills (needs a display); part=mid | side | fore | seat | crew
var main
var fails := 0
var out := ""
var part := ""
var zoom := "14"
var outfit := ""                     # a suit to do it in
var only := ""                       # up = just the way up (for pictures)
var t := 0.0
var f := 0
var stage := 0
var strip: Array = []
var tag := ""
var log_y: Array = []
var seen := {}


func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1


func _initialize():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("every="):
			every = int(a.substr(6))
		for k in ["out", "part", "zoom", "only", "outfit"]:
			if a.begins_with(k + "="):
				set(k, a.substr(k.length() + 1))
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"t": "11", "time_run": "0", "at": "-40,4", "zoom": zoom, "folk": "0", "save": "0", "ship": "mule" if part == "mule" else "brask", "steps": "1", "wx": "0"})
	if outfit != "":
		main.get_meta("opts")["outfit"] = outfit
	root.add_child(main)


func dk() -> ShipDecks:
	return main.sk.decks


func rel() -> Vector3:
	return main.captain.position - main._ship_at


func put(lv: String, p: Vector2) -> void:
	dk().level = lv
	main.captain.position = main._ship_at + Vector3(p.x, dk().y_at(lv, p.x, p.y), p.y)


func lad(id: String) -> Dictionary:
	for l in dk().js["ladders"]:
		if l["id"] == id:
			return l
	return {}


func grab() -> void:
	if out == "" or DisplayServer.get_name() == "headless":
		return
	var im: Image = root.get_viewport().get_texture().get_image()
	var k: float = float(im.get_width()) / main.rig.camera.get_viewport().get_visible_rect().size.x
	var c: Vector2 = main.rig.camera.unproject_position(main._ship_at + strip_at) * k
	if n_frame % 30 == 0:
		print("grab ", im.get_size(), " ", c, " ", main.rig.camera.get_viewport().get_visible_rect().size)
	var r := Rect2i(int(c.x) - 150, int(c.y) - 200, 300, 330).intersection(Rect2i(0, 0, im.get_width(), im.get_height()))
	if r.size == Vector2i(300, 330):
		strip.append(im.get_region(r))


var strip_at := Vector3.ZERO
func save(n: String) -> void:
	if strip.is_empty():
		return
	DirAccess.make_dir_recursive_absolute(out)
	if every < 5:                        # one by one, for a moving picture
		for i in strip.size():
			(strip[i] as Image).save_png("%s/%s_%03d.png" % [out, n, i])
	var cols := mini(strip.size(), 8)
	var im := Image.create(300 * cols, 330 * ceili(strip.size() / 8.0), false, Image.FORMAT_RGBA8)
	for i in strip.size():
		(strip[i] as Image).convert(Image.FORMAT_RGBA8)
		im.blit_rect(strip[i], Rect2i(Vector2i.ZERO, strip[i].get_size()), Vector2i(300 * (i % 8), 330 * (i / 8)))
	im.save_png("%s/%s.png" % [out, n])
	strip = []


# ------------------------------------------------------------------ the run: [what, ...]
var plan: Array = []
var last := Vector3.INF
var jump := 0.0
var n_frame := 0
var every := 8


func _plan() -> void:
	var ids := ["mid", "side", "fore"]
	for id in ids:
		if part == "" or part == id:
			plan.append(["ladder", id, true])
			if only != "up":
				plan.append(["ladder", id, false])
	if part == "" or part == "seat":
		plan.append(["sit"])
		plan.append(["hold", 2.5])
		plan.append(["up"])
	if part == "mule":
		plan.append(["sit"])
		plan.append(["hold", 2.5])
		plan.append(["up"])
	if part == "" or part == "crew":
		plan.append(["crew", "Ines", "fore", true])
		plan.append(["crew", "Ines", "mid", false])
		plan.append(["crew_sit", "Ines"])


func _watch() -> void:
	var c: Vector3 = main.cs.global_position - main._ship_at
	if last != Vector3.INF:
		jump = maxf(jump, c.distance_to(last))
	last = c
	if main.cs.cave_move != "":
		seen[main.cs.cave_move] = main.cs.move
	log_y.append(c.y)


func _begin() -> void:
	t = 0.0
	n_frame = 0
	seen = {}
	log_y = []
	last = Vector3.INF
	jump = 0.0


func _process(d):
	f += 1
	t += d
	if f < 20:
		return false
	if f == 20:
		_plan()
		if out != "":
			main.hud.visible = false if "visible" in main.hud else true
	if plan.is_empty():
		print("DONE %d failed" % fails)
		quit(1 if fails else 0)
		return true
	var s: Array = plan[0]
	n_frame += 1
	# drawing is off between the pictures (no GPU here: needs --fixed-fps)
	RenderingServer.render_loop_enabled = out != "" and (n_frame + 1) % every < 2
	var done := false
	match s[0]:
		"ladder":
			var l := lad(s[1])
			var upw: bool = s[2]
			if n_frame == 1:
				_begin()
				n_frame = 1
				var q: Array = l["s0" if upw else "s1"]
				var lv := "main" if upw else "up"
				put(lv, dk().nearest(lv, q[0], q[1]))
				strip_at = Vector3(l["x"], (float(l["y0"]) + float(l["y1"])) * 0.5 + 0.9, (float(l["z0"]) + float(l["z1"])) * 0.5)
			elif n_frame == 12:
				main.walk_steps(dk()._climb(l, "up" if upw else "main"), "Climbing")
			elif n_frame > 12:
				_watch()
				if out != "" and n_frame % every == 0:
					grab()
				if not main.auto_busy() or t > 20.0:
					var nm := "%s %s" % [s[1], "up" if upw else "down"]
					var on := "act:ladder:ladder_side" if not upw else "act:ladder:ladder_on"
					var b := "" if upw else "<"
					ok(seen.get("act:ladder:ladder_on" + b, "") == "ladder_on" and seen.get("ladder:steel", "") == "ladder" and seen.get("act:ladder:ladder_side" + b, "") == "ladder_side", "%s: on, hand over hand, and off at the side %s" % [nm, seen])
					ok(dk().level == ("up" if upw else "main") and dk().nearest(dk().level, rel().x, rel().z, 0.15) != Vector2.INF, "%s: stands on the floor there (%s %s)" % [nm, dk().level, rel()])
					ok(jump < 0.12 and t < 9.0, "%s: no jumps (%.3f m a frame), %.1f s" % [nm, jump, t])
					ok(main.cs.cave_move == "" and is_equal_approx(main.cs.push, 0.7), nm + ": on his own feet again")
					save(nm.replace(" ", "_"))
					done = true
		"sit":
			if n_frame == 1:
				_begin()
				n_frame = 1
				if part == "mule":
					main.captain.position = main._ship_at + Vector3(0.6, 0, 0)
					main.captain.position.y = main.ground.height_at(main.captain.position.x, main.captain.position.z)
					strip_at = Vector3(3.9, 2.4, 0)
				else:
					put("up", dk().nearest("up", 23.6, -1.4))
					strip_at = Vector3(25.4, 6.7, -0.85)
			elif n_frame == 10:
				main.board_ship()
			elif n_frame > 10:
				_watch()
				if out != "" and n_frame % every == 0 and rel().x > (1.5 if part == "mule" else 24.6):
					grab()
				if main.aboard_parked and not main.auto_busy() or t > 20.0:
					ok(main.aboard_parked and seen.get("act:seat:sit_down", "") == "sit_down", "sits down (%.1f s) %s" % [t, seen])
					ok(jump < 0.2, "no jump into the chair (%.3f m a frame)" % jump)
					done = true
		"crew":
			# sent to the other storey from beside a ladder: they take it, as he does
			var ps: ShipPosts = main.play.crew.posts
			var l2 := lad(s[2])
			var up2: bool = s[3]
			if n_frame == 1:
				_begin()
				n_frame = 1
				var r := LadderRide.new(l2, up2)
				if not ps.who.has(s[1]):
					ps._enter(s[1], "main", Vector2(0, 0))
				var b: Dictionary = ps.who[s[1]]
				for k in ["sit", "seat", "ride", "ex", "with"]:
					b.erase(k)
				b["lv"] = "main" if up2 else "up"
				b["p"] = Vector2(r.start.x, r.start.z)
				b["legs"] = []
				b["tolv"] = ""
				b["t"] = 99.0
				b["ex"] = ["up" if up2 else "main", r.end.x, r.end.z, Vector2(1, 0), "stand", "waiting"]
				put("main" if up2 else "up", dk().nearest("main" if up2 else "up", r.start.x - 1.0, r.start.z + 1.2, 3.0))
				strip_at = Vector3(l2["x"], (float(l2["y0"]) + float(l2["y1"])) * 0.5 + 0.9, l2["z0"])
			else:
				var c: Dictionary = main.play.crew.home[s[1]]
				if c["cs"].cave_move != "":
					seen[c["cs"].cave_move] = c["cs"].move
				if out != "" and n_frame % every == 0:
					grab()
				if n_frame == 90:                    # he follows their way by eye: the other storey opens up
					dk().level = "up" if up2 else "main"
				if bool(ps.who[s[1]]["there"]) or t > 15.0:
					ok(seen.values().has("ladder") and seen.values().has("ladder_side") and seen.values().has("ladder_on") and ps.who[s[1]]["lv"] == ("up" if up2 else "main") and c["cs"].cave_move == "", "%s takes the %s ladder %s (%.1f s) %s" % [s[1], s[2], "up" if up2 else "down", t, seen])
					save("crew_%s_%s" % [s[1], s[2]])
					done = true
		"crew_sit":
			var ps2: ShipPosts = main.play.crew.posts
			var c2: Dictionary = main.play.crew.home[s[1]]
			if n_frame == 1:
				_begin()
				n_frame = 1
				var b2: Dictionary = ps2.who[s[1]]
				b2.erase("ex")
				b2["i"] = 2
				b2["lv"] = "up"
				b2["p"] = dk().nearest("up", -5.6, 1.6)
				b2["t"] = 4.0
				put("up", dk().nearest("up", -4.6, 0.9))
				strip_at = Vector3(-5.6, 6.7, 2.4)
			else:
				if c2["cs"].cave_move != "":
					seen[c2["cs"].cave_move] = c2["cs"].move
				if out != "" and n_frame % every == 0:
					grab()
				if seen.size() == 2 and not s.has("up"):
					s.append("up")
					ok(seen.values().has("sit_down") and seen.values().has("seated"), "%s sits down at the table %s" % [s[1], seen])
				if s.size() > 2 and c2["cs"].cave_move == "" or t > 20.0:
					ok(s.size() > 2 and t < 20.0, "%s gets up again (%.1f s)" % [s[1], t])
					save("crew_sit")
					done = true
		"hold":
			_watch()
			if out != "" and n_frame % (every * 2) == 0:
				grab()
			if n_frame == 1:
				t = 0.0
				seen = {}
			if t > float(s[1]):
				ok(main.cs.visible and seen.get("act:seat:seated", "") == "seated", "sits there in sight %s" % seen)
				done = true
		"up":
			if n_frame == 1:
				_begin()
				n_frame = 1
				main.stand_up()
			_watch()
			if out != "" and n_frame % every == 0:
				grab()
			if not main.auto_busy() or t > 10.0:
				ok(seen.has("act:seat:sit_down") and main.captain.visible and (part == "mule" or dk().room("up", rel().x, rel().z) > 0) and main.cs.cave_move == "", "gets up (%.1f s, %s)" % [t, rel()])
				ok(jump < 0.12, "no jump out of it (%.3f m a frame)" % jump)
				save("mule" if part == "mule" else "seat")
				done = true
	if done:
		plan.pop_front()
		n_frame = 0
	return false
