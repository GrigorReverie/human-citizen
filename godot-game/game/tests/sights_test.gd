extends SceneTree
## The land's natural sights (01-01): do people stand on the ground that is drawn there, and do they do what they look like?
## heights: drawn: xvfb-run -a -s "-screen 0 393x852x24" godot --path . --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 -s res://tests/sights_test.gd -- part=0..4
## late:    (the pictures come after he does, as in a browser) as rules, with part=late
## rules:   godot --headless --path . --fixed-fps 30 -s res://tests/sights_test.gd -- part=rules
const SETS := [["lava", "forest"], ["high", "grass"], ["snow", "wetland"], ["canyon", "dunes", "salt"], ["old_ember", "thunder", "serpent"]]
var main
var bad := 0
var part := "rules"


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("part="):
			part = a.substr(5)
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "time_run": "1" if part == "rules" else "0", "t": "10.5", "wx": "0", "welcome": "0", "zoom": "14", "traffic": "0", "squad": "pick"})
	root.add_child(main)
	_run()


func _wait(n: int, draw := 0) -> void:
	for i in n:
		RenderingServer.render_loop_enabled = i >= n - draw      # (it needs --fixed-fps)
		await process_frame


func _ok(yes: bool, what: String) -> void:
	print("  ok   " if yes else "  FAIL ", what)
	bad += 0 if yes else 1


func _go(id: String) -> Vector2:
	for s in main.jump_spots():
		if s["id"] in [id, "wonder_" + id]:
			main.jump_to(s["ll"])
			for k in 900:
				await _wait(1)
				if not main.jumper.busy:
					break
			await _wait(10)
			main.ground.planet.sights.step(main.here_xz(), true)
			var si: PlanetSights = main.ground.planet.sights
			if si.wonder.get("id", "") == id:
				return Vector2(si.wonder["x"], si.wonder["z"])
			return main.ground.planet.here_of(s["ll"], main.here_xz())
	_ok(false, id + " is no place to go to")
	return Vector2.ZERO


func _put(at: Vector2) -> void:
	main.captain.position = Vector3(at.x, main.ground.height_at(at.x, at.y), at.y)
	main.rig.snap()


## the shadow's height picture, which the ground shader draws itself, against where people stand
func _look(what: String, at: Vector2) -> void:
	_put(at)
	main.pieces.visible = false
	await _wait(6, 1)
	_put(at)
	main.hf.mark_dirty()
	await _wait(8, 5)
	var hf = main.hf
	var img: Image = hf.top_vp.get_texture().get_image()
	var n := img.get_width()
	var ds := []
	for j in 21:
		for i in 21:
			var px := Vector2i(floori((at.x + (i - 10) * 1.7 - hf.origin.x) / hf.extent * n), floori((at.y + (j - 10) * 1.7 - hf.origin.y) / hf.extent * n))
			if not Rect2i(0, 0, n, n).has_point(px):
				continue
			var q := img.get_pixelv(px)
			var y: float = hf.z0 + (q.r8 * 256.0 + q.g8) / 65535.0 * (hf.z1 - hf.z0)
			var w := Vector2(hf.origin.x + (px.x + 0.5) / n * hf.extent, hf.origin.y + (px.y + 0.5) / n * hf.extent)
			if main.ground.kinds_at(w.x, w.y).g > 0.0:
				continue
			var steep: float = absf(main.ground.height_at(w.x + 1.0, w.y) - main.ground.height_at(w.x - 1.0, w.y)) + absf(main.ground.height_at(w.x, w.y + 1.0) - main.ground.height_at(w.x, w.y - 1.0))
			if steep < 0.7:                       # (on a wall one cell of the picture spans metres)
				ds.append(y + 0.05 - main.ground.height_at(w.x, w.y))
	main.pieces.visible = true
	if ds.size() < 40:
		print("  --   %s: all wall or water" % what)
		return
	ds.sort()
	_ok(absf(ds[ds.size() / 2]) < 0.05 and ds[ds.size() / 10] > -0.2 and ds[ds.size() * 9 / 10] < 0.2,
			"%-22s drawn ground and feet agree (%.1f cm, most %.1f to %.1f, %d spots)" % [what, ds[ds.size() / 2] * 100.0, ds[ds.size() / 10] * 100.0, ds[ds.size() * 9 / 10] * 100.0, ds.size()])


