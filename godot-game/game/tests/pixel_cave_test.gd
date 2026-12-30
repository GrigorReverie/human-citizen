extends SceneTree
## The walk-in cave (V3 phase 2 round 7): the ledge on the north valley floor, the cut from the south-west
## and the dark mouth at its end. Walls and the pool stop him, the floor lets him walk, stepping past the mouth swaps
## the ledge for the cutaway cave (dark: sun off, the torch on even at noon, the fungus and crystals glow), and
## walking back out brings the ledge and the daylight back. Run with --fixed-fps 30.
var main
var f := 0
var fails := 0

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

## local cave metres (x east, y north, origin at the layout origin) -> world
func w(lx: float, ly: float) -> Vector3:
	return Vector3(ValleyMap.CAVE.x + lx, 0, ValleyMap.CAVE.y - ly)

var g_in := 0.0

func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	var s := w(-2.0, 3.0)
	main.set_meta("opts", {"t": "13", "time_run": "0", "at": "%.2f,%.2f" % [s.x, s.z]})
	root.add_child(main)

func stick_for(d: Vector2) -> Vector2:
	var cb: Basis = main.rig.camera.global_basis
	var r := Vector2(cb.x.x, cb.x.z).normalized()
	var u := Vector2(-cb.z.x, -cb.z.z).normalized()
	var det := r.x * u.y - u.x * r.y
	return Vector2((d.x * u.y - u.x * d.y) / det, (r.x * d.y - d.x * r.y) / det).normalized() * 0.7

func cave_i() -> int:
	for i in main.scatter.inside.size():
		if main.scatter.inside[i].has("cave"):
			return i
	return -2

