extends SceneTree
## Walk-in buildings (V3 phase 2 round 4): walls stop him except at the door, furniture stops him, stepping through
## the cantina door swaps the building for its room (fade 1, room lamps on, people inside shown, camera closer), and
## walking back out swaps it back. Run with --fixed-fps 30.
var main
var f := 0
var fails := 0
var g0 := 0.0

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"t": "15", "time_run": "0", "at": "138,-29.5"})
	root.add_child(main)

## the stick that walks him along the world direction d (x, z)
func stick_for(d: Vector2) -> Vector2:
	var cb: Basis = main.rig.camera.global_basis
	var r := Vector2(cb.x.x, cb.x.z).normalized()
	var u := Vector2(-cb.z.x, -cb.z.z).normalized()
	var det := r.x * u.y - u.x * r.y
	return Vector2((d.x * u.y - u.x * d.y) / det, (r.x * d.y - d.x * r.y) / det).normalized() * 0.7

func cantina() -> int:
	for i in main.scatter.inside.size():
		if main.scatter.inside[i]["id"] == "town_cantina":
			return i
	return -2

func _process(_d):
	f += 1
	var wi = main.walk_in
	if f == 15:
		ok(wi != null, "walk-in controller is there")
		ok(main.scatter.inside.size() >= 6, "six walk-in buildings in Halden (%d)" % main.scatter.inside.size())
		ok(wi.cur == -1 and wi.fade == 0.0, "outside: no room shown")
		ok(main._solid(Vector3(135.0, 0, -32.0)), "south wall beside the door stops him")
		ok(not main._solid(Vector3(138.0, 0, -32.0)), "the doorway lets him through")
		ok(main._solid(Vector3(141.0, 0, -41.6)), "the bar counter stops him")
		ok(not main._solid(Vector3(139.0, 0, -36.0)), "open floor inside is walkable")
		# round 6: the round clinic dome (97, -40): its curved wall stops him, its porch door lets him in
		ok(main.scatter.inside.size() >= 10, "ten walk-in buildings with the dome, shed, greenhouse (%d)" % main.scatter.inside.size())
		ok(main._solid(Vector3(97.0 + 3.6, 0, -40.0 + 3.6)), "the dome's curved wall stops him (north-east)")
		ok(main._solid(Vector3(97.0 - 5.0, 0, -40.0)), "the dome's curved wall stops him (west)")
		ok(not main._solid(Vector3(97.0, 0, -40.0 + 5.0)), "the dome's doorway lets him through")
		ok(main._solid(Vector3(97.0 + 1.05, 0, -40.0 + 5.5)), "the porch side wall stops him")
		ok(not main._solid(Vector3(97.0 + 0.8, 0, -40.0 + 0.8)), "the clinic floor is walkable")
		ok(not main._solid(Vector3(79.0, 0, -52.0 + 3.0)), "the greenhouse doorway lets him through")
		ok(main._solid(Vector3(84.0, 0, -52.0 + 3.0)), "the greenhouse wall stops him")
		var dome := {}
		for b in main.scatter.inside:
			if b["id"] == "town_dome":
				dome = b
		ok(not dome.is_empty() and wi._in(dome, Vector2(97.0, -40.0), -0.1), "standing in the dome counts as inside")
		ok(not dome.is_empty() and not wi._in(dome, Vector2(97.0 + 4.5, -40.0 + 4.5), -0.1), "outside the curve (in the square's corner) is not inside")
		g0 = main.rig._goal
		main._stick_id = 99
		main._stick = stick_for(Vector2(0, -1))     # north, through the door
	if f == 150:
		var p: Vector3 = main.captain.global_position
		ok(p.z < -33.5, "walked in through the door (z %.1f)" % p.z)
		ok(wi.cur == cantina(), "the cantina's room is shown")
		ok(wi.fade > 0.99, "swap finished (fade %.2f)" % wi.fade)
		ok(wi.lamps().size() >= 4, "room lamps on (%d)" % wi.lamps().size())
		ok(main.rig._goal < g0 * 0.9, "camera came in closer (%.1f -> %.1f)" % [g0, main.rig._goal])
		var shown := 0
		for fo in main.folk.folk:
			if fo.has("bld") and fo["node"].visible:
				shown += 1
		ok(shown >= 3, "people inside the cantina shown (%d)" % shown)
		ok(main.pieces.chunks.has("walkin"), "the cutaway picture is drawn")
		main._stick = stick_for(Vector2(0, 1))      # back out south
	if f == 300:
		var p2: Vector3 = main.captain.global_position
		ok(p2.z > -30.5, "walked back out (z %.1f)" % p2.z)
		ok(wi.cur == -1 and wi.fade == 0.0, "room swapped back to the building")
		ok(absf(main.rig._goal - g0) < 0.01, "camera zoom restored")
		ok(not main.pieces.chunks.has("walkin"), "cutaway picture dropped")
		var shown2 := 0
		for fo in main.folk.folk:
			if fo.has("bld") and fo["node"].visible:
				shown2 += 1
		ok(shown2 == 0, "people inside hidden again")
		print("RESULT fails=%d" % fails)
		quit(fails)
	return false
