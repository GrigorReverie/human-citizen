extends SceneTree
## Crouched, three paces (Grigor NOTE 12-30): how far the thumb is dragged picks the slow crouch, the faster one or up and
## running, and slowing or letting go puts him back down; squad, raiders and townsfolk by the same rule.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_low_test.gd [-- shots=/tmp/mv/low]
var main
var play
var f := 0
var fails := 0
var stage := 0
var t0 := 0
var seen := {}
var sp := {}                       # crew name -> {move: true}
var from := Vector3.ZERO
var dir := Vector2(1, 0)
var shots := ""
var kept := {}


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
	var o := {"save": "0", "new": "1", "time_run": "0", "t": "14", "at": "-90,70"}
	if shots != "":
		o["zoom"] = "11"
		o["hud"] = "0"
	main.set_meta("opts", o)
	root.add_child(main)


func go(k: float) -> void:
	main._stick_id = 99
	var cb: Basis = main.rig.camera.global_basis
	var r := Vector2(cb.x.x, cb.x.z).normalized()
	var u := Vector2(-cb.z.x, -cb.z.z).normalized()
	main._stick = Vector2(dir.dot(r), dir.dot(u)).normalized() * k


func next() -> void:
	stage += 1
	t0 = f
	seen = {}
	sp = {}
	from = main.captain.position
	print("-- ", stage)


func pic(n: String) -> void:
	if shots != "" and not kept.has(n):
		kept[n] = true
		root.get_texture().get_image().save_png(shots + "/" + n + ".png")


func speed() -> float:
	return from.distance_to(main.captain.position) / maxf(float(f - t0) / 30.0, 0.01)


