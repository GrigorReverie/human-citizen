extends SceneTree
## The packed hazmat suit (Grigor 12-24 05:31Z) + suits go on in steps, his and the crew's (no snapping).
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_hazmat_test.gd
var main
var f := 0
var t0 := 39
var stage := "start"
var fails := 0
var looks := []

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "time_run": "0", "t": "11", "move": "tap", "at": "-60,40"})
	root.add_child(main)

func _go(s: String) -> void:
	stage = s
	t0 = f

func _rook() -> String:
	var cs = main.play.crew.members().get("Rook", {}).get("cs")
	return String(cs.get_meta("outfit")) if cs != null and cs.has_meta("outfit") else ""

func kit():
	return main.play.kit

func _process(_d) -> bool:
	f += 1
	if f < 40:
		return false
	var el := f - t0
	var ro := _rook()
	if ro != "" and not looks.has("R:" + ro):
		looks.append("R:" + ro)          # (12-26: the crew now dress with him, from the moment he does)
	match stage:
		"start":
			ok(kit().pack.count("hazpack") == 1, "he carries a packed hazmat suit from the start")
			var w := ValleyMap.WRECK + Vector2(-40, 20)
			main.captain.position = Vector3(w.x, main.ground.height_at(w.x, w.y), w.y)
			main.rig.snap()
			main.play.press("crew_all:follow")
			_go("near")
		"near":
			if el == 10:
				var ids: Array = main.ui_actions().map(func(a): return String(a["id"]))
				ok(ids.has("p:haz"), "by the wreck: HAZMAT ON (%s)" % str(ids))
				main.ui_press("p:haz")
				ok(main.auto_busy(), "it takes a moment")
			if main.cs.outfit != "" and not looks.has(main.cs.outfit):
				looks.append(main.cs.outfit)
			if el == 100:
				ok(kit().haz_wearing() and kit().gear.sealed(), "sealed in the hazmat suit")
				ok(looks.size() >= 2 and looks[0].ends_with("_helm"), "it went on in steps (%s)" % str(looks))
				ok(kit().pack.count("hazpack") == 0, "out of the pack")
				var ids2: Array = main.hud.holds._fan_for("items").map(func(x): return String(x[1]))
				ok(ids2.has("SUIT OFF"), "ITEMS offers SUIT OFF (%s)" % str(ids2))
				_go("crew")
		"crew":
			# walk them to the wreck: their suits go on in steps too
			if el == 1:
				var w := ValleyMap.WRECK + Vector2(-20, 10)
				main.captain.position = Vector3(w.x, main.ground.height_at(w.x, w.y), w.y)
				var cr = main.play.crew
				for n in cr.members():
					var nd: Node3D = cr.node_of(n)
					nd.global_position = main.captain.global_position + Vector3(1.5, 0, 1.5)
			if el == 15:
				ok(main.play.roles.task.get("Rook", {}).get("kind", "") == "dress", "Rook stops to dress (%s)" % str(main.play.roles.task.get("Rook", {})))
			var cs = main.play.crew.members().get("Rook", {}).get("cs")
			if cs != null and cs.has_meta("outfit"):
				var o := String(cs.get_meta("outfit"))
				if not looks.has("R:" + o):
					looks.append("R:" + o)
			if el == 120:
				ok(looks.has("R:hazmat_helm") and looks.has("R:hazmat_top") and looks.has("R:hazmat"), "Rook: hood, torso, then the whole suit (%s)" % str(looks))
				_go("away")
		"away":
			# Grigor NOTE 12-26 04:57Z: the team keeps his suit on, away from the wreck too, until he changes back
			if el == 1:
				var a := Vector2(-60, 40)
				main.captain.position = Vector3(a.x, main.ground.height_at(a.x, a.y), a.y)
				var cr2 = main.play.crew
				for n in cr2.members():
					cr2.node_of(n).global_position = main.captain.global_position + Vector3(1.5, 0, 1.5)
				main.rig.snap()
			if el == 90:
				ok(_rook() == "hazmat" and main.play.roles.outfit_of("Rook") == "hazmat", "away from the wreck, Rook keeps the suit he picked (%s)" % _rook())
				main.play.press("haz")
				_go("off")
		"off":
			if el == 120:
				ok(not kit().haz_wearing() and kit().pack.count("hazpack") == 1, "packed away again")
				ok(String(kit().gear.worn.get("top", "")) == "cl_top", "his jacket is back on")
			if el == 200:
				ok(main.play.roles.outfit_of("Rook") == "clothes" and _rook() == "clothes", "he's back in his clothes: so is the team (%s)" % _rook())
				_go("end")
		"end":
			print("DONE fails=%d" % fails)
			quit(1 if fails > 0 else 0)
	return false
