extends SceneTree
## Steep ground (round 9, Pip): grip, slips, falls, slides and getting up, in Tarrow Vale.
## godot --headless --fixed-fps 60 --path . -s res://tests/slope_test.gd
var main
var ok := 0
var bad := 0


func check(name: String, cond: bool, note := "") -> void:
	if cond:
		ok += 1
	else:
		bad += 1
	print(("PASS  " if cond else "FAIL  ") + name + ("  " + note if note != "" else ""))


func frames(n: int) -> void:
	for i in n:
		await process_frame


func _initialize() -> void:
	main = load("res://forest.tscn").instantiate()
	root.add_child(main)
	run()


func put(cap, p: Vector2, face: Vector2) -> void:
	cap.velocity = Vector3.ZERO
	cap.global_position = Vector3(p.x, main.place.ground_y(Vector3(p.x, 0, p.y)) + 0.05, p.y)
	cap.facing = face
	cap.state.slope.sliding = false
	cap.state.slope.slipping = 0.0
	cap.sprite._slide = &""
	cap.sprite._once = ""


## walk the captain in a world direction (x, z) at walking pace through the screen stick
func walk(dir: Vector2) -> void:
	var yaw: float = main.rig.yaw if main.rig else 0.0
	var v := Vector3(dir.x, 0, dir.y).rotated(Vector3.UP, -yaw)
	main.touch.stick = Vector2(v.x, v.z).normalized() * 0.6 if dir.length() > 0.0 else Vector2.ZERO


## a spot of ground at about this slope (deg) that eases off below within ~25 m, not in water or snow
func find(lo: float, hi: float, want := &"") -> Dictionary:
	var place: ForestValley = main.place
	var fx: Fx = main.fx
	for x in range(ForestValley.X0 + 20, ForestValley.X0 + ForestValley.SIZE - 20, 3):
		for z in range(ForestValley.Z0 + 20, ForestValley.Z0 + ForestValley.SIZE - 20, 3):
			var a := place.slope_at(x, z)
			if a < lo or a > hi:
				continue
			var p3 := Vector3(x, place.height_at(x, z), z)
			var k: StringName = fx.surface_at(p3)
			if k in [&"snow", &"mud"] or fx.depth_at(p3) > 0.0 or (want != &"" and k != want):
				continue
			var n := place.normal_at(x, z)
			var dn := Vector2(n.x, n.z).normalized()
			var up_ok := true
			for s: float in [1.5, 3.0]:                 # the same kind of slope for a few metres above
				var q := Vector2(x, z) - dn * s
				var aq := place.slope_at(q.x, q.y)
				up_ok = up_ok and aq > lo - 3.0 and aq < hi + 4.0
			if not up_ok:
				continue
			var flat_below := false
			for s in range(4, 26, 2):
				var q := Vector2(x, z) + dn * s
				if place.slope_at(q.x, q.y) < 16.0:
					flat_below = true
					break
			if flat_below:
				return {"p": Vector2(x, z), "down": dn, "a": a, "key": k}
	return {}