func _run() -> void:
	await _wait(60, 1)
	if part == "rules":
		await _rules()
	elif part == "late":
		await _late()
	else:
		for id in SETS[int(part)]:
			var c: Vector2 = await _go(id)
			var si: PlanetSights = main.ground.planet.sights
			if id in ["old_ember", "thunder", "serpent"]:
				_ok(si.wonder.get("id", "") == id, id + " is there")
				for o in [Vector2(0, 0), Vector2(0.11, -0.07), Vector2(-0.16, 0.12), Vector2(0.2, 0.2), Vector2(-0.3, -0.05)]:
					await _look(id, c + o * float(si.wonder["size"]))
				continue
			var near: Array = si.near(c, 8)
			near.sort_custom(func(a, b): return a["at"].distance_squared_to(c) < b["at"].distance_squared_to(c))
			_ok(near.size() > 1, "%s has sights (%s)" % [id, ", ".join(near.map(func(e): return e["id"]))])
			for e in near.slice(0, 5):
				await _look(id + " " + e["id"], e["at"] + Vector2(0.14, -0.05) * float(e["size"]))
			# the river nearest to him, on its bank
			for k in 4000:
				var q := c + Vector2(sqrt(float(k)) * 40.0, 0).rotated(k * 2.4)
				if si.flow(q.x, q.y).length() > 0.5 and main.ground.kinds_at(q.x, q.y).g > 0.2:
					var f := si.flow(q.x, q.y).orthogonal().normalized()
					await _look(id + " river bank", q + f * 22.0)
					break
	print("DONE %d wrong" % bad)
	quit(1 if bad > 0 else 0)


## the spot of a sight where its picture says something holds
func _find(e: Dictionary, f: Callable) -> Vector2:
	for k in 9000:
		var q: Vector2 = e["at"] + Vector2(sqrt(float(k)) * 1.4, 0).rotated(k * 2.4)
		if q.distance_to(e["at"]) > float(e["size"]) * 0.5:
			break
		if f.call(q):
			return q
	return Vector2.INF


## he is there and stands still, and only then the pictures come (01-01: the volcano never showed in a browser)
func _late() -> void:
	for o in ["sights", "wonder_thunder"]:
		OutfitPack.slow[o] = 1 << 40
	var at := await _go("thunder")
	var si: PlanetSights = main.ground.planet.sights
	_ok(si.wonder.is_empty() and not si.ready, "without its pictures the land is plain")
	_put(at)
	await _wait(60)
	var was: float = main.ground.height_at(at.x, at.y)
	OutfitPack.slow.erase("sights")
	await _wait(40)
	_ok(si.ready and si.wonder.is_empty(), "the small ones come first")
	OutfitPack.slow.erase("wonder_thunder")
	for k in 200:
		await _wait(1)
		OS.delay_msec(5)
	_ok(si.wonder.get("id", "") == "thunder", "the falls stand there once theirs are here, though he never moved")
	_ok(absf(main.ground.height_at(at.x, at.y) - was) > 1.0, "and the ground took their shape (%.1f m)" % (main.ground.height_at(at.x, at.y) - was))


