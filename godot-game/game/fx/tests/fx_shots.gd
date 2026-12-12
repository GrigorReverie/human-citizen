extends SceneTree
## Stills of the effects range: xvfb-run godot --rendering-driver opengl3 --path . -s res://fx/tests/fx_shots.gd -- out=/tmp/a.png frames=240 world=pell path=7,4;7,-6 ...
var lab
var f := 0
var frames := 120
var out := "/tmp/fx.png"
func _initialize():
	for a in OS.get_cmdline_user_args():
		var kv = a.split("=", true, 1)
		if kv.size() == 2 and kv[0] == "frames": frames = int(kv[1])
		if kv.size() == 2 and kv[0] == "out": out = kv[1]
	lab = load("res://fx/lab/fx_lab.tscn").instantiate()
	root.add_child(lab)
func _process(_d):
	f += 1
	if f == frames:
		root.get_viewport().get_texture().get_image().save_png(out)
		print("saved ", out, " captain ", lab.captain.global_position, " marks ", lab.fx.marks.alive_count(), " particles ", lab.fx.parts.born, " wet ", lab.fx.wet, " puddles ", lab.fx.puddles)
		return true
	return false
