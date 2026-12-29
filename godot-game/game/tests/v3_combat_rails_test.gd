extends SceneTree
## Combat tidy, layout A "Rails" (Grigor 12-26 picked A on the mock-up): in a fight the thumb has TAKE COVER only
## (hold = RELOAD), the tactics live in SQUAD's hold (FALL BACK / TAKE COVER / ATTACK / FLANK / SUPPRESS), the bar has
## no ORDERS, and Command puts faces down the left edge, the squad's settings as icons down the right edge, ORDERS and
## DONE under the thumb, with nothing overlapping.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_combat_rails_test.gd -- shots=/tmp/rails
var main
var cb
var f := 0
var fails := 0
var shots := ""

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _initialize():
	var dpr := "1"
	for a in OS.get_cmdline_user_args():
		var kv = a.split("=", true, 1)
		if kv.size() == 2 and kv[0] == "shots":
			shots = kv[1]
		if kv.size() == 2 and kv[0] == "dpr":
			dpr = kv[1]
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "new": "1", "time_run": "0", "t": "14", "at": "1172,-146", "move": "stick", "dpr": dpr})
	root.add_child(main)

func p2(n) -> Vector2:
	return Vector2(n.global_position.x, n.global_position.z)

func _place(nm: String, q: Vector2) -> void:
	var c: Dictionary = main.play.crew.members()[nm]
	c["node"].visible = true
	c["state"] = "order"
	c["node"].global_position = Vector3(q.x, main.ground.height_at(q.x, q.y), q.y)
	main.play.crew.orders[nm] = "follow"

func _shot(n: String) -> void:
	if shots != "":
		root.get_viewport().get_texture().get_image().save_png(shots + "_" + n + ".png")

func _overlaps(rs: Array) -> int:
	var n := 0
	for i in rs.size():
		for j in range(i + 1, rs.size()):
			if (rs[i] as Rect2).intersects(rs[j]):
				n += 1
	return n

func _process(_d) -> bool:
	f += 1
	if f == 20:
		cb = main.play.combat
	if f == 40:
		var k := 0
		for nm in ["Rook", "Kaia", "Mira", "Odile", "Sefu"]:
			_place(nm, p2(main.captain) + Vector2(-2.0 - k % 2, -4.0 + k * 1.9))
			k += 1
		main.play.press("status:combat")
		cb.fought = true
		for r in cb.raiders:
			r["state"] = "alert"
			r["last"] = main.captain.global_position
	if f > 40:
		main.play.body.hp = 1.0
		cb.crew_hits.clear()
		cb.crew_down.clear()
	if f == 75:
		var acts: Array = main.ui_actions()
		ok(cb.in_fight(), "a fight is on")
		ok(acts.size() == 1 and String(acts[0]["id"]) == "p:cover_me", "the thumb has TAKE COVER only (%s)" % [acts.map(func(a): return a["id"])])
		var hud = main.hud
		var bar_ids: Array = hud.foot.BAR.map(func(b): return b[0]) if hud.foot != null else []
		ok(not ("orders" in bar_ids), "no ORDERS in the bottom bar")
		ok(hud.squad.moment() == "fight", "SQUAD's hold is the fight set")
		var ids: Array = hud.squad.SHOUT_SETS["fight"].map(func(s): return s[0])
		ok(ids == ["fallback", "cover", "target", "flank", "suppress"], "fight shouts: FALL BACK, TAKE COVER, ATTACK, FLANK, SUPPRESS")
		_shot("1_live")
		hud.squad.shout_open()
	if f == 80:
		var hud = main.hud
		var rs := []
		for i in hud.squad.SHOUTS.size():
			var w := V3Style.caps_width(String(hud.squad.SHOUTS[i][1]), 8, 700) + V3Style.pt(24)
			rs.append(Rect2(hud.squad._shout_spots()[i] - Vector2(w * 0.5, V3Style.pt(14)), Vector2(w, V3Style.pt(28))))
		ok(_overlaps(rs) == 0, "five shouts, none on top of another")
		_shot("2_shouts")
		hud.squad.shout_release(hud.squad._shout_spots()[3])
		ok(cb.tactic == "flank", "letting go on FLANK sets the flank tactic (%s)" % cb.tactic)
	if f == 90:
		cb.mag = 5
		var acts: Array = main.hud.holds._acts_here()
		ok(not acts.is_empty() and String(acts[0]["id"]) == "p:reload", "holding TAKE COVER offers RELOAD first")
		var spare: int = main.play.kit.pack.count("ammo")
		main.ui_press("p:reload")
		ok(cb._reload > 0.0 and main.play.kit.pack.count("ammo") == spare - 1, "RELOAD by hand takes a magazine")
		main.hud.squad.set_cmd(true)
	if f == 100:
		var sq = main.hud.squad
		var vs: Vector2 = main.hud.vsize()
		var rs := []
		for c in sq.cards:
			rs.append(c[1])
		for ch in sq.chips:
			rs.append(ch[2])
		rs.append(sq.title_r)
		ok(_overlaps(rs) == 0, "Command: nothing overlaps (%d rects)" % rs.size())
		var left := true
		for c in sq.cards:
			left = left and (c[1] as Rect2).end.x < vs.x * 0.25
		ok(left and sq.cards.size() == 6, "faces down the left edge (ALL + 5)")
		var right := true
		for ch in sq.chips:
			if ch[0] in ["stance", "fire", "form"]:
				right = right and (ch[2] as Rect2).position.x > vs.x * 0.75
		ok(right, "stance, fire and formation down the right edge")
		var done: Rect2 = sq.chips.filter(func(ch): return ch[0] == "back")[0][2]
		ok(done.position.y > vs.y * 0.8 and done.position.x > vs.x * 0.6, "DONE under the right thumb")
		ok(sq.chips.any(func(ch): return ch[0] == "orders"), "ORDERS beside it")
		_shot("3_command")
		sq.ui_press("chip:form")
	if f == 106:
		var sq = main.hud.squad
		ok(not sq.menu.is_empty() and (sq.menu["opts"] as Array).size() == 4, "formation opens its four shapes")
		var r0: Rect2 = sq.menu["rects"][0]
		ok(r0.end.x < (sq.menu["from"] as Rect2).position.x, "the list opens to the left of the rail")
		_shot("4_form")
		sq.ui_press("opt:2")
		ok(String(main.play.crew.form) == "wedge", "picked WEDGE (%s)" % main.play.crew.form)
		sq.ui_press("chip:orders")
	if f == 112:
		var sq = main.hud.squad
		ok(not sq.menu.is_empty() and (sq.menu["opts"] as Array).size() == 5, "ORDERS lists the five fight shouts")
		var rs := (sq.menu["rects"] as Array).duplicate()
		ok(rs.all(func(r): return r.position.y > main.hud.safe_top), "the list fits on screen")
		_shot("5_orders")
		sq.ui_press("opt:4")
		ok(cb.tactic == "suppress", "SUPPRESS from ORDERS (%s)" % cb.tactic)
		sq.ui_press("card:Rook")
	if f == 118:
		_shot("6_one")
		main.hud.squad.set_cmd(false)
		print("RESULT: %d failed" % fails)
		quit(1 if fails > 0 else 0)
	return false
