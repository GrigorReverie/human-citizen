extends SceneTree
## The crew aboard the Brask (Grigor 12-31 NOTE: "ines speaks to me but she isn't inside the ship as a character. Develope and
## integrate those within too"): everyone he hasn't called has a place of their own in her rooms and is seen on the storey he
## is on; the one he calls comes along on foot, up the stairs and down the ramp behind him; sent back, they walk to it again.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s tests/v3_ship_posts_test.gd [-- shots=<folder>]
var main
var f := 0
var t0 := 0
var stage := "start"
var fails := 0
var shots := ""
var looks := [["up", 23.6, 0.2, "Ines", "flight"], ["main", 8.9, -1.2, "Tomas", "power"], ["main", -0.6, -1.0, "Sefu", "med"], ["main", 4.6, -0.8, "Rook", "shop"],
	["main", -9.0, -2.6, "Odile", "hold"], ["up", -0.4, -1.6, "Mira", "grow"], ["up", -8.8, -4.3, "Kaia", "survey"], ["up", 20.2, 2.4, "Ines", "flight2"], ["main", 12.2, -0.4, "Tomas", "life"],
	["main", 0.2, 3.2, "Sefu", "med2"], ["main", 4.9, 2.9, "Rook", "shop2"], ["main", -1.6, -3.4, "Odile", "store2"], ["up", -0.6, -6.0, "Mira", "survey2"], ["up", -5.4, -0.8, "Kaia", "galley2"]]
var k := 0
var was := Vector3.ZERO
var jump := 0.0

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			shots = a.substr(6)
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "time_run": "0", "folk": "0", "wx": "0", "fleet": "1", "squad": "pick", "steps": "1", "welcome": "0", "t": "10", "at": "-40,9"})
	root.add_child(main)

func go(s: String) -> void:
	stage = s
	t0 = f

func late(s: int, what: String) -> bool:
	if f - t0 > 30 * s:
		ok(false, what + " (%s)" % str(main.play.crew.posts.who.get("Kaia" if stage == "come" else "Tomas", {})))
		end()
		return true
	return false

func end() -> void:
	print("DONE fails=%d" % fails)
	quit(1 if fails > 0 else 0)

func node(n: String) -> Node3D:
	var cr = main.play.crew
	return cr.home_node(n) if cr.home.has(n) else cr.node_of(n)

func stand(lv: String, x: float, z: float) -> void:
	main._parked = true
	main.captain.position = main._ship_at + Vector3(x, 0, z)
	main.sk.decks.wake(lv, Vector2(main._ship_at.x + x, main._ship_at.z + z))

var hit := 0
func hits(n: String) -> void:
	if main.play.crew.posts.has(n) and main.rover.blocks(node(n).global_position):
		hit += 1

