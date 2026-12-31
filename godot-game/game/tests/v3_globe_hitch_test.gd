extends SceneTree
## Slowest frames of a high flight on the planet, the jump included (12-31: 2.4 s in one frame was read in a browser).
var main
var f := 0
var t0 := 0
var rows := []
var jumps := 0
func _initialize() -> void:
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "time_run": "0", "t": "11", "wx": "0", "welcome": "0", "fly": "1", "falt": "3500"})
	root.add_child(main)
func _process(_d) -> bool:
	f += 1
	RenderingServer.render_loop_enabled = f < 4      # (script time only; needs --fixed-fps)
	var now := Time.get_ticks_usec()
	if f > 1:
		rows.append([(now - t0) / 1000.0, f, main.jumps > jumps])
	jumps = main.jumps
	t0 = now
	if f == 60:
		main.core.mode = "flight"
		main.core.thr = 1.0
		main.core.vel = main.core.nose() * 200.0
	if f == 200:
		main.core.pos = Vector2(500, 38000)
		main.core.h = -PI / 2.0
		main.core.vel = main.core.nose() * 200.0
	if f == 600:
		for r in rows:
			if r[2]:
				print("  jump in frame %d: %.0f ms" % [r[1], r[0]])
		var later := rows.filter(func(r): return r[1] > 60)
		rows.sort_custom(func(a, b): return a[0] > b[0])
		later.sort_custom(func(a, b): return a[0] > b[0])
		print("  over 25 ms: ", later.filter(func(r): return r[0] > 25.0).map(func(r): return "%.0f@%d" % [r[0], r[1]]))
		print("  slowest: ", rows.slice(0, 5).map(func(r): return "%.0f ms at %d" % [r[0], r[1]]))
		print("%s after the start no frame over 60 ms: %.0f ms at %d" % ["PASS" if later[0][0] < 60.0 else "FAIL", later[0][0], later[0][1]])
		quit()
	return false
