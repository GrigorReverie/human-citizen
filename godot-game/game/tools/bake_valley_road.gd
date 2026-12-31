extends SceneTree
## The road from Halden's east gate over the ridge to the edge of the valley, where the wide land's road takes it up (the
## Halden road in pixel/wide/roads.json). The valley is drawn by hand, so its road is too: WAY. It is cut into the hillside
## as a bench (valley_h.png and .bin), with two bends to get up there. Run it last: after bake_valley.gd (which draws the
## hill whole again) and after bake_roads.gd (which writes the road without this part):
## godot --headless --path . -s res://tools/bake_valley_road.gd
const WAY := [[178, -15.7], [184, -16.4], [194, -16.4], [204, -18], [214, -25], [223, -40], [237, -62], [262, -84], [292, -101], [322, -118], [344, -146], [364, -176], [386, -197], [414, -210],
	[438, -219], [449, -226], [452, -238], [445, -249], [432, -254], [400, -262], [360, -278], [318, -296], [286, -303], [266, -309], [256, -322], [260, -337], [274, -349], [300, -364],
	[332, -398], [362, -440], [390, -482], [424, -523], [470, -558], [500, -604], [540, -650], [600, -680], [672, -720], [740, -776], [786, -810], [810, -822]]
const MOST := 0.13                    # how hard it may climb
const FLAT := 4.6                     # half the bench, m
const RUN := 13.0                     # and how far the cut runs out into the hill


func _initialize() -> void:
	var way := PackedVector2Array()
	for q in WAY:
		way.append(Vector2(q[0], q[1]))
	var raw := RoadPlan.even(way, 4.0)
	for n in 3:
		var s := raw.duplicate()
		for i in range(1, raw.size() - 1):
			s[i] = raw[i] * 0.5 + (raw[i - 1] + raw[i + 1]) * 0.25
		raw = s
	var line := RoadPlan.even(raw, 4.0)
	# how high it runs: the hill's own height, calmed, then eased until no step climbs too hard
	var v := ValleyMap.new()
	var y := PackedFloat32Array()
	for p in line:
		y.append(v.height(p.x, p.y))
	var was := y.duplicate()
	for n in 6000:
		var calm := true
		if n < 12:
			var s := y.duplicate()
			for i in range(1, y.size() - 1):
				s[i] = y[i] * 0.5 + (y[i - 1] + y[i + 1]) * 0.25
			y = s
		for i in y.size() - 1:
			var up := y[i + 1] - y[i]
			var over := absf(up) - MOST * line[i].distance_to(line[i + 1])
			if over > 0.005:
				calm = false
				var a := 0.0 if i == 0 else (1.0 if i == y.size() - 2 else 0.5)
				y[i] += signf(up) * over * a
				y[i + 1] -= signf(up) * over * (1.0 - a)
		if calm and n >= 12:
			break
	var steep := 0.0
	var deep := 0.0
	for i in y.size() - 1:
		steep = maxf(steep, absf(y[i + 1] - y[i]) / line[i].distance_to(line[i + 1]))
		deep = maxf(deep, absf(y[i] - was[i]))
	print("Halden's road: ", roundi(line.size() * 4.0), " m, steepest ", snappedf(steep, 0.01), ", deepest cut or bank ", snappedf(deep, 0.1), " m")
	# the bench
	var img := Image.load_from_file(ProjectSettings.globalize_path("res://pixel/valley/valley_h.png"))
	var near := {}
	var r := ceili((FLAT + RUN) / ValleyMap.TEX) + 1
	for i in line.size() - 1:
		var c := Vector2i(((line[i] - Vector2(ValleyMap.X0, ValleyMap.Z0)) / ValleyMap.TEX).floor())
		for dj in range(-r, r + 1):
			for di in range(-r, r + 1):
				var t := c + Vector2i(di, dj)
				if t.x < 0 or t.y < 0 or t.x >= img.get_width() or t.y >= img.get_height():
					continue
				var m := Vector2(ValleyMap.X0, ValleyMap.Z0) + (Vector2(t) + Vector2(0.5, 0.5)) * ValleyMap.TEX
				var q := Geometry2D.get_closest_point_to_segment(m, line[i], line[i + 1])
				var d := m.distance_to(q)
				if d < FLAT + RUN and (not near.has(t) or d < near[t][0]):
					near[t] = [d, lerpf(y[i], y[i + 1], line[i].distance_to(q) / line[i].distance_to(line[i + 1]))]
	for t in near:
		var m := Vector2(ValleyMap.X0, ValleyMap.Z0) + (Vector2(t) + Vector2(0.5, 0.5)) * ValleyMap.TEX
		if m.x < 190.0:                                 # (the town's own ground stays as it is)
			continue
		var h := lerpf(v.height(m.x, m.y), near[t][1], (1.0 - smoothstep(FLAT, FLAT + RUN, near[t][0])) * smoothstep(190.0, 205.0, m.x))
		var b := int(clampf((h - ValleyMap.H0) / (ValleyMap.H1 - ValleyMap.H0), 0.0, 1.0) * 65535.0)
		img.set_pixelv(t, Color8(b >> 8, b & 255, 0, 255))
	img.save_png(ProjectSettings.globalize_path("res://pixel/valley/valley_h.png"))
	ValleyMap.pack(img, ProjectSettings.globalize_path("res://pixel/valley/valley_h.bin"))
	# and its line, before the part that is there already
	var all: Array = JSON.parse_string(FileAccess.get_file_as_string(Roads.FILE))
	for e in all:
		if e["a"] == "halden":
			var on: Array = e["pts"].filter(func(q): return Vector2(q[0], q[1]).distance_to(line[-1]) > 1.0 and q[1] < line[-1].y)
			e["pts"] = Array(RoadPlan.even(line, 12.0)).map(func(q): return [snappedf(q.x, 0.1), snappedf(q.y, 0.1)]) + on
	FileAccess.open(Roads.FILE, FileAccess.WRITE).store_string(JSON.stringify(all))
	quit()
