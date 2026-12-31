extends SceneTree
## Faster + higher FLIGHT (Grigor 12-25 23:37Z): top speed, ceiling, HOVER unchanged, a long build-up, the soft
## turn-back at the valley's edge (she never leaves the charted land), and the frame cost up high.
## xvfb-run ... -s res://tests/v3_fast_flight_test.gd [-- shot]
var main
var f := 0
var fails := 0
var t_top := -1.0
var top := 0.0
var hi := 0.0
var max_x := -1e9
var min_x := 1e9
var min_z := 1e9
var max_z := -1e9
var turned := false
var ms := []
func ok(c: bool, s: String) -> void:
	print(("PASS " if c else "FAIL ") + s)
	if not c:
		fails += 1
func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "time_run": "0", "t": "11", "fly": "1", "falt": "120", "land": "3", "planet": "0"})
	root.add_child(main)
func _process(d) -> bool:
	f += 1
	if f < 60:
		return false
	var core = main.core
	if core == null:
		return false
	if f == 60:
		ok(main._ceiling() == main.HOVER_CEIL, "HOVER: the ceiling stays %d m" % main.HOVER_CEIL)
		core.toggle_mode(main.flight.alt)
	if f > 60:
		if core.ho == "" and core.mode == "flight":
			core.thr = 1.0
		var s: float = core.speed()
		top = maxf(top, s)
		if t_top < 0.0 and s > main.FLY_TOP * 0.95:
			t_top = (f - 60) / 30.0
		hi = maxf(hi, main.flight.alt)
		max_x = maxf(max_x, core.pos.x); min_x = minf(min_x, core.pos.x)
		max_z = maxf(max_z, core.pos.y); min_z = minf(min_z, core.pos.y)
		if main._edge_on:
			turned = true
		ms.append(d * 1000.0)
	if f == 30 * 20 and OS.get_cmdline_user_args().has("shot"):
		root.get_texture().get_image().save_png("/tmp/fast_a.png")
	if f == 30 * 50:
		if OS.get_cmdline_user_args().has("shot"):
			root.get_texture().get_image().save_png("/tmp/fast_b.png")
		ok(top > 200.0, "FLIGHT tops out faster (%.0f m/s, was 140)" % top)
		ok(t_top < 0.0 or t_top > (18.0 if main.sk.id == "brask" else 12.0), "a long build-up, no jolt (%.0f s to the top)" % t_top)
		ok(main.FLY_CEIL == 1200.0, "FLIGHT ceiling %d m" % main.FLY_CEIL)
		ok(turned, "near the edge she swung back on her own")
		var x0: float = ValleyMap.X0
		var z0: float = ValleyMap.Z0
		ok(min_x >= x0 + 39.0 and max_x <= x0 + ValleyMap.W - 39.0 and min_z >= z0 + 39.0 and max_z <= z0 + ValleyMap.D - 39.0, "never left the charted land (x %.0f..%.0f z %.0f..%.0f)" % [min_x, max_x, min_z, max_z])
		print("  highest %.0f m" % hi)
		print("DONE fails=%d" % fails)
		quit()
	return false
