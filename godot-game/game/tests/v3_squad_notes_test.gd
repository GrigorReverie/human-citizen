extends SceneTree
## Grigor's notes 12-26 (played 12-29): a mate he puts somewhere stays there until ON ME; ON ME once = they keep that
## place round him at his pace; ON ME again = formation; ON ME + HOLD in every shout set; DISMOUNT only takes out who's
## inside, the whole squad out = a ring round the rover about 10 m out; a wider drive stick in the rover.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_squad_notes_test.gd
var main
var cr
var f := 0
var fails := 0
var mark := {}
const NAMES := ["Rook", "Kaia", "Mira", "Odile", "Sefu"]

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "new": "1", "time_run": "0", "t": "12", "at": "1046,-200", "move": "stick"})
	root.add_child(main)

func p2(n) -> Vector2:
	return Vector2(n.global_position.x, n.global_position.z)

func _put_cap(q: Vector2) -> void:
	main.captain.global_position = Vector3(q.x, main.ground.height_at(q.x, q.y), q.y)

func _place(nm: String, q: Vector2) -> void:
	var c: Dictionary = cr.members()[nm]
	c["node"].visible = true
	c["state"] = "order"
	c["node"].global_position = Vector3(q.x, main.ground.height_at(q.x, q.y), q.y)
	cr.orders[nm] = "follow"

func _walk(to: Vector2, sp := 3.0) -> void:
	var c := p2(main.captain)
	var d := to - c
	if d.length() > 0.05:
		var stp := d.normalized() * minf(d.length(), sp / 30.0)
		_put_cap(c + stp)
		main.captain.facing = d.normalized()

func _process(_d) -> bool:
	f += 1
	if f == 20:
		cr = main.play.crew
		var k := 0
		for nm in NAMES:
			_place(nm, p2(main.captain) + Vector2(-2.0 - k % 2, 2.0 + k * 1.5))
			k += 1
		mark["c0"] = p2(main.captain)
		for st in main.hud.squad.SHOUT_SETS:
			var ss: Array = main.hud.squad.SHOUT_SETS[st]
			ok(ss[0][0] == "onme" and ss[1][0] == "hold", "%s: ON ME and HOLD first" % st)
	if f == 30:
		cr.sel = {"Rook": true}
		cr.send(mark["c0"] + Vector2(8, 0))
		mark["spot"] = mark["c0"] + Vector2(8, 0)
	if f > 30 and f < 200:
		pass
	if f >= 200 and f < 420:
		_walk(mark["c0"] + Vector2(-14, -10))       # he walks off ~17 m
	if f == 420:
		var rp := p2(cr.node_of("Rook"))
		ok(rp.distance_to(mark["spot"]) < 1.6, "Rook stays at the spot he was put (%.1f m off)" % rp.distance_to(mark["spot"]))
		main.hud.squad.do_shout("onme")
		ok(cr.orders["Rook"] == "keep", "ON ME once: Rook keeps his place round you (%s)" % cr.orders["Rook"])
		mark["off"] = rp - p2(main.captain)
		mark["c1"] = p2(main.captain)
	if f > 420 and f < 600:
		_walk(mark["c1"] + Vector2(0, -16), 2.5)
	if f == 640:
		var off := p2(cr.node_of("Rook")) - p2(main.captain)
		var want: Vector2 = cr.rel_now("Rook")
		ok(off.distance_to(want) < 3.0 and absf(off.length() - (mark["off"] as Vector2).length()) < 3.0,
			"walking: he keeps that distance and side, turned with your way (%.1f m off it, %.1f vs %.1f m away)" % [off.distance_to(want), off.length(), (mark["off"] as Vector2).length()])
		main.hud.squad.do_shout("onme")
		ok(cr.orders["Rook"] == "follow", "ON ME again: back into formation (%s)" % cr.orders["Rook"])
		main.hud.squad.do_shout("hold")
		ok(NAMES.all(func(n): return cr.orders.get(n, "") == "hold"), "HOLD: everyone holds")
		main.hud.squad.do_shout("onme")
		ok(NAMES.all(func(n): return cr.orders.get(n, "") == "keep"), "ON ME after HOLD: they keep their places round you")
		main.hud.squad.do_shout("onme")
		# the whole squad into the rover
		var rv = main.rover
		rv.position = main.captain.position + Vector3(4, 0, 4)
		rv.position.y = main.ground.height_at(rv.position.x, rv.position.z)
		rv.mount_up()
	if f == 1000:
		var rv = main.rover
		ok(rv.crew_aboard() == 5, "all five aboard (%d)" % rv.crew_aboard())
		rv.dismount()
		mark["rv"] = rv.global_position
	if f == 1500:
		var rv = main.rover
		var ds := []
		for nm in NAMES:
			ds.append(snappedf(p2(cr.node_of(nm)).distance_to(Vector2(mark["rv"].x, mark["rv"].z)), 0.1))
		ok(ds.all(func(d): return d > 7.5 and d < 12.5), "whole squad out: a ring round the rover about 10 m out %s" % [ds])
		var mn := 99.0
		for i in NAMES.size():
			for j in range(i + 1, NAMES.size()):
				mn = minf(mn, p2(cr.node_of(NAMES[i])).distance_to(p2(cr.node_of(NAMES[j]))))
		ok(mn > 4.0, "spread round her, not bunched (closest two %.1f m)" % mn)
		rv.mount_up(["Rook"])
	if f == 1800:
		var rv = main.rover
		ok(rv.crew["Rook"]["state"] == "in", "Rook alone back in")
		for nm in ["Kaia", "Mira"]:
			mark[nm] = p2(cr.node_of(nm))
		mark["ko"] = cr.orders.get("Kaia", "")
		rv.dismount()
	if f == 1802:
		ok(cr.orders.get("Kaia", "") == mark["ko"] and p2(cr.node_of("Kaia")).distance_to(mark["Kaia"]) < 0.5, "DISMOUNT: Kaia, outside, is left alone")
		ok(main.rover.crew["Rook"]["state"] != "in", "and Rook steps out")
		var rv = main.rover
		_put_cap(Vector2(rv.global_position.x + 2, rv.global_position.z + 2))
		main.board_rover(true)
	if f == 2250:                 # (the ramp comes down, he walks up it, 12-30)
		ok(main.rover.driving, "at the wheel")
		ok(is_equal_approx(main.hud.stick_radius(), V3Style.pt(main.hud.STICK_R_ROVER)) and main.hud.stick_radius() > V3Style.pt(70), "the drive stick is wider in the rover")
		print("RESULT: %d failed" % fails)
		quit(1 if fails > 0 else 0)
	return false
