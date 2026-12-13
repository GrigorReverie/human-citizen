extends SceneTree
## Build step: appends (or replaces, by name) extra kit meshes exported in the kit binary format, such as the water
## plants (blender/export_halden_water.py -> halden_water.bin + .json), to the Halden kit without rebuilding it:
## halden_kit.res, halden_kit_lite.res (copied unchanged: these pieces are light) and halden_kit.json.
## godot --headless --path . -s res://tools/add_kit.gd -- /path/to/halden_water.bin /path/to/halden_water.json
const DIR := "res://places/halden/kit/"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var add: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[1]))
	var f := FileAccess.open(args[0], FileAccess.READ)
	var meshes := {}
	for key in add:
		for m in add[key]:
			meshes[m["name"]] = _read(f, m)
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "halden_kit.json"))
	for key in add:
		meta[key] = add[key]
	for res in ["halden_kit.res", "halden_kit_lite.res"]:
		var lib: MeshLibrary = load(DIR + res)
		var by_name := {}
		var top := 0
		for id in lib.get_item_list():
			by_name[lib.get_item_name(id)] = id
			top = maxi(top, id + 1)
		for nm in meshes:
			var id: int = by_name.get(nm, -1)
			if id < 0:
				id = top
				top += 1
				lib.create_item(id)
				lib.set_item_name(id, nm)
			lib.set_item_mesh(id, meshes[nm])
		var err := ResourceSaver.save(lib, DIR + res, ResourceSaver.FLAG_COMPRESS)
		print(res, ": ", lib.get_item_list().size(), " meshes, err ", err)
	var jf := FileAccess.open(DIR + "halden_kit.json", FileAccess.WRITE)
	jf.store_string(JSON.stringify(meta))
	jf.close()
	quit()


func _read(f: FileAccess, m: Dictionary) -> ArrayMesh:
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
	return mesh
