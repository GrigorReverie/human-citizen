extends SceneTree
## Speed probe (performance round 1): xvfb-run godot --rendering-driver opengl3 --path . -s res://tests/perf_probe.gd -- zooms=9,40,72,170 frames=40
## Prints per zoom: average frame ms (CPU+GPU, software GL in the cloud), draw calls, triangles, objects.
var main
var f := 0
var zooms := [9.0, 40.0, 72.0, 170.0]
var frames := 40
var zi := 0
var t0 := 0
var acc := {}
var warm := 20
var extra := []
var budget := {}
var fails := 0
func _initialize():
	for a in OS.get_cmdline_user_args():
		var kv = a.split("=", true, 1)
		if kv.size() != 2: continue
		if kv[0] == "zooms": zooms = Array(kv[1].split(",")).map(func(s): return float(s))
		if kv[0] == "frames": frames = int(kv[1])
	budget = JSON.parse_string(FileAccess.get_file_as_string("res://places/halden/budget.json")) if FileAccess.file_exists("res://places/halden/budget.json") else {}
	main = load("res://halden.tscn").instantiate()
	root.add_child(main)
	if main.has_method("_kinds_report"):
		pass
func _set_zoom(z):
	main.rig._goal = z
	main.rig.snap()
func _process(_d):
	f += 1
	if f == 5:
		_report_kinds()
		_set_zoom(zooms[0])
		t0 = Time.get_ticks_usec()
	if f < 5:
		return false
	var k := f - 5
	if k == warm:
		t0 = Time.get_ticks_usec()
		acc = {"dc": 0.0, "pr": 0.0, "ob": 0.0}
	elif k > warm:
		acc["dc"] += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		acc["pr"] += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		acc["ob"] += Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
	if k == warm + frames:
		var ms := (Time.get_ticks_usec() - t0) / 1000.0 / frames
		var dc: float = acc["dc"] / frames
		var pr: float = acc["pr"] / frames
		var ok: bool = budget.is_empty() or (dc <= budget["draws"] and pr <= budget["tris"])
		if not ok:
			fails += 1
		print("PERF zoom %5.0f  %6.1f ms  draws %6.0f  tris %9.0f  objects %6.0f  %s" % [zooms[zi], ms, dc, pr, acc["ob"] / frames, "ok" if ok else "OVER BUDGET"])
		zi += 1
		if zi >= zooms.size():
			print("PERF RESULT ", "PASS" if fails == 0 else "FAIL (%d zooms over budget)" % fails)
			return true
		_set_zoom(zooms[zi])
		f = 5 + 0
		f = 5
	return false
func _report_kinds():
	var fol = main.foliage
	var per := {}
	for c in fol.get_children():
		if c is MultiMeshInstance3D and c.layers == 1:
			var mm: MultiMesh = c.multimesh
			var kind := "?"
			for k in fol.mats:
				if fol.mats[k] == c.material_override: kind = k
			var tris := 0
			var m: Mesh = mm.mesh
			for s in m.get_surface_count():
				var arr = m.surface_get_arrays(s)
				var idx = arr[Mesh.ARRAY_INDEX]
				tris += (idx.size() if idx else arr[Mesh.ARRAY_VERTEX].size()) / 3
			if not per.has(kind): per[kind] = [0, 0, 0]
			per[kind][0] += mm.instance_count
			per[kind][1] += mm.instance_count * tris
			per[kind][2] += 1
	for k in per:
		print("KIND %-9s instances %6d  tris %9d  multimeshes %5d" % [k, per[k][0], per[k][1], per[k][2]])