func far(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func walk(lv: String, x: float, z: float) -> void:
	var c: Vector3 = main.captain.position - main._ship_at
	main.walk_steps(main.sk.decks.route(main.sk.decks.level, Vector2(c.x, c.z), lv, Vector2(x, z), 3.0), "Test")

func _process(_d: float) -> bool:
	f += 1
	if f < 60:
		if f == 2:                       # (all seven aboard here; who is out round the Mule: v3_ship_yard_test)
			main.play.crew.yard.outside = []
			main.play.crew.yard.st.clear()
		return false
	if main.play.crew.posts.who.has("Ines") and f == 60 * 30:
		main.play.crew.posts.who["Ines"].merge({"i": 0, "t": 9999.0}, true)
	var cr = main.play.crew
	var po = cr.posts
	if stage in ["follow", "out", "back"]:
		var p: Vector3 = node("Tomas").global_position
		if was != Vector3.ZERO:
			if p.distance_to(was) > 0.6:
				print("jump in %s from %s to %s, level '%s'" % [stage, was - main._ship_at, p - main._ship_at, main.sk.decks.level])
			jump = maxf(jump, p.distance_to(was))
		was = p
	match stage:
		"start":
			ok(main.sk.id == "brask" and po.on(), "the Brask is the ship in use and has places for her crew")
			ok(po.who.size() == 7 and cr.home.size() == 7, "all seven have a place (%d)" % po.who.size())
			ok(cr.home.values().all(func(c): return not c["node"].visible), "from outside nobody shows through her hull")
			var bad := []
			for r in main.sk.posts:
				for e in main.sk.posts[r]:
					if not String(e[4]).begins_with("sit") and main.sk.decks.room(e[0], e[1], e[2]) <= 0:
						bad.append([r, e[1], e[2]])
					var lv0: String = main.sk.posts[r][0][0]
					if po._way(lv0, Vector2(main.sk.posts[r][0][1], main.sk.posts[r][0][2]), "main", Vector2(-12, 0)).is_empty():
						bad.append([r, "no way out"])
			ok(bad.is_empty(), "every place is on open floor with a way to the ramp %s" % str(bad))
			go("looks")
		"looks":
			var l: Array = looks[k]
			if f - t0 == 1:
				po.who[l[3]]["i"] = 0 if k < 7 else 1
				po.who[l[3]]["t"] = 999.0
				var e: Array = po.places(l[3])[po.who[l[3]]["i"]]
				po._enter(l[3], e[0], Vector2(e[1], e[2]))
				po.who[l[3]]["i"] = 0 if k < 7 else 1
				po.who[l[3]]["t"] = 999.0
				stand(l[0], l[1], l[2])
			if f - t0 == 70 and shots != "":
				RenderingServer.render_loop_enabled = true
			if f - t0 == 80:
				var nd := node(l[3])
				ok(nd.visible and far(nd.global_position, main.captain.position) < 6.5 and absf(nd.global_position.y - main.captain.position.y) < 1.0, "%s is seen %s" % [l[3], po.doing(l[3])])
				if k == 0:
					ok(not node("Tomas").visible and not node("Sefu").visible, "those on the deck below are not")
				if shots != "":
					main.get_viewport().get_texture().get_image().save_png("%s/posts_%s.png" % [shots, l[4]])
				if k == 1:
					ok(cr.markers().any(func(m): return m["key"] == "crew_Tomas" and m["items"][0][0] == "TALK" and m["items"][-1][0] == "COME WITH ME"), "his mark offers TALK and COME WITH ME")
				k += 1
				go("looks" if k < looks.size() else "call")
		"call":
			if f - t0 == 2:
				po.who["Tomas"]["i"] = 0
				po.who["Tomas"]["t"] = 999.0
				stand("main", 2.0, -2.3)
			if f - t0 == 30 * 12:
				ok(po.who["Tomas"]["legs"].is_empty(), "Tomas is back in the power room")
				cr.press("crew:follow:Tomas")
				ok(cr.members().has("Tomas") and not cr.home.has("Tomas"), "called: he is in the squad")
				was = Vector3.ZERO
				walk("up", -4.0, -2.9)
				go("follow")
		"follow":
			if f - t0 > 60 and not main.auto_busy() and far(node("Tomas").global_position, main.captain.position) < 3.0 and absf(node("Tomas").global_position.y - main.captain.position.y) < 0.4:
				ok(node("Tomas").visible, "he came along up the stairs (%.0f s)" % ((f - t0) / 30.0))
				if shots != "":
					main.get_viewport().get_texture().get_image().save_png("%s/posts_follow.png" % shots)
				var st: Array = main.sk.decks.route("up", Vector2(main.captain.position.x - main._ship_at.x, main.captain.position.z - main._ship_at.z), "main", Vector2(-21, 0.5), 3.0)
				st.append({"k": "walk", "to": main._ship_at + Vector3(-36, 0, 2.0), "spd": 3.0, "max": 25.0})
				main.walk_steps(st, "Test")
				go("out")
			else:
				late(60, "Tomas follows him upstairs")
		"out":
			if f - t0 > 60 and not main.auto_busy() and not po.has("Tomas"):
				ok(node("Tomas").visible and node("Tomas").global_position.y < main._ship_at.y + 1.0, "down the ramp behind him (%.0f s)" % ((f - t0) / 30.0))
				cr.press("crew:ship:Tomas")
				go("back")
			else:
				late(60, "Tomas comes out of the ship")
		"back":
			if cr.home.has("Tomas") and po.has("Tomas") and po.who["Tomas"]["legs"].is_empty() and f - t0 > 60 and po.who["Tomas"]["p"].x > 0.0:
				ok(true, "sent back: he walked aboard and to his own place (%.0f s)" % ((f - t0) / 30.0))
				ok(jump < 0.6, "no jump on any of his ways (most in a frame %.2f m)" % jump)
				main.rover.position = main._ship_at + Vector3(-13.0, main.sk.floor_y, 0.0)      # the rover stands in the hold
				main.rover.heading = 0.0
				cr.press("crew:follow:Kaia")
				ok(cr.members().has("Kaia"), "called from outside: Kaia is in the squad")
				go("come")
			else:
				late(90, "Tomas goes back to his place")
		"come":
			if node("Kaia").visible and not po.has("Kaia") and far(node("Kaia").global_position, main.captain.position) < 5.0:
				ok(true, "she came down the ramp to him (%.0f s)" % ((f - t0) / 30.0))
				var up: Array = [{"k": "walk", "to": main._ship_at + Vector3(-31, 0, 0.5), "spd": 3.0, "max": 25.0}, {"k": "walk", "to": main._ship_at + Vector3(-21, 0, 0.5), "spd": 3.0, "max": 25.0}]
				main.walk_steps(up + main.sk.decks.route("main", Vector2(-21, 0.5), "up", Vector2(20.2, 1.6), 3.0), "Test")
				go("in")
			else:
				hits("Kaia")
				late(60, "Kaia comes out to him")
		"in":
			hits("Kaia")
			if f - t0 > 60 and not main.auto_busy() and po.has("Kaia") and far(node("Kaia").global_position, main.captain.position) < 3.5 and main.sk.decks.level == "up":
				ok(node("Kaia").visible, "up the ramp and through her behind him to the flight deck (%.0f s)" % ((f - t0) / 30.0))
				ok(hit == 0, "nobody walked through the rover in the hold (%d)" % hit)
				ok(cr.home_node("Ines").visible, "Ines is in there")
				if shots != "":
					main.get_viewport().get_texture().get_image().save_png("%s/posts_in.png" % shots)
				main.hud.press("sys:sit") if main.hud.has_method("press") else main.play.press("sys:sit")
				go("sit")
			else:
				late(60, "Kaia follows him in")
		"sit":
			if main.aboard_parked and cr.flown.has("Kaia") and po.has("Kaia") and po.who["Kaia"]["legs"].is_empty() and po.who["Kaia"]["lv"] == "main":
				ok(cr.home_node("Ines").visible, "he sits: Kaia waits in the hold, Ines beside him (%.0f s)" % ((f - t0) / 30.0))
				if shots != "":
					main.get_viewport().get_texture().get_image().save_png("%s/posts_sit.png" % shots)
				end()
			else:
				late(60, "Kaia goes to the hold when he sits down (aboard %s, flown %s, %s)" % [main.aboard_parked, cr.flown, po.who.get("Kaia", {})])
	return false
