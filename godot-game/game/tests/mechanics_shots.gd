extends SceneTree
## Stills of the mechanics library in the effects range (for Pip's look check and the round's pictures):
##   xvfb-run -a -s "-screen 0 1280x800x24" godot --rendering-driver opengl3 --fixed-fps 30 --resolution 1280x800 \
##     --path . -s res://tests/mechanics_shots.gd -- out=/tmp/mech
var lab
var out := "/tmp/mech"
var _i := 0
var only := ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
		if a.begins_with("only="):
			only = a.substr(5)
	DirAccess.make_dir_recursive_absolute(out)
	lab = load("res://fx/lab/fx_lab.tscn").instantiate()
	root.add_child(lab)
	_run()


func frames(n: int) -> void:
	for i in n:
		await process_frame


func shot(name: String) -> void:
	await frames(2)
	var img := root.get_viewport().get_texture().get_image()
	img.save_png("%s/%02d_%s.png" % [out, _i, name])
	print("saved ", name)
	_i += 1


func zoom(z: float) -> void:
	lab.rig._goal = z
	lab.rig.snap()


func _run() -> void:
	await frames(4)
	var cap = lab.captain
	# 1. the river: riffle, pool, run; the captain on the gravel bar, bits drifting downstream
	lab.go_to(Vector3(6, 0, 61.4))
	cap.rotation.y = atan2(0.0, 1.0)
	zoom(26.0)
	await frames(90)
	await shot("river")
	# 2. wading out from the bar, then the middle of the riffle takes him and carries him downstream
	lab.go_to(Vector3(-1, 0, 56.1))
	zoom(16.0)
	await frames(75)
	await shot("swept")
	if only == "river":
		quit()
		return
	# 3. the pond keeper (greybox NPC) swimming the deep middle, the captain wading the shelf beside him
	var keeper: BeatWalker = lab.npcs[0]
	keeper.global_position = Vector3(20.0, lab.pond.level - 1.2, 29.0)
	keeper._i = 2
	keeper._wait = 0.0
	lab.go_to(Vector3(25.5, 0, 25.0))
	cap.auto_path.clear()
	cap.auto_path.append(Vector3(24.0, 0, 27.0))
	zoom(14.0)
	await frames(60)
	await shot("npc_swims")
	# 4. fresh water vs brine: the same swimmer floats higher in brine
	keeper._wait = 999.0
	keeper.global_position = Vector3(33, 0, 19)
	lab.go_to(Vector3(21, 0, 30))
	zoom(9.0)
	await frames(100)
	await shot("fresh")
	lab.set_pond_liquid(&"brine")
	await frames(100)
	await shot("brine")
	lab.set_pond_liquid(&"water")
	# 5. the Brask comes down on the field: the pad hand ducks, then stands braced, back to the blast
	var hand: BeatWalker = lab.npcs[1]
	lab.go_to(Vector3(-18, 0, -44))
	zoom(28.0)
	lab.ship_button()
	var duck := false
	var braced := false
	for i in 1200:
		await process_frame
		if not duck and hand.drv._once == "flinch" and hand.drv._once_t > 0.35:
			await shot("blast_duck")
			duck = true
		if duck and not braced and hand.drv.move == "wind_idle" and hand.drv._once == "" and hand.drv.state.blast > 12.0:
			await frames(20)
			await shot("blast_braced")
			braced = true
		if lab.ship_state == "landed" and braced:
			break
	quit()
