extends SceneTree
## The animals of every land (01-01, pixel/fauna.gd): all twelve lands have some, they stand on the ground that is drawn,
## the same herds are there when he comes back, they run, charge, hunt, take wing and climb, a scan and the field guide
## name them, nothing is drawn before its pictures are here, and it costs little. godot --headless --fixed-fps 30 --path .
## -s res://tests/fauna_test.gd
var main
var fa
var bad := 0
func _initialize() -> void:
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "time_run": "0", "t": "10", "wx": "0", "welcome": "0", "fly": "0", "go": "grass", "squad": "pick"})
	root.add_child(main)
	run()
func ok(c: bool, t: String) -> void:
	print("  ok   " if c else "  FAIL ", t)
	bad += 0 if c else 1
func frames(n: int) -> void:
	for i in n:
		await process_frame
## alone with one herd
func only(kind: String, off: Vector2, n := 0) -> Dictionary:
	fa.groups.clear()
	for k in range(-9, 10):                       # (and nobody else comes)
		for j in range(-9, 10):
			fa.cells[Vector2i(((fa._focus + fa._org()) / fa.CELL).floor()) + Vector2i(k, j)] = true
	return fa.add(kind, here() + off, n)
func here() -> Vector2:
	return Vector2(main.captain.global_position.x, main.captain.global_position.z)
func put(p: Vector2) -> void:
	main.captain.global_position = Vector3(p.x, main.ground.height_at(p.x, p.y), p.y)
func until(f: Callable, n: int) -> bool:
	for i in n:
		await process_frame
		if f.call():
			return true
	return false
