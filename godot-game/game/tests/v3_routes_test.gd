extends SceneTree
## Grigor 12-30 05:17Z: "pathing for when I tap a place to go to to be better and not have my character run into walls ...
## And npc should be the same". He is sent to spots with things in between: he gets there, or as near as anyone can, without
## pushing against a wall; the squad comes along; the town's people keep out of solid things. Also what it costs.
## godot --headless --fixed-fps 30 --path . -s res://tests/v3_routes_test.gd        (-- route=0 = the straight walk of before)
var main
var f := 0
var fails := 0
var i := -1
var t := 0
var push := 0
var inside := 0
var last := Vector3.ZERO
var folk_in := 0
var folk_n := 0
var went := 0.0
var wait := 0
var trips: Array = []
var folk_last := {}
var folk_still := 0
var opts := {"save": "0", "time_run": "0", "t": "11", "move": "tap", "at": "60,-14", "crew": "1"}


func ok(c: bool, s: String) -> void:
	print(("PASS " if c else "FAIL ") + s)
	if not c:
		fails += 1


func _initialize():
	for a in OS.get_cmdline_user_args():
		opts[a.get_slice("=", 0)] = a.get_slice("=", 1)
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", opts)
	root.add_child(main)


func here() -> Vector2:
	return Vector2(main.captain.position.x, main.captain.position.z)


func _plan() -> void:
	var in_of := func(id: String) -> Vector2:
		for b in main.scatter.inside:
			if b["id"] == id:
				var sp: Dictionary = b["spec"]
				var s0: Array = sp["spots"][0]
				return Vector2(b["p"].x + float(s0[1]), b["p"].z - float(s0[2]) + 0.9)
		return Vector2.INF
	# name, from, to, how near he must end, link: may end short (a tap on something solid)
	trips = [
		["across the street behind the office", Vector2(78, -20), Vector2(78, -45), 1.0],
		["round behind the dome", Vector2(97, -20), Vector2(97, -52), 1.0],
		["into the cantina from behind it", Vector2(140, -52), in_of.call("town_cantina"), 1.6],
		["out of the cantina again", Vector2.INF, Vector2(126, -20), 2.0],
		["down through the market stalls", Vector2(107, -28), Vector2(107, -8), 1.5],
		["along behind the counters", Vector2(98, -23), Vector2(114, -24), 1.5],
		["into the office", Vector2(66, -40), in_of.call("town_office"), 1.6],
		["a tap on the tanks (solid): beside them", Vector2(60, -16), Vector2(72, -6), 5.5],
		["round the wreck", Vector2(ValleyMap.WRECK.x - 26, ValleyMap.WRECK.y + 14), Vector2(ValleyMap.WRECK.x + 24, ValleyMap.WRECK.y - 14), 1.0],
		["up the ramp into the hold", Vector2(main._ship_at.x + 4, main._ship_at.z - 13), Vector2(main._ship_at.x + main.sk.ramp_top.x + 1.5, main._ship_at.z + main.sk.ramp_top.z), 1.0],
		["and out again to her other side", Vector2.INF, Vector2(main._ship_at.x + 6, main._ship_at.z - 13), 1.0],
		["into the cave", ValleyMap.CAVE + Vector2(0, 16), ValleyMap.CAVE + Vector2(0, -16), 3.0],
		["over the creek", Vector2(main.scatter.decks[0]["c"].x + 14, main.scatter.decks[0]["c"].z + 14), Vector2(main.scatter.decks[0]["c"].x + 10, main.scatter.decks[0]["c"].z - 14), 1.0],
		["round the parked ship", Vector2(main._ship_at.x, main._ship_at.z + 13), Vector2(main._ship_at.x + 2, main._ship_at.z - 13), 1.0],
	]
	trips = trips.filter(func(x): return x[2] != Vector2.INF)


