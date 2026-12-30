extends SceneTree
## Generated places (pixel/library/town_gen.gd): everything they name exists, a landing field a ship fits on, level and
## empty, no building inside another, every door reached from the street, the same place every time.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_town_gen_test.gd
var main: Node
var f := 0
var bad := 0
var ids: Array = []
var i := -1
var wait := 0

func ok(c: bool, t: String) -> void:
	print(("PASS " if c else "FAIL ") + t)
	bad += 0 if c else 1

func _initialize():
	for id in WideLand.BUILD:
		if WideLand.BUILD[id].has("gen"):
			ids.append(id)
	var c: Vector2 = WideMap.PLACES[ids[0]]["at"]
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"t": "11", "save": "0", "time_run": "0", "storm": "off", "at": "%f,%f" % [c.x, c.y]})
	root.add_child(main)

func _process(_d) -> bool:
	f += 1
	if f < 60:
		return false
	for id in ids:
		_check(id)
	print("%d failed" % bad)
	quit(1 if bad else 0)
	return true

func _check(id: String) -> void:
	var c: Vector2 = WideMap.PLACES[id]["at"]
	var m: Dictionary = main.land.made(id)
	var p: PixelPieces = main.pieces
	var miss: Array = m["parts"].filter(func(e): return not p.has(e[0])).map(func(e): return e[0])
	ok(miss.is_empty(), "%s: every item it names is there %s" % [id, miss])
	var a := str(m["parts"])
	TownGen._made.erase(id)
	ok(str(TownGen.recipe(id, WideLand.BUILD[id]["gen"], p)["parts"]) == a, "%s: laid out the same way every time (%d items)" % [id, m["parts"].size()])
	var pad: Vector2 = c + m["pad"]
	var pr: float = m["pad_r"]
	ok(pr * 2.0 >= 60.0, "%s: the landing field takes the Brask (%d m)" % [id, pr * 2.0])
	var lo := INF
	var hi := -INF
	for k in 81:
		var q := pad + Vector2(k % 9 - 4, k / 9 - 4) * pr / 4.0
		var y: float = main.ground.height_at(q.x, q.y)
		lo = minf(lo, y)
		hi = maxf(hi, y)
	ok(hi - lo < 1.2, "%s: it is level (%.2f m from one side to the other)" % [id, hi - lo])
	var on := []
	for r in main.scatter.solids:
		if (r as Rect2).grow(1.0).has_point(pad) or ((r as Rect2).get_center().distance_to(pad) < pr * 0.8):
			on.append(r)
	ok(on.is_empty(), "%s: nothing stands on it %s" % [id, on])
	var big := []
	for e in m["parts"]:
		if p.has(e[0]) and p.piece(e[0])["kind"] == "building":
			var fm: Array = p.piece(e[0])["footprint_m"]
			big.append([e[0], Rect2(e[1] - fm[0] * 0.5, e[2] - fm[1] * 0.5, fm[0], fm[1]).grow(-0.3)])
	var over := []
	for x in big.size():
		for y in range(x + 1, big.size()):
			if (big[x][1] as Rect2).intersects(big[y][1]):
				over.append([big[x][0], big[y][0]])
	ok(over.is_empty() and big.size() >= 4, "%s: %d buildings, none in another %s" % [id, big.size(), over])
	var w = main.walker()
	var st := Vector3(c.x, 0, c.y + m["road"])
	st.y = main.ground.height_at(st.x, st.z)
	var shut := []
	for d in main.land._facts[id]["doors"]:
		var g := Vector3(d.x, d.y, d.z)
		if w.route(st, g).is_empty() and not w.clear(st, g):
			shut.append(g - Vector3(c.x, 0, c.y))
	ok(shut.is_empty(), "%s: every door can be walked to from the street (%d) %s" % [id, main.land._facts[id]["doors"].size(), shut])
	var mid := Vector3(pad.x, main.ground.height_at(pad.x, pad.y), pad.y)
	ok(w.clear(st, mid) or not w.route(st, mid).is_empty(), "%s: and so can the landing field" % id)