func _process(_d) -> bool:
	f += 1
	# (needs --fixed-fps; pictures are only drawn round the frames that are saved)
	if shots != "":
		RenderingServer.render_loop_enabled = f < 45 or stage == 1 and f - t0 > 70 or stage == 2 and f - t0 > 100 or stage == 3 and f - t0 > 70 \
				or stage == 7 and f - t0 > 210 or stage == 12 and f - t0 > 30 or stage == 14 and f - t0 > 80 and f - t0 < 112
	if f < 40:
		return false
	var cs: CaptainSprite = main.cs
	var t := f - t0
	if stage > 0:
		seen[cs._once if cs._once != "" else cs.move] = true
		for n in ["Rook", "Kaia", "Sefu", "Odile", "Mira"]:
			if not sp.has(n):
				sp[n] = {}
			var c: CaptainSprite = play.crew.members()[n]["cs"]
			sp[n][c._once if c._once != "" else c.move] = true
	match stage:
		0:
			play = main.play
			main.stance_pick = 1
			dir = Vector2(1, 0.15)
			if shots != "":                       # across the picture, so the poses show
				var cx: Vector3 = main.rig.camera.global_basis.x
				dir = Vector2(cx.x, cx.z).normalized()
			var k := 0
			for n in ["Rook", "Kaia", "Sefu", "Odile", "Mira"]:
				var nd: Node3D = play.crew.node_of(n)
				var q: Vector3 = main.captain.position + (Vector3(-1.5 - 0.9 * k, 0, -1.4 if k % 2 == 0 else 1.4) if shots == "" else Vector3(-dir.x, 0, -dir.y) * (1.6 + 1.1 * k))
				nd.global_position = Vector3(q.x, main.ground.height_at(q.x, q.z), q.z)
				nd.visible = true
				play.crew.members()[n]["state"] = "order"
				play.crew.orders[n] = "follow"
				k += 1
			next()
		1:
			go(0.4)
			if t == 100:
				pic("slow")
				ok(cs.move == "crouch" and speed() < 1.1 and play.stance() == 1, "a little: the slow crouch (%s, %.2f m/s)" % [cs.move, speed()])
				next()
		2:
			go(0.75)
			if t == 130:
				pic("fast")
				ok(cs.move == "lowrun" and speed() > 1.7 and speed() < 2.4 and play.stance() == 1, "further: the faster crouch, still low (%s, %.2f m/s)" % [cs.move, speed()])
				ok(not seen.has("run") and not seen.has("walk"), "never up on his feet for it %s" % [seen.keys()])
				var low := 0
				for n in sp:
					if sp[n].has("lowrun"):
						low += 1
				ok(low >= 4, "the squad goes bent low with him (%d of 5) %s" % [low, sp])
				next()
		3:
			go(1.0)
			if t == 100:
				pic("run")
				ok(cs.move == "run" and speed() > 3.4 and play.stance() == 0, "right out: up and running (%s, %.2f m/s)" % [cs.move, speed()])
				var up := 0
				for n in sp:
					if sp[n].has("run"):
						up += 1
				ok(up >= 4, "and so do they (%d of 5) %s" % [up, sp])
				next()
		4:
			go(0.86)
			if t == 20:
				ok(main.low_up and cs.move == "run", "a small ease of the thumb doesn't drop him")
				next()
		5:
			go(0.6)
			if t == 30:
				ok(cs.move == "lowrun" and play.stance() == 1, "slowing down: back in the faster crouch (%s)" % cs.move)
				next()
		6:
			go(1.0)
			if t == 40:
				ok(cs.move == "run", "up again")
				main._stick = Vector2.ZERO
				next()
		7:
			main._stick = Vector2.ZERO
			if t == 235:
				pic("stopped")
			if t == 240:
				ok(seen.has("kneelin") and cs.move == "kneel" and play.stance() == 1 and main.stance_pick == 1, "letting go: down in the crouch %s" % [seen.keys()])
				var kn := 0
				for n in sp:
					kn += 1 if play.crew.members()[n]["cs"].move == "kneel" else 0
				ok(kn >= 4, "and the squad with him (%d of 5) %s" % [kn, ["Rook", "Kaia", "Sefu", "Odile", "Mira"].map(func(n): return "%s %s %s %.2f" % [n, play.crew.members()[n]["cs"].move, play.crew.act.get(n, ""), play.crew._mv.get(n, 0.0)])])
				next()
		8:
			go(1.0 if t < 3 else 0.7)
			if t == 20:
				ok(not seen.has("run"), "a flick past the edge doesn't stand him up")
				play.body.injury = &"leg"
				next()
		9:
			go(1.0)
			if t == 30:
				ok(not main.low_up and cs.move != "run", "a bad ankle: he can't get up and run")
				play.body.injury = &""
				main.stance_pick = 0
				main._stick = Vector2.ZERO
				play.press("status:sneak")
				next()
		10:
			go(0.75)
			if t == 40:
				ok(cs.move == "lowrun", "SNEAK goes by the same drag (%s)" % cs.move)
				next()
		11:
			go(1.0)
			if t == 40:
				ok(cs.move == "run" and play.stance() == 0, "SNEAK, right out: up and running")
				play.press("status:combat")
				main.stance_pick = 1
				next()
		12:
			go(0.75)
			if t == 60:
				pic("gun")
				ok(cs.move in ["g_lowrun", "lowrun"], "weapon in hand: the faster crouch too (%s, %s)" % [cs.move, cs._name_of(cs.move)])
				play.press("status:relaxed")
				main.stance_pick = 0
				next()
		13:
			go(0.7)
			if t == 40:
				ok(cs.move in ["walk", "sand"] and not main.low_up, "standing: he walks as before (%s)" % cs.move)
				main._stick = Vector2.ZERO
				# a raider's sprite by the plain rule, and the townsfolk's shots
				var b := CaptainSprite.new()
				b.camera = main.rig.camera
				main.captain.get_parent().add_child(b)
				var got := []
				for v in [0.9, 2.2, 4.3, 2.6, 2.2, 0.0]:
					for k in 3:
						b.drive(0.033, v, 1)
					got.append(b._once if b._once != "" else b.move)
				ok(got.slice(0, 5) == ["crouch", "lowrun", "run", "run", "lowrun"] and got[5] in ["kneelin", "kneel"], "anyone who crouches: %s" % [got])
				b.queue_free()
				main.captain.position = Vector3(104, main.ground.height_at(104, -20), -20)
				next()
		14:
			var folk = main.folk if main.get("folk") != null else null
			if folk == null:
				print("no townsfolk node found")
				return _end()
			if t == 60:
				var p: Vector3 = main.captain.position
				for x in folk.folk:
					if not x.has("bld") and not x.has("extra"):
						seen["who"] = x
				play.combat._shot(p + Vector3(0, 1, 0), main.captain, false, true)
			if t > 60 and t % 3 == 0:
				var n := 0
				for x in folk.folk:
					if float(x.get("duck", 0.0)) > 0.0 and x["node"].visible:
						n += 1
						seen["m_" + x["cs"].move] = true
				seen["n"] = maxi(int(seen.get("n", 0)), n)
			if t == 110:
				pic("town")
			if t == 330:
				ok(int(seen.get("n", 0)) >= 3, "shots in town: %d people duck" % int(seen.get("n", 0)))
				ok(seen.has("m_lowrun") or seen.has("m_run"), "and make for the doors %s" % [seen.keys().filter(func(k): return k.begins_with("m_"))])
				return _end()
	return f > 4000


func _end() -> bool:
	print("LOW TEST ", "ALL PASS" if fails == 0 else "%d FAILED" % fails)
	quit()
	return true
