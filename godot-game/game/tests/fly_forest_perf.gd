extends SceneTree
## Grigor 12-24 flight film over the forest: lag, and 13,000-28,000 draws in a third of the frames. Flies the Brask
## low over the forest at ~27 m/s and reports draws per frame (max, frames over 1,000) and frame times.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --path . -s res://tests/fly_forest_perf.gd [-- opts=k:v;...]
var main
var f := 0
var draws: Array = []
var ms: Array = []
var _t := 0

func _initialize():
	var o := {"t": "12.3", "time_run": "0", "save": "0", "at": "1780,-90", "ship_at": "1780,-90", "fly": "1", "falt": "20"}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("opts="):
			for kv in a.substr(5).split(";"):
				var p := kv.split(":")
				o[p[0]] = p[1]
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", o)
	root.add_child(main)

func _process(d):
	f += 1
	var now := Time.get_ticks_usec()
	if f > 60 and main.ship:
		if str(main.opts.get("move", "1")) == "1":
			main.core.pos += Vector2(0.3, -0.85) * 27.0 * minf(d, 0.1)
		var rs := RenderingServer
		draws.append(rs.get_rendering_info(rs.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		ms.append((now - _t) / 1000.0)
	_t = now
	if f >= 360:
		var big := 0
		var mx := 0
		for v in draws:
			mx = maxi(mx, v)
			if v > 1000:
				big += 1
		ms.sort()
		var tot := 0.0
		for v in ms:
			tot += v
		print("ship at %s, hf moves %d, view %.0f m" % [main.ship.global_position, main.hf._seq, main.rig.camera.size])
		print("FLY draws max %d, frames over 1000: %d of %d; frame ms mean %.1f p90 %.1f" % [mx, big, draws.size(), tot / ms.size(), ms[int(ms.size() * 0.9)]])
		quit(0)
	return false