func run() -> void:
	await frames(5)
	var place: ForestValley = main.place
	var cap = main.captain
	var fx: Fx = main.fx
	var sp: CaptainSprite = cap.sprite
	var sg: SlopeGrip = cap.state.slope
	# --- the rules on paper
	check("grip: dry rock holds to 38 deg, wet rock to 28, litter 33, mud 22, ice 12",
		SlopeGrip.hold_of(&"hard", 0.0, false) == 38.0 and SlopeGrip.hold_of(&"hard", 1.0, false) == 28.0
		and SlopeGrip.hold_of(&"litter", 0.0, false) == 33.0 and SlopeGrip.hold_of(&"mud", 0.0, false) == 22.0
		and SlopeGrip.hold_of(&"hard", 0.0, true) == 12.0)
	check("going down feels steeper than up, across easier, standing easiest, running hardest",
		SlopeGrip.felt(30, -1, 1.2) > SlopeGrip.felt(30, 1, 1.2) and SlopeGrip.felt(30, 0, 1.2) < SlopeGrip.felt(30, 1, 1.2)
		and SlopeGrip.felt(30, 1, 0.0) < SlopeGrip.felt(30, 1, 1.2) and SlopeGrip.felt(30, 1, 3.6) > SlopeGrip.felt(30, 1, 1.2))
	check("the book picks the steep walks and falls back for rigs without them",
		MoveBook.walk_move({"slope": &"up", "speed": 1.0}) == "slope_up" and MoveBook.walk_move({"slope": &"down", "speed": 1.0}) == "slope_down"
		and MoveBook.resolve("slide_back", func(m): return m in ["down", "idle"]) == "down")
	var have := true
	for m in ["slope_up", "slope_down", "slope_slip", "fall_fwd", "slide_fwd", "getup_fwd", "fall_back", "slide_back", "getup_back"]:
		have = have and sp.has_move(m)
	check("the captain has all nine slope moves", have)
	# --- a steady climb up a ~26 deg slope of needle litter
	var s1 := find(25.0, 27.5, &"litter")
	check("found a 25-27 deg litter slope", not s1.is_empty(), str(s1))
	if not s1.is_empty():
		put(cap, s1["p"] + s1["down"] * 0.5, -s1["down"])
		await frames(20)
		var y0: float = cap.global_position.y
		walk(-s1["down"])
		var seen_up := false
		for i in 150:
			await process_frame
			seen_up = seen_up or sp.move == "slope_up"
		walk(Vector2.ZERO)
		check("walking up a steep slope he leans in (slope_up) and climbs", seen_up and cap.global_position.y > y0 + 0.3,
			"angle %.1f, rose %.2f m, move %s" % [sg.angle, cap.global_position.y - y0, sp.move])
		walk(s1["down"])
		var seen_down := false
		for i in 90:
			await process_frame
			seen_down = seen_down or sp.move == "slope_down"
		walk(Vector2.ZERO)
		check("walking down it he steps down carefully (slope_down)", seen_down, "move %s" % sp.move)
		check("climbing slows him (slope_up top 0.85 m/s)", MoveBook.top_speed("slope_up", 1.6) == 0.85)
	# --- wet rock past its grip: he falls going up, slides on his belly, stops lower down and gets up
	var s2 := find(33.0, 42.0)
	check("found a 33-42 deg slope", not s2.is_empty(), str(s2))
	if not s2.is_empty():
		fx.wet = 1.0
		put(cap, s2["p"], -s2["down"])
		await frames(10)
		var y0: float = cap.global_position.y
		var f0 := sg.falls
		walk(-s2["down"])
		var fell := false
		var slid := false
		var slide_move := false
		var got_up := false
		var lowest := y0
		for i in 900:
			await process_frame
			fx.wet = 1.0
			if sg.falls > f0:
				fell = true
				walk(Vector2.ZERO)
			slid = slid or sg.sliding and sg.slide_speed > 0.5
			slide_move = slide_move or (sp.move == "slide_fwd" and sp.sliding())
			lowest = minf(lowest, cap.global_position.y)
			if fell and not sg.sliding and sp._once == "getup_fwd":
				got_up = true
			if got_up and not sp.busy():
				break
		walk(Vector2.ZERO)
		check("on wet steep ground going up, his feet go: he falls forward", fell and sg.kind == &"fwd",
			"angle %.1f %s, hold %.1f" % [s2["a"], s2["key"], sg.hold])
		check("... slides down on his belly, feet first, facing up the slope", slid and slide_move,
			"facing.down %.2f" % cap.facing.dot(sg.down))
		check("... ends up lower, and gets up (getup_fwd) once he stops", got_up and lowest < y0 - 0.5, "dropped %.2f m" % (y0 - lowest))
		check("he can walk again after getting up", not sp.is_down() and sp.top_speed(1.6) > 0.5)
		# going down the same wet slope: he sits down hard and slides on his back
		put(cap, s2["p"] - s2["down"] * 1.0, s2["down"])
		await frames(10)
		f0 = sg.falls
		walk(s2["down"])
		var back := false
		for i in 240:
			await process_frame
			fx.wet = 1.0
			if sg.falls > f0:
				back = sg.kind == &"back" and sp.sliding() and (sp.move == "slide_back")
				break
		walk(Vector2.ZERO)
		check("going down wet steep ground he falls back and slides on his back", back, "kind %s move %s" % [sg.kind, sp.move])
		for i in 900:
			await process_frame
			if not sg.sliding and not sp.busy():
				break
		check("... and gets up facing down the slope", not sg.sliding and not sp.is_down())
		fx.wet = 0.0
	# --- standing on ice that is too steep: the feet go without walking
	var s3 := find(20.0, 26.0)
	if not s3.is_empty():
		cap.state.slippery = true
		put(cap, s3["p"], -s3["down"])
		var f0 := sg.falls
		for i in 120:
			await process_frame
		cap.state.slippery = false
		check("standing on a steep icy slope he can't stay up", sg.falls > f0, "angle %.1f" % s3["a"])
		for i in 1200:
			await process_frame
			if not sg.sliding and not sp.busy():
				break
	# --- recoverable slips near the limit: a minute walking up an even 29 deg slope of half-wet litter (grip ~30)
	var fx2 := Fx.new()
	var tn := tan(deg_to_rad(29.0))
	fx2.ground_fn = func(q: Vector3) -> float: return -q.z * tn
	var g2 := SlopeGrip.new()
	var pos := Vector3.ZERO
	for i in 3600:
		g2.update(1.0 / 60.0, fx2, pos, Vector2(0, -1), Vector2(0, -1), 0.85, 0, &"litter", 0.45, false, false)
		pos.z -= 0.85 / 60.0
	check("near the limit of his grip he slips now and then and catches himself, without falling", g2.slips >= 2 and g2.falls == 0,
		"a minute at %.1f deg, grip %.1f: slips %d falls %d" % [g2.angle, g2.hold, g2.slips, g2.falls])
	fx2.free()
	# --- flat ground: nothing happens
	put(cap, Vector2(20, 10), Vector2(1, 0))
	var n1 := sg.slips + sg.falls
	walk(Vector2(1, 0))
	for i in 120:
		await process_frame
	walk(Vector2.ZERO)
	check("on the flat pad no slope move, no slip", sg.way == &"" and sg.slips + sg.falls == n1 and sp.move != "slope_up")
	print("SLOPE TEST: %d passed, %d failed" % [ok, bad])
	quit(1 if bad > 0 else 0)
