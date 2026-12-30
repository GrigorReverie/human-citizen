extends SceneTree
## Video memory with the rover near and far: -- opts=rover:burro (the old one) or none (the Outrider). 12-30
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/rover_mem.gd [-- opts=k:v,k:v]
var main
var f := 0

func _initialize():
	var o := {"t": "16.5", "time_run": "0", "save": "0", "at": "-60,60", "rover_at": "-70,58", "rover_h": "2.6"}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("opts="):
			for kv in a.substr(5).split(","):
				o[kv.split(":")[0]] = kv.split(":")[1].replace(";", ",")
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", o)
	root.add_child(main)

func say(w: String) -> void:
	var rs := RenderingServer
	print("%s: video %.1f MB, textures %.1f, draws %d" % [w, rs.get_rendering_info(rs.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0,
		rs.get_rendering_info(rs.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0, rs.get_rendering_info(rs.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])

func _process(_d) -> bool:
	f += 1
	if f == 120:
		say("on foot, far view")
	if f == 121:
		main.rover.get_in(true)
		main.rig.size = 20.0
	if f == 240:
		say("aboard, close view")
		main._stick_id = 99
		main._stick = Vector2(-1, 0.3)
	if f == 480:
		say("driving")
		quit()
	return false
