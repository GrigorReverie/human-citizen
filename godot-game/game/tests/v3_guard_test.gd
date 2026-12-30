extends SceneTree
## ON ME = a column in his footsteps; ON GUARD = a ring round him, Sefu at his back (Grigor NOTE 12-24 04:54Z).
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_guard_test.gd
var main
var f := 0
var t0 := 39
var stage := "start"
var fails := 0
var path := []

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

func cr():
	return main.play.crew

func _process(_d) -> bool:
	f += 1
	if f < 40:
		return false
	var el := f - t0
	var cap: Vector3 = main.captain.global_position
	match stage:
		"start":
			main.play.press("crew_all:follow")
			_go("gather")
		"gather":
			if el == 60:
				main.hud.squad.do_shout("onme")
				ok(cr().form == "column" and cr().trail, "ON ME: a column on his trail")
				_go("walk")
		"walk":
			# an L: east 8 m, then north 8 m
			var dir := Vector3(1, 0, 0) if el < 80 else Vector3(0, 0, -1)
			if el < 160:
				main.captain.position += dir * 0.1
				main.captain.facing = Vector2(dir.x, dir.z)
				path.append(Vector2(cap.x, cap.z))
			if el == 170:
				var off := 0.0
				var worst := ""
				for n in cr()._out_names("follow"):
					var p: Vector3 = cr().node_of(n).global_position
					var best := INF
					for q in path:
						best = minf(best, (q as Vector2).distance_to(Vector2(p.x, p.z)))
					if best > off:
						off = best
						worst = n
				ok(off < 2.0, "they walked his footsteps round the corner (worst %s %.1f m off his path)" % [worst, off])
				main.hud.squad.do_shout("onguard")
				_go("ring")
		"ring":
			if el == 150:
				var names: Array = cr()._out_names("ring")
				ok(names.size() >= 4, "ON GUARD: all of them (%s)" % str(names))
				var far := 0.0
				for n in names:
					var p: Vector3 = cr().node_of(n).global_position
					var rs: Vector2 = cr().ring_spot(n)
					far = maxf(far, rs.distance_to(Vector2(p.x, p.z)))
				ok(far < 1.2, "each in their place round him (%.1f m)" % far)
				var sp: Vector3 = cr().node_of("Sefu").global_position
				var fc: Vector2 = main.captain.facing
				ok(Vector2(sp.x - cap.x, sp.z - cap.z).normalized().dot(fc.normalized()) < -0.8, "Sefu at his back")
				var out := 0
				for n in names:
					var cs = cr().members()[n]["cs"]
					var p2: Vector3 = cr().node_of(n).global_position
					if (cs.facing as Vector2).dot(Vector2(p2.x - cap.x, p2.z - cap.z).normalized()) > 0.5:
						out += 1
				ok(out >= names.size() - 1, "facing out (%d of %d)" % [out, names.size()])
				_go("end")
		"end":
			print("DONE fails=%d" % fails)
			quit(1 if fails > 0 else 0)
	return false
