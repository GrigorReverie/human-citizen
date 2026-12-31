extends SceneTree
## The city street's fine pictures (blender/pixel_city/city_street.py packfine) as the phone holds them: ETC2, one byte a
## pixel in video memory instead of four. godot --headless --path . -s res://tools/pack_city_fine.gd -- in=/tmp/fine
func _init() -> void:
	var src := "/tmp/fine"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("in="):
			src = a.substr(3)
	for n in ["look_city", "look_city_ground", "city_cut"]:
		var im := Image.load_from_file(src.path_join(n + "_fine.png"))
		im.convert(Image.FORMAT_RGBA8)
		var e := im.compress_from_channels(Image.COMPRESS_ETC2, Image.USED_CHANNELS_RGBA)
		if e != OK:
			print("FAIL ", n, " ", e)
			continue
		var path := "res://pixel/city/art/%s_fine.res" % n
		var it := ImageTexture.create_from_image(im)
		e = ResourceSaver.save(it, path, ResourceSaver.FLAG_COMPRESS)
		print("FINE ", n, " ", im.get_size(), " fmt ", im.get_format(), " held ", im.get_data().size() / 1048576.0, " MB, file ", FileAccess.get_file_as_bytes(path).size() / 1048576.0, " MB ", e)
	quit()
