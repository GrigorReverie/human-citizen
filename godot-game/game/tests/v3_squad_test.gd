extends SceneTree
## Squad control SOLO / SHOUT / COMMAND (Grigor 12-22): the SQUAD button (tap = Command, hold = shouts), Command's slow
## clock, cards, chips, orders by what is tapped (land, drag, hold ring, raider, cover, the rover), Solo aim.
## Real touches through the HUD.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_squad_test.gd [-- shot]
var main
var hud
var f := 0
var fails := 0
var mark := {}
var cr
var cb

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func win(p: Vector2) -> Vector2:
	return root.get_final_transform() * p

func touch(i: int, p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = win(p)
	e.pressed = down
	Input.parse_input_event(e)

func drag(i: int, p: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = win(p)
	Input.parse_input_event(e)

func tap(i: int, p: Vector2) -> void:
	touch(i, p, true)
	touch(i, p, false)

func snap(n: String) -> void:
	if OS.get_cmdline_user_args().has("shot"):
		root.get_texture().get_image().save_png("/tmp/squad_%s.png" % n)

func card(k: String) -> Vector2:
	for c in hud.squad.cards:
		if c[0] == k:
			return (c[1] as Rect2).get_center()
	return Vector2(-99, -99)

## tap a chip: its list stacks up above it; tap the choice whose value is v ("" = the first that isn't current)
func choose(i: int, k: String, v := "") -> void:
	hud._down(i, chip(k))
	hud._up(i, chip(k))
	var m: Dictionary = hud.squad.menu
	ok(not m.is_empty() and (m["rects"][0] as Rect2).position.y < chip(k).y, "%s chip: its choices open above it" % k.to_upper())
	if m.is_empty():
		return
	for j in (m["opts"] as Array).size():
		var o: Array = m["opts"][j]
		if (v == "" and not o[2]) or String(o[1]) == v:
			hud._down(i, (m["rects"][j] as Rect2).get_center())
			hud._up(i, (m["rects"][j] as Rect2).get_center())
			return

func chip(k: String) -> Vector2:
	for c in hud.squad.chips:
		if c[0] == k:
			return (c[2] as Rect2).get_center()
	return Vector2(-99, -99)

func sp(at: Vector3) -> Vector2:
	return main.rig.camera.unproject_position(at)

func cap_sp() -> Vector2:
	return sp(main.captain.global_position + Vector3(0, 0.9, 0))

func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "time_run": "0", "t": "11", "at": "-24,40", "move": "stick", "plan": "1"})
	root.add_child(main)

