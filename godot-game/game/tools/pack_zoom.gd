extends SceneTree
## A place's fine pictures (blender/zoom/pack_fine.py) as the phone holds them: the page in ETC2 (one byte a dot in video memory
## instead of four). godot --headless --path . -s res://tools/pack_zoom.gd -- in=/tmp/zoom
func _init() -> void:
	var src := "/tmp/zoom"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("in="):
			src = a.substr(3)
	var all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://pixel/zoom/zoom.json"))
	var book: Dictionary = all["places"]
	for f in DirAccess.get_files_at(src):
		if f.get_extension() != "png":
			continue
		var im := Image.load_from_file(src.path_join(f))
		im.convert(Image.FORMAT_RGBA8)
		var was: Image = im.duplicate()
		var e := im.compress_from_channels(Image.COMPRESS_ETC2, Image.USED_CHANNELS_RGBA)
		# the map at its top must read back exactly (four bits a channel)
		var back: Image = im.duplicate()
		back.decompress()
		var wrong := 0
		for y in range(1, int(book[f.trim_suffix("_page.png")]["head"]), 4):
			for x in range(1, was.get_width(), 4):
				var a := was.get_pixel(x, y)
				var b := back.get_pixel(x, y)
				if [a.r, a.g, a.b, a.a].map(func(v): return roundi(v * 15.0)) != [b.r, b.g, b.b, b.a].map(func(v): return roundi(v * 15.0)):
					wrong += 1
		print("MAP ", "ok" if wrong == 0 else "FAIL %d blocks read wrong" % wrong)
		if e == OK:
			e = ResourceSaver.save(ImageTexture.create_from_image(im), "res://pixel/zoom/art/%s.res" % f.get_basename(), ResourceSaver.FLAG_COMPRESS)
		book[f.trim_suffix("_page.png")]["mb"] = snappedf(im.get_data().size() / 1048576.0, 0.01)      # (a browser counts them: ZoomDetail.TAB_MB)
		print("ZOOM " if e == OK else "FAIL ", f, " ", im.get_size(), " held %.2f MB" % (im.get_data().size() / 1048576.0))
	var o := FileAccess.open("res://pixel/zoom/zoom.json", FileAccess.WRITE)
	o.store_string(JSON.stringify(all, " ", false))
	o.close()
	quit()