func _rules() -> void:
	var w = main.play.world
	var sf: V3Surface = main.play.surface
	_ok(w.sights.is_empty(), "no sight is known at the start")
	# lava
	var c: Vector2 = await _go("old_ember")
	var si: PlanetSights = main.ground.planet.sights
	var e := {"at": c, "size": 2600.0}
	_ok(main.place_name() != "", "he is at " + main.place_name())
	var lava := Vector2.INF
	for k in 20000:
		var q := c + Vector2(sqrt(float(k)) * 7.0, 0).rotated(k * 2.4)
		if si.barred(q.x, q.y):
			lava = q
			break
	_ok(lava != Vector2.INF, "Old Ember has lava")
	_ok(main._solid(Vector3(lava.x, 0, lava.y)) and not main.walker().open(Vector3(lava.x, 0, lava.y)), "nobody walks into it")
	_ok(sf.water_at(Vector3(lava.x, 0, lava.y)) == 0.0, "lava is no water")
	var edge := lava
	while si.barred(edge.x, edge.y):
		edge += Vector2(0.5, 0.2)
	_ok(si.heat(edge.x + 0.3, edge.y) > 0.8 and si.heat(edge.x + 200.0, edge.y + 200.0) <= 1.0, "it is hot at its edge (%.2f)" % si.heat(edge.x + 0.3, edge.y))
	_put(edge + Vector2(0.3, 0.1))
	var was: float = main.play.body.wound
	await _wait(150)
	_ok(main.play.body.wound > was, "its heat hurts him (%.3f)" % (main.play.body.wound - was))
	_ok(w.sights.any(func(s): return s["id"] == "wonder_old_ember"), "he has found it")
	_ok(w.places().any(func(p): return p["id"] == "wonder_old_ember" and p["known"]), "it is on his map")
	_ok(w.guide_me("wonder_old_ember").begins_with("Heading"), "and he can be guided back")
	var st: Dictionary = JSON.parse_string(JSON.stringify(w.save_state()))
	w.load_state(st)
	_ok(w.sights.any(func(s): return s["id"] == "wonder_old_ember"), "a saved game keeps it")
	# a hot spring, and a river that pulls
	for land in ["lava", "forest", "high", "jungle", "grass"]:
		c = await _go(land)
		for s in si.near(c, 14):
			if s["id"] == "spring" and not main.has_meta("bath"):
				var rim := _find(s, func(q): return si.liquid(q.x, q.y)[1] > 0.3 and si.liquid(q.x, q.y)[1] < 0.8)
				var mid := _find(s, func(q): return si.liquid(q.x, q.y)[1] > 2.6)
				if rim != Vector2.INF and mid != Vector2.INF:
					main.set_meta("bath", true)
					_ok(sf.water_temp(Vector3(rim.x, 0, rim.y)) in [38.0] and sf.water_temp(Vector3(mid.x, 0, mid.y)) > 60.0, "the spring is a bath at its rim and scalds in the middle (%.0f, %.0f C)" % [sf.water_temp(Vector3(rim.x, 0, rim.y)), sf.water_temp(Vector3(mid.x, 0, mid.y))])
			if s["id"] in ["falls", "cascade"] and not main.has_meta("fall"):
				var lip := _find(s, func(q): return sf.water_at(Vector3(q.x, 0, q.y)) > 0.3 and sf.flow_at(q.x, q.y).length() > 1.5)
				if lip != Vector2.INF:
					main.set_meta("fall", true)
					_ok(true, "the fall pulls: %.1f m/s, %s" % [sf.flow_at(lip.x, lip.y).length(), s["id"]])
		if not main.has_meta("river"):
			for k in 5000:
				var q := c + Vector2(sqrt(float(k)) * 40.0, 0).rotated(k * 2.4)
				if sf.water_at(Vector3(q.x, 0, q.y)) > 1.2 and sf.flow_at(q.x, q.y).length() > 0.9:
					main.set_meta("river", true)
					_put(q)
					await _wait(90)
					var p: Vector3 = main.captain.position
					_ok(Vector2(p.x, p.z).distance_to(q) > 1.0, "a river in the %s takes him along (%.1f m in 3 s), and he swims: %s" % [land, Vector2(p.x, p.z).distance_to(q), sf.of(main.cs)["swim"]])
					break
	for k in ["bath", "fall", "river"]:
		_ok(main.has_meta(k), "found a place to try: " + k)
	_ok(main.jump_spots().any(func(s): return s["group"] == "Natural sights near you"), "the testing menu offers the sights near him")
