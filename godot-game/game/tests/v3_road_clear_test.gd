extends SceneTree
## Nothing wide and solid (a fallen trunk, a boulder) lies on a road, in the valley or out in the hand-made land: every
## piece of land a road runs through is dressed once into a list and each thing is held against the roads.
##   godot --headless --path . -s tests/v3_road_clear_test.gd

class Listed extends PixelPieces:
	var got := []
	func add(id: String, p: Vector3, k := 1.0, _flip := false, _sway := 1.0, _look := {}) -> void:
		got.append([id, p, k])
	func begin_chunk(_key: Variant, _cell := 0.0) -> void:
		pass
	func end_chunk() -> Node3D:
		return null

const WIDE := ["boulder", "rock", "slab", "log", "rubble", "cliff", "talus", "fallslab"]


func _initialize() -> void:
	var main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"t": "11", "save": "0", "time_run": "0", "wx": "0"})
	root.add_child(main)
	for i in 20:
		await process_frame
	var l := Listed.new()
	l.lib = main.pieces.lib
	var real = main.scatter.p
	main.set_process(false)
	main.scatter.finish()             # (a square half set out would go on into the list)
	main.scatter.p = l
	var roads = main.land.roads
	var keys := {}
	for s in roads.segs:
		keys[Vector2i(((s[0] + s[1]) * 0.5 / ValleyScatter.CH).floor())] = true
	for key in keys:
		await main.scatter.dress(key, true)
	main.scatter.p = real
	var on := []
	var seen := 0
	for e in l.got:
		var wide := false
		for w in WIDE:
			wide = wide or w in e[0]
		if not wide:
			continue
		seen += 1
		var half: float = float(l.piece(e[0])["rect"][2]) * float(l.piece(e[0])["m_per_px"]) * e[2] * 0.5
		if half > 1.5 and roads.edge(Vector2(e[1].x, e[1].z)) < half:
			on.append("%s (%d, %d)" % [e[0], e[1].x, e[1].z])
	print("  ", keys.size(), " pieces of land, ", l.got.size(), " things, ", seen, " boulders and trunks")
	print("PASS " if on.is_empty() and seen > 100 else "FAIL ", "no boulder or trunk reaches onto a road (", on.size(), ": ", on.slice(0, 8), ")")
	l.free()
	quit()
