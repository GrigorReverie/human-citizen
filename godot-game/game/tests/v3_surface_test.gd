extends SceneTree
## Water, mud, wet and cold (12-29, V3Surface): the captain and the squad by the same rules.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_surface_test.gd [-- part=2]
var main
var sf
var f := 0
var fails := 0
var stage := 0
var t0 := 0
var mark := {}
var part := 1


func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1


func _start(opts: Dictionary) -> void:
	if main != null:
		main.queue_free()
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", opts)
	root.add_child(main)
	t0 = f


func _initialize():
	for a in OS.get_cmdline_user_args():        # part=2: from the cold on (two runs side by side)
		if a == "part=2":
			part = 2
	_start({"save": "0", "new": "1", "time_run": "0", "t": "11"})


func _put(x: float, z: float) -> void:
	main.captain.position = Vector3(x, main.ground.height_at(x, z), z)


func stick_for(d: Vector2, k := 0.7) -> Vector2:
	var cb: Basis = main.rig.camera.global_basis
	var r := Vector2(cb.x.x, cb.x.z).normalized()
	var u := Vector2(-cb.z.x, -cb.z.z).normalized()
	return Vector2(d.dot(r), d.dot(u)).normalized() * k


func go(d: Vector2, k := 0.7) -> void:
	main._stick_id = 99
	main._stick = stick_for(d, k) if d != Vector2.ZERO else Vector2.ZERO


func me() -> Dictionary:
	return sf.of(main.cs)


func next() -> void:
	stage += 1
	t0 = f


