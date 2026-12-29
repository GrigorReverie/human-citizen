extends SceneTree
## The earlier versions' moves for everyone (12-29, V3Moves): the captain, the squad and the raiders by the same rules.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_moves_test.gd [-- part=2]
var main
var mv
var play
var f := 0
var fails := 0
var stage := 0
var t0 := 0
var mark := {}
var seen := {}
var part := 1


func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1


func _initialize():
	for a in OS.get_cmdline_user_args():
		if a == "part=2":
			part = 2
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "new": "1", "time_run": "0", "t": "14"})
	root.add_child(main)


func _put(x: float, z: float) -> void:
	main.captain.position = Vector3(x, main.ground.height_at(x, z), z)


func go(d: Vector2, k := 0.7) -> void:
	main._stick_id = 99
	if d == Vector2.ZERO:
		main._stick = Vector2.ZERO
		return
	var cb: Basis = main.rig.camera.global_basis
	var r := Vector2(cb.x.x, cb.x.z).normalized()
	var u := Vector2(-cb.z.x, -cb.z.z).normalized()
	main._stick = Vector2(d.dot(r), d.dot(u)).normalized() * k


func next() -> void:
	stage += 1
	t0 = f
	seen = {}


func shown(cs) -> String:
	return cs._once if cs._once != "" else cs.move


func watch(cs) -> void:
	seen[shown(cs)] = true


func crew_cs(n: String):
	return play.crew.members()[n]["cs"]


## a bank of about this steepness to walk on: [spot, way up]
func _bank(lo: float, hi: float) -> Array:
	for z in range(120, 330, 3):
		for x in range(-420, 420, 6):
			var p := Vector3(x, 0, z)
			var g: Vector2 = mv._grad(p)
			var a := rad_to_deg(atan(g.length()))
			if a < lo or a > hi or main._solid(p) or main.ground.kinds_at(x, z).g > 0.0:
				continue
			var u := g.normalized()
			var good := true
			for k in [-2.0, -1.0, 1.0, 2.0]:
				var q: Vector3 = p + Vector3(u.x, 0, u.y) * k
				var b := rad_to_deg(atan(mv._grad(q).length()))
				good = good and b > lo - 5.0 and b < hi + 5.0 and not main._solid(q)
			if good:
				return [p, u]
	return []


