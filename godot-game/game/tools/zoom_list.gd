extends SceneTree
## What stands at a place: every picture in use there, for blender/zoom/pack_fine.py to draw finer (ZoomDetail).
## godot --headless --fixed-fps 60 --path . -s res://tools/zoom_list.gd -- at=75,-10 box=x0,z0,x1,z1 out=/tmp/halden.json
var f := 0
var main
var arg := {"at": "0,0", "box": "-100,-100,100,100", "out": "/tmp/zoom_list.json"}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		arg[a.get_slice("=", 0)] = a.get_slice("=", 1)
	seed(7)
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"at": arg["at"], "welcome": "0", "save": "0", "wx": "0", "zoom": "50"})
	root.add_child(main)


func _process(_d) -> bool:
	f += 1
	if f < 240:
		return false
	var b: PackedFloat64Array = arg["box"].split_floats(",")
	var n := {}
	var spots := []                                    # where=file: every one of them with its place, to cut a big area in parts
	for k in main.pieces.obs:
		for o in main.pieces.obs[k]:
			var p: Vector3 = o[1]
			if p.x > b[0] and p.x < b[2] and p.z > b[1] and p.z < b[3]:
				var at: String = main.pieces.piece(o[0])["atlas"]
				if not n.has(at):
					n[at] = {}
				n[at][o[0]] = int(n[at].get(o[0], 0)) + 1
				if arg.has("where"):
					spots.append([o[0], at, roundi(p.x), roundi(p.z)])
	for e in main.scatter.inside:                      # rooms he can walk into
		if e.has("cut") and b[0] < e["p"].x and e["p"].x < b[2] and b[1] < e["p"].z and e["p"].z < b[3]:
			var at2: String = main.pieces.piece(e["cut"])["atlas"]
			if not n.has(at2):
				n[at2] = {}
			n[at2][e["cut"]] = 1
	if arg.has("where"):
		FileAccess.open(arg["where"], FileAccess.WRITE).store_string(JSON.stringify(spots))
	var w := FileAccess.open(arg["out"], FileAccess.WRITE)
	w.store_string(JSON.stringify(n, " "))
	for a in n:
		print("LIST ", a, " ", n[a].size(), " ", n[a].keys())
	quit()
	return false
