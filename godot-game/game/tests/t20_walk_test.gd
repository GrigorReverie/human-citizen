extends SceneTree
## T-20: walk up the ramp, through the cabin and the cockpit door to the pilot's chair; RAMP / DOOR buttons; smooth take-off.
## xvfb-run godot --rendering-driver opengl3 --resolution 1000x700 --fixed-fps 30 -s res://tests/t20_walk_test.gd -- out=/tmp/t20walk
var main
var f := 0
var out := "/tmp/t20walk"
var fails := 0
var wp := [Vector2(-4.05, -5.5), Vector2(-4.05, -1.0), Vector2(3.0, -0.75), Vector2(5.0, -0.75), Vector2(6.0, -0.5), Vector2(6.4, -0.4), Vector2(6.3, 0.0)]
var wi := 0
var peak := 0.0
var low_after := 99.0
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
	var cap = main.captain
	if f == 3:
		main.rig._goal = 20.0
		main.rig.target = t2
		main.rig.snap()
		cap.place_world(t2.spot_world(wp[0]))
	if f == 60:
		ok(t2.ramp < 0.05 and t2.door < 0.05, "ramp and door stay shut with him standing next to them")
		t2.toggle_ramp()
	if f % 120 == 0 and f < 1400:
		var l0: Vector3 = t2.to_local(cap.global_position)
		print("stick %s tgt %s mode %s blk %s" % [str(main.touch.stick), str(t2.to_local(t2.spot_world(wp[min(wi,6)]))), cap.mode, str(main.blocks_walk())])
		print("f%d wi%d local %.2f %.2f %.2f gy %.2f ramp %.2f vel %s" % [f, wi, l0.x, l0.y, l0.z, cap.global_position.y, t2.ramp, str(cap.velocity)])
	if f > 90 and f < 1300 and wi < wp.size():
		var tgt: Vector3 = t2.spot_world(wp[wi]) if wp[wi].y > -2.0 else t2.global_transform * Vector3(wp[wi].x, 0, -wp[wi].y)
		var dv: Vector3 = tgt - cap.global_position
		dv.y = 0
		if dv.length() < 0.35:
			wi += 1
			if wi == 2:
				ok(t2.ramp > 0.9, "ramp down as he walks up")
			if wi == 3:
				ok(t2.inside, "inside the cabin")
				t2.toggle_door()                  # open the cockpit door (button)
		else:
			var yaw: float = main.rig.yaw
			var v := dv.normalized().rotated(Vector3.UP, -yaw)
			main.touch.stick = Vector2(v.x, v.z)
	elif wi >= wp.size():
		main.touch.stick = Vector2.ZERO
	if f == 1400:
		var l: Vector3 = t2.to_local(cap.global_position)
		ok(wi >= wp.size(), "reached the chair (waypoint %d of %d, at x %.2f z %.2f y %.2f)" % [wi, wp.size(), l.x, l.z, l.y])
		ok(t2.can_board(cap.global_position), "FLY T-20 offered at the chair")
		shot("1_chair")
		t2.toggle_ramp()
	if f == 1500:
		ok(t2.ramp < 0.5, "RAMP button raised the ramp even with him inside (ramp %.2f)" % t2.ramp)
		main.hud.press("t20_board")
		main.hud.press("t20_up")
	if f > 1500 and f < 1800:
		t2.up = false
	if f > 1500 and f < 2300:
		peak = maxf(peak, t2.alt)
		if t2.alt > 7.4:
			low_after = minf(low_after, t2.alt)
	if f == 2300:
		ok(peak < 8.6, "no overshoot on take-off (peak %.2f m)" % peak)
		ok(low_after > 7.4, "no sag after take-off (low %.2f m)" % low_after)
		print("DONE fails=", fails)
		return true
	return false
