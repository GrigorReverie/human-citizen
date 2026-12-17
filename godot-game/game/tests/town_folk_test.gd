extends SceneTree
## Pip: people of remote settlements (round 2): godot --rendering-driver opengl3 --path . -s res://tests/town_folk_test.gd --fixed-fps 30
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
	run()


func run() -> void:
	var map := PlanetMap.new(7)
	var ham: Dictionary = {}
	for p in map.places_of("outpost"):
		if p["size"] == "hamlet" and p["pos"].length() < 300000.0:
			ham = p
			break
	check("a hamlet exists", not ham.is_empty())
	var anchor: Vector2 = ham["pos"] + Vector2(70, 70)
	PlanetMain.next_anchor = anchor
	var main = load("res://planet_game.tscn").instantiate()
	root.add_child(main)
	await frames(6)
	var pl: PlanetStream = main.place
	var q: Vector2 = ham["pos"] - pl.anchor
	main.captain.global_position = Vector3(q.x, pl.height_at(q.x, q.y) + 0.3, q.y + 14.0)
	var wt := 0
	while (not pl.idle() or pl.settlements.is_empty()) and wt < 3000:
		main.captain.global_position = Vector3(q.x, pl.height_at(q.x, q.y) + 0.3, q.y + 14.0)
		await frames(1)
		wt += 1
	check("settlement registered", not pl.settlements.is_empty())
	await frames(70)
	var n0: int = main.people.everyone.size()
	var folk: Array = []
	for p in main.people.everyone:
		if p.id.begins_with("tf"):
			folk.append(p)
	check("hamlet people appear (%d)" % folk.size(), folk.size() >= 4)
	var roles := {}
	for p in folk:
		roles[p.role] = true
	check("a bartender or depot hand stands inside", roles.has("Bartender") or roles.has("Depot hand"), str(roles.keys()))
	if not folk.is_empty():
		var f: Person = folk[0]
		var c: Dictionary = main.people.card(f)
		check("talk card has chips", c["chips"].size() >= 4)
		main.people.do(f, "small")
		check("small talk speaks", not f.log.is_empty())
		main.people.do(f, "rumour")
		check("rumour points at a real place", f.log[-1].contains("km"), f.log[-1])
		var x0 := f.lp
		await frames(400)
		var moved := false
		for p in folk:
			if p.lp.distance_to(q) > 60.0:
				check("nobody wanders far from the settlement", false)
			if not p.get_meta("fixed", false) and not p.path.is_empty() or p.lp.distance_to(x0) > 0.1:
				moved = true
		check("walkers walk", moved)
	# routines: at 23:00 the locals head indoors (homes), at 19:30 for the cantina; the way in is a doorway on the south wall
	var tf: TownFolk = null
	for n in main.get_children():
		if n is TownFolk:
			tf = n
	check("the town folk node exists", tf != null)
	if tf != null:
		main.systems.clock.hour = 23.0
		var rooms: Array = []
		for b in TownPlan.buildings(pl.settlements[0]["plan"]):
			rooms.append(Rect2(q + (b["c"] as Vector2) - Vector2(b["w"], b["d"]) * 0.5, Vector2(b["w"], b["d"])))
		var inside := 0
		for t in 6:
			for p in folk:
				if not p.get_meta("fixed", false) and p.arrived():
					p.dwell = 0.0
			await frames(500)
			inside = 0
			for p in folk:
				for r in rooms:
					if r.has_point(p.lp) and not p.get_meta("fixed", false):
						inside += 1
			if inside > 0:
				break
		check("at night some locals are inside a building (%d)" % inside, inside > 0 or (pl.settlements[0]["plan"]["parts"].size() < 1))
	main.captain.global_position = Vector3(q.x + 400.0, pl.height_at(q.x + 400.0, q.y) + 0.3, q.y)
	await frames(120)
	var left := 0
	for p in main.people.everyone:
		if p.id.begins_with("tf"):
			left += 1
	check("people leave when he walks away (%d left)" % left, left == 0)
	# an extra (small) cave: its rock is built, the cave loads when he is near, and he can step in
	main.queue_free()
	await frames(3)
	var cv: Dictionary = {}
	for p in map.places_of("cave"):
		if p.get("minor", false) and p["pos"].length() < 250000.0:
			cv = p
			break
	check("an extra cave exists", not cv.is_empty())
	PlanetMain.next_anchor = cv["pos"] + Vector2(90, 90)
	var m2 = load("res://planet_game.tscn").instantiate()
	root.add_child(m2)
	await frames(6)
	var p2: PlanetStream = m2.place
	var cq: Vector2 = cv["pos"] - p2.anchor
	wt = 0
	while (p2.cave_lips.is_empty() or m2.cave == null) and wt < 3000:
		m2.captain.global_position = Vector3(cq.x, p2.height_at(cq.x, cq.y) + 0.3, cq.y + 18.0)
		await frames(1)
		wt += 1
	check("cave rock built for the extra cave", not p2.cave_lips.is_empty())
	check("cave place loaded near it", m2.cave != null)
	print("town_folk_test: %d ok, %d failed" % [ok, bad])
	quit(1 if bad > 0 else 0)
