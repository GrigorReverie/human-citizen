extends SceneTree
## Weather that hits everyone (Grigor 12-29: "whatever happens to my character should be able to happen to other
## NPCs as well"): the captain, the squad, a townsman, a raider and anyone new lean into the sandstorm, shield their
## faces and slow down alike, stand easy behind a wall or under a roof, and hunch and brace in a downpour.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_storm_people_test.gd
var main
var st
var f := 0
var fails := 0
var stage := 0
var t0 := 0
var who := {}                    # name -> CaptainSprite
var extra: CaptainSprite
var seen := {}
var v0 := {}

var OPEN := Vector2(104, -10)         # moved to open ground first (nothing to hide behind)


func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1


func _initialize() -> void:
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "new": "1", "t": "13", "at": "%d,%d" % [OPEN.x, OPEN.y], "time_run": "0"})
	root.add_child(main)


func at(x: float, z: float) -> Vector3:
	return Vector3(x, main.ground.height_at(x, z), z)


func _find_open() -> void:
	for x in range(40, 140, 4):
		for z in range(-40, 60, 4):
			var free := true
			for i in range(-6, 22, 2):
				for j in range(-3, 6):
					var q := Vector3(x + i, 0, z + j)
					if main._solid(q) or st.lee_at(q) > 0.0 or st.rain_node.roofed(q):
						free = false
			if free:
				OPEN = Vector2(x, z)
				main.captain.position = at(x, z)
				print("open ground at ", OPEN)
				return


## how far a raider, a townsman and a squad mate get in a second when they want 1.7 m/s
func paces() -> Dictionary:
	var out := {}
	var cb = main.play.combat
	var r: Dictionary = cb.raiders[0]
	var p0: Vector3 = r["node"].position
	r["node"].position = at(OPEN.x, OPEN.y + 3.0)
	var a: Vector3 = r["node"].position
	for i in 30:
		cb._move(r, Vector2(1, 0), 1.7, 1.0 / 30.0)
	out["raider"] = Vector2(a.x, a.z).distance_to(Vector2(r["node"].position.x, r["node"].position.z))
	r["node"].position = p0
	var fk := {"p": OPEN + Vector2(0, 3)}
	fk.merge(main.folk.folk[0], false)
	for i in 30:
		main.folk._go(fk, OPEN + Vector2(20, 3), 1.7, 1.0 / 30.0)
	out["townsman"] = (fk["p"] as Vector2).distance_to(OPEN + Vector2(0, 3))
	out["squad"] = main.play.surface.slowed(at(OPEN.x, OPEN.y), 1.7)
	out["captain"] = 1.7 * main.play.speed_factor()
	return out


func gather() -> void:
	var k := 0
	for n in main.play.crew.members():
		var c: Dictionary = main.play.crew.members()[n]
		main.play.crew.orders[n] = "follow"
		c["state"] = "order"
		c["node"].visible = true
		c["node"].global_position = main.captain.position + Vector3(1.4 * (k - 2), 0, 2.4)
		who[n] = c["cs"]
		k += 1
	who["captain"] = main.cs
	who["townsman"] = main.folk.folk[0]["cs"]
	who["raider"] = main.play.combat.raiders[0]["cs"]
	var nd := Node3D.new()
	main.add_child(nd)
	extra = CaptainSprite.new()
	nd.add_child(extra)
	extra.camera = main.rig.camera
	nd.position = at(OPEN.x + 4.0, OPEN.y + 4.0)
	who["someone new"] = extra


## the two who live elsewhere are drawn here for a moment, as their own code draws them
func here(sp: float) -> void:
	for n in ["townsman", "raider"]:
		var nd: Node3D = (who[n] as CaptainSprite).get_parent()
		var p := nd.global_position
		var ind: bool = who[n].indoor
		who[n].indoor = false
		nd.global_position = at(OPEN.x + 3.0, OPEN.y + 2.0)
		who[n].drive(1.0 / 30.0, sp)
		nd.global_position = p
		who[n].indoor = ind
	extra.drive(1.0 / 30.0, sp)