## the way-finder's drawn map says the same as the ground under his feet
func _same() -> void:
	var w = main.walker()
	w._fresh()
	var bad := 0
	var n := 0
	var solid := 0
	for at in [Vector2(100, -30), Vector2(0, 0), ValleyMap.CAVE, ValleyMap.WRECK, here(), Vector2(430, 30)]:
		for k in 1500:
			var ix: int = w.cell(at.x + randf_range(-40, 40))
			var iz: int = w.cell(at.y + randf_range(-40, 40))
			var p := Vector3((ix + 0.5) * 0.5, 0, (iz + 0.5) * 0.5)
			p.y = main.ground.height_at(p.x, p.z)
			var a: bool = main._solid(p)
			n += 1
			if a:
				solid += 1
			if a != (w._at(ix, iz) & 1 != 0):
				bad += 1
				if bad < 5:
					print("  differs at %s: %s" % [p, a])
	ok(bad == 0 and solid > 100, "its map agrees with what stops him (%d of %d differ, %d solid)" % [bad, n, solid])


func _go(k: int) -> void:
	var w = main.walker()
	if trips[k][1] == Vector2.INF:
		trips[k][1] = here()                 # on from where he is
	var a: Vector2 = trips[k][1]
	w._fresh()
	a = w._beside(a, a, false)
	main.captain.position = Vector3(a.x, main.ground.height_at(a.x, a.y), a.y)
	last = main.captain.position
	push = 0
	inside = 0
	went = 0.0
	wait = 0
	t = -45                                  # the land round him first


func _process(_d) -> bool:
	RenderingServer.render_loop_enabled = false         # needs --fixed-fps
	f += 1
	if f < 40:
		return false
	if i < 0:
		_plan()
		_same()
		i = 0
		_go(0)
	var w = main.walker()
	for fo in main.folk.folk:
		if fo["role"] != "walker" or not main.folk.awake:
			continue
		folk_n += 1
		var q: Vector2 = fo["p"]
		var legs: Array = fo["legs"]
		if main._solid(Vector3(q.x, 0, q.y)) and not legs.is_empty() and q.distance_to(legs[0]) > 1.6:
			folk_in += 1
			if folk_in % 20 == 1:
				print("folk in %s, legs %s" % [q, legs])
	if i >= trips.size():
		var st: Dictionary = w.stats
		print("COST routes %d, cells looked at %d (asked %d), %.1f ms in all, worst slice %.2f ms" % [st["routes"], st["seen"], st["cells"], st["us"] / 1000.0, st["worst"] / 1000.0])
		ok(folk_n > 0 and float(folk_in) / folk_n < 0.01, "townsfolk keep out of solid things (%d of %d)" % [folk_in, folk_n])
		print("DONE fails=%d" % fails)
		quit()
		return true
	t += 1
	if t < 0:
		return false
	var goal: Vector2 = trips[i][2]
	if t == 0:
		main.ctl.goto = Vector3(goal.x, main.ground.height_at(goal.x, goal.y), goal.y)
		main.ctl.goto_run = false
		main.ctl.goto_lead = false
		main.play.body.food = 1.0 if "food" in main.play.body else 0.0
		return false
	var mv: float = main.captain.position.distance_to(last)
	went += mv
	last = main.captain.position
	if main.ctl.goto != null:
		if main._stick.length() < 0.05:
			wait += 1
		elif mv < 0.02 and push % 20 == 5:
			push += 1
			print("push at %s y %.2f, %s, aim %s left %.1f, goal %s" % [here(), main.captain.position.y, main.in_ship(main.captain.position), w._st["captain"]["path"], here().distance_to(goal), goal])
		elif mv < 0.02:
			push += 1
		if main._solid(main.captain.position):
			inside += 1
	if main.ctl.goto == null or t > 30 * 75:
		var off := here().distance_to(goal)
		var on_solid: bool = main._solid(Vector3(goal.x, 0, goal.y))
		ok(off < float(trips[i][3]) + (2.0 if on_solid else 0.0) and push < 20, "%s: %.1f m off after %.1f s, %.0f m walked (%.0f as the crow flies), %d frames pushing, %d thinking" % [trips[i][0], off, t / 30.0, went, (trips[i][1] as Vector2).distance_to(goal), push, wait])
		var ws: Dictionary = w.stats
		print("COST   %d routes, %d cells, %d asked, %.0f ms" % [ws["routes"], ws["seen"], ws["cells"], ws["us"] / 1000.0])
		i += 1
		if i < trips.size():
			_go(i)
	return false