func _process(_d):
	f += 1
	if hud == null and main.get("hud"):
		hud = main.hud
	if hud == null or main.get("play") == null:
		return false
	cr = main.play.crew
	cb = main.play.combat
	var sq = hud.squad
	match f:
		30:
			ok(sq != null, "squad control ready")
			main.play.press("crew_all:come")
		200:
			ok(sq.btn_r > 0.0 and not sq.cmd, "Solo: the SQUAD button shows on the right edge")
			ok(sq.btn_c.x > hud.vsize().x * 0.7, "... right side (x %.0f)" % sq.btn_c.x)
			snap("solo")
			mark["goal"] = main.rig._goal
			tap(40, sq.btn_c)
		203:
			ok(sq.cmd, "tap SQUAD: Command")
			ok(is_equal_approx(Engine.time_scale, 0.25), "time runs at a quarter (%.2f)" % Engine.time_scale)
			mark["n"] = sq.team("*all").size()
			ok(cr.sel.is_empty() and mark["n"] >= 3, "opens with nobody picked (Grigor 12-24) (%d)" % cr.sel.size())
			sq.ui_press("card:*all")
			ok(sq.cards.size() == mark["n"] + 1 and sq.chips.size() == 6, "cards ALL + %d, chips STANCE FIRE FORM PLAN ORDERS DONE (rails 12-26)" % mark["n"])
			ok(hud._buttons.size() == 1, "the thumb buttons step aside (only the device button)")
		220:
			ok(main.rig._goal > float(mark["goal"]) * 1.2, "the view lifts (%.0f -> %.0f)" % [mark["goal"], main.rig._goal])
			snap("command")
			tap(41, card("Rook"))
		223:
			ok(cr.sel.size() == mark["n"] - 1 and not cr.sel.has("Rook"), "tap Rook's card: unpicked")
			tap(42, card("*all"))
		226:
			ok(cr.sel.size() == mark["n"], "ALL: everyone")
			tap(43, card("*all"))
		229:
			ok(cr.sel.is_empty(), "ALL again: nobody (%s)" % str(cr.sel.keys()))
			sq.ui_hold("card:*all")
			sq.ui_press("opt:1")
			ok(cr.sel.size() == sq.team("*A").size() and sq._all_label() == "TEAM A", "hold ALL, pick TEAM A (%s)" % str(cr.sel.keys()))
			sq.ui_hold("card:*all")
			sq.ui_press("opt:2")
			ok(sq._all_label() == "TEAM B", "hold again, pick TEAM B")
			tap(45, card("*all"))
		235:
			ok(cr.sel.size() == mark["n"], "ALL from a mix: everyone")
			mark["p1"] = cap_sp() + Vector2(V3Style.pt(-60), V3Style.pt(80))
			tap(46, mark["p1"])
		238:
			ok(String(cr.orders.get("Kaia", "")) == "goto", "tap the land: they go (%s)" % cr.orders.get("Kaia", ""))
			ok(cr.sel.is_empty(), "... and the pick is used up")
			tap(50, card("*all"))
			mark["p2"] = cap_sp() + Vector2(V3Style.pt(70), V3Style.pt(40))
			touch(47, mark["p2"], true)
		240:
			drag(47, mark["p2"] + Vector2(V3Style.pt(30), V3Style.pt(40)))
		242:
			drag(47, mark["p2"] + Vector2(V3Style.pt(60), V3Style.pt(110)))
		244:
			ok(not sq.staged.is_empty() and (sq.staged["face"] as Vector2).length() > 0.5, "drag on the land: spot + facing")
			mark["gap"] = sq.spacing()
			snap("drag")
			touch(47, mark["p2"] + Vector2(V3Style.pt(60), V3Style.pt(110)), false)
		246:
			ok(sq.staged.is_empty() and cr._face_to.has("Rook"), "let go: they go, facing the drag's way")
			var d := (cr._hold_at["Rook"] as Vector3).distance_to(cr._hold_at["Kaia"])
			ok(mark["gap"] > 1.3 and d > 1.0, "spread by the drag (%.1f m asked, Rook-Kaia %.1f m)" % [mark["gap"], d])
			ok(cr.sel.is_empty(), "... pick used up")
			cr.press("crew_pick:all")
			mark["p3"] = cap_sp() + Vector2(V3Style.pt(-40), V3Style.pt(-60))
			touch(48, mark["p3"], true)
		262:
			ok(hud.ring_open and hud.ring_items.size() == 8, "hold still on the land: the extras ring (%d)" % hud.ring_items.size())
			snap("ring")
			touch(48, mark["p3"], false)
		265:
			main.ui_press(String(hud.ring_items[1]["id"]))
			hud.close_ring()
			ok(String(cr._then.get("Mira", "")) == "guard", "Guard from the ring (%s)" % cr._then.get("Mira", ""))
			mark["fire"] = String(cb.crew_fire)
			choose(49, "fire")
		268:
			ok(String(cb.crew_fire) != mark["fire"], "FIRE chip: %s -> %s" % [mark["fire"], cb.crew_fire])
			mark["form"] = String(cr.form)
			choose(50, "form")
		271:
			ok(String(cr.form) != mark["form"], "FORM chip: %s -> %s" % [mark["form"], cr.form])
			cr.press("crew_pick:none")
			cr.press("crew_pick:Rook")
		273:
			snap("one")
			ok(sq.one_picked() == "Rook" and sq.detail_r.size.x > 0.0, "one face picked: the details strip shows")
			choose(51, "stance", "sneak")
		276:
			ok(String(cr.stance_of.get("Rook", "relaxed")) == "sneak", "STANCE chip: picked ones to sneak")
			mark["team"] = sq.fteam("Mira")
			touch(52, card("Mira"), true)
		296:
			touch(52, card("Mira"), false)
			var rids: Array = hud.ring_items.map(func(it): return String(it["id"]))
			ok(hud.ring_open and hud.ring_target == "sq:Mira" and rids.has("p:role_air"), "hold Mira's card: her own orders (%s)" % str(rids))
			hud.close_ring()
			cr.press("crew_pick:none")
			cr.press("crew_pick:Mira")
		299:
			ok(chip("team").x > 0.0, "one picked: a TEAM chip")
			choose(53, "team")
		302:
			ok(sq.fteam("Mira") != mark["team"], "TEAM chip: Mira to the other fire team (%s -> %s)" % [mark["team"], sq.fteam("Mira")])
			# the rover: Kaia alone, tap the Burro
			cr.press("crew_pick:none")
			cr.press("crew_pick:Kaia")
			var rv = main.rover
			tap(53, sp(rv.global_position + Vector3(0, 1.0, 0)))
		305:
			ok(String(main.rover.crew["Kaia"]["state"]) in ["walk", "in"], "Kaia picked + tap the Burro: she walks to it (%s)" % main.rover.crew["Kaia"]["state"])
			ok(String(main.rover.crew["Rook"]["state"]) != "walk", "... only her")
			tap(54, chip("back"))
		308:
			ok(not sq.cmd and is_equal_approx(Engine.time_scale, 1.0), "BACK: Solo, time normal")
			ok(cr.sel.is_empty(), "... nobody picked")
		530:
			ok(String(main.rover.crew["Kaia"]["state"]) == "in", "Kaia climbed in (%s)" % main.rover.crew["Kaia"]["state"])
			var open_seat: bool = not main.rover is OutriderRover      # (her cabin is closed: whoever is in is not seen)
			ok((main.rover.crew["Kaia"]["node"] as Node3D).visible == open_seat, "... and shows in her seat, if the rover has open seats")
			snap("rover")
			# SHOUT: hold SQUAD, slide onto HOLD HERE
			main.play.press("crew_all:follow")
			touch(55, sq.btn_c, true)
		545:
			ok(sq.shout, "hold SQUAD: the shouts fan out")
			drag(55, sq._shout_spots()[1])
		547:
			# by the rover the second shout is GUARD IT (shouts fit the moment, 12-23); out in the open it's WAIT HERE
			ok(sq.shout_pick == sq.SHOUTS[1][0] and sq.shout_pick in ["hold", "guard"], "slide onto the second shout (%s)" % sq.shout_pick)
			snap("shout")
			touch(55, sq._shout_spots()[1], false)
		549:
			ok(not sq.shout and String(cr.orders.get("Rook", "")) in ["hold", "goto", "station"], "let go: the squad stays / guards (%s)" % cr.orders.get("Rook", ""))
			# the fight
			main.play.press("crew_all:follow")
			var v: Dictionary = {}
			for r in cb.raiders:
				if r["id"] == "vess":
					v = r
			var vp: Vector3 = (v["node"] as Node3D).position
			var at := Vector2(vp.x, vp.z) + Vector2(-8, 3)
			main.captain.position = Vector3(at.x, main.ground.height_at(at.x, at.y), at.y)
			var i := 0
			for n in ["Rook", "Mira"]:
				var p := at + Vector2(-3, -2 + i * 2)
				cr.node_of(n).global_position = Vector3(p.x, main.ground.height_at(p.x, p.y), p.y)
				i += 1
			v["last"] = main.captain.position
			cb._alert(v)
		710:
			ok(cb.in_fight(), "in a fight")
			main.play.press("status:combat")
			tap(56, sq.btn_c)
		714:
			ok(sq.cmd, "Command in the fight")
		740:
			ok(sq.covers.size() > 0, "cover markers by the rocks (%d)" % sq.covers.size())
			snap("command_fight")
			var rk: Dictionary = cb._raider_by("ruk")      # the fight may have had him give up or off screen by now: stand him up in view
			rk["state"] = "alert"
			rk["hp"] = 3
			var vn: Node3D = rk["node"]
			var by: Vector3 = main.captain.position + Vector3(4.5, 0, -3.5)
			vn.position = Vector3(by.x, main.ground.height_at(by.x, by.z), by.z)
			tap(57, sp(vn.global_position + Vector3(0, 0.9, 0)))
		743:
			ok(cb.target_id == "ruk" and cb.tactic == "attack", "tap a raider: his aim locks, the squad attacks (%s, %s)" % [cb.target_id, cb.tactic])
			ok(cr.sel.is_empty(), "... and the pick is used up")
			cr.press("crew_pick:all")
			if not sq.covers.is_empty():
				tap(58, sp(sq.covers[0]))
		746:
			ok(String(cr._then.get("Rook", "")) == "cover" or String(cr._then.get("Mira", "")) == "cover", "tap a cover marker: they take cover there")
			tap(59, chip("back"))
		749:
			ok(not sq.cmd, "back to Solo")
			# Solo aim: the right thumb in Action
			mark["aim"] = Vector2(hud.vsize().x * 0.72, hud.vsize().y * 0.55)
			touch(60, mark["aim"], true)
		751:
			drag(60, mark["aim"] + Vector2(V3Style.pt(30), V3Style.pt(-40)))
		754:
			mark["half0"] = float(cb.aim_half)
		800:
			ok(hud.foot.aim_steady > 0.9 and float(cb.aim_half) < 6.0, "held steady: the cone tightens (%.1f -> %.1f deg)" % [mark["half0"], cb.aim_half])
			ok(float(cb.aim_k) > 1.2, "... and the shot is truer (x%.2f)" % cb.aim_k)
			snap("aim")
			touch(60, mark["aim"] + Vector2(V3Style.pt(30), V3Style.pt(-40)), false)
		803:
			ok(is_equal_approx(float(cb.aim_half), cb.CONE_HALF), "let go: the cone is back to normal")
			print("DONE fails=%d" % fails)
			quit(1 if fails > 0 else 0)
	return false
