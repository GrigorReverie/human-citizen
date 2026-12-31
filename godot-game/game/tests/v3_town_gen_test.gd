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
var met := false

func ok(c: bool, t: String) -> void:
	print(("PASS " if c else "FAIL ") + t)
	bad += 0 if c else 1

func _initialize():
	for id in WideLand.BUILD:
		if WideLand.BUILD[id].has("gen"):
			ids.append(id)
	var c: Vector2 = WideMap.PLACES[ids[0]]["at"]
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"t": "11", "save": "0", "time_run": "0", "wx": "0", "at": "%f,%f" % [c.x, c.y]})
	root.add_child(main)

func _process(_d) -> bool:
	f += 1
	if f < 60:
		return false
	if not met:
		met = true
		for id in ids:
			_check(id)
			if id != ids[0]:                         # he is at the first one; the others' people are called up for the look
				main.folk.groups[id] = {"c": WideMap.PLACES[id]["at"], "awake": true, "left": []}
				for e in PlaceFolk.world()[id]:
					main.folk.arrive(e)
			_folk(id)
			if id != ids[0]:
				main.folk.leave(id)
		_jobs(ids[0])
		main.hour = 22.5                         # and then it is night
		main.play.people.by_id[main.play.people.people[-1]["id"]]["met"] = true
		return false
	if f < 60 + 30 * 45:
		return false
	_night(ids[0])
	print("%d failed" % bad)
	quit(1 if bad else 0)
	return true

func _folk(id: String) -> void:
	var cast: Array = PlaceFolk.world()[id]
	var ppl: Dictionary = main.play.people.by_id
	ok(cast.size() >= 5 and cast.all(func(e): return ppl.has(e["id"])), "%s: %d people came up with it (%s)" % [id, cast.size(), ", ".join(cast.map(func(e): return "%s the %s" % [e["name"], e["role"]]))])
	var names := []
	for p in main.play.people.people:
		names.append(p["name"])
	ok(names.all(func(n): return names.count(n) == 1), "%s: nobody shares a name" % id)
	var w = main.walker()
	var c: Vector2 = WideMap.PLACES[id]["at"]
	var st := Vector3(c.x, main.ground.height_at(c.x, c.y), c.y + main.land.made(id)["road"])
	var stuck := []
	var spots := 0
	for e in cast:
		for s in PlaceFolk.spots(e, main):
			spots += 1
			var q := Vector3(s[0].x, main.ground.height_at(s[0].x, s[0].y), s[0].y)
			if not w.open(q) or (w.route(st, q).is_empty() and not w.clear(st, q)):
				stuck.append([e["id"], s[0] - c])
	ok(stuck.is_empty(), "%s: their %d spots are open ground he can walk to %s" % [id, spots, stuck])
	var bare := cast.filter(func(e): return "{" in e["script"] or V3TalkWindow.face_of(e["id"]).is_empty())
	ok(bare.is_empty(), "%s: everyone has a portrait, and no gap is left in what they say" % id)


func _jobs(id: String) -> void:
	var j = main.play.jobs
	var pl: V3Places = j.book.places
	ok(pl.find({"has": "it_sawmill"}, Vector2.ZERO) == ["w_mill"] and id in pl.find({"people": true}, Vector2.ZERO) and "halden" in pl.find({"people": true}, Vector2.ZERO), "a place can be asked for by what stands there and who lives there")
	for w in ["board", "stack", "fire", "store", "seat", "water", "gate", "pad"]:
		var s := pl.spot(id, w)
		ok(s != Vector2.INF and main.walker().open(Vector3(s.x, main.ground.height_at(s.x, s.y), s.y)), "%s: its %s is a spot to stand at" % [id, w])
	j._look_round()
	var mine: Array = j.offers.filter(func(o): return o.get("home", "") == id)
	var locals: Array = PlaceFolk.world()[id].map(func(e): return e["id"])
	ok(j.here == id and mine.size() >= 3 and mine.all(func(o): return o["giver"] in locals and o["where"] != id), "%s: gives its own work (%s)" % [id, str(mine.map(func(o): return [o["title"], o["giver"], o["pay"]]))])
	var at := pl.spot(id, "board")
	main.captain.position = Vector3(at.x, main.ground.height_at(at.x, at.y), at.y)
	var b: Array = j.markers().filter(func(m): return m["key"] == "job_board")
	ok(b.size() == 1 and j.near_board() and b[0]["items"].size() == mine.filter(func(o): return not o.has("mouth")).size(), "%s: and only that hangs on its board" % id)
	for i in j.offers.size():
		if j.offers[i] == mine[0]:
			j.accept(i)
			break
	ok(j.active.get("home", "") == id, "%s: taken there (%s)" % [id, j.active.get("title", "")])
	j.abandon()


func _night(id: String) -> void:
	var out: Array = main.folk.folk.filter(func(g): return g.get("at", "") == id and g["node"].visible).map(func(g): return [g["who"], g.get("sh", ""), g["p"] - g.get("sh_door", g["p"])])
	ok(out.size() == 1 and out[0][0] == PlaceFolk.world()[id].filter(func(e): return e["kit"].get("night", "") == "up")[0]["id"], "%s: at night they have walked home, all but the one who sits up %s" % [id, out])
	var n: int = main.play.people.people.size()
	var who: String = main.play.people.people[-1]["id"]
	main.folk.leave(id)
	ok(main.play.people.people.size() < n and main.play.people.away.has(who) and main.play.people.save_state()["ties"].has(who), "%s: gone when he is, but %s is remembered" % [id, who])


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
