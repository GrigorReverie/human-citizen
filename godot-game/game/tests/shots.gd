extends SceneTree
## Stills for the team playtest (Pip): runs the game with the given options, waits, saves a PNG.
## xvfb-run godot --rendering-driver opengl3 --path . -s res://tests/shots.gd -- out=/tmp/a.png frames=90 dmg=story2 ...
var main
var f := 0
var frames := 90
var out := "/tmp/shot.png"
func _initialize():
	for a in OS.get_cmdline_user_args():
		var kv = a.split("=", true, 1)
		if kv.size() == 2 and kv[0] == "frames": frames = int(kv[1])
		if kv.size() == 2 and kv[0] == "out": out = kv[1]
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
func _process(d):
	f += 1
	if f == frames:
		var img = root.get_viewport().get_texture().get_image()
		img.save_png(out)
		print("saved ", out, " ", img.get_size(), " captain ", main.captain.global_position, " focus ", main.rig._focus)
		if OS.get_cmdline_user_args().has("readback=1"):
			var t = main.hf.top_vp.get_texture().get_image()
			t.save_png(out.replace(".png", "_hf.png"))
			var bb = main.hf.bot_vp.get_texture().get_image()
			bb.save_png(out.replace(".png", "_hfb.png"))
		return true
	return false
