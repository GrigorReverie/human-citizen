extends SceneTree
## What the river costs to draw: the same view with the mud on and off in turn (so other load on the machine evens out)
## old=/path/ground.gdshader compares with an older ground shader instead
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --path . -s res://tests/v3_river_cost.gd [-- at=1068,166.6 zoom=22]
var main
var f := 0
var sum := [0.0, 0.0]
var n := [0, 0]
var last := 0
const RUN := 6
var shaders: Array = []


func _initialize() -> void:
	var o := {"save": "0", "new": "1", "time_run": "0", "hud": "0", "t": "15", "at": "1068,166.6", "zoom": "22", "wx": "0"}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		if kv.size() == 2:
			o[kv[0]] = kv[1]
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", o)
	root.add_child(main)
	Engine.max_fps = 0
	if o.has("old"):
		var sh := Shader.new()
		sh.code = FileAccess.get_file_as_string(o["old"])
		shaders = [load("res://pixel/ground.gdshader"), sh]


func _process(_d) -> bool:
	f += 1
	var now := Time.get_ticks_usec()
	if f > 40:
		var k := (f - 41) / RUN % 2
		if (f - 41) % RUN > 1:                 # the first two frames after a switch don't count
			sum[k] += (now - last) / 1000.0
			n[k] += 1
		if f - 41 > 20 * RUN:
			print("river: mud %.1f ms, no mud %.1f ms a frame; video %.0f MB, draws %d" % [sum[0] / n[0], sum[1] / n[1],
					Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
			quit()
		if not shaders.is_empty():
			for m in main.ground.materials():
				m.shader = shaders[(f - 40) / RUN % 2]
			return _end(now)
		main.ground.mat.set_shader_parameter("mud_on", 1.0 if (f - 40) / RUN % 2 == 0 else 0.0)
	return _end(now)


func _end(now: int) -> bool:
	last = now
	return false
