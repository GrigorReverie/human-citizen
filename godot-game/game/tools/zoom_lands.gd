extends SceneTree
## Every atlas that the planet's lands grow from, as a list for its page of fine pictures (blender/zoom/pack_fine.py), and its
## line in pixel/zoom/zoom.json. One page an atlas ("with"): lands borrow from each other at their borders (a palm of the
## jungle on the coast), so a page goes where its atlas goes and not where a land's name does.
## godot --headless --path . -s res://tools/zoom_lands.gd -- out=/tmp/zl
## Then for each:  python3 blender/zoom/pack_fine.py /tmp/zl/<atlas>.json <fine cells> - <out> land_<land>
## (fine cells: FINE=1 python3 blender/pixel_lands/lands.py <dir>), and tools/pack_zoom.gd for the phone.
func _init() -> void:
	var out := "/tmp/zl"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
	DirAccess.make_dir_recursive_absolute(out)
	var path := "res://pixel/zoom/zoom.json"
	var book: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	for lib in ["res://pixel/lands/lands.json", "res://pixel/snow/snow_pieces.json"]:
		var want := {}
		var pieces: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(lib))["pieces"]
		for p in pieces:
			var at: String = pieces[p]["atlas"]
			if not want.has(at):
				want[at] = []
			(want[at] as Array).append(p)
		for at in want:
			var n: String = at if at.begins_with("land_") else "land_" + at
			FileAccess.open(out.path_join(n + ".json"), FileAccess.WRITE).store_string(JSON.stringify({at: want[at]}))
			var e: Dictionary = book["places"].get(n, {})
			e.erase("land")
			e["with"] = at
			e["pack"] = "zoom_" + n
			book["places"][n] = e
			print("LIST ", n, " ", want[at])
	FileAccess.open(path, FileAccess.WRITE).store_string(JSON.stringify(book, " ", false))
	quit()