func run() -> void:
	RenderingServer.render_loop_enabled = false
	# --- the book
	var all := {}
	for l in FaunaKits.LANDS:
		for e in FaunaKits.LANDS[l]:
			all[e[0]] = true
	ok(FaunaKits.LANDS.size() == 13 and all.keys().all(func(k): return FaunaKits.KINDS.has(k)), "every land has its list, and every kind on it is known")
	var art: Array = FaunaKits.KINDS.keys().filter(func(k): return ["", "_fine"].any(func(e): return not FileAccess.file_exists(Fauna.DIR + k + e + ".bin")) or not FileAccess.file_exists(Fauna.DIR + k + ".json"))
	ok(art.is_empty(), "every kind has its pictures %s" % [art])
	# --- late pictures
	OutfitPack.slow["fauna_grass"] = Time.get_ticks_msec() + 1000000
	await until(func(): return main.get("fauna") != null, 200)
	fa = main.fauna
	await frames(40)
	fa.tame = true
	var g0: Dictionary = only("drumback", Vector2(6, -6))         # (in the middle of a narrow picture)
	await frames(20)
	ok(not fa.art_ready("drumback") and (not fa.art.has("drumback") or not fa.art["drumback"].has("mi")), "nothing is drawn while its pictures are on their way")
	OutfitPack.slow.clear()
	await frames(30)
	ok(fa.art_ready("drumback") and fa.art["drumback"]["mm"].visible_instance_count > 0, "and the herd is there once they come")
	# --- on the ground
	var off := 0.0
	for a in g0["who"]:
		if not is_nan(a["y"]) and a["sink"] == 0.0:
			off = maxf(off, absf(a["y"] - main.ground.height_at(a["p"].x, a["p"].y)))
	ok(off < 0.02, "they stand on the ground that is drawn (%.3f m off)" % off)
	# --- the same herds again
	var seen := []
	for turn in 2:
		fa.groups.clear()
		fa.cells.clear()
		for i in 60:
			fa._crowd()
		var l := []
		for g in fa.groups:
			l.append("%s %d" % [g["kind"], g["who"].size()])
		l.sort()
		seen.append(l)
	ok(seen[0].size() > 2 and seen[0] == seen[1], "he comes back to the same herds (%s)" % ", ".join(seen[0]))
	# --- they run
	fa.tame = false
	var g: Dictionary = only("reedhorn", Vector2(30, 0))
	await frames(20)
	ok(g["state"] != "flee", "30 m off a herd grazes on")
	put(g["at"] + Vector2(-8, 0))
	await frames(8)
	ok(g["state"] == "flee", "8 m off it runs")
	var a0: Dictionary = g["who"][0]
	var d0: float = a0["p"].distance_to(here())
	var gone: bool = await until(func(): return a0["p"].distance_to(here()) > d0 + 14.0, 400)
	ok(gone and a0["mv"] == "run", "and is far off soon after (%d m)" % int(a0["p"].distance_to(here())))
	g = only("reedhorn", Vector2(50, 0))
	await frames(4)
	fa.scare(here(), 75.0)
	ok(g["state"] == "flee", "a shot sends a herd off")
	# --- it charges
	g = only("drumback", Vector2(22, 0))
	await frames(5)
	put(fa._closest(g, here())[0]["p"] + Vector2(-6, 0))
	var warned: bool = await until(func(): return g["state"] == "warn", 40)
	var hit: bool = await until(func(): return fa.hits > 0, 260)
	ok(warned and hit, "a bold one warns, and then it charges")
	# --- the hunt
	fa.tame = true
	g = only("reedhorn", Vector2(60, 0), 9)
	var h: Dictionary = fa.add("goldhound", here() + Vector2(60, 50), 5)
	h["hungry"] = 0.0
	var ran: bool = await until(func(): return h["state"] == "chase", 3000)
	var over: bool = await until(func(): return h["state"] in ["feast", "calm", "move"], 3000)
	ok(ran and over and g["state"] in ["flee", "watch", "calm", "move"], "gold hounds run a herd down or let it go (kills %d)" % fa.kills)
	fa.tame = false
	# --- a scan and the field guide
	g = only("tallneck", Vector2(20, 0), 3)
	await frames(10)
	var near: Array = fa.near(here(), 60.0)
	ok(near.size() == 1 and near[0][1] == "tallneck" and near[0][2] == 3, "a scan finds the herd and how many")
	var life: Array = main.play.scan._gather_life(here(), 60.0, "hand").filter(func(e): return e["name"] == "Tallnecks")
	ok(life.size() == 1 and main.play.scan._about(life[0])[0] == "Tallnecks", "and it names them: %s" % [main.play.scan._about(life[0]) if not life.is_empty() else []])
	await frames(15)
	ok(main.play.world.field_guide().any(func(e): return e["title"] == "Tallneck"), "the field guide has a page on them: %s" % [V3World.page("tallneck")])
	ok(main.play.world.radar(80.0).any(func(e): return e["name"] == "Tallnecks"), "the radar names them too")
	# --- the numbers step along
	var at: Vector2 = g["who"][0]["p"]
	fa.shift(Vector2(-4096, 4096))
	ok(g["who"][0]["p"].distance_to(at + Vector2(-4096, 4096)) < 0.01 and g["at"].distance_to(here()) > 4000.0, "they step along with the numbers")
	fa.shift(Vector2(4096, -4096))
	# --- what it costs
	fa.groups.clear()
	for k in ["reedhorn", "drumback", "tallneck", "strider", "reedhorn", "drumback", "drumback", "reedhorn", "strider"]:
		fa.add(k, here() + Vector2.RIGHT.rotated(fa.groups.size()) * 45.0)
	await frames(20)
	var t := 0
	var worst := 0
	for i in 90:
		var t0 := Time.get_ticks_usec()
		fa._process(1.0 / 30.0)
		var u := Time.get_ticks_usec() - t0
		t += u
		worst = maxi(worst, u)
		await process_frame
	ok(t / 90 < 4000, "%d animals cost %.2f ms a picture (worst %.2f)" % [fa.count(), t / 90000.0, worst / 1000.0])
	var bytes := 0
	for k in fa.art:
		if fa.art[k].has("json"):
			var s: Dictionary = fa.art[k]["json"]["base"]
			bytes += int(s["w"]) * int(s["h"]) * 2
	ok(bytes < 2800000, "the grassland's animals hold %.1f MB of pictures" % (bytes / 1048576.0))
	print("FAUNA ", "FAIL %d" % bad if bad > 0 else "PASS")
	quit(1 if bad > 0 else 0)
