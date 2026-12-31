extends SceneTree
## Time per drawn frame and the processor's share in one spot (12-31): -- go=lat,lon [any link option] walk=1 label=x
var main
var f := 0
var t0 := 0
var cpu := 0.0
var o := {"save": "0", "time_run": "0", "t": "10", "fly": "0", "wx": "0", "welcome": "0", "zoom": "18"}
func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		if kv.size() == 2:
			o[kv[0]] = kv[1]
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", o)
	root.add_child(main)
func _process(_d) -> bool:
	f += 1
	RenderingServer.render_loop_enabled = f < 4 or f > 200           # (needs --fixed-fps)
	if f > 60 and o.get("walk", "1") == "1":
		main._stick_id = 99
		main._stick = Vector2(0.8, 0.1)
	if f == 215:
		t0 = Time.get_ticks_usec()
	if f > 215:
		cpu += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	if f == 255:
		print("SHOT PERF ", o.get("label", ""), " frame ", (Time.get_ticks_usec() - t0) / 40000.0, " ms, script ", main.get("_ms") if main.get("_ms") != null else cpu / 40.0, " MB ", Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, " draws ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		quit()
	return false
