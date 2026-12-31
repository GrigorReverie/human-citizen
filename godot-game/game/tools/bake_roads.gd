extends SceneTree
## Finds the roads between the generated places and writes them to pixel/wide/roads.json (Roads reads it). Run again after a
## place moves, its plan changes or the land is baked again:
## godot --headless --path . -s res://tools/bake_roads.gd
## Where a road climbs too hard it also eases the land under it (wide_h.bin), so bake the land first, then the roads.
## Then tools/bake_valley_road.gd (Halden's own stretch over the ridge is put back in front) and tools/bake_grass.gd.
## A new road: a line in WANT. "w": the west end of a place's street, "e": its east end; or a point of the land.
const WANT := [
	["w_dunecamp", "e", "w_mill", "w"],
	["w_saltworks", "e", "w_dunecamp", "w"],
	["w_steps", "w", "w_saltworks", "w"],
	["w_mill", "e", "w_shoulder", "w"],
	["halden", Vector2(810, -822), "w_dunecamp", "e"],       # from the edge of Halden's own valley, up onto the first
]


func _initialize() -> void:
	var t := Time.get_ticks_msec()
	var p := PixelPieces.new()
	var plan := RoadPlan.new()
	plan.setup(Rect2(-6000, -6400, 14600, 12600))
	var out := []
	for w in WANT:
		var a := _end(p, w[0], w[1])
		var b := _end(p, w[2], w[3])
		var line := plan.road(a[0], a[1], b[0], -b[1])
		if w[0] == "halden":                     # it ends where it meets a road that is there already
			for i in line.size():
				for r in out:
					for q in r["pts"]:
						if line.size() > i and line[i].distance_to(Vector2(q[0], q[1])) < 26.0:
							line = line.slice(0, i)
							line.append(Vector2(q[0], q[1]))
		out.append({"a": w[0], "b": w[2], "pts": Array(line).map(func(q): return [snappedf(q.x, 0.1), snappedf(q.y, 0.1)])})
		var cut := plan.grade(line)
		var steep := 0.0
		for i in line.size() - 1:
			steep = maxf(steep, absf(plan._at(line[i + 1]) - plan._at(line[i])) / line[i].distance_to(line[i + 1]))
		print(w[0], " - ", w[2], ": ", line.size(), " points, straight ", roundi(a[0].distance_to(b[0])), " m, steepest ", snappedf(steep, 0.01), ", eased in ", cut, " places")
	FileAccess.open("res://pixel/wide/roads.json", FileAccess.WRITE).store_string(JSON.stringify(out))
	var h := ProjectSettings.globalize_path(WideMap.H_BIN)
	WideMap.save_heights(plan.h, h + ".webp")            # (Godot picks the format by the name's end)
	DirAccess.rename_absolute(h + ".webp", h)
	print("roads in ", (Time.get_ticks_msec() - t) / 1000.0, " s")
	p.free()
	quit()


func _end(p: PixelPieces, id: String, which) -> Array:
	if which is Vector2:
		return [which, Vector2(0, -1)]
	var at: Vector2 = WideMap.PLACES[id]["at"]
	var m := TownGen.recipe(id, WideLand.BUILD[id]["gen"], p)
	var st: Vector2 = m["street"]
	return [at + Vector2(st.x if which == "w" else st.y, m["road"]), Vector2(-1 if which == "w" else 1, 0)]
