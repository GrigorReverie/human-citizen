extends SceneTree
## Build step: turns the Blender kit export (blender/export_halden_kit.py -> halden_kit.bin + .json) into one
## Godot MeshLibrary the game loads directly.
## godot --headless --path game -s res://tools/import_kit.gd -- /path/to/halden_kit.bin
func _initialize() -> void:
	var bin_path := OS.get_cmdline_user_args()[0]
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://places/halden/kit/halden_kit.json"))
	var f := FileAccess.open(bin_path, FileAccess.READ)
	var lib := MeshLibrary.new()
	var id := 0
	for key in meta:
		for m in meta[key]:
			var nv := int(m["nv"])
			f.seek(int(m["off"]))
			var pos := f.get_buffer(nv * 12).to_float32_array()
			var nrm := f.get_buffer(nv * 12).to_float32_array()
			var col := f.get_buffer(nv * 4)
			var idx := f.get_buffer(nv * 4).to_int32_array()
			var pv := PackedVector3Array()
			var nvv := PackedVector3Array()
			var cv := PackedColorArray()
			pv.resize(nv)
			nvv.resize(nv)
			cv.resize(nv)
			for i in nv:
				pv[i] = Vector3(pos[i * 3], pos[i * 3 + 1], pos[i * 3 + 2])
				nvv[i] = Vector3(nrm[i * 3], nrm[i * 3 + 1], nrm[i * 3 + 2])
				cv[i] = Color8(col[i * 4], col[i * 4 + 1], col[i * 4 + 2], col[i * 4 + 3])
			var arr := []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = pv
			arr[Mesh.ARRAY_NORMAL] = nvv
			arr[Mesh.ARRAY_COLOR] = cv
			arr[Mesh.ARRAY_INDEX] = idx
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			lib.create_item(id)
			lib.set_item_name(id, m["name"])
			lib.set_item_mesh(id, mesh)
			id += 1
	var err := ResourceSaver.save(lib, "res://places/halden/kit/halden_kit.res", ResourceSaver.FLAG_COMPRESS)
	print("saved ", id, " meshes, err ", err)
	quit()
