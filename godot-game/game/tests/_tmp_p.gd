extends SceneTree
var main
var f := 0
func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"t": "15", "time_run": "0", "at": "1890,150"})
	root.add_child(main)
func _process(_d) -> bool:
	f += 1
	if f == 60:
		var bm = main.pieces.mats["blender"]
		var n := 0
		var tot := 0
		for c in main.pieces.chunks.values():
			for mi in c.get_children():
				if mi is MultiMeshInstance3D and mi.material_override == bm:
					n += mi.multimesh.instance_count
				if mi is MultiMeshInstance3D and mi.layers == 1:
					tot += mi.multimesh.instance_count
		print("R blender instances ", n, " of ", tot, " chunks ", main.pieces.chunks.size())
		quit()
	return false
