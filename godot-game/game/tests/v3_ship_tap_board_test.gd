extends SceneTree
## Grigor NOTE 12-29 20:16Z (r1798607216985): "make the squad get into the ship the same way I get them to go inside
## the rover ... by tapping all and then tapping the ship and they go inside". Command: ALL + tap the ship; live pick:
## one mate + tap the ship; the BOARD shout by the ramp stays the button way.
var main
var hud
var f := 0
var t0 := 39
var stage := "start"
var fails := 0
var out_n := 0
func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1
func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "time_run": "0", "t": "11", "steps": "1", "move": "tap", "at": "-15,3"})
	root.add_child(main)
func _go(s: String) -> void:
	stage = s
	t0 = f
func cr():
	return main.play.crew
func ship_px() -> Vector2:
	return main.rig.camera.unproject_position(main._ship_at + Vector3(0, main.sk.mid, 0))
func _process(_d) -> bool:
	f += 1
	if f < 40:
		return false
	if hud == null:
		hud = main.hud
	var el := f - t0
	var sq = hud.squad
	match stage:
		"start":
			main.play.press("crew_all:follow")
			_go("cmd")
		"cmd":
			if el == 60:
				ok(sq.ship_at_px(ship_px()), "her middle on screen counts as the ship (%s)" % main.sk.title)
				ok(not sq.ship_at_px(main.rig.camera.unproject_position(main.captain.global_position + Vector3(0, 0.9, 0))) or main.captain.global_position.distance_to(main._ship_at) < 12.0, "he himself is not the ship")
				sq.set_cmd(true)
				var all := {}
				for e in cr().squad():
					if not bool(e["in_rover"]) and not bool(e.get("down", false)):
						all[String(e["name"])] = true
				out_n = all.size()
				cr().sel = all
			if el == 64:
				sq.cmd_tap(ship_px())
				var n_ship := 0
				for n in cr().members():
					if cr().orders.get(n, "") == "ship":
						n_ship += 1
				ok(n_ship == out_n and out_n > 0, "ALL + a tap on the ship: all %d go aboard" % out_n)
				ok(cr().sel.is_empty(), "the pick clears")
				ok(main.ramp_open, "her ramp is down for them")
				sq.set_cmd(false)
				_go("boarding")
		"boarding":
			if cr().flown.size() >= out_n:
				ok(true, "they walked up the ramp (%.0f s)" % (el / 30.0))
				cr().disembark()
				_go("out")
			elif el > 30 * 60:
				ok(false, "aboard %d of %d" % [cr().flown.size(), out_n])
				_go("end")
		"out":
			if el == 30 * 8:
				var nd: Node3D = cr().node_of("Kaia")
				ok(nd.visible, "back out")
				sq.live_tap_member("Kaia", nd)
				ok(sq.live_pick == "Kaia", "a tap on Kaia picks her")
				ok(sq.send_tap(ship_px()), "then a tap on the ship takes it")
				ok(cr().orders.get("Kaia", "") == "ship", "Kaia goes aboard alone")
				var others := 0
				for n in cr().members():
					if n != "Kaia" and cr().orders.get(n, "") == "ship":
						others += 1
				ok(others == 0, "nobody else does")
				_go("kaia")
		"kaia":
			if cr().flown.has("Kaia"):
				ok(true, "Kaia is aboard (%.0f s)" % (el / 30.0))
				_go("end")
			elif el > 30 * 40:
				ok(false, "Kaia aboard")
				_go("end")
		"end":
			print("DONE fails=%d" % fails)
			quit(1 if fails > 0 else 0)
	return false
