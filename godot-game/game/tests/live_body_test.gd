extends SceneTree
## The live body keeps its word: godot --headless --fixed-fps 60 --script tests/live_body_test.gd
var bad := 0
var at := Vector3.ZERO
func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	bad += 0 if ok else 1
func _initialize() -> void:
	_go.call_deferred()
func body(look := "own") -> LiveBody:
	var b := LiveBody.new()
	root.add_child(b)
	b.wear(Wardrobe.LOOKS[look])
	at = Vector3.ZERO
	return b
func run(b: LiveBody, sec: float, mv := "idle", v := 0.0) -> void:
	var ph := 0.0
	for i in int(sec * 60.0):
		ph = fposmod(ph + (v / 60.0 / float(BodyData.moves[mv]["dist"]) if v > 0.0 else 0.005), 1.0)
		if not b.down:
			at += Vector3(b.drift.x, 0, b.drift.y) / 60.0 + Vector3(0, 0, v / 60.0)
		at += b.carried
		b.carried = Vector3.ZERO
		at.y = b.height(at.x, at.z)
		b.step(1.0 / 60.0, at, Vector2(0, 1), mv, ph, v)
func _go() -> void:
	await process_frame
	BodyData.ready_up()
	check(BodyData.n == 47 and BodyData.moves.size() > 60, "skeleton and moves: %d joints, %d moves" % [BodyData.n, BodyData.moves.size()])
	for p in Wardrobe.SLOT:
		if not BodyData.pieces.has(p):
			check(false, "no piece " + p)
	for l in Wardrobe.LOOKS:
		for p in Wardrobe.LOOKS[l]:
			check(Wardrobe.SLOT.has(p), "%s wears %s" % [l, p]) if not Wardrobe.SLOT.has(p) else null
	var b := body()
	run(b, 1.0)
	check(absf(b.joint("foot.L").y - LiveBody.ANKLE) < 0.05 and absf(b.joint("foot.R").y - LiveBody.ANKLE) < 0.05, "stands with both feet on the ground (%.3f, %.3f)" % [b.joint("foot.L").y, b.joint("foot.R").y])
	# a step under one foot
	b.ground = func(x: float, _z: float) -> float: return 0.2 if x > 0.0 else 0.0
	at = Vector3(-0.001, 0, 0)
	for i in 60:
		b.step(1.0 / 60.0, at, Vector2(0, 1), "idle", 0.2, 0.0)
	var hi := maxf(b.joint("foot.L").y, b.joint("foot.R").y)
	var lo := minf(b.joint("foot.L").y, b.joint("foot.R").y)
	check(hi - lo > 0.14, "one foot up on a step, the other below (%.2f)" % (hi - lo))
	b.ground = Callable()
	run(b, 0.5)
	# pushed: gives way and catches himself
	var was := at
	b.shove(Vector2(2.5, 0))
	run(b, 1.2)
	check(not b.down and at.distance_to(was) > 0.15, "a shove moves him %.2f m and he keeps his feet" % at.distance_to(was))
	b.shove(Vector2(4.6, 0))
	run(b, 0.3)
	check(b.down, "a hard one knocks him down")
	run(b, 0.9)
	check(b.joint("head").y < 0.75, "he lies (head at %.2f m)" % b.joint("head").y)
	run(b, 6.0)
	check(not b.down and b.joint("head").y > 1.45, "and gets up again (head at %.2f m)" % b.joint("head").y)
	# wind
	run(b, 0.5, "walk", 1.6)
	b.wind = Vector3(0, 0, -20)
	run(b, 1.5, "walk", 1.2)
	check(b.joint("neck01").z - b.joint("root").z > 0.08, "leans into a headwind (%.2f m)" % (b.joint("neck01").z - b.joint("root").z))
	b.wind = Vector3.ZERO
	# clothes
	var s := b.change(Wardrobe.LOOKS["cold"])
	check(s > 1.0 and s < 9.0, "changes into the cold look in %.1f s" % s)
	run(b, s + 0.3)
	check(b.worn.has("parka") and not b.worn.has("bomber") and not b.dressing(), "and wears it: " + ", ".join(b.worn))
	b.swap("top", "bomber")
	run(b, 3.0)
	check(b.worn.has("bomber") and not b.worn.has("parka") and b.worn.has("furhood"), "one piece alone: " + ", ".join(b.worn))
	# every move holds together
	var worst := 0.0
	for m in BodyData.moves:
		for k in 5:
			b.step(1.0 / 60.0, at, Vector2(0, 1), m, k / 5.0, 0.0)
			for j in BodyData.n:
				var p: Vector3 = b._P[j]
				worst = maxf(worst, p.length()) if p.is_finite() else 99.0
	check(worst < 3.0, "every move keeps him in one piece (furthest joint %.2f m)" % worst)
	print("DONE %d failed" % bad)
	quit(bad)
