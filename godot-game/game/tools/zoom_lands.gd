extends SceneTree
## What grows in each land of the planet, as lists for its fine pictures (blender/zoom/pack_fine.py takes one a land), and
## the lands' own lines in pixel/zoom/zoom.json. godot --headless --path . -s res://tools/zoom_lands.gd -- out=/tmp/zl
## Then for every land:  python3 blender/zoom/pack_fine.py /tmp/zl/<land>.json <fine cells> - <out> land_<land>
## (fine cells: FINE=1 python3 blender/pixel_lands/lands.py <dir>), and tools/pack_zoom.gd for the phone.
func _init() -> void:
	var out := "/tmp/zl"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
	DirAccess.make_dir_recursive_absolute(out)
	var lib: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://pixel/lands/lands.json"))
	var path := "res://pixel/zoom/zoom.json"
	var book: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	for id in LandKits.KITS:
		var want := {}
		for k in ["trees", "edge", "rocks", "steep", "lone", "small", "under", "wet"]:
			for e in LandKits.KITS[id].get(k, []):
				if lib["pieces"].has(e[0]):
					var at: String = lib["pieces"][e[0]]["atlas"]
					if not want.has(at):
						want[at] = []
					if not (want[at] as Array).has(e[0]):
						(want[at] as Array).append(e[0])
		if id == "snow":                              # its trees, rocks and ice are a kit of their own (SnowDress)
			want["snow"] = (JSON.parse_string(FileAccess.get_file_as_string("res://pixel/snow/snow_pieces.json"))["pieces"] as Dictionary).keys()
		if want.is_empty():
			continue
		FileAccess.open(out.path_join(id + ".json"), FileAccess.WRITE).store_string(JSON.stringify(want))
		var e: Dictionary = book["places"].get("land_" + id, {})
		e["land"] = id
		e["pack"] = "zoom_land_" + id
		book["places"]["land_" + id] = e
		print("LIST ", id, " ", want)
	FileAccess.open(path, FileAccess.WRITE).store_string(JSON.stringify(book, " ", false))
	quit()
