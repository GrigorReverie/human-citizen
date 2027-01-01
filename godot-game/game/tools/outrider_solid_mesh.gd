extends SceneTree
## The Outrider's model from blender/outrider-solid/solid.py into the game's mesh:
## godot --headless --path . -s res://tools/outrider_solid_mesh.gd -- /path/outrider.bin outrider_solid
## (and the same with lite.bin outrider_solid_lite, from lite.py)
func _initialize():
	var f := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.READ)
	assert(f.get_buffer(4).get_string_from_ascii() == "SOL1")
	var n := f.get_32()
	var m := f.get_32()
	var v := func() -> PackedVector3Array:
		var a := f.get_buffer(n * 12).to_float32_array()
		var o := PackedVector3Array()
		o.resize(n)
		for i in n:
			o[i] = Vector3(a[i * 3], a[i * 3 + 1], a[i * 3 + 2])
		return o
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v.call()
	arr[Mesh.ARRAY_NORMAL] = v.call()
	var cb := f.get_buffer(n * 4)
	var col := PackedColorArray()
	col.resize(n)
	for i in n:
		col[i] = Color8(cb[i * 4], cb[i * 4 + 1], cb[i * 4 + 2], cb[i * 4 + 3])
	arr[Mesh.ARRAY_COLOR] = col
	var cu := f.get_buffer(n * 4)
	for i in n:
		cu[i * 4] += 33 * cu[i * 4 + 1]          # one byte: part + 33 x class
	arr[Mesh.ARRAY_CUSTOM0] = cu
	arr[Mesh.ARRAY_INDEX] = f.get_buffer(m * 4).to_int32_array()
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	print(ResourceSaver.save(mesh, "res://pixel/rover/%s.res" % OS.get_cmdline_user_args()[1], ResourceSaver.FLAG_COMPRESS), " ", n, " corners ", m / 3, " triangles")
	quit()
