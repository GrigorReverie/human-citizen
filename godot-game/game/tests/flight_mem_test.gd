extends SceneTree
## Stability: memory and draws while the Brask takes off, raises her gear, flies and lands (Grigor 12-21 03:33Z:
## the test link crashed on his iPhone "while taking off and going for a flight").
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/flight_mem_test.gd [-- opts=k:v,k:v]
var main
var f := 0
var peak_draws := 0
var merges := 0
var _was := false

func mb(v: float) -> String:
	return "%.0f" % (v / 1048576.0)

func _initialize():
	var o := {"t": "16.5", "time_run": "0", "save": "0", "at": "-6,40", "fly": "1", "falt": "45"}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("opts="):
			for kv in a.substr(5).split(","):
				var p := kv.split(":")
				o[p[0]] = p[1].replace(";", ",")
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", o)
	root.add_child(main)

func _process(_d):
	f += 1
	var rs := RenderingServer
	var dr := rs.get_rendering_info(rs.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	if f > 20:
		peak_draws = maxi(peak_draws, dr)
	if main.ship:
		if main.ship.merged_on and not _was:
			merges += 1
		_was = main.ship.merged_on
	if f % 30 == 0:
		var alt: float = main.ship.global_position.y if main.ship else 0.0
		print("t=%ds alt %.0f draws %d merged %s static %s MB peak %s MB vmem %s MB" % [f / 30, alt, dr, main.ship.merged_on if main.ship else false,
			mb(OS.get_static_memory_usage()), mb(OS.get_static_memory_peak_usage()), mb(rs.get_rendering_info(rs.RENDERING_INFO_VIDEO_MEM_USED))])
	if f >= 480:
		print("DONE merges %d peak draws %d static peak %s MB" % [merges, peak_draws, mb(OS.get_static_memory_peak_usage())])
		quit()
	return false
