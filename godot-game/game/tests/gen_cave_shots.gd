extends "res://tests/cave9_shots.gd"
## Stills of a generated cave (12-31): its mouth, the land over it, every room by torch, the heart without it.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/gen_cave_shots.gd -- out=/tmp/c cave=w_cave_root [only=...]
func _initialize() -> void:
	var cid := "w_cave_root"
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("cave="):
			cid = a.substr(5)
		if a.begins_with("only="):
			only = a.substr(5)
	var sp: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://pixel/caves/caves.json"))["pieces"][cid]["inside"]
	S = [["mouth", -8.6, -4.4, 0.7, 0.7, 34, ""], ["mouth_wide", -8.6, -4.4, 0.7, 0.7, 75, ""], ["cut", -2.6, 2.4, 0.7, 0.7, 20, ""], ["over", 3.0, 27.0, -0.7, -0.7, 60, "top"]]
	var n := 0
	for r in sp["rooms"]:
		S.append(["r%d_%s" % [n, r["kind"]], r["c"][0] - 1.6, r["c"][1] - 1.6, 0.3, 1.0, 26, ""])
		if r["kind"] == "heart" or r["hidden"]:
			S.append(["r%d_%s_dark" % [n, r["kind"]], r["c"][0] - 1.6, r["c"][1] - 1.6, 0.3, 1.0, 20, "off"])
		n += 1
	S.append(["pit", sp["pit"][0] + 2.4, sp["pit"][1] - 0.6, -1.0, 0.1, 18, ""])
	var c: Vector2 = WideMap.PLACES[cid]["at"]
	o["at"] = "%f,%f" % [c.x - 3.0, c.y + 5.0]
	super()
	if only != "":
		S = S.filter(func(e): return only.split(",").has(e[0]))
