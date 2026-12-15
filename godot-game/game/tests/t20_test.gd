extends SceneTree
## T-20 round A: ramp, walk-in, squad boarding, flight with the crew aboard, unload.
## xvfb-run godot --rendering-driver opengl3 --resolution 1000x700 --fixed-fps 30 -s res://tests/t20_test.gd -- out=/tmp/t20test
var main
var f := 0
var out := "/tmp/t20test"
var fails := 0
var crew: Array = []
func _initialize():
	for a in OS.get_cmdline_user_args():
		var kv = a.split("=", true, 1)
		if kv.size() == 2 and kv[0] == "out":
			out = kv[1]
	main = load("res://halden.tscn").instantiate()
	root.add_child(main)
func ok(c: bool, msg: String) -> void:
	print(("PASS " if c else "FAIL ") + msg)
	if not c:
		fails += 1
func shot(n: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("%s_%s.png" % [out, n])
func _process(d):
	f += 1
	var t2: T20Ship = main.t20
	if f == 3:
		main.rig._goal = 24.0
		main.rig.target = main.t20
		main.rig.snap()
		for id in ["odile", "sefu"]:
			var p: Person = main.people.by_id[id]
			p.place("world", t2.ramp_foot() + Vector2(3.0 + crew.size() * 1.0, 3.0))
			main.people.join_squad(p)
			crew.append(p)
		main.captain.place_world(t2.global_transform * Vector3(-4.05, 0, 7.0))
	if f == 10:
		ok(t2.board_crew(main.people.squad) == 2, "two crew sent to the hold")
	if f == 150:
		shot("1_boarding")
		ok(t2.ramp > 0.9, "ramp is down for the boarding (ramp %.2f)" % t2.ramp)
	if f == 420:
		ok(t2.aboard_count() == 2, "both crew aboard (%d)" % t2.aboard_count())
		var l: Vector3 = t2.to_local(crew[0].global_position)
		ok(absf(l.y - T20Ship.FLOOR_H) < 0.3, "crew stand on the cabin floor (y %.2f)" % l.y)
		main.captain.place_world(t2.global_transform * Vector3(-4.0, 1.7, 0.0))
	if f == 480:
		ok(t2.inside, "captain inside: cutaway shows")
		ok(main.captain.global_position.y > t2.global_position.y + 1.2, "captain stands on the floor (y %.2f)" % (main.captain.global_position.y - t2.global_position.y))
		shot("2_inside")
		main.captain.place_world(t2.global_transform * Vector3(-4.05, 0, 7.5))
	if f == 600:
		ok(not t2.inside, "captain back outside")
		main.captain.place_world(t2.global_transform * Vector3(4.85, 0, 3.2))
	if f == 640:
		ok(t2.can_board(main.captain.global_position), "FLY T-20 at the crew door")
		shot("3_door")
		main.hud.press("t20_board")
		main.hud.press("t20_up")
	if f > 640 and f < 1000:
		t2.up = f < 760
	if f == 800:
		ok(t2.alt > 1.5, "lifting off (alt %.1f)" % t2.alt)
		ok(t2.ramp < 0.5, "ramp shut in the air (ramp %.2f)" % t2.ramp)
		ok(crew[0].global_position.distance_to(t2.global_position) < 8.0, "crew ride along")
		shot("4_flying")
	if f == 801:
		main.hud.press("t20_land")
	if f == 1300:
		ok(t2.phase == "parked", "landed (phase %s alt %.1f)" % [t2.phase, t2.alt])
		main.hud.press("t20_exit")
		main.hud.press("t20_crew_out")
	if f == 1600:
		ok(t2.passengers.is_empty(), "hold empty after unload")
		ok(crew[0].mode == "world" and crew[0].global_position.distance_to(t2.global_position) < 20.0, "crew out on the pad (mode %s)" % crew[0].mode)
		shot("5_unloaded")
		print("DONE fails=", fails)
		return true
	return false