func _process(_d):
	f += 1
	var wi = main.walk_in
	var sc = main.scatter
	if f == 15:
		ok(not sc.cave.is_empty(), "the cave is placed with its cutaway")
		ok(main.pieces.chunks.has("cave_out"), "the ledge has its own picture chunk")
		ok(not main._solid(w(-12, -9)), "the valley floor in front of the ledge is walkable")
		ok(not main._solid(w(-3.0, 2.0)), "the cut's floor is walkable")
		sc.below = true                      # (one x, z is two places now: tests/play_cave_over_test.gd)
		ok(main._solid(w(-10, 10)), "the solid rock stops him")
		ok(not main._solid(w(1, 16)), "the main chamber floor is walkable")
		ok(main._solid(w(4.2, 18.4)), "the still pool stops him")
		ok(main._solid(w(0, 30)), "rock between the chambers stops him")
		ok(not main._solid(w(-11, 27)), "the back chamber floor is walkable")
		ok(sc.in_cave(w(1, 16).x, w(1, 16).z), "the main chamber counts as inside the cave")
		var bk := w(-11, 29)
		ok(absf(float(sc.cave_floor_dy(bk.x, bk.z)) - 1.2) < 0.05, "the back chamber floor is raised 1.2 m (%.2f)" % sc.cave_floor_dy(bk.x, bk.z))
		var mid := w(-7.2, 21.6)
		var dm: float = sc.cave_floor_dy(mid.x, mid.z)
		ok(dm > 0.1 and dm < 1.2, "the passage up to it slopes (%.2f)" % dm)
		ok(absf(sc.cave_floor_dy(w(1, 16).x, w(1, 16).z)) < 0.01, "the main chamber floor is the base level")
		ok(sc.cave_floor_dy(w(6.4, 13.4).x, w(6.4, 13.4).z) < -0.2, "the wet hollow dips down")
		# round 8: the deep cave
		var fl := func(lx: float, ly: float) -> float: return sc.cave_floor_dy(w(lx, ly).x, w(lx, ly).z)
		ok(absf(fl.call(21.5, 34.0) - 3.0) < 0.05, "the ledge above the scree is 3 m up (%.2f)" % fl.call(21.5, 34.0))
		ok(absf(fl.call(17.5, 41.6) + 1.0) < 0.05, "the hall below it is sunk 1 m (%.2f)" % fl.call(17.5, 41.6))
		ok(fl.call(20.5, 30.0) > 0.8 and fl.call(20.5, 30.0) < 2.4, "the scree climbs (%.2f)" % fl.call(20.5, 30.0))
		ok(not sc.cave_step_ok(w(20.9, 37.0), w(21.0, 36.2)), "no walking up the drop's face")
		ok(sc.cave.get("falls", false) == (main.play != null) and (sc.cave.get("falls", false) or not sc.cave_step_ok(w(21.0, 35.9), w(21.0, 36.9))), "walking off the drop is the gameplay's fall (play.cave.deep); without it, no walking off")
		sc.cave["falls"] = true
		ok(sc.cave_step_ok(w(21.0, 35.9), w(21.0, 36.9)), "with falls on he can step off it")
		sc.cave.erase("falls")
		ok(sc.cave_step_ok(w(20.0, 28.6), w(20.1, 28.9)), "the scree can be walked up")
		var sw := w(10.6, 38.6)
		ok(not is_nan(sc.cave_water(sw.x, sw.z)) and sc.cave_water(sw.x, sw.z) - fl.call(10.6, 38.6) > 1.2, "the sump is deep water (swim)")
		var hw := w(13.9, 41.6)
		var hd: float = sc.cave_water(hw.x, hw.z) - fl.call(13.9, 41.6)
		ok(hd > 0.3 and hd < 1.0, "the hall's west end is wading depth (%.2f)" % hd)
		ok(sc.cave_in("squeeze", w(-2.0, 39.6).x, w(-2.0, 39.6).z), "the squeeze is marked crawl-only")
		ok(not main._solid(w(-2.0, 39.6)), "the squeeze can be passed")
		ok(not main._solid(w(-8.5, 41.0)) and main._solid(w(-8.5 + 1.9 * cos(0.3), 43.6 + 1.9 * sin(0.3))), "the hidden chamber: floor, and its standing stones")
		ok(sc.cave_in("deep", w(-8.5, 43.6).x, w(-8.5, 43.6).z), "the hidden chamber is a deep part")
		ok(main._solid(w(-13.0, 31.6)), "the pit stays shut until the gameplay does falls")
		ok(sc.cave["spec"].has("drops") and sc.cave["spec"].has("camp"), "the spec has drops and the survey camp")
		ok(not sc.in_cave(w(-3.0, 2.0).x, w(-3.0, 2.0).z), "the open slot is outside the cave")
		ok(wi.cur == -1, "outside: no cutaway shown")
		ok(not main.lights.torch.on, "noon outside: torch off")
		main._stick_id = 99
		main._stick = stick_for(Vector2(1, -1))     # north-east up the slot, through the mouth
	if f == 75:
		main._stick = stick_for(Vector2(0, -1))     # then north up the tunnel
	if f == 170:
		var p: Vector3 = main.captain.global_position
		var ly: float = ValleyMap.CAVE.y - p.z
		ok(ly > 5.0, "walked in past the mouth (%.1f m)" % ly)
		ok(wi.cur == cave_i(), "the cave's cutaway is shown")
		ok(wi.fade > 0.99 and wi.cave_fade() > 0.99, "swap finished (fade %.2f)" % wi.fade)
		ok(not main.pieces.chunks["cave_out"].visible, "the ledge outside is hidden")
		ok(main.lights.torch.on, "the torch came on in the dark at noon")
		ok(wi.lamps().size() >= 6, "fungus and crystal glow (%d lamps)" % wi.lamps().size())
		var cyan := false
		for l in wi.lamps():
			if (l[1] as Color).g > (l[1] as Color).r * 1.5:
				cyan = true
		ok(cyan, "the glow is coloured (cyan fungus)")
		ok(wi.room_fade() == 0.0, "the torch is not held low like in a lit room")
		ok(main._solid(w(9.6, 8.9)) and not main._solid(w(7.0, 11.5)), "the rockfall closes the side passage's end (12-24)")
		ok(not main.lights.torch.shadows, "underground the torch casts no buffer shadows (the roof blocked its light)")
		g_in = main.rig._goal
		main._stick = Vector2.ZERO                     # stand still for the pinch
		main.view_zoom(0.6)                            # pinch in, inside the cave (Grigor 12-24)
	if f == 185:
		ok(main.rig._goal < g_in * 0.7, "a pinch zooms in inside the cave (%.1f -> %.1f)" % [g_in, main.rig._goal])
		main.view_zoom(1.0 / 0.6)
	if f == 200:
		ok(absf(main.rig._goal - g_in) < 1.0, "and back out (%.1f)" % main.rig._goal)
		main._stick = stick_for(Vector2(0, 1))      # back out: south down the tunnel
	if f == 270:
		main._stick = stick_for(Vector2(-1, 1))     # then south-west down the slot
	if f == 410:
		var p2: Vector3 = main.captain.global_position
		ok(ValleyMap.CAVE.y - p2.z < 5.0, "walked back out (%.1f m)" % (ValleyMap.CAVE.y - p2.z))
		ok(wi.cur == -1 and wi.fade == 0.0, "the cutaway swapped back to the ledge")
		ok(main.pieces.chunks["cave_out"].visible, "the ledge is shown again")
		ok(not main.lights.torch.on, "outside at noon the torch is off again")
		print("RESULT fails=%d" % fails)
		quit(fails)
	return false
