extends SceneTree
## Pip's playtest of the shared mechanics library (mechanics/README.md): the world rules, the water bodies (pond +
## river), one set of water rules for the captain's walker and the NPCs, the engine blast on people, the shared
## move catalogue. Runs in the effects range:
##   godot --headless --fixed-fps 60 --path . -s res://tests/mechanics_test.gd

var lab
var fx: Fx
var cap
var passed := 0
var failed := 0


func _initialize() -> void:
	lab = load("res://fx/lab/fx_lab.tscn").instantiate()
	root.add_child(lab)
	_run()


func ok(cond: bool, what: String) -> void:
	if cond:
		passed += 1
		print("  pass  ", what)
	else:
		failed += 1
		print("  FAIL  ", what)


func wait(sec: float) -> void:
	var t0: float = fx.now
	while fx.now - t0 < sec:
		await process_frame


func walk(points: Array, limit := 6000) -> void:
	cap.auto_path.clear()
	for p in points:
		cap.auto_path.append(p)
	var guard := 0
	while not cap.auto_path.is_empty() and guard < limit:
		guard += 1
		await process_frame


func _run() -> void:
	await process_frame
	await process_frame
	fx = lab.fx
	cap = lab.captain

	# ---------------------------------------------------------------- world rules
	var t := WorldRules.make(&"tessaly")
	var pell := WorldRules.make(&"pell")
	ok(absf(t.safe_fall() - 4.0) < 0.1 and absf(pell.safe_fall() - 18.5) < 0.3, "safe drop from gravity: Tessaly %.1f m, Pell %.1f m" % [t.safe_fall(), pell.safe_fall()])
	ok(t.floats_in(&"water") and t.floats_in(&"brine") and not t.floats_in(&"methane"), "a person floats in water and brine, sinks in liquid methane")
	ok(t.float_depth(1.22, &"brine") < t.float_depth(1.22, &"water") - 0.15, "brine holds a swimmer higher (%.2f m under vs %.2f)" % [t.float_depth(1.22, &"brine"), t.float_depth(1.22, &"water")])
	ok(t.liquid_ok(&"water") and not pell.liquid_ok(&"water") and not t.liquid_ok(&"methane"), "no open water in a vacuum; methane boils off on warm Tessaly")
	var cold := WorldRules.make(&"tessaly", {"temp": -12.0})
	ok(not cold.liquid_ok(&"water") and cold.liquid_ok(&"brine"), "a -12 C region: fresh water frozen, brine still liquid")
	ok(t.knock_down(0.5, 1.6) and not t.knock_down(0.3, 0.6), "a fast knee-deep current knocks you over, a slow shallow one doesn't")
	ok(WorldRules.make(&"tessaly", {"g": 3.0}).knock_down(0.4, 1.0) and not t.knock_down(0.4, 1.0), "the same current knocks you over in low gravity but not on Tessaly")

	# ---------------------------------------------------------------- water bodies
	var r: WaterRiver = lab.river
	var w: Waters = lab.waters
	ok(w.bodies.size() == 2 and fx.water_fn.is_valid() and fx.flow_fn.is_valid(), "the range's pond and river sit in one registry hooked to the effects")
	var riffle := Vector2(0, 56.0)
	var pool := Vector2(20, 58.5)
	var f_riffle := r.flow_at(riffle.x, riffle.y).length()
	var f_pool := r.flow_at(pool.x, pool.y).length()
	ok(f_riffle > 2.0 * f_pool and f_pool > 0.05, "the same water runs fast over the riffle and slow through the pool (%.2f vs %.2f m/s)" % [f_riffle, f_pool])
	ok(r.flow_at(riffle.x, riffle.y).x > 0.0, "it runs downstream (east)")
	var edge := r.flow_at(riffle.x, riffle.y + 2.2).length()
	ok(edge < f_riffle * 0.6, "the middle runs faster than the edge (%.2f vs %.2f)" % [f_riffle, edge])
	ok(r.surface_y(-8, 57.2) > r.surface_y(49, 56.5) + 0.2, "the surface slopes downstream")
	ok(r.flow_at(-8.5, 57.3).length() < 0.4, "a seep at its head: hardly any current there (%.2f m/s)" % r.flow_at(-8.5, 57.3).length())
	var bed: float = lab.ground_y(Vector3(pool.x, 0, pool.y))
	ok(absf(r.surface_y(pool.x, pool.y) - bed - 1.45) < 0.1, "the pool is 1.45 m deep in the middle (%.2f)" % (r.surface_y(pool.x, pool.y) - bed))
	ok(absf(fx.depth_at(Vector3(pool.x, 0, pool.y)) - 1.45) < 0.1, "the effects read the river's depth through the registry")
	ok(lab.surface_at(Vector3(20, 0, 62.4)) == &"gravel" and lab.surface_at(Vector3(20, 0, 54.6)) == &"mud", "a gravel bar on the camera side, a muddy cut bank on the far side")
	ok(w.depth_at(Vector3(21, 0, 30)) > 1.6 and w.body_at(Vector3(21, 0, 30)) == lab.pond, "the pond answers through the same registry")
	ok(lab.river.drift.pos.size() > 20, "bits float on the river too (%d)" % lab.river.drift.pos.size())

	# ---------------------------------------------------------------- the walker in the river
	lab.go_to(Vector3(0, 0, 59.6))        # the gravel bar by the riffle
	await wait(0.3)
	await walk([Vector3(0, 0, 57.9)])
	await wait(0.5)
	var wm: WaterMover = cap.state.water
	ok(wm.depth > 0.05 and not wm.swept, "wading the riffle's edge he keeps his feet (%.2f m, %.2f m/s)" % [wm.depth, wm.flow.length()])
	lab.go_to(Vector3(0, 0, 56.1))        # the middle of the riffle
	await wait(0.2)
	var swept := false
	var t0 := fx.now
	while fx.now - t0 < 3.0:
		swept = swept or cap.state.water.swept
		await process_frame
	ok(swept and cap.swimming, "in the middle of the riffle the current takes him off his feet")
	ok(cap.global_position.x > 2.0, "... and carries him downstream (%.1f m)" % cap.global_position.x)
	ok(cap.sprite.move in ["swim", "tread"], "carried, he swims (%s)" % cap.sprite.move)

	# ---------------------------------------------------------------- brine
	lab.go_to(Vector3(21, 0, 30))
	await wait(2.5)
	var fresh_y: float = cap.global_position.y
	lab.set_pond_liquid(&"brine")
	await wait(2.5)
	var brine_y: float = cap.global_position.y
	ok(cap.swimming and brine_y > fresh_y + 0.15, "brine holds him %.2f m higher than fresh water" % (brine_y - fresh_y))
	ok(cap.state.water.top_speed() < 0.55, "brine is thicker: a slower swim (%.2f m/s)" % cap.state.water.top_speed())
	lab.set_pond_liquid(&"water")
	await wait(0.3)

	# ---------------------------------------------------------------- vacuum
	lab.set_world(&"pell")
	await wait(0.4)
	ok(not cap.swimming and fx.depth_at(Vector3(21, 0, 30)) == 0.0, "on the moon the basin is dry: no swimming in a vacuum")
	lab.set_world(&"tessaly")
	await wait(0.4)

	# ---------------------------------------------------------------- NPCs on the same rules
	var keeper: BeatWalker = lab.npcs[0]
	keeper.global_position = Vector3(33, 0, 19)
	keeper._i = 1
	keeper._wait = 0.0
	var kswim := false
	var kwade := false
	var kmoves := {}
	var kspeed_wade := 9.0
	var kfloat := false
	t0 = fx.now
	while fx.now - t0 < 60.0 and not (kfloat and kwade):
		var kw: WaterMover = keeper.drv.state.water
		if kw.swimming:
			kswim = true
			var bedy: float = lab.ground_y(keeper.global_position)
			kfloat = kfloat or keeper.global_position.y > bedy + 0.2
		elif kw.depth > 0.5 and keeper.speed > 0.1:
			kwade = true
			kspeed_wade = minf(kspeed_wade, keeper.speed)
		kmoves[keeper.drv.move] = true
		await process_frame
	ok(kwade and kspeed_wade < 0.9, "the pond keeper wades the shelf slowly (%.2f m/s, same rule as the captain)" % kspeed_wade)
	ok(kswim and kfloat, "... and swims across the deep middle, afloat")
	ok(kmoves.has("swim") and kmoves.has("wade"), "his body shows the shared moves (%s)" % ", ".join(kmoves.keys()))
	ok(keeper.feet != null and fx.wake_points > 0, "he leaves a wake like the captain")

	# the engine blast: the pad hand ducks as it arrives, then stands braced with his back to it
	var hand: BeatWalker = lab.npcs[1]
	var fl0: int = hand.drv.flinches
	var brace := false
	var back_to := false
	lab.ship_button()
	var guard := 0
	while lab.ship_state != "landed" and guard < 4000:
		guard += 1
		var st: BodyState = hand.drv.state
		if st.blast > BodyState.BLAST_BRACE and hand.speed < 0.05:
			brace = brace or hand.drv.move == "wind_idle"
			var fwd := Vector2(-sin(hand.rotation.y), -cos(hand.rotation.y))
			back_to = back_to or fwd.dot(st.wind.normalized()) > 0.7
		await process_frame
	ok(hand.drv.flinches > fl0, "the pad hand ducks when the landing blast reaches him")
	ok(brace and back_to, "... then stands braced, back to the blast, forearm up")
	lab.ship_button()
	guard = 0
	while lab.ship_state != "away" and guard < 6000:
		guard += 1
		await process_frame

	# ---------------------------------------------------------------- the shared move book
	ok(MoveBook.resolve("limp", Body.has_pose) == "walk" and MoveBook.resolve("swim", Body.has_pose) == "swim", "a move a rig lacks falls back (greybox: limp -> walk), one it has is used")
	ok(MoveBook.resolve("swim", cap.sprite.has_move) == "swim" and MoveBook.resolve("wave", cap.sprite.has_move) == "idle", "the captain has the swim; the NPC wave waits for his art (idle)")
	ok(CaptainSprite.STRIDE == MoveBook.STRIDE, "the captain's move tables are the book's")

	print("MECHANICS TEST: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)