func _process(_d) -> bool:
	f += 1
	RenderingServer.render_loop_enabled = f < 40 or f % 10 == 0
	if f < 40:
		return false
	st = main.storm
	var k := f - t0
	match stage:
		0:
			_find_open()
			v0 = paces()
			ok(absf(v0["raider"] - 1.7) < 0.1 and absf(v0["townsman"] - 1.7) < 0.1, "clear sky: nobody is slowed %s" % str(v0))
			gather()
			main.ui_device_press("t_storm")
			main.ui_device_press("t_storm=1")
			st.skip(60.0)
			stage = 1
			t0 = f
		1:
			here(1.4 if k <= 60 or k >= 130 else 0.0)
			if k == 60:
				var out := []
				for n in who:
					if who[n].weather != &"dust":
						out.append(n)
				ok(st.here() > 0.9 and out.is_empty(), "everybody braces in the sandstorm (not: %s)" % str(out))
				for n in ["captain", "townsman", "raider", "someone new"]:
					ok(who[n]._name_of("dust_walk").contains("dust_walk") or who[n]._name_of("dust_walk").contains("wind_walk"), "%s has a leaning walk (%s)" % [n, who[n]._name_of("dust_walk")])
				ok(extra.move == "dust_walk", "and walks with it")
				var own := 0
				for n in main.play.crew.members():
					var nm: String = who[n]._name_of("dust_walk")
					ok(nm.begins_with("crew_"), "%s keeps to their own clothes (%s)" % [n, nm])
					own += 1 if nm.ends_with("dust_walk") else 0
				print("squad members with their own storm walk: ", own)
				var v := paces()
				for n in v:
					var q: float = v[n] / v0[n]
					ok(q > 0.65 and q < 0.85, "%s is slowed (x%.2f)" % [n, q])
			if k == 100:
				ok(extra.move == "wind_idle", "standing: braced against it (%s)" % extra.move)
				# behind a wall: easy
				var lee := Vector2.INF
				for i in 60:
					for j in 60:
						var q := Vector3(80.0 + i, 0, -60.0 + j)
						if lee == Vector2.INF and not main._solid(q) and not st.rain_node.roofed(q) and st.lee_at(q) > 0.9:
							lee = Vector2(q.x, q.z)
				ok(lee != Vector2.INF, "a wall to stand behind at %s" % str(lee))
				extra.get_parent().position = at(lee.x, lee.y)
			if k == 130:
				ok(extra.weather == &"" and st.pace(extra.global_position) > 0.98, "behind a wall they stand easy")
				var rm: Rect2 = main.scatter.inside[0]["rect"]
				extra.get_parent().position = at(rm.get_center().x, rm.get_center().y)
			if k == 160:
				ok(extra.weather == &"", "and under a roof")
				extra.get_parent().position = at(OPEN.x + 4.0, OPEN.y + 4.0)
				extra.weather = &"cold"
			if k == 175:
				ok(extra.weather == &"dust", "the wind comes before the shivers")
				main.ui_device_press("t_storm=off")
				st.skip(60.0)
				stage = 2
				t0 = f
		2:
			here(1.4)
			if k == 60:
				var out := []
				for n in who:
					if who[n].weather == &"dust":
						out.append(n)
				ok(not st.on and out.is_empty(), "it clears and all stand easy (not: %s)" % str(out))
				ok(st.pace(at(OPEN.x, OPEN.y)) == 1.0, "nobody is slowed any more")
				main.ui_device_press("t_storm=pour")
				st.rain_node.skip(60.0)
				stage = 3
				t0 = f
		3:
			here(1.4)
			for n in who:
				if not seen.has(n):
					seen[n] = {}
				seen[n][who[n].weather] = true
			if k == 30 * 40:
				var no_rain := []
				var no_gust := []
				for n in who:
					if not seen[n].has(&"rain") and not seen[n].has(&"cold"):
						no_rain.append(n)
					if not seen[n].has(&"wind"):
						no_gust.append(n)
				ok(no_rain.is_empty(), "everybody hunches in the downpour (not: %s)" % str(no_rain))
				ok(no_gust.is_empty(), "and leans when a gust hits (not: %s)" % str(no_gust))
				print("DONE fails=%d" % fails)
				quit(1 if fails else 0)
	return false
