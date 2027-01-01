extends SceneTree
## Steps by the ground (01-01): each ground presses, throws up, slows and sounds its own way, for him and everyone else.
## xvfb-run -a godot --rendering-driver opengl3 --fixed-fps 30 --disable-render-loop --path . -s res://tests/v3_steps_test.gd
const G := preload("res://pixel/library/ground_kind.gd")
var main
var fails := 0


func ok(c: bool, t: String) -> void:
	print("PASS " if c else "FAIL ", t)
	fails += 0 if c else 1


func _initialize() -> void:
	_run()


func _wait(n: int) -> void:
	for i in n:
		await process_frame


func _start(o: Dictionary) -> void:
	if main != null:
		main.queue_free()
		await _wait(2)
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "new": "1", "time_run": "0", "wx": "0", "fly": "0", "welcome": "0", "traffic": "0"}.merged(o, true))
	root.add_child(main)
	await _wait(30)


## the kind the last print of a walker at q was pressed into (from the picture the ground reads), and its load
func _print(q: Vector2, foot: float) -> Array:
	var tm: TrailMap = main.trail
	var at := q + Vector2(0, 1) * 0.13 * foot
	var c := Vector2i(((at - tm.origin) / tm.TEXEL).floor())
	var a := roundi(tm.pimg.get_pixelv(c).a * 255.0)
	return [(a - 96) % 80 / 8, (a - 96) % 8, a >= 176] if a >= 96 else [-1, 0, false]


## a spot of this kind within r metres of him
func _spot(kind: int, r := 260.0) -> Vector2:
	var c: Vector3 = main.captain.global_position
	seed(3)
	for i in 3000:
		var q := Vector2(c.x + randf_range(-r, r), c.z + randf_range(-r, r))
		var g := G.at(main, q.x, q.y)
		if g.kind == kind and g.wet <= 0.0 and G.at(main, q.x + 1.0, q.y).kind == kind:
			return q
	return Vector2.INF


