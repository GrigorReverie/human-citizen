extends SceneTree
## Stills of the effects range: xvfb-run godot --rendering-driver opengl3 --path . -s res://fx/tests/fx_shots.gd -- out=/tmp/a.png frames=240 world=pell path=7,4;7,-6 ...
var lab
var f := 0
var _hit := -1
var _after := -1
var frames := 120
var out := "/tmp/fx.png"
func _initialize():
	for a in OS.get_cmdline_user_args():
		var kv = a.split("=", true, 1)
		if kv.size() == 2 and kv[0] == "frames": frames = int(kv[1])
		if kv.size() == 2 and kv[0] == "out": out = kv[1]
		if kv.size() == 2 and kv[0] == "strike": _after = int(kv[1])
	lab = load("res://fx/lab/fx_lab.tscn").instantiate()
	root.add_child(lab)
func _process(_d):
	f += 1
	# strike: wait for the next heel strike after `frames`, then save two frames later (the picture lags a frame)
	if _after >= 0 and f >= frames and f < frames + 200 and _hit < 0:
		if lab.captain.sprite and lab.captain.sprite.foot_side != 0:
			_hit = f
		return false
	if f >= frames and (_hit < 0 or f >= _hit + _after) and f < 100000:
		f = 100000
		root.get_viewport().get_texture().get_image().save_png(out)
		print("saved ", out, " captain ", lab.captain.global_position, " marks ", lab.fx.marks.alive_count(), " particles ", lab.fx.parts.born, " wet ", lab.fx.wet, " puddles ", lab.fx.puddles)
		var cam: Camera3D = lab.rig.camera
		var c: Vector3 = lab.captain.global_position
		print("vp ", root.get_viewport().get_visible_rect().size, " img ", root.get_viewport().get_texture().get_image().get_size(), " proj captain ", cam.unproject_position(c), " +1x ", cam.unproject_position(c + Vector3(1, 0, 0)), " +1z ", cam.unproject_position(c + Vector3(0, 0, 1)))
		for st in lab.captain.recent_steps:
			print("step ", cam.unproject_position(st))
		return true
	return false