func _process(_d) -> bool:
	f += 1
	RenderingServer.render_loop_enabled = f < 4
	var k := f - t0
	match stage:
		0:
			if k < 12:
				return false
			play = main.play
			mv = play.moves
			ok(CaptainSprite.moves == mv, "everyone drawn asks the same rules")
			ok(main.cs.draws("faint") and main.cs.draws("slope_up"), "the captain's older moves are there")
			next()
			if part == 2:
				stage = 20
		1:                                      # a wound: he limps and so do they, slower, until it is patched
			if k == 1:
				var c = crew_cs("Rook")
				mark["n"] = "Rook"
				play.crew.order("Rook", "hold")
				c.global_position
				mv.of(c)["wound"] = &"leg"
				play.combat.crew_hits["Rook"] = 1
				play.crew.order("Rook", "come")
				play.crew.node_of("Rook").global_position = main.captain.global_position + Vector3(9, 0, 5)
			var cr = crew_cs("Rook")
			watch(cr)
			if k == 60:
				ok(seen.has("limp"), "a hit squad member limps %s" % str(seen.keys()))
				ok(mv.slowed(cr, 4.2) < 1.3, "and cannot run on it")
				play.combat.crew_hits["Rook"] = 0
			if k == 70:
				ok(cr.health == &"", "patched up, the limp is gone")
				next()
		2:                                      # down and up again
			var c2 = crew_cs("Rook")
			if k == 1:
				play.combat._crew_goes_down("Rook")
			watch(c2)
			if k == 60:
				ok(seen.has("faint") and c2.move == "down", "down in a fight they fall and lie there %s" % str(seen.keys()))
				play.combat.crew_down.erase("Rook")
				play.combat.crew_hits["Rook"] = 0
				seen = {}
			if k == 160:
				ok(seen.has("getup") and not c2.is_down(), "helped, they get up %s" % str(seen.keys()))
				next()
		3:                                      # the same for him
			if k == 1:
				play.moves.knock(main.cs, 1.0)
				mark["p"] = main.captain.position
			go(Vector2(1, 0))
			watch(main.cs)
			if k == 40:
				ok(seen.has("faint"), "knocked down, he goes down")
				ok(main.captain.position.distance_to(mark["p"]) < 0.3, "and cannot walk while he lies there")
			if k == 130:
				ok(seen.has("getup") and main.captain.position.distance_to(mark["p"]) > 0.5, "he gets up and walks on")
				go(Vector2.ZERO)
				next()
		4:                                      # a steep bank, up and down, both of them
			if k == 1:
				var b := _bank(29.0, 35.0)
				ok(not b.is_empty(), "there is a bank to climb")
				if b.is_empty():
					next()
					return false
				mark["b"] = b
				_put(b[0].x, b[0].z)
				mark["up"] = b[1]
				play.crew.order("Rook", "follow")
			mv.of(main.cs)["slip"] = 9.0
			go(mark["up"])
			watch(main.cs)
			if k == 25:
				ok(seen.has("slope_up"), "he works his way up it %s" % str(seen.keys()))
				_put(mark["b"][0].x, mark["b"][0].z)
				seen = {}
			if k > 25:
				go(-mark["up"])
			if k == 50:
				ok(seen.has("slope_down"), "and picks his way down %s" % str(seen.keys()))
				go(Vector2.ZERO)
				next()
		5:                                      # a tumble: on his back, a slide, up again
			if k == 1:
				_put(mark["b"][0].x, mark["b"][0].z)
				mark["y"] = main.captain.position.y
			if k == 12:
				mv.tumble(main.cs)
			watch(main.cs)
			if k == 170:
				ok(seen.has("fall_back") and seen.has("slide_back") and seen.has("getup_back"), "he slides down the bank and gets up %s" % str(seen.keys()))
				ok(main.captain.position.y < mark["y"] - 0.4, "further down than he was (%.1f m)" % (mark["y"] - main.captain.position.y))
				ok(not main.cs.is_down(), "on his feet again")
				seen = {}
				_put(mark["b"][0].x, mark["b"][0].z)
			if k == 185:
				mv.tumble(main.cs, true)
			if k == 350:
				ok(seen.has("fall_fwd") and seen.has("slide_fwd") and seen.has("getup_fwd"), "and on his belly the same %s" % str(seen.keys()))
				next()
		6:                                      # a squad member on the same bank
			var c6 = crew_cs("Rook")
			if k == 1:
				play.crew.order("Rook", "hold")
			if k <= 40:
				play.crew.node_of("Rook").global_position = Vector3(mark["b"][0].x, 0, mark["b"][0].z)
			if k == 40:
				mv.tumble(c6)
			watch(c6)
			if k == 200:
				ok(seen.has("fall_back") and seen.has("getup_back") if c6.draws("fall_back") else seen.has("slip") or not c6.draws("slip"), "a squad member goes down the same way %s" % str(seen.keys()))
				next()
		7:                                      # out of breath, hands busy, a word
			if k == 1:
				_put(-20, 34)
				mv.of(main.cs)["breath"] = 0.9
			if k < 20:
				watch(main.cs)
			if k == 20:
				ok(seen.has("pant_idle"), "after a long run he stands and pants")
				mv.of(main.cs)["breath"] = 0.0
				play.kit.working = "test"
				seen = {}
			if k > 20 and k < 50:
				play.kit.working = "test"
				watch(main.cs)
			if k == 50:
				ok(seen.has("work") or not main.cs.draws("work"), "at work his hands are busy %s" % str(seen.keys()))
				play.kit.working = ""
				seen = {}
			if k == 60:
				play.body.canteen = 2
				play.press("drink")
			if k > 60:
				watch(main.cs)
			if k == 80:
				ok(seen.has("drink") or not main.cs.draws("drink"), "he drinks from the canteen %s" % str(seen.keys()))
				next()
		_:
			if stage >= 20:
				return _second(k)
			return _done()
	return false


func _done() -> bool:
	print("v3_moves_test part %d: %s" % [part, "ALL PASS" if fails == 0 else "%d FAILED" % fails])
	quit(1 if fails else 0)
	return true


func _second(k: int) -> bool:
	match stage:
		20, 21:
			next()
			stage = 22
		22:                                     # a raider: hit, off his feet, on his knees
			if k == 1:
				_put(V3Combat.CAMP.x + 30.0, V3Combat.CAMP.y)
			if k == 10:
				mark["r"] = play.combat.raiders[0]
				for i in 6:
					if mark["r"]["state"] != "yield":
						play.combat._hit_raider(mark["r"], Vector3(1, 0, 0))
			if k > 10:
				watch(mark["r"]["cs"])
			if k == 160:
				ok(seen.has("faint") and seen.has("getup"), "the last hit puts a raider on his back; he gets up again %s" % str(seen.keys()))
				ok(not mark["r"]["cs"].is_down() and mark["r"]["state"] in ["yield", "leave"], "and has given up")
				next()
		23:                                     # words come with hands
			if k == 1:
				mark["f"] = main.folk.folk[0]
				_put(mark["f"]["p"].x + 3.0, mark["f"]["p"].y)
			if k == 30:
				var g: Dictionary = mark["f"]
				mv.of(g["cs"])["still"] = 5.0
				play.said.emit(g["node"], "Test", "There is water to the north, past the rocks.")
			if k > 30:
				watch(mark["f"]["cs"])
			if k == 90:
				ok(seen.has("point") or not main.cs.draws("point") or mark["f"]["role"] == "walker", "naming a way, they point there %s" % str(seen.keys()))
				next()
		24:                                     # he dies: down first, then the dark
			if k == 1:
				_put(-20, 34)
			if k == 10:
				play.body.damage(2.0, "a test")
			watch(main.cs)
			if k == 40:
				ok(main.cs.move == "down" and play.body._fade.color.a < 0.05, "he falls before the screen goes dark")
			if k == 130:
				ok(not play.body.dead, "he wakes")
			if k == 200:
				ok(not main.cs.is_down(), "and gets up")
				next()
				stage = 99
		_:
			return _done()
	return false
