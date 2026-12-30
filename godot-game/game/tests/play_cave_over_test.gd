extends "res://tests/play_cave_walk_test.gd"
## The cave lies under open desert (Grigor 12-30: "I don't want to see basically a building of the size of the cave"),
## so one x, z is two places (ValleyScatter.below). He walks over it, down the cut into it and back up on top with the
## crew after him; the rover drives over it but not into the cut, the ship can't land on it, a save keeps which it is.
## godot --headless --fixed-fps 30 --path . -s res://tests/play_cave_over_test.gd
var k := 0

func _base(p: Vector2) -> float:
	var was: bool = main.scatter.below
	main.scatter.below = false
	var y: float = main.ground.height_at(p.x, p.y)
	main.scatter.below = was
	return y

func _with_him(want: bool) -> Array:
	var cr = main.play.crew
	var near := 0
	var right := 0
	for n in cr.orders:
		if cr.orders[n] != "follow" and cr.orders[n] != "come":
			continue
		var nd: Node3D = cr.node_of(n)
		if nd == null or cr.flown.has(n):
			continue
		if nd.global_position.distance_to(_cap()) < 14.0:
			near += 1
			if cr._under[n][0] == want and nd.visible and absf(nd.global_position.y - _base(Vector2(nd.global_position.x, nd.global_position.z))) < 0.4 == not want:
				right += 1
	return [near, right]

var todo: Array = []

func _go() -> void:
	var g: Vector2 = todo.pop_front()
	main.ctl.goto = Vector3(g.x, main.ground.height_at(g.x, g.y), g.y)
	main.ctl.goto_run = false
	main.ctl.goto_lead = false
	t_step = f

## (taps, so the way-finder walks him: the same one the crew use)
func _process(_d) -> bool:
	f += 1
	if f < 20:
		return false
	var sc = main.scatter
	if f == 20:
		o = sc.cave["o"]
		for c in main.play.crew.members():
			var nd: Node3D = main.play.crew.node_of(c)
			if nd != null:
				nd.global_position = _cap() + Vector3(randf_range(-3, 3), 0, randf_range(2, 5))
		print(main.play.press("crew_all:follow"), " ", main.play.crew.orders)
		todo = [W(1.0, 20.0)]
		_go()
		return false
	var secs := float(f - t_step) / 30.0
	if k % 2 == 0:
		if main.ctl.goto != null and secs < 75.0:
			return false
		if secs >= 75.0:
			ok(false, "leg %d: stuck at %s" % [k, str(_cap() - o)])
			main.ctl.goto = null
		if not todo.is_empty():
			_go()
			return false
		k += 1
		t_step = f
		return false
	if secs < 8.0:
		return false
	var y := _cap().y - _base(Vector2(_cap().x, _cap().z))
	var m := _with_him(k == 3)
	match k:
		1:
			ok(sc.over_cave(_cap().x, _cap().z) and not sc.below and absf(y) < 0.2, "he stands on the desert over the cave (%.2f)" % y)
			ok(main.walk_in.cur == -1 and not main.play.cave.inside and not main.in_cave_dark, "no cave picture, no dark up there")
			ok(m[0] >= 2 and m[1] == m[0], "the crew stand up there with him (%d of %d)" % [m[1], m[0]])
			ok(sc.ledge_blocks(W(-3, 2).x, W(-3, 2).y, 1.0) and not sc.ledge_blocks(W(-4, 24).x, W(-4, 24).y, 1.0), "the rover: over the cave yes, into the cut no")
			ok(main.land_blocked(W(-4, 24)).contains("hollow"), "no landing on it")
			print(main.play.crew.orders)
			var st: Dictionary = main.play.save.sections["cave"][0].call()
			ok(st["below"] == false, "the save says on top")
			sc.resume_below = 1
			sc.watch(_cap(), true)
			var a: bool = sc.below
			sc.resume_below = 0
			sc.watch(_cap(), true)
			ok(a and not sc.below, "a loaded game puts him back in it, or over it")
			todo = [W(-6.5, -2.0), W(-0.3, 4.7), W(1.0, 16.0)]
		3:
			ok(sc.below and y < -2.0 and main.play.cave.inside, "down the cut and in (%.2f)" % y)
			ok(m[0] >= 2 and m[1] == m[0], "the crew came down with him (%d of %d)" % [m[1], m[0]])
			ok(main.play.save.sections["cave"][0].call()["below"] == true, "the save says in the cave")
			todo = [W(-7.5, -3.0), W(1.0, 20.0)]
		5:
			ok(not sc.below and absf(y) < 0.2 and main.walk_in.cur == -1, "back up on top of it (%.2f)" % y)
			ok(m[0] >= 2 and m[1] == m[0], "and the crew too (%d of %d)" % [m[1], m[0]])
			print("DONE fails=%d" % fails)
			quit(fails)
			return true
	k += 1
	_go()
	return false
