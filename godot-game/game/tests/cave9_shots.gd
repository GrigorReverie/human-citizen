extends SceneTree
## Lowhollow stills (cave round 9): one valley, he is set down at one spot after another. Drawing is off while things
## settle (needs --fixed-fps; put it back on for good if the cave ever gets GPU particles).
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/cave9_shots.gd -- out=/tmp/c9 [only=a,b] [cdark=0] [hud=1]
# name, local x, y, facing x, y (y north), zoom, what
var S := [
	["hall", 0.6, 12.5, 0.2, 1.0, 26, ""],
	["hall_dark", -1.4, 17.8, -1.0, 0.4, 20, "off"],
	["junction", -6.6, 21.2, -0.7, 0.7, 22, ""],
	["junction_dark", -6.6, 20.9, -0.7, 0.7, 18, "off"],
	["back", -9.6, 28.0, -0.5, 1.0, 26, ""],
	["loop", 12.6, 24.8, 0.7, 0.7, 24, ""],
	["gallery", 2.6, 34.4, 1.0, 0.3, 26, ""],
	["gallery_dark", 1.8, 34.6, -0.4, 1.0, 18, "off"],
	["ledge", 21.4, 34.2, 0.0, 1.0, 24, ""],
	["camp", 17.4, 41.4, 1.0, 0.3, 26, ""],
	["hidden", -8.4, 41.3, 0.0, 1.0, 20, ""],
	["hidden_open", -8.4, 41.3, 0.0, 1.0, 18, "open"],
	["way_out", 0.4, 12.0, 0.1, -1.0, 24, ""],
	["note", 1.0, 7.0, 0.3, 1.0, 14, ""],                    # where Grigor stood, 12-30 (the entrance tunnel, night)
	["note_dark", 1.0, 7.0, 0.3, 1.0, 14, "off"],
	["mouth", -8.6, -4.4, 0.7, 0.7, 34, ""],                 # outside: the ledge and the cut going down under it
	["mouth_wide", -8.6, -4.4, 0.7, 0.7, 75, ""],
	["cut", -2.6, 2.4, 0.7, 0.7, 20, ""],                    # half way down
	["over", 3.0, 27.0, -0.7, -0.7, 60, "top"],              # on the desert over the cave
	["alcove", -14.9, 19.3, -1.0, 0.0, 18, ""],
]
var out := "/tmp/c9"
var o := {"save": "0", "t": "14", "time_run": "0", "at": "430.6,-63", "zoom": "26", "hud": "0"}
var main
var i := 0
var f := 0
const WAIT := 150          # (his eyes take 3 s to get used to the dark)


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		if kv[0] == "out":
			out = kv[1]
		elif kv[0] == "only":
			var keep: PackedStringArray = kv[1].split(",")
			S = S.filter(func(e): return keep.has(e[0]))
		elif kv.size() == 2:
			o[kv[0]] = kv[1]
	DirAccess.make_dir_recursive_absolute(out)
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", o)
	root.add_child(main)
	RenderingServer.render_loop_enabled = o.has("live")


func _process(_d) -> bool:
	f += 1
	if f < 40 and i == 0:
		return false
	if i >= S.size():
		quit()
		return true
	var e: Array = S[i]
	var k := f - (40 if i == 0 else 0)
	var w := V3Cave.pt(e[1], e[2])
	if e[6] == "top":
		main.scatter.resume_below = 0
	main.captain.position = Vector3(w.x, main.play.cave._floor(w.x, w.y), w.y)
	main.captain.facing = Vector2(e[3], -e[4]).normalized()
	if main.cs != null:
		main.cs.facing = main.captain.facing
	main._stick = Vector2.ZERO
	main.torch_off = e[6] == "off" and k > 50
	if k == 2:
		main.rig._goal = float(e[5])
		main.rig.size = float(e[5])
		main.play.cave.marks.opened = e[6] == "open"
		main.play.cave.marks.turn = 1.0 if e[6] == "open" else 0.0
	if k == WAIT - mini(WAIT - 5, int(o.get("drawn", "12"))):      # (outside, the shadow picture needs drawn=140)
		RenderingServer.render_loop_enabled = true
	if k == WAIT:
		root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, e[0]])
		print("%s dark %.2f ms  vmem %.0f MB draws %d" % [e[0], main.play.cave.dark.ray_ms, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
		RenderingServer.render_loop_enabled = o.has("live")
		i += 1
		f = 0
	return false
