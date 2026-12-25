extends SceneTree
## Grigor 12-23 15:36Z: squad mates got stuck in Halden; they should find a way round, and after a long stick hop a
## short way and carry on. Sends Rook to the far side of a Halden building (the straight line runs through it).
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_crew_unstick_test.gd
var main
var f := 0
var fails := 0
var cr
var t_goal := Vector2.ZERO
var t0 := 0
var mark_u := 0

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "t": "10", "time_run": "0", "at": "150,-15"})
	root.add_child(main)

func solid2(x: float, z: float) -> bool:
	return main._solid(Vector3(x, main.ground.height_at(x, z), z))

func rook() -> Node3D:
	return cr.node_of("Rook")

func _process(_d):
	f += 1
	if main.get("play") == null:
		return false
	cr = main.play.crew
	if f == 30:
		main.play.press("crew_all:come")
	if f == 200:
		# find a building wall near him: a solid run with open ground on both sides along x or z
		var found := false
		for ox in range(-30, 31, 2):
			for oz in range(-30, 31, 2):
				var c := Vector2(150 + ox, -15 + oz)
				if not solid2(c.x, c.y):
					continue
				for ax in [Vector2(1, 0), Vector2(0, 1)]:
					var a: Vector2 = c - ax * 1.0
					while solid2(a.x, a.y) and (c - a).length() < 14.0:
						a -= ax
					var b: Vector2 = c + ax * 1.0
					while solid2(b.x, b.y) and (b - c).length() < 14.0:
						b += ax
					var wide := (b - a).length()
					if wide > 4.0 and wide < 16.0 and not solid2(a.x, a.y) and not solid2(b.x, b.y):
						var st: Vector2 = a - ax * 1.5
						var gl: Vector2 = b + ax * 1.5
						if not solid2(st.x, st.y) and not solid2(gl.x, gl.y) and main.ground.kinds_at(st.x, st.y).g < 0.3 and main.ground.kinds_at(gl.x, gl.y).g < 0.3:
							rook().global_position = Vector3(st.x, main.ground.height_at(st.x, st.y), st.y)
							t_goal = gl
							found = true
							print("  wall %.1f m thick from %s to %s" % [wide, str(st), str(gl)])
							break
				if found:
					break
			if found:
				break
		ok(found, "a Halden building to walk round")
		cr.press("crew_pick:Rook")
		cr.press("crew_send:%f:%f:0:0:hold:1.2" % [t_goal.x, t_goal.y])
		t0 = f
	if f > 200 and t0 > 0:
		var p := rook().global_position
		if Vector2(p.x, p.z).distance_to(t_goal) < 1.6:
			ok(true, "Rook got round the building in %.1f s" % ((f - t0) / 30.0))
			t0 = -1
			_box_test()
		elif f - t0 > 30 * 40:
			ok(false, "Rook got round the building (still %.1f m off after 40 s)" % Vector2(p.x, p.z).distance_to(t_goal))
			t0 = -1
			_box_test()
	if f == 1500:
		# a dead end: a U of walls opening away from the goal (the old steering held them against its back wall)
		var c := Vector2(main.captain.position.x, main.captain.position.z) + Vector2(-14, 6)
		var walls := [Rect2(c.x - 3.0, c.y + 2.0, 6.0, 0.8), Rect2(c.x - 3.0, c.y - 5.0, 0.8, 7.8), Rect2(c.x + 2.2, c.y - 5.0, 0.8, 7.8)]
		for w in walls:
			main.scatter.solids.append(w)
		rook().global_position = Vector3(c.x, main.ground.height_at(c.x, c.y + 1.0), c.y + 1.0)
		t_goal = c + Vector2(0, 7)
		cr._stk.erase("Rook")
		cr.press("crew_pick:Rook")
		cr.press("crew_send:%f:%f:0:0:hold:1.2" % [t_goal.x, t_goal.y])
		mark_u = f
	if mark_u > 0 and f > mark_u:
		var p2 := rook().global_position
		if Vector2(p2.x, p2.z).distance_to(t_goal) < 1.6:
			ok(true, "a dead end: Rook backs out and goes round (%.1f s)" % ((f - mark_u) / 30.0))
			mark_u = -1
		elif f - mark_u > 30 * 30:
			ok(false, "a dead end: Rook backs out and goes round (still %.1f m off after 30 s)" % Vector2(p2.x, p2.z).distance_to(t_goal))
			mark_u = -1
	if f == 2600:
		print("DONE fails=%d" % fails)
		quit(1 if fails > 0 else 0)
	return false

func _box_test() -> void:
	# a long stick: pretend he has made no headway for 8 s; the next step hops him a short way toward the goal
	var p := rook().global_position
	var far := Vector2(p.x, p.z) + Vector2(30, 0)
	cr.press("crew_pick:Rook")
	cr.press("crew_send:%f:%f:0:0:hold:1.2" % [far.x, far.y])
	cr._stk["Rook"] = {"p": p, "w": 0.0, "t": 8.5}
	await process_frame
	await process_frame
	var q := rook().global_position
	var hop := Vector2(q.x - p.x, q.z - p.z).length()
	ok(hop > 1.5 and hop < 7.0 and cr._open(q), "a long stick hops him %.1f m onto open ground" % hop)
	ok(cr.orders.get("Rook", "") == "goto", "... and he carries on with the order")
