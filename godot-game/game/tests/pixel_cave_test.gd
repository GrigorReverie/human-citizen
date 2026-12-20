extends SceneTree
## The walk-in cave (V3 phase 2 round 7): the butte north of the valley floor, its slot canyon from the south-west
## and the dark mouth at its end. Walls and the pool stop him, the floor lets him walk, stepping past the mouth swaps
## the butte for the cutaway cave (dark: sun off, the torch on even at noon, the fungus and crystals glow), and
## walking back out brings the butte and the daylight back. Run with --fixed-fps 30.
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
		ok(main.pieces.chunks.has("cave_out"), "the butte has its own picture chunk")
		ok(not main._solid(w(-12, -9)), "the valley floor in front of the butte is walkable")
		ok(not main._solid(w(-3.0, 2.0)), "the slot canyon floor is walkable")
		ok(main._solid(w(-10, 10)), "the butte's solid rock stops him")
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
		ok(not main.pieces.chunks["cave_out"].visible, "the butte outside is hidden")
		ok(main.lights.torch.on, "the torch came on in the dark at noon")
		ok(wi.lamps().size() >= 6, "fungus and crystal glow (%d lamps)" % wi.lamps().size())
		var cyan := false
		for l in wi.lamps():
			if (l[1] as Color).g > (l[1] as Color).r * 1.5:
				cyan = true
		ok(cyan, "the glow is coloured (cyan fungus)")
		ok(wi.room_fade() == 0.0, "the torch is not held low like in a lit room")
		main._stick = stick_for(Vector2(0, 1))      # back out: south down the tunnel
	if f == 240:
		main._stick = stick_for(Vector2(-1, 1))     # then south-west down the slot
	if f == 380:
		var p2: Vector3 = main.captain.global_position
		ok(ValleyMap.CAVE.y - p2.z < 5.0, "walked back out (%.1f m)" % (ValleyMap.CAVE.y - p2.z))
		ok(wi.cur == -1 and wi.fade == 0.0, "the cutaway swapped back to the butte")
		ok(main.pieces.chunks["cave_out"].visible, "the butte is shown again")
		ok(not main.lights.torch.on, "outside at noon the torch is off again")
		print("RESULT fails=%d" % fails)
		quit(fails)
	return false