func _run() -> void:
	await _start({"at": "-80,56"})
	var f: V3Steps = main.footfall
	var tm: TrailMap = main.trail
	ok(G.at(main, -80, 56).kind == G.SAND and G.at(main, 62, -15).kind == G.PACK and G.at(main, 0, 20).kind == G.HARD and G.at(main, 1880, 137).kind == G.GRASS \
			and G.at(main, 1355, 319).kind == G.LITTER and G.at(main, 1068, 166.6).kind == G.MUD, "Halden: sand, town earth, pad, meadow, forest and mud are told apart")
	# a boot print says what it is in, left and right, walking and running
	var q := Vector2(-80, 56)
	tm.boot(q, Vector2(1, 0), 1.0, 0.5, "a", 0.0)
	ok(_print(q, 1.0) == [G.SAND, 0, true], "sand: a right print that says sand %s" % str(_print(q, 1.0)))
	tm.boot(q + Vector2(1, 0), Vector2(1, 0), -1.0, 0.5, "a", 1.0)
	ok(_print(q + Vector2(1, 0), -1.0) == [G.SAND, 7, false], "and a left one of a run")
	for i in 4:
		f.step("b", q, Vector2(1, 0), 0.0)
	main.captain.global_position = Vector3(20, 0, 17)
	await _wait(3)
	# clean boots leave nothing on the pad, sandy ones sand that wears off
	tm.boot(Vector2(31, 17), Vector2(1, 0), 1.0, 0.5, "clean", 0.0)
	ok(_print(Vector2(31, 17), 1.0)[0] == -1, "clean boots leave nothing on the pad")
	var n := 0
	for i in 14:
		var p := Vector2(30 - i, 17)
		tm.boot(p, Vector2(1, 0), 1.0, 0.5, "b", 0.0)
		n += 1 if _print(p, 1.0) == [G.HARD, V3Steps.C_SAND, true] else 0
	ok(n >= 5 and n <= 12, "sandy boots print sand on the pad, and it wears off (%d steps)" % n)
	# what each ground throws up
	var t := {}
	for e in [["sand", Vector2(-76, 58)], ["pad", Vector2(20, 17)], ["meadow", Vector2(1880, 137)], ["forest", Vector2(1355, 319)]]:
		main.captain.global_position = Vector3(e[1].x, main.ground.height_at(e[1].x, e[1].y), e[1].y)
		f.boots.clear()
		f.thrown.clear()
		for i in 20:
			f.step("t", e[1] + Vector2(i * 0.1, 0), Vector2(1, 0), 1.0)
		t[e[0]] = f.thrown.duplicate()
	ok(t["sand"].get(0, 0) > 60 and t["sand"].get(0, 0) < 200 and t["sand"].get(2, 0) == 0, "running in sand: grains %s" % str(t["sand"]))
	ok(t["pad"].is_empty(), "on the pad: nothing")
	ok(t["meadow"].get(2, 0) > 15 and t["meadow"].get(2, 0) < 70 and t["meadow"].get(0, 0) == 0, "in the meadow: torn blades, no dust %s" % str(t["meadow"]))
	ok(t["forest"].get(2, 0) > 25 and t["forest"].get(2, 0) < 90 and t["forest"].get(0, 0) == 0, "in the forest: leaves, no dust %s" % str(t["forest"]))
	f.thrown.clear()
	f.step("t", Vector2(1300, 319), Vector2(1, 0), 1.0)
	ok(f._mat in main._pieces_mats, "what flies is in the same light as the ground (lamps, clouds, shade)")
	ok(f.thrown.is_empty(), "nobody sees a step 50 m away: nothing thrown")
	f.thrown.clear()
	main.play.surface._soaked = 1.0
	main.play.surface._seen_t = 1e9
	main.captain.global_position = Vector3(-80, 0, 56)
	for i in 20:
		f.step("t", Vector2(-80, 56), Vector2(1, 0), 1.0)
	ok(f.thrown.get(0, 0) == 0 and f.thrown.get(1, 0) > 10 and f.boots["t"][0] == V3Steps.C_MUD, "after rain: no dust, wet flecks, muddy boots %s" % str(f.thrown))
	# the lands
	for e in [["lava", G.ASH, V3Steps.C_ASH], ["salt", G.SALT, V3Steps.C_SALT], ["canyon", G.RED, V3Steps.C_RED], ["grass", G.GRASS, 0], ["jungle", G.LITTER, V3Steps.C_SOIL], ["snow", G.SNOW, V3Steps.C_WATER]]:
		await _start({"go": e[0], "t": "14"})
		f = main.footfall
		var s := _spot(e[1])
		ok(s != Vector2.INF, "%s: the ground there is %s" % [e[0], G.NAMES[e[1]]])
		if s == Vector2.INF:
			continue
		main.captain.global_position = Vector3(s.x, main.ground.height_at(s.x, s.y), s.y)
		f.thrown.clear()
		for i in 4:
			f.step("x", s, Vector2(1, 0), 0.0)
		ok(f.boots["x"][0] == e[2], "  boots bring it along %s, thrown %s" % [str(f.boots["x"]), str(f.thrown)])
		var snd: StringName = main.play.sound.surface_at(main.captain.global_position, main.ground.kinds_at(s.x, s.y))
		ok(snd == [&"", &"", &"salt", &"ash", &"litter", &"grass", &"", &"snow", &"", &"red"][e[1]], "  and it sounds like %s" % snd)
		if e[0] == "lava":
			ok(f.thrown.get(0, 0) > 25 and f.thrown.get(0, 0) < 70, "  ash: a low puff even at a walk, no more (%d in four steps)" % f.thrown.get(0, 0))
			await _wait(40)
			main._stick = Vector2.ZERO
			var sf: V3Surface = main.play.surface
			var go: Dictionary = sf.loose(main.captain.global_position)
			ok(go["pace"] < 0.97 and sf.pace(main.captain.global_position) < 0.97, "  it slows him (%.2f)" % sf.pace(main.captain.global_position))
			ok(main.cs.position.y < -0.01 and main.cs.ground == &"sand", "  he sinks in (%.3f) and walks the loose-ground walk" % main.cs.position.y)
			# someone else, the same rules
			main.play.crew.join_team()
			await _wait(20)
			var who = null
			for nm in main.play.crew.members():
				var c: Dictionary = main.play.crew.members()[nm]
				if c["node"].visible or who == null:
					who = c
			var cs = who["cs"]
			cs.global_position = Vector3(s.x, main.ground.height_at(s.x, s.y), s.y)
			for i in 90:
				sf.feel(cs, 0.3, 1.5, 0)
			var st := sf.of(cs)
			ok(cs.ground == &"sand" and float(st["dirt"]) > 0.2 and not st["muddy"], "  the crew too: same walk, ash on their boots (%.2f)" % float(st["dirt"]))
			var col: Color = cs.coat.mud_col
			ok(absf(col.r - col.b) < 0.06, "  grey, not brown %s" % str(col))
	print("DONE fails=%d" % fails)
	quit(1 if fails > 0 else 0)