func _process(_d) -> bool:
	f += 1
	RenderingServer.render_loop_enabled = f < 4      # nothing to look at here (needs --fixed-fps)
	var k := f - t0
	match stage:
		0:
			if k < 8:
				return false
			sf = main.play.surface
			if part == 2:
				stage = 5
				t0 = f
				return false
			ok(CaptainSprite.surface == sf, "everyone drawn asks the same rules")
			# the mud: on some of each bank, none far off, and one share of both banks
			for sd in [-1.0, 1.0]:
				var n := 0
				for x in range(-500, 1200, 4):
					var m := 0.0
					for e in [0.0, 1.0, 2.0]:
						m = maxf(m, ValleyMap.mud(x, ValleyMap.creek_z(x) + sd * (7.5 + 2.0 * sin(x * 0.03) + e)))
					if m > 0.4:
						n += 1
				var share := n / 425.0
				ok(share > 0.12 and share < 0.5, "%s bank muddy for %d%% of its length" % ["north" if sd < 0 else "south", roundi(share * 100)])
			ok(ValleyMap.mud(0, 0) == 0.0 and ValleyMap.mud(60, -10) == 0.0, "no mud at the pad or in town")
			var dry: float = sf.pace(Vector3(1000, 0, 100))
			ok(dry == 1.0 and sf.depth_pace(0.3) < 0.75 and sf.depth_pace(0.9) < sf.depth_pace(0.5), "deeper is slower")
			ok(sf.flow_at(1000.0, ValleyMap.creek_z(1000.0)).x < -0.7 and sf.flow_at(1000.0, 100.0) == Vector2.ZERO, "the current runs west down the creek")
			ok(sf.water_temp(Vector3(1000, 0, 0)) < 13.0 and sf.water_temp(Vector3(-560, 0, 250)) > 18.0, "the forest creek is cold, the pool in the sun is not")
			# dry ground pace for later
			_put(1000, 120)
			go(Vector2(0, 1))
			next()
		1:
			if k == 20:
				mark["p"] = main.captain.position
			if k == 50:
				mark["dry"] = main.captain.position.distance_to(mark["p"])
				_put(1060, 166.0)
				go(Vector2(1, 0.05))
				next()
		2:
			if k == 40:
				mark["p"] = main.captain.position
				ok(sf.mud_at(main.captain.position.x, main.captain.position.z) > 0.4, "he is in the mud")
				ok(main.cs.move == "mud" and main.cs.sink > 0.05, "the mud walk, boots %.2f m in" % main.cs.sink)
				ok(not main.play.can_run(), "no running in mud")
			if k == 70:
				var v: float = main.captain.position.distance_to(mark["p"]) / float(mark["dry"])
				ok(v > 0.5 and v < 0.8, "mud slows him (%.2f of his pace)" % v)
				ok(float(me()["dirt"]) > 0.3, "muddy boots")
				_put(1081, 171.0)
				go(Vector2(0, 1))
				next()
		3:
			if k == 75:
				mark["x"] = main.captain.position.x
			if k == 120:
				ok(main.cs.move == "wade" and float(me()["depth"]) > 0.6, "wades at %.2f m" % float(me()["depth"]))
				ok(absf(main.cs.sink - float(me()["depth"])) < 0.12 and absf(main.cs.position.y + main.cs.sink) < 0.02, "in it to %.2f m" % main.cs.sink)
				ok(not bool(me()["swim"]), "the creek is waded, not swum")
				ok(main.captain.position.x < float(mark["x"]) - 0.15, "the current takes him downstream (%.2f m)" % (float(mark["x"]) - main.captain.position.x))
				ok(float(me()["wet"]) > 0.9 and float(me()["line"]) > 0.7, "wet to %.2f m" % float(me()["line"]))
				ok(float(me()["dirt"]) < 0.62, "the water washes the mud off")
				# out again on the south bank
			if k == 620:
				ok(float(me()["depth"]) < 0.05, "out on the other bank")
				ok(float(me()["wet"]) > 0.8, "still wet")
				ok(main.cs.move in ["walk", "cold_walk", "mud", "idle", "cold_idle", "slope_up"], "walks dry-shod again (%s)" % main.cs.move)
				ok(absf(main.cs.position.y) < 0.12, "stands on the ground")
				go(Vector2.ZERO)
				# the seep pool: swims
				_put(-560, 216)
				for n in main.play.crew.members():
					main.play.crew.orders[n] = "follow"
					var c: Dictionary = main.play.crew.members()[n]
					c["state"] = "order"
					c["node"].visible = true
					c["node"].global_position = Vector3(-562.0 + randf() * 4.0, 0, 213)
				go(Vector2(0, 1))
				next()
		4:
			if k == 500:
				ok(bool(me()["swim"]) and main.cs.move == "swim", "swims in the pool")
				ok(main.play.ground.swimming and not main.play.can_run(), "the game knows he swims")
				var ins := 0
				var low := 0
				for n in main.play.crew.members():
					var c: Dictionary = main.play.crew.members()[n]
					var s: Dictionary = sf.of(c["cs"])
					if float(s["wet"]) > 0.5:
						ins += 1
					if bool(s["swim"]):
						low += 1
				ok(ins >= 4 and low >= 3, "the squad is wet too (%d) and swims after him (%d)" % [ins, low])
				go(Vector2.ZERO)
			if k == 540:
				ok(main.cs.move == "tread", "treads water when he stops")
				print("DONE fails=%d" % fails)
				quit(1 if fails > 0 else 0)
				return true
		5:
			# cold: chest deep in cold water shivers, dry and warm stops it
			if k == 1:
				_put(1081, ValleyMap.creek_z(1081.0))
				sf.st[main.cs.get_instance_id()]["cold"] = 0.0
				Engine.time_scale = 1.0
			if k == 450:
				ok(float(me()["cold"]) > 0.1, "the cold creek chills him (%.2f after 15 s)" % float(me()["cold"]))
				sf.st[main.cs.get_instance_id()]["cold"] = 0.7
				_put(1064, 150)
			if k == 480:
				ok(main.cs.weather == &"cold" and main.cs.move == "cold_idle", "he shivers")
				ok(str(main.play.body.effects()).contains("Shivering"), "it says so on his YOU page")
				ok(main.play.notes.has("You are shivering. Get dry, find a fire or get inside."), "and once in words")
				main.play.body.camp = {"x": 1066.0, "z": 150.0}
				main.play.camp.restore()                 # a lit camp fire two metres away
			if k == 480 + 660:
				ok(float(me()["cold"]) < 0.1 and main.cs.weather != &"cold", "a fire warms him (%.2f)" % float(me()["cold"]))
				main.play.body.camp = {}
				next()
		6:
			# a raider and a townsman: the same rules
			if k == 1:
				var cs := CaptainSprite.new()
				var n := Node3D.new()
				main.add_child(n)
				n.add_child(cs)
				cs.camera = main.rig.camera
				n.position = Vector3(1085, main.ground.height_at(1085, 176), 176)
				mark["cs"] = cs
			if k > 1:
				(mark["cs"] as CaptainSprite).drive(1.0 / 30.0, 0.6)
			if k == 60:
				var cs: CaptainSprite = mark["cs"]
				ok(cs.move == "wade" and cs.sink > 0.4 and cs._soak.y > 0.5, "anyone else wades and gets wet by the same rules")
				(cs.get_parent() as Node3D).position = Vector3(1064, main.ground.height_at(1064, 166.6), 166.6)
			if k == 160:
				var cs: CaptainSprite = mark["cs"]
				ok(cs.move == "mud" and cs._soak.w > 0.2, "and sinks in the mud, boots dirty")
				# the bridge: dry
				var dk: Array = main.scatter.decks
				ok(dk.size() > 0 and sf.water_at(dk[0]["c"]) == 0.0, "the footbridge is dry")
				# the cave's pool
				var cv: Dictionary = main.scatter.cave
				print("cave water ", cv["spec"].get("water"), " o ", cv["o"])
				var best := Vector3.ZERO
				var deep := 0.0
				for i in 60:
					for j in 60:
						var q := Vector3(ValleyMap.BUTTE.position.x + i * 0.8, 0, ValleyMap.BUTTE.position.y + j * 0.8)
						var c: float = sf.cave_at(q)
						if c > deep and not main._solid(q):
							deep = c
							best = q
				print("deepest cave water %.2f at %s" % [deep, best])
				ok(deep > 0.0, "the cave has water")
				_put(best.x, best.z)
				mark["deep"] = deep
				next()
		7:
			if k == 60:
				var d: float = me()["depth"]
				ok(absf(d - float(mark["deep"])) < 0.05 and main.cs.sink > 0.03, "in the cave's water (%.2f m, sunk %.2f, %s)" % [d, main.cs.sink, main.cs.move])
				ok(absf(main.cs.position.y + main.cs.sink - d) < 0.05, "drawn at its surface")
				print("DONE fails=%d" % fails)
				quit(1 if fails > 0 else 0)
				return true
	return false
