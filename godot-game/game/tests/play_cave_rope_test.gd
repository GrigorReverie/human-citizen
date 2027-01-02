extends SceneTree
## "The climbing down and up didn't happen at the rope. Setting up the rope too. He should walk to where the action is
## to be taken." (Grigor 12-30, game note at the pit). Presses the rings from 2 m off and watches where he is.
## godot --headless --fixed-fps 30 --path . -s res://tests/play_cave_rope_test.gd [xvfb and -- out=/tmp/r for stills]
var main
var cv
var dp
var f := 0
var t0 := 0
var stage := 0
var fails := 0
var out := ""
var m := {}

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _initialize():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
			DirAccess.make_dir_recursive_absolute(out)
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "time_run": "0", "t": "14", "nodepth": "1"})
	root.add_child(main)

func _put(p: Vector2) -> void:
	main.scatter.below = main.scatter.over_cave(p.x, p.y)
	main.captain.position = cv._y(p)

func _snap(n: String) -> void:
	if out != "":
		root.get_texture().get_image().save_png("%s/%s.png" % [out, n])

func _next() -> void:
	stage += 1
	t0 = f

func _process(_d) -> bool:
	f += 1
	var k := f - t0
	if f < 20:
		return false
	cv = main.play.cave
	dp = cv.deep
	var c: Vector2 = cv._cap()
	var pc := V3Cave.pt(cv.pit()[0], cv.pit()[1])
	var y: float = main.captain.position.y
	match stage:
		0:
			_put(V3Cave.pt(-10.0, 28.2))
			V3Cave.coil_rope(main.play.kit.pack)
			_next()
		1:
			if k == 40:
				ok(c.distance_to(cv.pit_lip()) > 1.5, "he stands %.1f m from the rope's place" % c.distance_to(cv.pit_lip()))
				main.play.press("cave_rig")
				ok(cv.doing == "" and main.auto_busy(), "RIG ROPE: he walks over first")
				m["far"] = 0.0
			if k > 40 and cv.doing == "rig":
				ok(c.distance_to(cv.pit_lip()) < 0.45, "and ties it at the lip (%.2f m)" % c.distance_to(cv.pit_lip()))
				_next()
		2:
			if k == 30:
				_snap("1_rig")
			if cv.rigged:
				ok(cv._rope_node.material_override == RopeLine.material("climbing"), "the pit's rope is lit by what reaches it (RopeLine), no colour of its own in the dark")
				_put(V3Cave.pt(-15.6, 30.4) if main.scatter.over_cave(V3Cave.pt(-15.6, 30.4).x, V3Cave.pt(-15.6, 30.4).y) else V3Cave.pt(-13.6, 29.0))
				_next()
		3:
			if k == 10:
				m["at"] = c.distance_to(cv.pit_lip())
				main.play.press("cave_climb")
				m["low"] = 1e9
				m["y0"] = y
				m["in"] = 0.0
				m["cut"] = 1e9
			if k > 10 and cv.doing == "":
				m["cut"] = minf(m["cut"], c.distance_to(pc))
			if cv.doing == "climb":
				m["low"] = minf(m["low"], y)
				if y < m["y0"] - 1.0:
					m["in"] = maxf(m["in"], c.distance_to(pc))
				m["n"] = int(m.get("n", 0)) + 1
				if m["n"] in [12, 30, 50, 70]:
					_snap("2_climb_%d" % m["n"])
			if int(m.get("n", 0)) > 0 and cv.doing == "" and not main.auto_busy():
				ok(m["at"] > 0.5 and m["cut"] > cv.pit()[2], "CLIMB DOWN from %.1f m off: round the pit to the rope (nearest %.1f m)" % [m["at"], m["cut"]])
				ok(m["y0"] - m["low"] > 3.0, "he goes down %.1f m" % (m["y0"] - m["low"]))
				ok(m["in"] < cv.pit()[2], "inside the pit, at the rope (%.1f m from its middle)" % m["in"])
				ok(c.distance_to(cv.pit_lip()) < 0.3 and absf(y - m["y0"]) < 0.2 and cv.climbed, "and is back at the lip")
				_put(dp.top_spot() + (dp.drop_info()["up"] as Vector2) * 1.0 + (dp.drop_info()["up"] as Vector2).orthogonal() * 0.9)
				main.play.press("lamp_set")
				_next()
		4:
			if k == 10:
				V3Cave.coil_rope(main.play.kit.pack)
				ok(c.distance_to(dp.top_spot()) > 1.0, "%.1f m from the stake" % c.distance_to(dp.top_spot()))
				main.play.press("cave_tie")
				ok(not dp.rope_drop and main.auto_busy(), "TIE ROPE: he walks to it first")
			if dp.rope_drop and not m.has("tied"):
				m["tied"] = k
				ok(c.distance_to(dp.top_spot()) < 0.45, "and ties it at the stake")
			if m.has("tied") and k == m["tied"] + 20:
				_snap("3_tie")
				ok(dp._rope_node.material_override == RopeLine.material("climbing"), "the ledge's rope too")
			if m.has("tied") and k == m["tied"] + 80:
				ok(not dp.on_rope and not str(main.cs.cave_move).begins_with("ladder"), "standing by his rope he just stands")
				_put(dp.top_spot() + (dp.drop_info()["up"] as Vector2).orthogonal() * 1.1 + (dp.drop_info()["up"] as Vector2) * 0.5)
				_next()
		5:
			if k == 10:
				main.play.press("cave_rope_go")
				m["off"] = 0.0
				m["top"] = y
				m["n"] = 0
			if k > 10 and dp.climbing:
				m["n"] += 1
				var hang: Vector2 = dp.drop_info()["mid"] - dp.drop_info()["up"] * 0.5
				if y < m["top"] - 0.8 and y > m["top"] - 3.4:
					m["off"] = maxf(m["off"], c.distance_to(hang))
				if m["n"] in [20, 70, 110]:
					_snap("4_ledge_%d" % m["n"])
			if k > 12 and not main.auto_busy():
				ok(m["n"] > 60 and m["off"] < 0.25, "down the ledge on the rope itself (never %.2f m off it)" % m["off"])
				ok(m["top"] - y > 3.5, "%.1f m down, on the hall's floor" % (m["top"] - y))
				main.play.press("cave_rope_go")
				main.auto_finish()
				ok(dp.up_there(), "and up again")
				print("DONE fails=%d" % fails)
				quit(fails)
				return true
	if k > 900:
		print("FAIL stuck in stage %d at %s" % [stage, c])
		print("DONE fails=%d" % (fails + 1))
		quit(1)
		return true
	return false
