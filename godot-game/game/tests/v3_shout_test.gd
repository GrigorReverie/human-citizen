extends SceneTree
## Squad button hold (Grigor 12-23 15:42Z): shouts fit the moment, a flick finds a shout by its direction, the crew
## answer with a line and a hand signal.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_shout_test.gd [-- shot]
var main
var f := 0
var fails := 0
var sq
var cr

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "t": "10", "time_run": "0", "at": "40,10", "move": "stick"})
	root.add_child(main)

func ids() -> Array:
	return sq.SHOUTS.map(func(s): return s[0])

func flick(ang_deg: float) -> String:
	sq.shout_open()
	sq.shout_hover(sq.btn_c + Vector2.from_angle(deg_to_rad(ang_deg)) * V3Style.pt(40))
	var pick: String = sq.shout_pick
	sq.shout = false
	return pick

func _process(_d):
	f += 1
	if main.get("play") == null or main.get("hud") == null:
		return false
	sq = main.hud.squad
	cr = main.play.crew
	match f:
		30:
			main.play.press("crew_all:come")
			# the rover well away, so this is plain exploring
			main.rover.position = main.captain.position + Vector3(40, 0, 40)
		200:
			ok(sq.moment() == "explore", "exploring (%s)" % sq.moment())
			sq.shout_open()
			ok(ids() == ["onme", "hold", "scan", "onguard", "ask"], "explore shouts: %s" % str(ids()))
			sq.shout = false
			ok(flick(165) == "onme" and flick(192) == "hold" and flick(218) == "scan" and flick(243) == "onguard" and flick(272) == "ask", "a short flick picks by direction")
			ok(flick(90) == "", "a flick the wrong way picks nothing")
			sq.shout_open()
			sq.shout_release(sq.btn_c + Vector2.from_angle(deg_to_rad(216)) * V3Style.pt(34))
			ok(String(cr._then.get("Kaia", "")) == "scan", "SCAN HERE: Kaia goes to scan")
			ok(sq.signals.size() == 1 and String(sq.signals[0]["kind"]) == "point" and sq.signals[0]["node"] == cr.node_of("Kaia"), "... and she points back to say so")
		250:
			if OS.get_cmdline_user_args().has("shot"):
				root.get_texture().get_image().save_png("/tmp/shout_answer.png")
		420:
			sq.do_shout("onme")
			ok(sq.signals.size() >= 1 and String(sq.signals[-1]["kind"]) == "wave", "ON ME: someone waves back")
			main.rover.position = main.captain.position + Vector3(4, 0, 3)
		440:
			ok(sq.moment() == "ride", "by the rover (%s)" % sq.moment())
			sq.shout_open()
			ok(ids() == ["onme", "hold", "mount", "load", "guard"], "rover shouts (ON ME + HOLD always, 12-26): %s" % str(ids()))
			if OS.get_cmdline_user_args().has("shot"):
				pass
				root.get_texture().get_image().save_png("/tmp/shout_ride.png")
			sq.shout = false
		460:
			main.play.body.wound = 0.5
			ok(sq.moment() == "hurt", "hurt (%s)" % sq.moment())
			sq.shout_open()
			ok(ids() == ["onme", "hold", "medic", "cover"], "hurt shouts (ON ME + HOLD always, 12-26): %s" % str(ids()))
			sq.shout = false
			sq.do_shout("medic")
			ok(main.play.roles.goal("Sefu") != null, "MEDIC: Sefu comes to patch him up")
			ok(String(sq.signals[-1]["kind"]) == "wave" and sq.signals[-1]["node"] == cr.node_of("Sefu"), "... and waves that he's coming")
		480:
			print("DONE fails=%d" % fails)
			quit(1 if fails > 0 else 0)
	return false
