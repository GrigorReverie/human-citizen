extends SceneTree
## One land's animals (01-01): godot --headless --fixed-fps 30 --path .
##   -s res://tests/fauna_lands_test.gd -- go=desert|dunes|salt|canyon|high|forest|grass|snow|wetland|coast|sea|jungle|lava
## Herds are about in it, each stands where its kind belongs, and every kind of that land lives through a minute of calm,
## a fright and a night without an error: waders take wing and land again, climbers go up a trunk.
var main
var fa
var bad := 0
var go := "jungle"
func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("go="):
			go = a.substr(3)
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	# (the seashore of the book lies in open water: this is the nearest beach)
	main.set_meta("opts", {"save": "0", "time_run": "0", "t": "10", "wx": "0", "welcome": "0", "fly": "0", "go": "51.0222,28.96338" if go == "coast" else "coast" if go == "sea" else go, "squad": "pick"})
	root.add_child(main)
	run()
func ok(c: bool, t: String) -> void:
	print("  ok   " if c else "  FAIL ", go, ": ", t)
	bad += 0 if c else 1
func here() -> Vector2:
	return Vector2(main.captain.global_position.x, main.captain.global_position.z)
func run() -> void:
	RenderingServer.render_loop_enabled = false
	for i in 40:
		await process_frame
	fa = main.fauna
	fa.tame = true
	# his first step into a land: something that lives there is in sight, or walks in when he came by ship
	if go != "sea":
		var seen := []
		for g in fa.groups:
			for a in g["who"]:
				if fa._in_picture(a["p"]) and not a["k"] in seen:
					seen.append(a["k"])
		ok(not seen.is_empty(), "somebody is in the picture on the first arrival %s" % [seen])
		fa.groups.clear()
		fa._been.clear()
		fa._came = 0.0
		fa._greet()
		var g1: Dictionary = fa.groups[0] if not fa.groups.is_empty() else {}
		ok(go in ["lava", "salt", "wetland", "coast"] or not g1.is_empty() and g1["state"] == "move" and not fa._in_picture(fa._mean(g1)), "and comes walking in after a landing (%s, %.0f m)" % [g1.get("kind", "nobody"), fa._mean(g1).distance_to(here()) if not g1.is_empty() else -1.0])
	# who is about in the 2 km round him
	fa.groups.clear()
	var o: Vector2 = fa._org()
	var c := Vector2i(((here() + o) / fa.CELL).floor())
	var many := 0
	var who := {}
	var squares := 0
	var wrong := []
	for j in range(-8, 9):
		for i in range(-8, 9):
			fa.groups.clear()
			fa._settle(c + Vector2i(i, j), o)
			squares += 1 if not fa.groups.is_empty() else 0
			for g in fa.groups:
				many += g["who"].size()
				who[g["kind"]] = int(who.get(g["kind"], 0)) + 1
				if FaunaKits.KINDS[g["kind"]]["body"] in ["sky", "flock", "sea"]:
					continue
				for a in g["who"]:
					if not fa._step_ok(a["k"], fa.land(a["p"])) and a["p"] != g["at"]:
						wrong.append([a["k"], fa.land(a["p"])])
	ok(many > 20 or go == "sea" and many > 0, "%d animals in %d of 289 squares: %s" % [many, squares, who])
	ok(wrong.size() * 50 <= many, "they stand where they belong (%d do not: %s)" % [wrong.size(), wrong.slice(0, 3)])
	# every kind of the land, near him
	fa.groups.clear()
	var kinds: Array = FaunaKits.LANDS[go].map(func(e): return e[0])
	for k in kinds:
		var at: Vector2 = fa._spot(FaunaKits.KINDS[k]["where"], here(), 20.0, 60.0, 200)
		if FaunaKits.KINDS[k].has("climbs"):           # (near a tree they can climb, or it would be luck)
			for e in main.play.props.near(here(), 80.0):
				if String(e.get("id", "")) in Fauna.CLIMBED and e["pos"].distance_to(here()) > 20.0:
					at = e["pos"] + Vector2(4, 0)
					break
		fa.add(k, at if at != Vector2.INF else here() + Vector2(30, 0))
	var up := false
	var flew := false
	var lost := []
	for part in ["calm", "fright", "night"]:
		if part == "night":
			main.hour = 23.0
		if part == "fright":
			fa.scare(here(), 200.0)
		for i in 500:
			await process_frame
			for g in fa.groups:
				for a in g["who"]:
					up = up or a.has("tree") and a["h"] > 2.0
					flew = flew or a["st"] == "fly" and a["h"] > 2.0
					if (is_nan(a["p"].x) or is_nan(a["face"].x) or a["p"].distance_to(here()) > 900.0) and not a["k"] in lost:
						lost.append(a["k"])
	ok(lost.is_empty(), "calm, a fright and a night went well %s" % [lost])
	if kinds.any(func(k): return FaunaKits.KINDS[k]["body"] == "wade"):
		ok(flew, "the waders took wing")
	if "leaper" in kinds:
		ok(up, "the climbers went up a trunk")
	var late: Array = kinds.filter(func(k): return not fa.art_ready(k) and fa.groups.any(func(g): return g["kind"] == k))
	ok(late.is_empty(), "every picture is in %s" % [late])
	var bytes := 0
	for k in fa.art:
		if fa.art[k].has("json"):
			bytes += int(fa.art[k]["json"]["base"]["w"]) * int(fa.art[k]["json"]["base"]["h"]) * 2
	ok(bytes < 2800000, "all its kinds at once hold %.2f MB" % (bytes / 1048576.0))
	print("FAUNA LANDS ", go, " ", "FAIL %d" % bad if bad > 0 else "PASS")
	quit(1 if bad > 0 else 0)
